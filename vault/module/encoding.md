# encoding

> Base64 / Hex 编码工具

## 文件

`encoding.rs`（或 encoding/mod.rs）

## 函数

| 函数 | 功能 |
|------|------|
| base64_encode(data) | Base64 编码 |
| base64_decode(data) | Base64 解码 |
| base64url_encode(data) | URL-safe Base64 编码 |
| base64url_decode(data) | URL-safe Base64 解码 |
| hex_encode(data) | Hex 编码 |
| hex_decode(data) | Hex 解码 |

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
