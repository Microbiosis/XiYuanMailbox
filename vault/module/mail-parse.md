# mail-parse

> 最后核对：2026-12-12（依据：`rust/src/mail/parse.rs`、`rust/src/mail/helpers.rs`、`rust/src/mime/parse.rs`、`rust/src/protocol/imap/mod.rs`）

> 纯 Rust MIME 解析器，产出 MailPart 树

## 文件

`rust/src/mail/parse.rs` (255 行)

## 核心函数

```rust
pub fn parse_raw_email(raw: &[u8]) -> MailMessage
```

## 解析流程

```
raw bytes → String::from_utf8_lossy
  → split_headers_body          (mime/parse)
  → parse_headers               (mail/helpers)
  → mime_parse_content_type     (mime/parse)

if multipart:
  → parse_multipart_parts       (递归 boundary 分割)
    → parse_single_part         (每个子部件)
      → extract_filename        (Content-Disposition / Content-Type)
      → 递归 multipart
  → get_text_body               (mail/helpers)
  → get_html_body               (mail/helpers)
  → extract_attachments         (mail/helpers)

if text/*:
  → mime_decode_content         (mime/parse)

if 非 text 单体:
  → extract_single_attachment
```

## 复用说明

parse.rs 从 [[mail-helpers]] 直接引入四个函数，不再自行实现：

```rust
use super::helpers::{extract_attachments, get_html_body, get_text_body, parse_headers};
```

- `parse_headers` → 头部解析（含模块内私有的 `normalize_header_key` 标准化）
- `get_text_body` / `get_html_body` → 正文提取
- `extract_attachments` → multipart 附件收集

本模块自有的私有函数：`parse_multipart_parts` / `parse_single_part` / `extract_filename` / `extract_single_attachment`（单体非 text 邮件的附件）。

## 关联

- [[mail-helpers]] — 复用的辅助函数
- [[mime-parse]] — 底层解码工具
- [[MailMessage]] — 产出类型
- [[MailPart]] — 递归部件树
- [[IMAP]] — 调用方
