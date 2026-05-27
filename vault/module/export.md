# export

> 邮件数据导出

## 文件

`export/mod.rs` (421 行)

## Lua API

所有导出函数接收 `(mails_table, options_table?)` 参数：

```lua
ext.export.export_eml(mails, options?)          → string
ext.export.export_mbox(mails, options?)         → string
ext.export.export_json(mails, options?)         → string
ext.export.export_csv(mails, options?)          → string
ext.export.export_vcf(contacts, options?)       → string
ext.export.export_ics(events, options?)         → string
ext.export.export_html(mails, options?)         → string
ext.export.export(mails, format, options?)      → string
ext.export.export_to_file(mails, format, path, options?) → true
```

## 关联

无外部模块依赖（self-contained，使用 serde_json）
