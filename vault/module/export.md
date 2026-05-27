# export

> 邮件数据导出

## 文件

`export/mod.rs`

## Lua API

```lua
ext.export.export_eml(mail)           → string
ext.export.export_mbox(mails)         → string
ext.export.export_json(mails)         → string
ext.export.export_csv(mails)          → string
ext.export.export_vcf(contacts)       → string
ext.export.export_ics(events)         → string
ext.export.export_html(mail)          → string
ext.export.export(mails, format)      → string
ext.export.export_to_file(mails, fmt, path) → true
```

## 关联

无外部模块依赖（self-contained，使用 serde_json）
