# protocol

> IMAP/SMTP/POP3 协议层（原 Lua 绑定已移除，现通过 flutter_rust_bridge 暴露）

## 文件

- `mod.rs` — 协议模块导出
- `account.rs` — [[AccountConfig]], [[AuthMethod]]
- `auth.rs` — [[OAuth2Store]], refresh_access_token
- `pool.rs` — [[SessionPool]]
- `imap/mod.rs` — [[IMAP]]
- `imap/types.rs` — [[ImapMail]], [[AttachmentInfo]]
- `smtp/mod.rs` — [[SMTP]]
- `pop3/mod.rs` — [[POP3]]

## Rust API（通过 flutter_rust_bridge 暴露）

```
connect(config)      → session_id
disconnect(sid)      → true
fetch(sid, folder, opts?) → [{id, from, to, subject, body, attachments}]
send(sid, envelope)  → message_id
search(sid, query)   → [uid, ...]
set_flags(sid, ids, flags) → true
sync(sid, folder)    → {total, new}
```

## 关联

- [[I/O 隔离策略]] — spawn_blocking 阻塞隔离
- [[SessionPool]] — 会话池实现
- [[OAuth2]] — token 自动刷新
- [[mail/parse]] — MIME 解析提取附件
