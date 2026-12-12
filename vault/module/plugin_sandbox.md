# plugin_sandbox

> **历史记录**（核对 2026-12-12）：本文档记录 V3.5.1 时期的状态，数字与结构不代表现状。
> **现状入口**：[rust/src/wasm/runtime.rs](../../rust/src/wasm/runtime.rs)（Wasmtime 的燃料计量 / epoch 中断 / 内存限制取代了原 WASI 沙箱）

> 插件沙箱环境（WASI 沙箱模式，Lua _ENV 沙箱已废弃）

## 文件

`plugin_sandbox.rs` (175 行)

## API

| 函数 | 功能 |
|------|------|
| create_sandbox() | 创建 WASI 沙箱（替代原 Lua VM） |
| load_plugin_into_sandbox(engine, wasm_bytes, name, id, perms) | 加载 WASM 插件到沙箱 |

## 白名单原则

### 允许
- **纯计算**：标准 WASM 指令集
- **宿主函数**：通过 Linker 注入的安全接口

### 阻止
- 文件系统访问（WASI 受限目录外）
- 网络访问
- 进程创建

## 沙箱强化

- WASI 权限最小化（只读目录挂载）
- 内存限制（防止 OOM）
- 每个插件有独立实例，无法跨实例访问

## 关联

- [[plugin_loader]] — 调用 create_sandbox + load_plugin_into_sandbox
- [[wasm]] — Wasmtime 运行时引擎
- [[manifest]] — 权限列表来源
