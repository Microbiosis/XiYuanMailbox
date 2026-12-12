# POP3

> POP3 协议，带缓冲的 TLS 行读取 (RFC 1939)

> 最后核对：2026-12-12（依据：rust/src/protocol/pop3/mod.rs）

## 文件

`protocol/pop3/mod.rs`（相对 `rust/src/`）

## 核心结构

```rust
pub struct Pop3Session {
    pub host: String,
    pub port: u16,
    stream: Option<rustls_connector::TlsStream<TcpStream>>,
    connected: bool,
    read_buf: Vec<u8>,  // 8KB 带缓冲读取
}
```

## 带缓冲读取

`read_line_bytes()` 扫描 `read_buf` 中已缓存数据：
1. 有 `\n` → 直接返回该行
2. 无 → 从 TLS 流批量读取 8KB 追加到缓冲区
3. 比逐字节 read() 减少数个数量级的系统调用

## 方法

| 方法 | 功能 |
|------|------|
| connect(user, pass) | TCP → TLS → USER/PASS |
| list() | LIST → Vec<(编号, 大小)> |
| retr(msg_num) | RETR → 原始字节（含 MIME 头+体，还原行首 `..` 字节填充） |
| dele(msg_num) | DELE 标记删除 |

## Drop 行为

实现 Drop trait，析构时发送 QUIT 确保服务器端 DELE 生效。

## 关联

- [[protocol]] — 父模块
