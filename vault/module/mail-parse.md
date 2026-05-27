# mail/parse

> 纯 Rust MIME 解析器，产出 MailPart 树

## 文件

`mail/parse.rs`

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

## 去重说明

v3.5.2 清理后，parse.rs 不再重复实现：
- `parse_headers` → 复用 [[mail/helpers]]
- `normalize_header_key` → 复用 [[mail/helpers]]
- `find_text_body` / `find_html_body` → 复用 `get_text_body` / `get_html_body` from [[mail/helpers]]
- `extract_attachment_info` → 复用 `extract_attachments` from [[mail/helpers]]

## 关联

- [[mail/helpers]] — 复用的辅助函数
- [[mime/parse]] — 底层解码工具
- [[MailMessage]] — 产出类型
- [[MailPart]] — 递归部件树
- [[IMAP]] — 调用方
