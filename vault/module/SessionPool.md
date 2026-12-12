# SessionPool

> 会话池管理，桥接 Flutter 与协议层（原 Lua 桥接已移除）

> 最后核对：2026-12-12（依据：rust/src/protocol/pool.rs）

## 文件

`protocol/pool.rs` (404 行)（相对 `rust/src/`）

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
| connect(pool, config) | async，双 spawn 并行 |
| disconnect(pool, sid) | 同步，直接 remove |
| fetch(pool, sid, folder, opts) | async，spawn_blocking |
| send(pool, sid, envelope) | async，spawn_blocking |
| search(pool, sid, query) | async，spawn_blocking |
| set_flags(pool, sid, ids, flags) | async，spawn_blocking |
| sync(pool, sid, folder) | async，spawn_blocking，返回 `(total, new)` |

## 池内数据类型

| 类型 | 说明 |
|------|------|
| FetchResult | fetch 的返回结构（`id`/`from`/`to`/`cc`/`subject`/`body`/`date`/`flags`/`attachments`） |
| FetchAttachment | fetch 附件（`filename`/`mime_type`/`size`/`content_id`/`content`） |
| FetchOpts | fetch 选项（`limit`，默认 50；`offset`，默认 0） |

## 关联

- [[I-O 隔离策略]] — 核心设计模式
- [[OAuth2]] — connect 时自动刷新 token
- [[IMAP]], [[SMTP]] — 管理的会话类型
- [[AccountConfig]] — 账户配置
