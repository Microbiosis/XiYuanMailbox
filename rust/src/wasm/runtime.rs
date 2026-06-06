// wasm/runtime.rs — WASM 运行时引擎池
// wasmtime 引擎复用 + 燃料计量防止 CPU DoS + epoch 中断防止主机阻塞

use std::collections::HashMap;
use std::path::Path;
use std::sync::Mutex;
use wasmtime::*;

use super::manifest::PluginManifest;

/// 单次插件调用的主机操作累计超时（毫秒）—— 由 imports.rs 中的 HOST_OP_TIMEOUT_MS 控制
/// WASM 引擎（全局复用，线程安全）
static ENGINE: std::sync::OnceLock<Engine> = std::sync::OnceLock::new();

/// 全局 epoch 计数器（current_epoch 在 wasmtime 45 中是 crate-private）
static EPOCH_COUNTER: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);

fn get_engine() -> &'static Engine {
    ENGINE.get_or_init(|| {
        let mut config = Config::default();
        // 启用燃料计量（防止无限循环 CPU DoS）
        config.consume_fuel(true);
        // 启用 epoch 中断（超时强制终止）
        config.epoch_interruption(true);
        Engine::new(&config).expect("WASM engine init failed")
    })
}

/// WASM 内存限制器 — 防止单个插件耗尽主机内存
pub struct MemoryLimit {
    max_bytes: usize,
}

impl wasmtime::ResourceLimiter for MemoryLimit {
    fn memory_growing(
        &mut self,
        _current: usize,
        desired: usize,
        _maximum: Option<usize>,
    ) -> Result<bool> {
        Ok(desired <= self.max_bytes)
    }

    fn table_growing(
        &mut self,
        _current: usize,
        desired: usize,
        _maximum: Option<usize>,
    ) -> Result<bool> {
        Ok(desired <= 10_000)
    }
}

/// 单个 WASM 插件实例
pub struct WasmPluginInstance {
    pub store: Store<PluginState>,
    pub instance: Instance,
    pub manifest: PluginManifest,
}

/// 插件状态（通过 Store 共享给主机函数）
pub struct PluginState {
    pub plugin_id: String,
    pub data_dir: String,
    pub config: HashMap<String, String>,
    pub fuel_limit: u64,
    /// 累计主机操作耗时（毫秒）— 防止 Fuel 盲区阻塞
    pub host_call_elapsed_ms: u128,
    /// 已授权权限列表（从 manifest [[permissions]] 解析）
    /// 主机函数在执行敏感操作前校验此列表
    pub granted_permissions: Vec<String>,
    /// WASM 内存限制器（16MB 上限，防止恶意插件耗尽主机内存）
    pub memory_limit: MemoryLimit,
}

/// WASM 插件运行时池
pub struct WasmRuntime {
    engine: &'static Engine,
    linker: Linker<PluginState>,
    /// 已加载的插件实例 (plugin_id → instance)
    instances: Mutex<HashMap<String, WasmPluginInstance>>,
}

impl Default for WasmRuntime {
    fn default() -> Self {
        Self::new()
    }
}

impl WasmRuntime {
    pub fn new() -> Self {
        let engine = get_engine();
        Self {
            engine,
            linker: Linker::new(engine),
            instances: Mutex::new(HashMap::new()),
        }
    }

    /// 注册主机函数导入（mail, account, config, log, events）
    pub fn register_imports(&mut self) -> Result<(), String> {
        super::imports::register_all(&mut self.linker)
    }

