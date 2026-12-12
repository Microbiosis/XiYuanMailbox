# MailMessage

> 核心邮件数据结构

> 最后核对：2026-12-12（依据：rust/src/mail/types.rs、rust/src/mail/parse.rs、rust/src/mail/helpers.rs）

## 定义

`mail/types.rs`（相对 `rust/src/`）

```rust
pub struct MailMessage {
    pub from: Option<String>,
    pub to: Option<String>,
    pub cc: Option<String>,
    pub bcc: Option<String>,
    pub subject: Option<String>,
    pub date: Option<String>,
    pub message_id: Option<String>,
    pub in_reply_to: Option<String>,
    pub references: Option<String>,
    pub body: Option<String>,        // text/plain
    pub body_html: Option<String>,   // text/html
    pub headers: HashMap<String, String>,
    pub parts: Vec<MailPart>,        // MIME 部件树
    pub attachments: Vec<MailAttachment>,
}
```

## 关联结构

- [[MailPart]] — 递归 MIME 部件
- `MailAttachment` — 附件元信息（同文件 `mail/types.rs`，无独立笔记）
- `MailAddress` — 地址解析（同文件 `mail/types.rs`，无独立笔记）

## 生产者

- [[mail-parse]] — `parse_raw_email()` 从原始字节解析

## 消费者

- [[IMAP]] — fetch_messages 内部用它解析 MIME 提取附件
- [[mail-helpers]] — build_reply, build_forward

## 关联

- [[mail]] — 父模块

> 注意：redb 里存的是 `storage::types::Mail`（`storage/types.rs`），与 `mail::types::MailMessage` 是两套独立类型，没有转换代码。
