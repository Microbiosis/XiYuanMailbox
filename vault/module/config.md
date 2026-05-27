# config

> TOML 配置管理

## 文件

`config/mod.rs` (513 行)

## 全局状态

`OnceLock<Mutex<ConfigManager>>`

## Lua API

```lua
-- 加载/保存
ext.config.load(path)         → true
ext.config.save()             → true

-- 读写
ext.config.get(key, default)  → value (自动类型)
ext.config.set(key, value)    → true
ext.config.delete(key)        → true
ext.config.has(key)           → bool
ext.config.reset()            → true
ext.config.all()              → table

-- 状态
ext.config.is_dirty()         → bool
ext.config.get_path()         → string
ext.config.clear_dirty()      → true
```

## 设计模式

[[全局状态模式]]（Mutex，写操作频繁）

## 关联

无外部模块依赖（self-contained，TOML 解析）
