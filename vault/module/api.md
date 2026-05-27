# api

> Flutter ↔ Rust API 层 (flutter_rust_bridge)

## 文件

- `api/mod.rs` (608 行) — 主 API 函数
- `api/storage.rs` (218 行) — 存储 API (直通轨)
- `api/canvas.rs` (25 行) — 画布 API

## 直通轨 API（免 Lua）

```rust
api_storage_mails(folder, opts)      → Vec<MailInfo>
api_storage_search(query)            → SearchResult
api_storage_star(id, starred)        → bool
api_storage_delete(id)               → bool
api_download_attachment(id, filename) → Vec<u8>
api_health_check()                   → "ok"
```

## Lua 轨 API

```rust
api_fetch_inbox(account_id, opts)    → Vec<MailInfo>
api_send_mail(account_id, envelope)  → String
api_event_stream()                   → Stream<Event>
```

## 数据类型

| 类型 | 字段 |
|------|------|
| MailInfo | id, from, to, subject, body, date, isRead, isStarred, tags, attachments |
| AttachmentInfo | filename, mimeType, size, contentId |
| AccountInfo | name, email, provider, connected |
| SearchResult | mails, total, highlights |

## 关联

- [[bridge-api]] — FRB 自动生成的 Dart 绑定
- [[storage]] — 直通轨存储
- [[protocol]] — Lua 轨协议
- [[vm_pool]] — with_vm() 借出 VM 执行 Lua 轨
- [[lua_host]] — 应用初始化
