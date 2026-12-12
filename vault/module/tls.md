# tls

> 最后核对：2026-12-12（依据：`rust/src/tls.rs`、全库 `crate::tls` 引用点）

> TLS 模块

## 文件

`rust/src/tls.rs` (136 行)

## 功能

提供 TLS 连接能力。使用 `tokio-rustls` + `rustls-rustcrypto`（纯 Rust TLS 栈）。

核心结构：`XiYuanTls { stream: Mutex<Option<TlsStream<TcpStream>>>, connected: Mutex<bool> }`，方法 new / connect / send / recv / close。另提供 `client_config()`（系统根证书 `ClientConfig`）供 webdav、ai 复用。

## 超时保护

所有 `rt().block_on()` 调用均包裹 `tokio::time::timeout`：

- TCP connect: 30s（`CONNECT_TIMEOUT`）
- TLS handshake: 30s（同用 `CONNECT_TIMEOUT`）
- send/recv I/O: 60s（`IO_TIMEOUT`）

## 被依赖

- [[webdav]] — `rust/src/webdav/client.rs` 使用 `crate::tls::client_config()`
- [[ai]] — `rust/src/ai.rs` 使用 `crate::tls::client_config()`

> 需复核：原笔记称 IMAP / POP3 / feed 依赖本模块；实际 IMAP / POP3 各自使用 `rustls-connector` 建连，feed 走 `crate::net::http`（reqwest blocking）。

## 关联

- [[protocol]] — 协议层 TLS（独立使用 rustls-connector）
- [[I-O 隔离策略]] — 超时保护方案
