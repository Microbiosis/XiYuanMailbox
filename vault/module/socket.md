# socket

> 最后核对：2026-12-12（依据：`rust/src/socket.rs`、全库 `crate::socket` 引用点）

> TCP 套接字（通用网络接口）

## 文件

`rust/src/socket.rs` (128 行)

## 功能

提供通用 TCP 连接能力。（原 Lua 绑定已移除）

核心结构：`XiYuanSocket { inner: Arc<Mutex<SocketInner>> }`；`SocketInner` 为 `Tcp(Option<TcpStream>)` / `Listener(Option<TcpListener>)` / `Closed` 枚举。方法：new / connect / bind / send / recv / close。

> 需复核：原笔记写「供协议层（IMAP/SMTP/POP3）使用」，但全库检索 `crate::socket` 在 `rust/src` 内没有其他调用点；IMAP/SMTP/POP3 各自使用 imap / lettre / rustls-connector 客户端。仓库内也没有 `api_socket_*` 桥接函数。

## 超时保护

以 `rt().block_on(tokio::time::timeout(...))` 直接包裹（没有 `block(dur, fut, label)` 封装函数）：

- connect: 30s（`TIMEOUT_CONNECT`）
- bind: 10s（`TIMEOUT_BIND`）
- send/recv: 60s（`TIMEOUT_IO`）

> 需复核：原笔记写有 `accept` 超时项，当前实现没有 `accept` 方法。

## 关联

- [[I-O 隔离策略]] — 超时保护方案
