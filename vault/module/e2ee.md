# e2ee

> 端到端加密会话管理

## 文件

- `mod.rs` — register(lua) (59 行)
- `protocol.rs` — 会话协议实现 (115 行)

## 全局状态

`OnceLock<RwLock<E2EEState>>` — sessions + tickets

## 核心结构

```rust
struct Session { id, peer_id, algorithm, session_key, nonce, state, created_at, updated_at }
struct Ticket { ticket_type, session_id, encrypted_key, signature, expires }
```

## Lua API

```lua
ext.e2ee.create_session(peer_id, algorithm?)  → Session (默认 aes-256-gcm)
ext.e2ee.close_session(sid)                   → true
ext.e2ee.encrypt(sid, plaintext)              → ciphertext
ext.e2ee.decrypt(sid, ciphertext)             → plaintext
ext.e2ee.issue_ticket(sid, ticket_type?)      → Ticket
ext.e2ee.verify_ticket(token)                 → Session
```

## 设计模式

[[全局状态模式]]

## 关联

- [[crypto]] — 密钥生成
