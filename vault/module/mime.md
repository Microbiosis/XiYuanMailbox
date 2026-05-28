# mime

> MIME 底层编解码工具

## 文件

- `mod.rs` — 模块入口，合并 encode/parse/build (24 行)
- `parse.rs` — [[mime/parse]] (994 行)
- `build.rs` — [[mime/build]] (322 行)
- `eml.rs` — EML 单邮件解析 (240 行)
- `encode.rs` — [[mime/encode]] (122 行)

## Rust API

Lua 绑定已移除，当前为纯 Rust 模块，通过 flutter_rust_bridge 暴露给 Flutter。

### 功能

| 类别 | 说明 |
|------|------|
| 解析 | parse(raw), parse_content_type(ct) |
| 构建 | build(msg) |
| 编解码 | base64_encode/decode, qp_encode/decode, format_date, encode/decode_filename |

## 关联

- [[mime/parse]] — Content-Type 解码、header word 解码
- [[mime/build]] — MIME 消息构建
- [[mime/encode]] — Base64/QP 编解码
- [[encoding]] — 底层编码工具
- [[mail/parse]] — 调用方
