# offline

> 最后核对：2026-12-12（依据：`rust/src/offline/mod.rs`、`rust/src/offline/queue.rs`、`rust/src/api/offline.rs`）

> 离线操作队列

## 文件

- `rust/src/offline/mod.rs` — 模块入口，定义 `OfflineOp` / `OfflineQueue` 与全局状态 (50 行)
- `rust/src/offline/queue.rs` — 队列实现，内存 + redb 双写 (146 行)

## 全局状态

`OnceLock<RwLock<OfflineQueue>>` — ops + network + max_size

## 核心结构

```rust
struct OfflineOp { id, op_type, params, priority, status, retries, max_retries, created_at }
```

## Rust API

通过 flutter_rust_bridge 暴露（`rust/src/api/offline.rs`）：

```
api_offline_enqueue(op_type, params, priority?) → bool
api_offline_list()                             → [OfflineOpInfo]
api_offline_size()                             → u32
api_offline_clear()                            → bool
api_offline_set_network(status)                → bool
api_offline_replay()                           → u32
```

队列层函数（`rust/src/offline/queue.rs`）：enqueue / dequeue / peek / sync_ops / retry / size / clear / set_network / get_network。

## 设计模式

[[全局状态模式]]

## 关联

- `crate::api::storage` — 队列内容通过 redb 持久化（`ensure_store()`）；`rust/src/storage/store.rs` 反向引用 `crate::offline::OfflineOp`

> 需复核：原笔记写「无外部模块依赖（self-contained）」，实际本模块依赖 `crate::api::storage` 做持久化。
