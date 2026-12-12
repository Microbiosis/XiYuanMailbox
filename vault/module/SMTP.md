# SMTP

> SMTP 邮件发送，基于 lettre v0.11

> 最后核对：2026-12-12（依据：rust/src/protocol/smtp/mod.rs、rust/Cargo.toml）

## 文件

`protocol/smtp/mod.rs`（相对 `rust/src/`）

## 核心结构

```rust
pub struct SmtpSession {
    pub host: String,
    pub port: u16,
    transport: Option<SmtpTransport>,
    connected: bool,
}
```

## 方法

| 方法 | 功能 |
|------|------|
| connect(username, password) | 构建 Credentials + SmtpTransport，验证连接 |
| send(from, to, cc, subject, body) | 构建 Message → transport.send（`to` / `cc` 为切片） |

`send` 发送前经 `sentinel` 归一化去重收件人并原子预留速率配额：超限返回「发送速率受限：收件人 … 超过阈值」，Sentinel 内部故障按 Fail Open 放行。

## 注意

- lettre v0.11 Response 不暴露 message_id，返回空字符串
- 通过 [[SessionPool]] 的 spawn_blocking 模式调用

## 关联

- [[protocol]] — 父模块
- [[SessionPool]] — extract→spawn→restore
