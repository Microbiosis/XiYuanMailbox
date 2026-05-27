# tls

> TLS 模块

## 文件

`tls.rs` (181 行)

## 功能

提供 TLS 连接能力。使用 `tokio-rustls` + `rustls-rustcrypto`（纯 Rust TLS 栈）。

## 超时保护

所有 `rt().block_on()` 调用均包裹 `tokio::time::timeout`：
- TCP connect: 30s
- TLS handshake: 30s
- send/recv I/O: 60s

## 被依赖

- [[IMAP]] — TLS 连接
- [[POP3]] — TLS 连接
- [[webdav]] — HTTPS 请求
- [[feed]] — HTTPS 订阅源
- [[ai]] — HTTPS API 调用

## 关联

- [[protocol]] — 协议层 TLS
- [[I/O 隔离策略]] — 超时保护方案
