# maildir

> Maildir 格式邮件存储

## 文件

`maildir/mod.rs`

## Lua API

```lua
ext.maildir.list(dir)            → [string]
ext.maildir.read(path)           → string
ext.maildir.write(dir, content)  → path
ext.maildir.move(src, dst)       → true
ext.maildir.set_flags(path, f)   → true
ext.maildir.delete(path)         → true
ext.maildir.unread_count(dir)    → int
ext.maildir.list_folders(dir)    → [string]
ext.maildir.create(dir)          → true
ext.maildir.count(dir)           → int
```

## 关联

无外部模块依赖（self-contained）
