# mail-helpers

> 最后核对：2026-12-12（依据：`rust/src/mail/helpers.rs`、`rust/src/mail/types.rs`、`rust/src/encoding/mod.rs`）

> 邮件辅助函数：地址解析、头部解析、正文提取、回复转发

## 文件

`rust/src/mail/helpers.rs` (603 行)

## 函数分组

### 地址解析
| 函数 | 功能 |
|------|------|
| parse_address(s) | 解析单个地址 "Name <email>" → `Option<MailAddress>` |
| parse_address_list(s) | 逗号分隔地址列表 → `Vec<MailAddress>` |
| format_address(email, name) | 格式化为 RFC 2822（name 为 `Option<&str>`） |
| format_address_list(addresses) | 格式化地址列表 |

### 头部解析
| 函数 | 功能 |
|------|------|
| parse_headers(raw) | RFC 5322 头部解析 → `HashMap<String, String>` |
| normalize_header_key(key) | 首字母大写标准化 (私有) |

### 正文提取
| 函数 | 功能 |
|------|------|
| get_text_body(parts) | 递归查找 text/plain |
| get_html_body(parts) | 递归查找 text/html |
| extract_attachments(parts) | 递归提取附件 → `Vec<MailAttachment>` |
| attachments_total_size(attachments) | 附件总字节数 |

### 回复/转发
| 函数 | 功能 |
|------|------|
| build_reply(original, params) | 构造回复消息（`ReplyParams`） |
| build_forward(original, params) | 构造转发消息（`ForwardParams`） |
| quote_original(message) | 引用原文 (私有) |

### 工具
| 函数 | 功能 |
|------|------|
| guess_mime_type(filename) | 扩展名→MIME 类型 |
| validate_send(to, subject, body) | 验证发送字段（三者均为 `Option<&str>`） |
| generate_message_id(domain) | 生成 RFC 2822 Message-ID |

## 关联

- [[mail-parse]] — 复用 parse_headers, get_text_body, get_html_body, extract_attachments
- [[MailMessage]] — 操作的数据类型
- [[encoding]] — base64_decode（QP 解码为模块内私有实现 `decode_quoted_printable`）
