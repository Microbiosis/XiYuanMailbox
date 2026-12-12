# crypto

> 最后核对：2026-12-12（依据：`rust/src/crypto/mod.rs`、`rust/src/crypto/keygen.rs`、`rust/src/crypto/keystore.rs`、`rust/src/crypto/cryptoutils.rs`）

> 密钥管理与加密工具

## 文件

- `rust/src/crypto/mod.rs` (70 行) — 模块入口，`KeyStore` / `KeyInfo` 定义
- `rust/src/crypto/keygen.rs` (171 行) — 密钥生成
- `rust/src/crypto/keystore.rs` (312 行) — 密钥存储
- `rust/src/crypto/cryptoutils.rs` (125 行) — 加密工具函数

## 全局状态

`OnceLock<RwLock<KeyStore>>` — 密钥库单例（`get_store()`）

## Rust API (纯 Rust)

纯 Rust 内部模块：`rust/src/api/` 无对应桥接接口，仓库内亦无其他模块调用 `crate::crypto::`。Lua API (`ext.crypto.*`) 已移除。

## 设计模式

[[全局状态模式]] — OnceLock + RwLock

## 关联

- [[encoding]] — hex 转换（`keygen.rs` / `keystore.rs` 使用 `crate::encoding::hex_*`）
- `rust/src/pgp.rs` — E2EE 实际使用的 PGP 引擎（不经过本模块）
