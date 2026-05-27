# crypto

> 密钥管理与加密工具

## 文件

- `mod.rs` — register(lua)，注册 ext.crypto.*
- `keygen.rs` — 密钥生成
- `keystore.rs` — 密钥存储
- `cryptoutils.rs` — 加密工具函数

## 全局状态

`OnceLock<RwLock<KeyStore>>` — 跨 VM 共享

## Lua API

```lua
ext.crypto.gen_symmetric(algo)       → KeyInfo
ext.crypto.gen_keypair(algo)         → {public, private}
ext.crypto.derive_key(password, salt, algo) → KeyInfo
ext.crypto.store(key_id, key)        → true
ext.crypto.get(key_id)               → KeyInfo
ext.crypto.delete(key_id)            → true
ext.crypto.list()                    → [KeyInfo]
ext.crypto.lock() / unlock(password) → true
ext.crypto.is_locked()               → bool
```

## 设计模式

[[全局状态模式]] — OnceLock + RwLock

## 关联

- [[encoding]] — hex/base64 转换
- [[e2ee]] — 使用 crypto 生成会话密钥
