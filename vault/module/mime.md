# mime

> MIME 底层编解码工具

## 文件

- `mod.rs` — register(lua)，合并 encode/parse/build 为 ext.mime (24 行)
- `parse.rs` — [[mime/parse]] (994 行)
- `build.rs` — [[mime/build]] (322 行)
- `eml.rs` — EML 单邮件解析 (240 行)
- `encode.rs` — [[mime/encode]] (122 行)

## Lua API

```lua
-- 解析
ext.mime.parse(raw)                    → 解析 MIME 消息
ext.mime.parse_content_type(ct)        → {type, subtype, params}

-- 构建
ext.mime.build(msg)                    → 构建 MIME 消息

-- 编解码
ext.mime.base64_encode(data, max_line) → Base64 编码
ext.mime.base64_decode(data)           → Base64 解码
ext.mime.qp_encode(data, max_line)     → QP 编码
ext.mime.qp_decode(data)               → QP 解码
ext.mime.format_date(ts)               → RFC 2822 日期
ext.mime.encode_filename(name)         → 编码文件名
ext.mime.decode_filename(name)         → 解码文件名
```

## 关联

- [[mime/parse]] — Content-Type 解码、header word 解码
- [[mime/build]] — MIME 消息构建
- [[mime/encode]] — Base64/QP 编解码
- [[encoding]] — 底层编码工具
- [[mail/parse]] — 调用方
