# protocol

> 最后核对：2026-12-12（依据：`rust/src/protocol/` 全部源文件、`rust/src/api/account.rs`、`rust/src/api/app.rs`、`rust/src/api/idle.rs`）

> IMAP/SMTP/POP3 协议层（原 Lua 绑定已移除）

## 文件

- `rust/src/protocol/mod.rs` — 协议模块导出 (9 行)
- `rust/src/protocol/account.rs` — [[AccountConfig]], `AuthMethod`
- `rust/src/protocol/auth.rs` — `OAuth2Store`, `OAuth2Token`, refresh_access_token
- `rust/src/protocol/pool.rs` — [[SessionPool]]
- `rust/src/protocol/imap/mod.rs` — [[IMAP]]
- `rust/src/protocol/imap/idle.rs` — IMAP IDLE 推送监听 (253 行)
- `rust/src/protocol/imap/types.rs` — [[ImapMail]], `AttachmentInfo`, `FetchOptions`
- `rust/src/protocol/smtp/mod.rs` — [[SMTP]]
- `rust/src/protocol/pop3/mod.rs` — [[POP3]]

## Rust API

`rust/src/protocol/pool.rs` 的会话池 API（纯 Rust；仓库内没有 `api_protocol_*` 桥接函数，未直接通过 flutter_rust_bridge 暴露）：

```
connect(pool, config)           → Result<String, String>          // session_id
disconnect(pool, sid)           → Result<(), String>
fetch(pool, sid, folder, opts?) → Result<Vec<FetchResult>, String>
send(pool, sid, from, to, cc?, subject, body) → Result<String, String>
search(pool, sid, query)        → Result<Vec<String>, String>
set_flags(pool, sid, ids, flags) → Result<(), String>
sync(pool, sid, folder)         → Result<(usize, usize), String>
```

`FetchResult { id, from, to, cc, subject, body, date, flags, attachments }`。

桥接层实际调用的是会话类：`ImapSession`（`rust/src/api/account.rs`）、`SmtpSession`（`rust/src/api/account.rs`、`rust/src/api/app.rs`）、`IdleWatcher`（`rust/src/api/idle.rs`）。

## 关联

- [[I-O 隔离策略]] — spawn_blocking 阻塞隔离
- [[SessionPool]] — 会话池实现
- [[OAuth2]] — token 自动刷新
- [[mail-parse]] — MIME 解析提取附件
