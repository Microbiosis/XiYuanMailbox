# mime-parse

> 最后核对：2026-12-12（依据：`rust/src/mime/parse.rs`、`rust/src/mail/parse.rs`）

> MIME 解码工具函数

## 文件

`rust/src/mime/parse.rs` (325 行)

## 函数

| 函数 | 功能 |
|------|------|
| split_headers_body(raw) | 分割头部与正文（空行分隔） |
| mime_parse_content_type(ct) | 解析 Content-Type → (type, subtype, params) |
| mime_is_multipart(type) | 判断是否 multipart |
| mime_decode_header_word(s) | RFC 2047 encoded-word 解码 |
| mime_decode_content(body, encoding) | 按传输编码解码内容 |
| parse_param(s) | 解析参数 key=value |
| split_header_params(s) | 分割头部参数 |
| decode_b64_to_string(s) | Base64 → String |
| decode_q_to_string(s) | QP → String |
| decode_q_bytes(s) | QP → bytes |

## 关联

- [[mime]] — 父模块
- [[mail-parse]] — 调用方（split_headers_body, mime_parse_content_type, mime_is_multipart, mime_decode_header_word, mime_decode_content）
- [[encoding]] — Base64 底层实现