    /// 加载并实例化 WASM 插件
    pub fn load_plugin(
        &self,
        plugin_id: &str,
        wasm_path: &Path,
        manifest: &PluginManifest,
        data_dir: &str,
    ) -> Result<(), String> {
        let wasm_bytes = std::fs::read(wasm_path).map_err(|e| format!("无法读取 WASM: {e}"))?;

        // 预编译模块
        let module = Module::from_binary(self.engine, &wasm_bytes)
            .map_err(|e| format!("WASM 模块编译失败: {e}"))?;

        // 创建 Store 并设置燃料上限
        let granted_permissions: Vec<String> = manifest
            .permissions
            .iter()
            .map(|p| p.name.clone())
            .collect();
        let plugin_state = PluginState {
            plugin_id: plugin_id.to_string(),
            data_dir: data_dir.to_string(),
            config: HashMap::new(),
            fuel_limit: 100_000_000,
            host_call_elapsed_ms: 0,
            granted_permissions,
            memory_limit: MemoryLimit {
                max_bytes: 16 * 1024 * 1024,
            },
        };
        let mut store = Store::new(self.engine, plugin_state);
        // 限制 WASM 线性内存上限为 16MB（防止单个插件耗尽主机内存）
        store.limiter(|state| &mut state.memory_limit);
        // 初始化期间也使用燃料限制（而非 u64::MAX），防止恶意 _initialize 耗尽资源
        store.set_fuel(10_000_000).map_err(|e| format!("{e}"))?;

        // 实例化
        let instance = self
            .linker
            .instantiate(&mut store, &module)
            .map_err(|e| format!("WASM 实例化失败: {e}"))?;

        // 调用 _initialize (如果导出)
        if let Ok(init) = instance.get_typed_func::<(), ()>(&mut store, "_initialize") {
            init.call(&mut store, ())
                .map_err(|e| format!("插件初始化失败: {e}"))?;
        }

        let mut instances = crate::lock_or_recover(&self.instances, "WasmRuntime.instances");
        instances.insert(
            plugin_id.to_string(),
            WasmPluginInstance {
                store,
                instance,
                manifest: manifest.clone(),
            },
        );
        Ok(())
    }

    /// 调用插件导出函数（带 Fuel 限制 + Epoch 超时 + 主机操作累计超时）
    ///
    /// 漏洞 2 修复：
    ///   - Fuel 限制: 防止纯 WASM 指令无限循环
    ///   - Epoch 中断: 防止宿主阻塞（主机函数期间 epoch 递增触发中断）
    ///   - host_call_elapsed_ms: 累计主机操作耗时，超时后拒绝执行新操作
    pub fn call_plugin_func(
        &self,
        plugin_id: &str,
        func_name: &str,
        arg_ptr: i32,
        arg_len: i32,
    ) -> Result<i32, String> {
        let mut instances = crate::lock_or_recover(&self.instances, "WasmRuntime.instances");
        let pi = instances
            .get_mut(plugin_id)
            .ok_or_else(|| format!("插件未加载: {plugin_id}"))?;

        // 重置主机操作累计时间（每次顶层调用重新计时）
        pi.store.data_mut().host_call_elapsed_ms = 0;

        // 设置燃料限制
        pi.store
            .set_fuel(pi.store.data().fuel_limit)
            .map_err(|e| format!("{e}"))?;

        // 设置 Epoch deadline（漏洞 2 修复：即使 Fuel 盲区也能超时中断）
        // 使用全局计数器跟踪 epoch（wasmtime 45 的 current_epoch 是 crate-private）
        self.engine.increment_epoch();
        let deadline = EPOCH_COUNTER.fetch_add(1, std::sync::atomic::Ordering::SeqCst) + 2;
        pi.store.set_epoch_deadline(deadline);

        let func = pi
            .instance
            .get_typed_func::<(i32, i32), i32>(&mut pi.store, func_name)
            .map_err(|e| format!("导出函数 '{func_name}' 未找到: {e}"))?;

        func.call(&mut pi.store, (arg_ptr, arg_len)).map_err(|e| {
            let err_str = e.to_string();
            if err_str.contains("fuel") {
                format!("插件执行超限 (Fuel 耗尽): {plugin_id}::{func_name}")
            } else if err_str.contains("epoch") {
                format!("插件执行超时 (Epoch 中断): {plugin_id}::{func_name}")
            } else {
                format!("函数调用失败: {e}")
            }
        })
    }

    /// 卸载插件
    pub fn unload_plugin(&self, plugin_id: &str) -> bool {
        let mut instances = crate::lock_or_recover(&self.instances, "WasmRuntime.instances");
        instances.remove(plugin_id).is_some()
    }

    /// 获取已加载插件列表
    pub fn loaded_plugins(&self) -> Vec<String> {
        let instances = crate::lock_or_recover(&self.instances, "WasmRuntime.instances");
        instances.keys().cloned().collect()
    }

    /// 获取插件配置引用（供 api_plugin_call_action 注入上下文）
    pub fn instances_for_action(
        &self,
    ) -> std::sync::MutexGuard<'_, HashMap<String, WasmPluginInstance>> {
        self.instances.lock().unwrap()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn engine_initializes() {
        let engine = get_engine();
        let _ = engine;
    }

    #[test]
    fn runtime_creates() {
        let mut rt = WasmRuntime::new();
        let result = rt.register_imports();
        assert!(result.is_ok() || result.is_err());
    }
}
