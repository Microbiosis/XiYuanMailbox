# maildir

> Maildir 格式邮件存储

## 文件

`maildir/mod.rs` (331 行)

## Lua API

大部分函数使用 `(root, folder)` 两参数模式：

```lua
ext.maildir.list(root, folder, limit?, offset?)  → [{id, delivery_time, flags, path, ...}]
ext.maildir.read(root, path)                      → string
ext.maildir.write(root, folder, content)          → path
ext.maildir.move(src_path, dst_folder, root)      → true
ext.maildir.set_flags(path, flags)                → new_path
ext.maildir.delete(path)                          → true
ext.maildir.unread_count(root, folder)            → int
ext.maildir.list_folders(root)                    → [string]
ext.maildir.create(root, folder)                  → true
ext.maildir.count(root, folder)                   → int
```

## 关联

无外部模块依赖（self-contained）
