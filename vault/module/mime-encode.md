# mime-encode

> 最后核对：2026-12-12（依据：`rust/src/mime/encode.rs`、`rust/src/encoding/mod.rs`）

> MIME 编解码函数

## 文件

`rust/src/mime/encode.rs` (104 行)

## 公开函数

| 函数 | 功能 |
|------|------|
| mime_base64_encode(data, max_line) | Base64 编码（支持行长限制，默认 76） |
| mime_base64_decode(data) | Base64 解码 |
| mime_qp_encode(data, max_line) | Quoted-Printable 编码 |
| mime_qp_decode(data) | QP 解码 → Vec<u8> |
| mime_encode_filename(filename, charset?) | RFC 2231 文件名编码 |
| mime_decode_filename(name) | RFC 2231/RFC 2047 文件名解码 → Vec<u8> |

> 需复核：原笔记标注这些函数为 pub(crate)，实际均为 `pub fn`。

## 关联

- [[mime]] — 父模块
- [[encoding]] — 底层 Base64/Hex 工具（`rust/src/encoding/mod.rs`）
