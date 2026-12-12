# api

> Flutter ↔ Rust API 层 (flutter_rust_bridge)

> 最后核对：2026-12-12（依据：rust/src/api/ 全部 20 个文件、rust/src/api/mod.rs、rust/src/api/storage.rs、rust/src/api/models.rs）

## 文件

`api/` 共 **20** 个文件，按域拆分（相对 `rust/src/`）：

- `api/mod.rs` (538 行) — 桥接入口：子模块声明、re-export、薄包装函数
- `api/storage.rs` (234 行) — 存储 API (直通轨)
- `api/canvas.rs` (25 行) — 画布 API
- 其余 17 个：`account.rs`、`ai.rs`、`app.rs`、`cleanup.rs`、`contact.rs`、`e2ee.rs`、`events.rs`、`export.rs`、`idle.rs`、`models.rs`、`offline.rs`、`plugin_actions.rs`、`plugin_install.rs`、`plugin_lifecycle.rs`、`plugin_repo.rs`、`rule.rs`、`template.rs`

## API 函数

```rust
// 存储直通轨（薄包装在 api/mod.rs，实现在 api/storage.rs）
api_storage_init()                                        → bool
api_storage_search(text, folder, is_read, is_starred, has_attachments, limit, offset) → Vec<MailInfo>
api_storage_search_query(query)                           → SearchResult
api_storage_fetch_inbox(folder, limit, offset)            → Vec<MailInfo>
api_storage_fetch_mail(mail_id)                           → Option<MailInfo>
api_storage_toggle_read(mail_id)                          → bool
api_storage_toggle_star(mail_id)                          → bool
api_storage_delete(mail_id)                               → bool

// 应用 / 账户 / 事件
api_init() / api_init_with_root(root_path)                → String
api_health_check()                                        → "ok"
api_account_info()                                        → AccountInfo
api_send_mail(to, subject, body, cc, encrypt)              → SendResult
api_download_attachment(mail_id, filename)                → Vec<u8>
api_fetch_inbox(folder, limit, offset)                    → Vec<MailInfo>   // 兼容旧名
api_event_stream()                                        → Stream<Uint8List>
```

`api/storage.rs` 里有 7 个函数标了 `#[cfg_attr(feature = "flutter", frb(ignore))]`（`api_storage_set_engine`、`toggle_read`、`toggle_star`、`delete`、`fetch_mail`、`fetch_inbox`、`search_query`），不生成 Dart 绑定；Dart 侧同名绑定来自 `api/mod.rs` 里的薄包装。

## 数据类型

| 类型 | 字段 |
|------|------|
| MailInfo | id, messageId, from, to, cc, subject, body, bodyHtml, bodyText, date, isRead, isStarred, tags, attachments, isEncrypted, isSigned |
| AttachmentInfo | filename, mimeType, size, contentId |
| AccountInfo | name, email, provider, connected |
| SearchResult | mails, total |
| SendResult | success, message |
| ContactInfo | id, name, email, phone, groupName, avatarUrl |

（Rust 侧字段名为 snake_case：`models.rs` 定义 `MailInfo` / `AttachmentInfo` / `AccountInfo` / `SearchResult` / `SendResult` / `ContactInfo`；`SearchResult` 里的 `highlights` 只存在于 `storage::types::SearchResult`，FRB 传输模型不含该字段。）

## 关联

- [[bridge-api]] — FRB 自动生成的 Dart 绑定
- [[storage]] — 直通轨存储
- [[protocol]] — IMAP/SMTP/POP3 协议实现
