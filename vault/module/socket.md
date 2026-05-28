# socket

> TCP 套接字（通用网络接口）

## 文件

`socket.rs` (217 行)

## 功能

提供通用 TCP 连接能力，供协议层（IMAP/SMTP/POP3）使用。（原 Lua 绑定已移除）

## 超时保护

通过 `block(dur, fut, label)` 封装函数统一超时：
- connect: 30s
- send/recv: 60s
- accept/bind: 10s

## 关联

- [[I/O 隔离策略]] — 超时保护方案
