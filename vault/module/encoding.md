# encoding

> 最后核对：2026-12-12（依据：`rust/src/encoding/mod.rs`、`rust/src/mime/parse.rs`、`rust/src/crypto/keystore.rs`、`rust/src/vault.rs`、`rust/src/webdav/client.rs`）

> Base64 / Base64URL / Base32 / Base16 编解码

## 文件

`rust/src/encoding/mod.rs` (244 行)

## 内部原语 (pub(crate))

被其他 Rust 模块直接调用：

| 函数 | 功能 |
|------|------|
| base64_encode(data) | 标准 Base64 编码 |
| base64_decode(s) | 标准 Base64 解码 |
| hex_encode(data) | 小写 Hex 编码 |
| hex_encode_upper(data) | 大写 Hex 编码 |
| hex_decode(s) | Hex 解码 |

## 公开 API (pub)

| 函数 | 功能 |
|------|------|
| base64url_encode / base64url_decode | Base64URL（无填充）编解码 |
| base32_encode / base32_decode | Base32 (RFC 4648) 编解码 |
| base16_encode / base16_decode | Base16（Hex）编解码 |
| is_valid_base64(s) | 判断是否为合法 Base64 |
| detect_encoding(s) | 自动识别 base64 / base16 / base32 |
| encoded_size(len) / decoded_size(len) | 编解码后长度估算 |

## Rust API (纯 Rust)

纯 Rust 模块，未通过 flutter_rust_bridge 暴露（Dart 侧无对应绑定）。Lua API (`ext.encoding.*`) 已移除。

## 被依赖

作为底层工具被多个模块引用：

- [[mime-parse]] — header word 解码
- [[mime-encode]] — Base64/QP 编解码
- [[mail-helpers]] — 正文解码
- [[crypto]] — 密钥 hex 转换
- `rust/src/vault.rs` — 密钥库 JSON 的 Base64 封装
- `rust/src/webdav/client.rs` — HTTP Basic 认证头

## 关联

- [[mime]] — MIME 编解码
- [[crypto]] — 密钥管理
- [[mail-helpers]] — 邮件辅助
