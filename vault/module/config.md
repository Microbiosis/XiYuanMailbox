# config

> TOML 配置管理

## 文件

`config/mod.rs` (513 行)

## 全局状态

`OnceLock<Mutex<ConfigManager>>`

## Rust API (纯 Rust)

通过 flutter_rust_bridge 暴露给 Flutter，Lua API (`ext.config.*`) 已移除。

## 设计模式

[[全局状态模式]]（Mutex，写操作频繁）

## 关联

无外部模块依赖（self-contained，TOML 解析）
