# mbox

> 最后核对：2026-12-12（依据：`rust/src/mbox/mod.rs`、`rust/src/lib.rs`）

> MBOX 格式邮件解析

## 文件

`rust/src/mbox/mod.rs` (208 行)

## Rust API

纯 Rust 模块，无 Lua 绑定。仓库内没有 `api_mbox_*` 桥接函数，未直接通过 flutter_rust_bridge 暴露给 Flutter。

| 函数 | 功能 |
|------|------|
| parse(source) | 解析 MBOX 内容 → Vec<MboxMail> |
| parse_file(path) | 读取并解析 MBOX 文件 |
| is_mbox(source) | 判断内容是否为 MBOX 格式 |
| count_mails(source) | 统计邮件数量 |
| is_mbox_separator(line) | 判断 `From ` 分隔行 |
| extract_address(from_line) | 从 `From ` 行提取地址 |
| clean_body(body) | 清理正文 |
| split_headers_body(raw) | 分割头部与正文 |

核心结构：`MboxMail { from, to, subject, date, message_id, cc, body, raw }`

## 关联

无外部模块依赖（self-contained）
