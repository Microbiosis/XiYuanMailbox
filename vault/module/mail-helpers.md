# mail/helpers

> 邮件辅助函数：地址解析、头部解析、正文提取、回复转发

## 文件

`mail/helpers.rs`

## 函数分组

### 地址解析
| 函数 | 功能 |
|------|------|
| parse_address(s) | 解析单个地址 "Name <email>" |
| parse_address_list(s) | 逗号分隔地址列表 |
| format_address(email, name) | 格式化为 RFC 2822 |
| format_address_list(addrs) | 格式化地址列表 |

### 头部解析
| 函数 | 功能 |
|------|------|
| parse_headers(raw) | RFC 5322 头部解析（支持续行） |
| normalize_header_key(key) | 首字母大写标准化 (私有) |

### 正文提取
| 函数 | 功能 |
|------|------|
| get_text_body(parts) | 递归查找 text/plain |
| get_html_body(parts) | 递归查找 text/html |
| extract_attachments(parts) | 递归提取附件 |

### 回复/转发
| 函数 | 功能 |
|------|------|
| build_reply(original, params) | 构造回复消息 |
| build_forward(original, params) | 构造转发消息 |
| quote_original(message) | 引用原文 (私有) |

### 工具
| 函数 | 功能 |
|------|------|
| guess_mime_type(filename) | 扩展名→MIME 类型 |
| validate_send(to, subject, body) | 验证发送字段 |
| generate_message_id(domain) | 生成 RFC 2822 Message-ID |

## 关联

- [[mail/parse]] — 复用 parse_headers, get_text_body, get_html_body, extract_attachments
- [[MailMessage]] — 操作的数据类型
- [[encoding]] — base64_decode, qp_decode
