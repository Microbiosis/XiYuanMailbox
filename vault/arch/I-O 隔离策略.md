# I/O 隔离策略

> 最后核对：2026-12-12（依据：`rust/src/protocol/pool.rs`、`rust/src/socket.rs`、`rust/src/tls.rs`、`rust/src/ai.rs`、`rust/src/feed.rs`、`rust/src/webdav/client.rs`、`rust/src/net/http.rs`）

> 阻塞协议 I/O 不饿死异步宿主线程

## 问题

[[IMAP]]/[[SMTP]]/[[POP3]] 均为同步阻塞 I/O。直接在 Tokio 异步线程执行会：
- 恶劣网速下 hang 住整个 runtime
- UI 假死（Flutter 通过 flutter_rust_bridge 调用）

## 方案 A：spawn_blocking（协议层）

[[SessionPool]] 中所有 IMAP/SMTP 操作使用 `spawn_blocking` 隔离：

```rust
// 1. 从 Mutex<HashMap> 取出 session
let mut imap = pool.imap_sessions.lock().unwrap().remove(sid);

// 2. 移入阻塞线程执行
let (imap, result) = tokio::task::spawn_blocking(move || {
    let r = imap.fetch_messages(&folder, &opts);
    (imap, r)  // 归还 session
}).await?;

// 3. 放回池中
pool.imap_sessions.lock().unwrap().insert(sid, imap);
```

| 操作 | 函数 |
|------|------|
| 连接 | connect → spawn_blocking(IMAP + SMTP 并行) |
| 获取 | fetch → spawn_blocking |
| 发送 | send → spawn_blocking |
| 搜索 | search → spawn_blocking |
| 标记 | set_flags → spawn_blocking |
| 同步 | sync → spawn_blocking |

## 方案 B：其他网络模块

| 模块 | 隔离机制 | 超时 |
|------|------|------|
| [[socket]] | `rt().block_on(tokio::time::timeout(...))` | connect 30s、bind 10s、send/recv 60s |
| [[tls]] | `rt().block_on(tokio::time::timeout(...))` | connect 30s、handshake 30s、send/recv 60s |
| [[ai]] | `rt().block_on(tokio::time::timeout(...))`（自建 TCP/TLS 通道） | HTTP 请求 60s |
| [[feed]] | 走 `rust/src/net/` 统一 HTTP 封装（reqwest blocking） | 60s（`HTTP_TIMEOUT`） |
| [[webdav]] | 原生 async + `tokio::time::timeout` | 30s（`HTTP_TIMEOUT`） |

`rust/src/net/` 是本轮新增的统一 HTTP 封装（`get_text` / `get_json` / `get_bytes`）：
基于 `reqwest::blocking`，不依赖 Tokio 运行时，可在任意线程调用，默认超时 60s。

## 关联

- [[SessionPool]] — 会话池实现
- [[protocol]] — 协议层总览
- [[Lua 绑定模型]] — (已废弃) 历史参考
