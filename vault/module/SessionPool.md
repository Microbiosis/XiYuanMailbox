# SessionPool

> 会话池管理，桥接 Lua 与协议层

## 文件

`protocol/pool.rs` (431 行)

## 核心结构

```rust
pub struct SessionPool {
    pub imap_sessions: Mutex<HashMap<String, ImapSession>>,
    pub smtp_sessions: Mutex<HashMap<String, SmtpSession>>,
    pub configs: Mutex<HashMap<String, AccountConfig>>,
    pub oauth2: OAuth2Store,
}
```

## Extract → Spawn → Restore

所有协议操作遵循同一模式：

1. 从 Mutex<HashMap> 取出 session
2. `spawn_blocking(move || { session.method() })`
3. 放回池中

connect 特殊：IMAP + SMTP 两个 spawn_blocking 并行执行。

## 函数

| 函数 | 模式 |
|------|------|
| connect(lua, pool, config) | async，双 spawn 并行 |
| disconnect(pool, sid) | 同步，直接 remove |
| fetch(lua, pool, sid, folder, opts) | async，spawn_blocking |
| send(lua, pool, sid, envelope) | async，spawn_blocking |
| search(lua, pool, sid, query) | async，spawn_blocking |
| set_flags(pool, sid, ids, flags) | async，spawn_blocking |
| sync(lua, pool, sid, folder) | async，spawn_blocking |

## 关联

- [[I/O 隔离策略]] — 核心设计模式
- [[OAuth2]] — connect 时自动刷新 token
- [[IMAP]], [[SMTP]] — 管理的会话类型
- [[AccountConfig]] — 账户配置
