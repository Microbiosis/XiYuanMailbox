# mime/build

> MIME 消息构建

## 文件

`mime/build.rs`

## 函数

| 函数 | 功能 |
|------|------|
| mime_format_date(ts) | Unix 时间戳 → RFC 2822 日期字符串 |
| mime_write_part(part, boundary) | 写入单个 MIME 部件 |
| mime_format_content_type(ct, params) | 格式化 Content-Type 头 |
| is_leap(year) | 闰年判断 |

## 关联

- [[mime]] — 父模块
- [[SMTP]] — 构建发送邮件
