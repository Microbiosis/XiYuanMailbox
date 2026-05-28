# wasm

> WebAssembly 插件运行时

## 文件

- `wasm/mod.rs` (211 行) — 模块导出
- `wasm/runtime.rs` (175 行) — Wasmtime 引擎初始化
- `wasm/imports.rs` (152 行) — WASI 导入函数
- `wasm/manifest.rs` (213 行) — WASM 插件清单解析

## 核心结构

```rust
struct WasmRuntime {
    engine: Engine,
    linker: Linker<WasiCtx>,
}
```

## Rust API（通过 flutter_rust_bridge 暴露）

```
load(path)          → instance_id
call(id, func, args) → result
unload(id)          → true
```

## 安全模型

- WASI 沙箱隔离
- 文件系统访问受限
- 无网络访问

## 关联

- [[plugin_loader]] — WASM 插件加载器
- [[manifest]] — 插件清单
