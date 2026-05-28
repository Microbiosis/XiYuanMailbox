# crypto

> 密钥管理与加密工具

## 文件

- `mod.rs` — 模块入口，注册 flutter_rust_bridge API
- `keygen.rs` — 密钥生成
- `keystore.rs` — 密钥存储
- `cryptoutils.rs` — 加密工具函数

## 全局状态

`OnceLock<RwLock<KeyStore>>` — 跨 VM 共享

## Rust API (纯 Rust)

通过 flutter_rust_bridge 暴露给 Flutter，Lua API (`ext.crypto.*`) 已移除。

## 设计模式

[[全局状态模式]] — OnceLock + RwLock

## 关联

- [[encoding]] — hex/base64 转换
- [[e2ee]] — 使用 crypto 生成会话密钥
