# offline

> 离线操作队列

## 文件

- `mod.rs` — 模块入口
- `queue.rs` — 队列实现

## 全局状态

`OnceLock<RwLock<OfflineQueue>>` — ops + network + max_size

## 核心结构

```rust
struct OfflineOp { id, op_type, params, priority, status, retries, max_retries, created_at }
```

## Rust API

Lua 绑定已移除，当前为纯 Rust 模块，通过 flutter_rust_bridge 暴露给 Flutter。

## 设计模式

[[全局状态模式]]

## 关联

无外部模块依赖（self-contained）
