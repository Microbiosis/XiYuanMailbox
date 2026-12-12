# IMAP

> IMAP 协议会话，基于 imap v3 + rustls-connector

> 最后核对：2026-12-12（依据：rust/src/protocol/imap/mod.rs、rust/src/protocol/imap/types.rs）

## 文件

`protocol/imap/mod.rs`, `protocol/imap/types.rs`, `protocol/imap/idle.rs`（相对 `rust/src/`）

## 核心结构

```rust
pub struct ImapSession {
    pub host: String,
    pub port: u16,
    pub username: String,
    session: Option<imap::Session<rustls_connector::TlsStream<TcpStream>>>,
}
```

## 方法

| 方法 | 功能 |
|------|------|
| connect(password) | TCP → TLS → LOGIN，带 30s 超时 |
| select(folder) | SELECT 邮箱 |
| fetch_messages(folder, opts) | UID FETCH，解析 MIME 提取附件 |
| search_ids(query) | UID SEARCH |
| set_flags(ids, flags) | UID STORE |

## 附件提取

fetch_messages 调用 [[mail-parse]] 的 `parse_raw_email` 解析 MIME：

```
原始 bytes → parse_raw_email → MailMessage.attachments
→ AttachmentInfo { filename, mime_type, size, content_id, content }
```

## 关联

- [[protocol]] — 父模块
- [[SessionPool]] — 会话池管理
- [[mail-parse]] — MIME 解析
- [[I-O 隔离策略]] — spawn_blocking 执行
- [[ImapMail]] — 返回数据结构
