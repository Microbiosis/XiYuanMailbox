# MailPart

> 递归 MIME 部件树节点

> 最后核对：2026-12-12（依据：rust/src/mail/types.rs、rust/src/mail/parse.rs、rust/src/mail/helpers.rs）

## 定义

`mail/types.rs`（相对 `rust/src/`）

```rust
pub struct MailPart {
    pub content_type: String,      // "text/plain", "application/pdf"
    pub encoding: String,          // "base64", "quoted-printable", "7bit"
    pub content: Vec<u8>,          // 原始内容字节
    pub headers: HashMap<String, String>,
    pub filename: Option<String>,  // Content-Disposition filename
    pub content_id: Option<String>,
    pub parts: Vec<MailPart>,      // 子部件（multipart 递归）
}
```

## 树结构示例

```
multipart/mixed
├── text/plain          → "Hello"
├── multipart/related
│   ├── text/html       → "<b>Bold</b>"
│   └── image/png       → (inline)
└── application/pdf     → (attachment, filename="doc.pdf")
```

## 生产者

- [[mail-parse]] — `parse_multipart_parts()` 递归解析 boundary

## 消费者

- [[mail-helpers]] — `get_text_body`, `get_html_body`, `extract_attachments`

## 关联

- [[MailMessage]] — 父结构，持有 `parts: Vec<MailPart>`
- [[mail-parse]] — 解析器
- [[mime-parse]] — 底层 Content-Type 解码（`mail/parse.rs` 直接 `use crate::mime::parse::{…}`）
