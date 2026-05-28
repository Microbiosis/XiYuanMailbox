# e2ee

> 端到端加密会话管理

## 文件

- `mod.rs` — 模块入口，注册 flutter_rust_bridge API (59 行)
- `protocol.rs` — 会话协议实现 (115 行)

## 全局状态

`OnceLock<RwLock<E2EEState>>` — sessions + tickets

## 核心结构

```rust
struct Session { id, peer_id, algorithm, session_key, nonce, state, created_at, updated_at }
struct Ticket { ticket_type, session_id, encrypted_key, signature, expires }
```

## Rust API (纯 Rust)

通过 flutter_rust_bridge 暴露给 Flutter，Lua API (`ext.e2ee.*`) 已移除。

## 设计模式

[[全局状态模式]]

## 关联

- [[crypto]] — 密钥生成
