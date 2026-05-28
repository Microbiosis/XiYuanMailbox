# vault

> 加密保险库 — 安全存储敏感数据

## 文件

`vault.rs` (473 行)

## 功能

使用 AES-256-GCM 加密存储 API Key、OAuth Token 等敏感数据。
主密钥由用户密码派生 (Argon2)。

## Rust API（通过 flutter_rust_bridge 暴露）

```
init(password)        → true
is_initialized()      → bool
store(key, value)     → true
get(key)              → string | nil
delete(key)           → true
change_password(old, new) → true
export()              → encrypted_blob
import(blob, password) → true
```

## 核心结构

```rust
struct Vault {
    keyring: RwLock<HashMap<String, Vec<u8>>>,  // key → AES-GCM 密文
    master_key: Option<[u8; 32]>,                // Argon2 派生
}
```

## 关联

- [[crypto]] — 密码学工具
- [[OAuth2]] — Token 存储
