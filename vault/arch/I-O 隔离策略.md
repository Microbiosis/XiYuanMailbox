# I/O 隔离策略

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

## 方案 B：rt().block_on + 超时（其他网络模块）

[[socket]]、[[tls]]、[[webdav]]、[[ai]]、[[feed]] 使用 `rt().block_on(tokio::time::timeout(...))` 模式：

| 模块 | 超时 |
|------|------|
| [[socket]] | connect 30s, send/recv 60s |
| [[tls]] | connect 30s, handshake 30s, send/recv 60s |
| [[webdav]] | 单文件 60s, 目录同步 300s |
| [[ai]] | HTTP 请求 60s |
| [[feed]] | HTTP 下载 60s |

## 关联

- [[SessionPool]] — 会话池实现
- [[protocol]] — 协议层总览
- [[Lua 绑定模型]] — async 回调注册
