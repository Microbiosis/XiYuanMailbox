# protocol

> IMAP/SMTP/POP3 协议层，Lua 绑定入口

## 文件

- `mod.rs` — register(lua)，注册 ext.mail.*
- `account.rs` — [[AccountConfig]], [[AuthMethod]]
- `auth.rs` — [[OAuth2Store]], refresh_access_token
- `pool.rs` — [[SessionPool]]
- `imap/mod.rs` — [[IMAP]]
- `imap/types.rs` — [[ImapMail]], [[AttachmentInfo]]
- `smtp/mod.rs` — [[SMTP]]
- `pop3/mod.rs` — [[POP3]]

## Lua API

```lua
ext.mail.connect(config)      → session_id
ext.mail.disconnect(sid)      → true
ext.mail.fetch(sid, folder, opts?) → [{id, from, to, subject, body, attachments}]
ext.mail.send(sid, envelope)  → message_id
ext.mail.search(sid, query)   → [uid, ...]
ext.mail.set_flags(sid, ids, flags) → true
ext.mail.sync(sid, folder)    → {total, new}
```

## 关联

- [[I/O 隔离策略]] — spawn_blocking 阻塞隔离
- [[SessionPool]] — 会话池实现
- [[OAuth2]] — token 自动刷新
- [[mail/parse]] — MIME 解析提取附件
