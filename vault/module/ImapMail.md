# ImapMail

> IMAP 邮件数据结构

## 定义

`protocol/imap/types.rs`

```rust
pub struct ImapMail {
    pub id: String,
    pub from: String,
    pub to: String,
    pub cc: Option<String>,
    pub subject: String,
    pub body: Option<String>,
    pub date: Option<String>,
    pub flags: Vec<String>,
    pub attachments: Vec<AttachmentInfo>,
}

pub struct AttachmentInfo {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    pub content_id: Option<String>,
    pub content: Vec<u8>,  // 二进制内容（serde skip，不序列化到 JSON）
}

pub struct FetchOptions {
    pub limit: u32,
    pub offset: u32,
}
```

## 生产者

- [[IMAP]] — fetch_messages 产出

## 消费者

- [[SessionPool]] — fetch 转换为 Lua table

## 关联

- [[IMAP]] — 生产者
- [[MailMessage]] — 底层解析模型
