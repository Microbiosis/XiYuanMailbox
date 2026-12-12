# mime-build

> 最后核对：2026-12-12（依据：`rust/src/mime/build.rs`）

> MIME 消息构建

## 文件

`rust/src/mime/build.rs` (108 行)

## 公开函数

| 函数 | 功能 |
|------|------|
| is_leap(year) | 闰年判断 |
| mime_format_date(timestamp) | Unix 时间戳 → RFC 2822 日期字符串 |
| mime_write_part(lines, boundary, content_type, charset, content, filename) | 写入单个 MIME 部件 |
| mime_format_content_type(mime_type, subtype, params) | 格式化 Content-Type 头 |

> 需复核：上述 4 个函数均为 `pub fn`（原笔记写作 pub(crate)），但在仓库内没有调用方；`rust/src/protocol/smtp/mod.rs` 的发送路径使用 lettre `Message`，不走本模块。

## 关联

- [[mime]] — 父模块
- [[SMTP]] — 协议层 SMTP 会话（邮件 MIME 由 lettre 组装，非本模块）
