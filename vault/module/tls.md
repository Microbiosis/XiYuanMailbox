# tls

> TLS 模块

## 文件

`tls.rs` (139 行)

## 功能

提供 TLS 连接能力。tls.rs 使用 `tokio-rustls` + `rustls-rustcrypto`（纯 Rust TLS 栈）。
IMAP/POP3 模块使用 `rustls_connector` 直接建立 TLS 连接。

## 被依赖

- [[IMAP]] — TLS 连接
- [[POP3]] — TLS 连接
- [[webdav]] — HTTPS 请求
- [[feed]] — HTTPS 订阅源
- [[ai]] — HTTPS API 调用

## 关联

- [[protocol]] — 协议层 TLS
