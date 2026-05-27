# mime/encode

> MIME 编解码函数

## 文件

`mime/encode.rs` (122 行)

## 内部函数 (pub(crate))

| 函数 | 功能 |
|------|------|
| mime_base64_encode(data, max_line) | Base64 编码（支持行长限制） |
| mime_base64_decode(data) | Base64 解码 |
| mime_qp_encode(data, max_line) | Quoted-Printable 编码 |
| mime_qp_decode(data) | QP 解码 → Vec<u8> |
| mime_encode_filename(filename, charset?) | RFC 2231 文件名编码 |
| mime_decode_filename(name) | RFC 2231 文件名解码 → Vec<u8> |

## 关联

- [[mime]] — 父模块
- [[encoding]] — 底层 Base64/Hex 工具
