# e2ee

> 最后核对：2026-12-12（依据：`rust/src/e2ee/mod.rs`、`rust/src/e2ee/protocol.rs`、`rust/src/api/e2ee.rs`、`rust/src/pgp.rs`）

> 端到端加密会话管理（PGP/MIME）

## 文件

- `rust/src/e2ee/mod.rs` (45 行) — 模块入口，PGP 密钥元数据与全局状态
- `rust/src/e2ee/protocol.rs` (98 行) — PGP/MIME 加解密协议

## 全局状态

`OnceLock<RwLock<E2EEState>>`

```rust
pub struct E2EEState {
    pub key_meta: HashMap<String, PgpKeyMeta>,   // 指纹 → 密钥元数据
    pub active_secret_fingerprint: Option<String>, // 当前活跃私钥指纹
}
```

## 核心结构

```rust
pub struct PgpKeyMeta {
    fingerprint, user_id, algorithm, key_type, created_at, expires_at
}
```

`protocol.rs` 另有独立全局状态 `OnceLock<PgpEngine>`（`pgp_engine()`）。

密钥 armored 文本与密码短语存于 Vault（`crate::vault::global_vault()`），元数据存于 E2EEState。

## Rust API (纯 Rust)

通过 flutter_rust_bridge 暴露给 Flutter（`rust/src/api/e2ee.rs`：`api_e2ee_generate_keypair` / `api_e2ee_export_public_key` / `api_e2ee_import_public_key` / `api_e2ee_load_private_key` / `api_e2ee_list_keys` / `api_e2ee_delete_key` / `api_e2ee_encrypt_mail` / `api_e2ee_decrypt_mail`）。Lua API (`ext.e2ee.*`) 已移除。

## 设计模式

[[全局状态模式]]

## 关联

- `rust/src/pgp.rs` — PGP 引擎（加解密实际走 `PgpEngine`）
- [[vault]] — armored 密钥与密码短语的存储处
