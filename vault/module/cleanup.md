# cleanup

> 最后核对：2026-12-12（依据：`rust/src/cleanup/mod.rs`、`rust/src/cleanup/wizard.rs`、`rust/src/api/cleanup.rs`）

> 存储清理向导

## 文件

- `rust/src/cleanup/mod.rs` (95 行) — 预设、清理建议、向导状态
- `rust/src/cleanup/wizard.rs` (287 行) — 存储扫描与清理分析

## 全局状态

`OnceLock<RwLock<WizardState>>` — 向导步骤（step / preset / suggestions）

## Rust API (纯 Rust)

通过 flutter_rust_bridge 暴露给 Flutter（`rust/src/api/cleanup.rs`：`api_cleanup_presets` / `api_cleanup_analyze` / `api_cleanup_execute` / `api_cleanup_estimate`）。Lua API (`ext.cleanup.*`) 已移除。

## 设计模式

[[全局状态模式]]（WizardState 状态机）

## 关联

- `rust/src/storage/` — 邮件数据来源（`wizard.rs` 经 `crate::api::storage::ensure_searcher()` 扫描 redb）
