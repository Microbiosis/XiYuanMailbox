# encoding

> Base64 / Base64URL / Base32 / Base16 编解码

## 文件

`encoding/mod.rs` (249 行)

## 内部 API (pub(crate))

被其他 Rust 模块直接调用：

| 函数 | 功能 |
|------|------|
| base64_encode(data) | 标准 Base64 编码 |
| base64_decode(s) | 标准 Base64 解码 |
| hex_encode(data) | 小写 Hex 编码 |
| hex_encode_upper(data) | 大写 Hex 编码 |
| hex_decode(s) | Hex 解码 |

## Lua API

```lua
ext.encoding.base64_encode(data)       → string
ext.encoding.base64_decode(s)          → string
ext.encoding.base64url_encode(data)    → string
ext.encoding.base64url_decode(s)       → string
ext.encoding.base32_encode(data)       → string
ext.encoding.base32_decode(s)          → string
ext.encoding.base16_encode(data)       → string (hex)
ext.encoding.base16_decode(s)          → string
ext.encoding.is_valid_b64(s)           → bool
ext.encoding.detect(s)                 → string ("base64"/"hex"/"base32"/"unknown")
ext.encoding.encoded_size(len)         → int
ext.encoding.decoded_size(len)         → int
```

## 被依赖

作为底层工具被多个模块引用：

- [[mime/parse]] — header word 解码
- [[mime/encode]] — Base64/QP 编解码
- [[mail/helpers]] — 正文解码
- [[crypto]] — 密钥 hex/base64 转换

## 关联

- [[mime]] — MIME 编解码
- [[crypto]] — 密钥管理
- [[mail/helpers]] — 邮件辅助
