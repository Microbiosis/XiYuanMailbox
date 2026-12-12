# mail

> 最后核对：2026-12-12（依据：`rust/src/mail/mod.rs`、`rust/src/mail/types.rs`、`rust/src/mail/helpers.rs`、`rust/src/mail/parse.rs`、`rust/src/protocol/imap/mod.rs`）

> 邮件数据模型与工具函数

## 文件

- `rust/src/mail/mod.rs` (10 行) — 模块导出（`pub use helpers::* / parse::* / types::*`）
- `rust/src/mail/types.rs` (69 行) — `MailMessage`, `MailPart`, `MailAttachment`, `MailAddress`
- `rust/src/mail/helpers.rs` (603 行) — [[mail-helpers]]
- `rust/src/mail/parse.rs` (255 行) — [[mail-parse]]

## 数据流

```
原始 bytes
  ↓
parse_raw_email (mail/parse)
  ↓
MailMessage {
  headers, from, to, cc, bcc, subject, date,
  message_id, in_reply_to, references,
  body (text/plain),
  body_html (text/html),
  parts (Vec<MailPart> 递归树),
  attachments (Vec<MailAttachment>)
}
```

## 关联

- [[mail-parse]] — MIME 解析器
- [[mail-helpers]] — 辅助函数
- [[mime]] — 底层编解码
- [[IMAP]] — fetch_messages 调用 parse_raw_email
