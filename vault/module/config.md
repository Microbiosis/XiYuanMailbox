# config

> TOML 配置管理

## 文件

`config/mod.rs`

## 全局状态

`OnceLock<Mutex<ConfigManager>>`

## Lua API

```lua
ext.config.load_file(path)           → true
ext.config.get_string(key, default)  → string
ext.config.get_int(key, default)     → int
ext.config.get_bool(key, default)    → bool
```

## 设计模式

[[全局状态模式]]（Mutex，写操作频繁）

## 关联

无外部模块依赖（self-contained，TOML 解析）
