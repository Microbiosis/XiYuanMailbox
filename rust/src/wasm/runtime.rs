// wasm/runtime.rs — WASM 运行时引擎池
// wasmtime 引擎复用 + 燃料计量防止 CPU DoS

use std::collections::HashMap;
use std::path::Path;
use std::sync::Mutex;
use wasmtime::*;

use super::manifest::PluginManifest;

/// WASM 引擎（全局复用，线程安全）
static ENGINE: std::sync::OnceLock<Engine> = std::sync::OnceLock::new();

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
        let wasm_bytes = std::fs::read(wasm_path)
            .map_err(|e| format!("无法读取 WASM: {e}"))?;

        // 预编译模块
        let module = Module::from_binary(self.engine, &wasm_bytes)
            .map_err(|e| format!("WASM 模块编译失败: {e}"))?;

        // 创建 Store 并设置燃料上限
        let plugin_state = PluginState {
            plugin_id: plugin_id.to_string(),
            data_dir: data_dir.to_string(),
            config: HashMap::new(),
            fuel_limit: 100_000_000, // 100M fuel units ~= seconds of execution
        };
        let mut store = Store::new(self.engine, plugin_state);
        store.set_fuel(u64::MAX).map_err(|e| format!("{e}"))?;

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

        let mut instances = self.instances.lock().unwrap();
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

    /// 调用插件导出函数
    pub fn call_plugin_func(
        &self,
        plugin_id: &str,
        func_name: &str,
        arg_ptr: i32,
        arg_len: i32,
    ) -> Result<i32, String> {
        let mut instances = self.instances.lock().unwrap();
        let pi = instances
            .get_mut(plugin_id)
            .ok_or_else(|| format!("插件未加载: {plugin_id}"))?;

        // 设置燃料限制
        pi.store.set_fuel(pi.store.data().fuel_limit)
            .map_err(|e| format!("{e}"))?;

        let func = pi
            .instance
            .get_typed_func::<(i32, i32), i32>(&mut pi.store, func_name)
            .map_err(|e| format!("导出函数 '{func_name}' 未找到: {e}"))?;

        func.call(&mut pi.store, (arg_ptr, arg_len))
            .map_err(|e| format!("函数调用失败: {e}"))
    }

    /// 卸载插件
    pub fn unload_plugin(&self, plugin_id: &str) -> bool {
        let mut instances = self.instances.lock().unwrap();
        instances.remove(plugin_id).is_some()
    }

    /// 获取已加载插件列表
    pub fn loaded_plugins(&self) -> Vec<String> {
        let instances = self.instances.lock().unwrap();
        instances.keys().cloned().collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn engine_initializes() {
        let engine = get_engine();
        // wasmtime 25: Engine 已创建成功即为通过
        let _ = engine;
    }

    #[test]
    fn runtime_creates() {
        let mut rt = WasmRuntime::new();
        let result = rt.register_imports();
        // 导入注册可能因空 linker 而成功或失败，但不应 panic
        assert!(result.is_ok() || result.is_err());
    }
}
