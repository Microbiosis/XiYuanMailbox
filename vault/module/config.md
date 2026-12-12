# config

> 最后核对：2026-12-12（依据：`rust/src/config/mod.rs`、`rust/src/api/app.rs`、`rust/src/api/account.rs`、`rust/src/api/idle.rs`）

> TOML 配置管理

## 文件

`rust/src/config/mod.rs` (357 行)

## 全局状态

`OnceLock<Mutex<ConfigManager>>`

## Rust API (纯 Rust)

纯 Rust 函数（`config_load_file` / `config_get_string` / `config_get_int` / `config_get_bool` / `config_set_value` / `config_delete_value` / `config_has_value` / `config_save_file` / `config_reset_defaults` / `config_get_path` / `config_is_dirty` / `config_clear_dirty`），由 Rust 侧直接调用（`rust/src/api/app.rs`、`api/account.rs`、`api/idle.rs`）；`rust/src/api/` 无对应桥接接口。Lua API (`ext.config.*`) 已移除。

## 设计模式

[[全局状态模式]]（Mutex，写操作频繁）

## 关联

无外部模块依赖（self-contained，TOML 解析）
