# vault

> 最后核对：2026-12-12（依据：`rust/src/vault.rs`）

> 加密保险库 — 安全存储敏感数据

## 文件

`rust/src/vault.rs` (340 行)

## 功能

使用 AES-256-GCM 加密存储 API Key、OAuth Token 等敏感数据。
主密钥由用户密码派生：PBKDF2-HMAC-SHA256，600,000 轮（`ITERATIONS = 600_000`）。

> 需复核：原笔记写的是 Argon2；当前实现是 PBKDF2-HMAC-SHA256（`rust/src/vault.rs` 头部注释与 `derive_key` 一致）。

## Rust API

纯 Rust 模块，无 Lua 绑定。仓库内没有 `api_vault_*` 桥接函数，未直接通过 flutter_rust_bridge 暴露；由 `rust/src/api/account.rs`、`rust/src/api/app.rs`、`rust/src/api/e2ee.rs`、`rust/src/api/idle.rs` 与 `rust/src/main.rs` 内部调用（全局单例 `global_vault()`）。

```
init(password)                  → ()
init_with_salt(password, salt)  → Result<(), String>
is_initialized()                → bool
store(name, value)              → Result<(), String>
get(name)                       → Result<String, String>
delete(name)                    → bool
list()                          → Vec<String>
export_encrypted()              → string
import_encrypted(data)          → Result<(), String>
get_salt()                      → Option<[u8; 16]>
verify_password(password, salt) → Result<bool, String>
```

> 需复核：原笔记列出的 `change_password` 在当前实现中不存在。

## 核心结构

```rust
pub struct Vault {
    key: RwLock<Option<[u8; 32]>>,               // 派生主密钥
    cache: RwLock<HashMap<String, String>>,       // 解密后的明文缓存
    salt: RwLock<Option<[u8; 16]>>,               // 盐值
    encrypted_store: RwLock<HashMap<String, Vec<u8>>>, // AES-GCM 密文
}
```

## 关联

- [[crypto]] — 密码学工具（本模块直接用 aes-gcm / sha2 / pbkdf2 crate，未引用 `crate::crypto`）
- [[OAuth2]] — `OAuth2Store` 位于 `rust/src/protocol/auth.rs`，该文件没有 `crate::vault` 引用
