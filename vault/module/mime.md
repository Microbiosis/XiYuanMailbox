# mime

> 最后核对：2026-12-12（依据：`rust/src/mime/` 全部源文件、`rust/src/mail/parse.rs`）

> MIME 底层编解码工具

## 文件

- `rust/src/mime/mod.rs` — 模块入口，声明 build/eml/encode/parse 四个子模块 (7 行)
- `rust/src/mime/parse.rs` — [[mime-parse]] (325 行)
- `rust/src/mime/build.rs` — [[mime-build]] (108 行)
- `rust/src/mime/eml.rs` — EML 单邮件解析，基于 mail-parser (77 行)
- `rust/src/mime/encode.rs` — [[mime-encode]] (104 行)

## Rust API

纯 Rust 模块，无 Lua 绑定。仓库内没有 `api_mime_*` 桥接函数，未直接通过 flutter_rust_bridge 暴露给 Flutter；`mime::parse` 由 `rust/src/mail/parse.rs` 调用。

### 功能

| 类别 | 函数 |
|------|------|
| 解析 | split_headers_body(raw), mime_parse_content_type(ct), mime_is_multipart(type), mime_decode_header_word(s), mime_decode_content(body, encoding) |
| 构建 | mime_format_date(ts), mime_write_part(...), mime_format_content_type(...) |
| 编解码 | mime_base64_encode/decode, mime_qp_encode/decode, mime_encode_filename, mime_decode_filename |
| EML | parse_eml_raw(raw), header_to_string(h) |

> 需复核：`mime/build.rs` 的三个 `mime_*` 构建函数在仓库内没有调用方；实际发送邮件走 `rust/src/protocol/smtp/mod.rs` 的 lettre `Message`。

## 关联

- [[mime-parse]] — Content-Type 解码、header word 解码
- [[mime-build]] — MIME 消息构建
- [[mime-encode]] — Base64/QP 编解码
- [[encoding]] — 底层编码工具（`rust/src/encoding/mod.rs`）
- [[mail-parse]] — 调用方
