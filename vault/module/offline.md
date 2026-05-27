# offline

> 离线操作队列

## 文件

- `mod.rs` — register(lua)
- `queue.rs` — 队列实现

## 全局状态

`OnceLock<RwLock<OfflineQueue>>` — ops + network + max_size

## 核心结构

```rust
struct OfflineOp { id, op_type, params, priority, status, retries, max_retries, created_at }
```

## Lua API

```lua
ext.offline.enqueue(type, params, priority) → true
ext.offline.dequeue()                       → OfflineOp
ext.offline.peek()                          → OfflineOp
ext.offline.sync()                          → [OfflineOp]
ext.offline.retry(id)                       → true
ext.offline.size()                          → int
ext.offline.clear()                         → true
ext.offline.set_network(status)             → true
```

## 设计模式

[[全局状态模式]]

## 关联

无外部模块依赖（self-contained）
