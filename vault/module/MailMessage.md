# MailMessage

> 核心邮件数据结构

## 定义

`mail/types.rs`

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
    pub headers: HashMap<String, String>,
    pub body: Option<String>,        // text/plain
    pub body_html: Option<String>,   // text/html
    pub parts: Vec<MailPart>,        // MIME 部件树
    pub attachments: Vec<MailAttachment>,
}
```

## 关联结构

- [[MailPart]] — 递归 MIME 部件
- [[MailAttachment]] — 附件元信息
- [[MailAddress]] — 地址解析

## 生产者

- [[mail/parse]] — `parse_raw_email()` 从原始字节解析

## 消费者

- [[IMAP]] — fetch_messages 返回
- [[mail/helpers]] — build_reply, build_forward
- [[storage]] — 存入 redb

## 关联

- [[mail]] — 父模块
