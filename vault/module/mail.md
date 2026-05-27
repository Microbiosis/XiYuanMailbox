# mail

> 邮件数据模型与工具函数

## 文件

- `mod.rs` — 模块导出
- `types.rs` — [[MailMessage]], [[MailPart]], [[MailAttachment]], [[MailAddress]]
- `helpers.rs` — [[mail/helpers]]
- `parse.rs` — [[mail/parse]]

## 数据流

```
原始 bytes
  ↓
parse_raw_email (mail/parse)
  ↓
MailMessage {
  headers, from, to, subject,
  body (text/plain),
  body_html (text/html),
  parts (Vec<MailPart> 递归树),
  attachments (Vec<MailAttachment>)
}
```

## 关联

- [[mail/parse]] — MIME 解析器
- [[mail/helpers]] — 辅助函数
- [[mime]] — 底层编解码
- [[IMAP]] — fetch_messages 调用 parse_raw_email
