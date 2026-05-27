# mbox

> MBOX 格式邮件解析

## 文件

`mbox/mod.rs`

## Lua API

```lua
ext.mbox.parse(content)          → [{raw, body, headers, from, to, subject, date, message_id, cc, attachments}]
ext.mbox.parse_file(path)        → [同上]
ext.mbox.is_mbox(content)        → bool
ext.mbox.extract_address(line)   → string
ext.mbox.clean_body(body)        → string
ext.mbox.count_mails(content)    → int
```

## 关联

无外部模块依赖（self-contained）
