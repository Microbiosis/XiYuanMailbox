# wasm

> 最后核对：2026-12-12（依据：`rust/src/wasm/` 全部源文件）

> WebAssembly 插件运行时

## 文件

- `rust/src/wasm/mod.rs` (120 行) — 模块导出 + 全局运行时单例
- `rust/src/wasm/runtime.rs` (251 行) — Wasmtime 引擎与插件实例池
- `rust/src/wasm/imports.rs` (487 行) — 宿主函数导入（10 处 func_wrap）
- `rust/src/wasm/manifest.rs` (266 行) — WASM 插件清单解析（plugin.toml）

## 核心结构

```rust
struct WasmRuntime {
    engine: &'static Engine,
    linker: Linker<PluginState>,
    instances: Mutex<HashMap<String, WasmPluginInstance>>,
}
```

全局单例：`OnceLock<RwLock<WasmRuntime>>`，经 `get_wasm_runtime()` 取得。

## Rust API

模块级函数：`get_wasm_runtime()`、`scan_plugins(plugin_dir)`、`generate_sample_manifest()`。
`WasmRuntime` 方法：new / register_imports / load_plugin / call_plugin_func / unload_plugin / loaded_plugins / instances_for_action。

> 需复核：原笔记列出的 `load(path)` / `call(id, func, args)` / `unload(id)` 不是本模块的函数；对 Flutter 暴露的是 `rust/src/api/plugin_actions.rs` 的 `api_plugin_call_action` 等桥接函数。

## 安全模型

当前实现不使用 WASI（全库检索无 `wasi` 引用），隔离靠 Wasmtime 机制：

- 燃料计量（`consume_fuel`）：`fuel_limit = 100_000_000`，初始化阶段 10,000,000
- Epoch 中断：每次调用设置 epoch deadline，超时强制终止
- 内存限制：`MemoryLimit` 上限 16 MB，table 上限 10,000 项
- 主机操作累计超时：`HOST_OP_TIMEOUT_MS = 2000`（`rust/src/wasm/imports.rs`）
- 权限校验：`PluginPermission` 定义 11 种权限；`check_permission` 实际只校验 `mail.read` 与 `notification`

## 关联

- [[plugin_loader]] — 插件加载辅助
- [[manifest]] — Lua 侧插件清单（`rust/src/manifest.rs`）；WASM 插件清单解析在 `rust/src/wasm/manifest.rs`
