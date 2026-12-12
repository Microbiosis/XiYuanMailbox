# E2EE 密钥管理模块迁移至 Rust 设计规范

> **已归档**（2026-12-12）：「2026-05 的 E2EE 密钥管理迁移至 Rust 设计」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

**版本**: V1.0
**日期**: 2026-05-22
**关联**: 平台层迁移规范 (2026-05-22), ARCHITECTURE.md V3.5.0
**优先级**: 高（后续模块迁移清单 #3）

---

## 1. 问题陈述

### 1.1 现状

`src/xiyan/crypto/` 目录中密钥管理由 2 个文件实现：

| 文件 | 行数 | 职责 |
|------|------|------|
| `XiYuanKeyManager.lua` | 1136 | 密钥存储/获取/删除/轮换/撤销、导入导出(PEM/DER/JWK/JSON)、锁定解锁 |
| `XiYuanKeyGenerator.lua` | 283 | 对称/非对称密钥生成、会话密钥、PBKDF2 密码派生、随机数 |

**零外部调用方**，纯基础设施模块。XiYuanE2EE.lua (1194行) 保留不迁移。

### 1.2 核心问题

- **随机数不安全**：`math.random(0, 255)` 非加密安全，所有生成的密钥可预测
- **PBKDF2 是伪实现**：XOR 循环替代 HMAC-SHA256，不提供真正的密钥派生
- **密钥明文存储**：JSON 文件保存无加密保护
- **RSA/Ed25519 仅生成元数据**：不产生实际密钥材料

---

## 2. 设计目标

1. **迁移 KeyManager + KeyGenerator**（1419 行），E2EE 协议层保留
2. **安全随机数**：引入 `getrandom` crate（Rust 官方项目）
3. **真实 PBKDF2**：HMAC-SHA256 + 100000 迭代
4. **加密持久化**：引入 `aes-gcm` crate（RustCrypto），AES-256-GCM 加密密钥库文件
5. **内存安全**：密钥在 Rust 堆上管理，使用后清零
6. **不保留向后兼容**

---

## 3. Rust 侧设计

### 3.1 新增依赖

```toml
getrandom = "0.2"
aes-gcm = "0.10"
```

### 3.2 模块结构

```
rust/src/crypto/
├── mod.rs      — OnceLock<RwLock<KeyStore>> 全局状态 + ext.crypto.* 注册
├── keygen.rs   — 安全随机数、PBKDF2-SHA256、密钥 ID/指纹生成
└── keystore.rs — 密钥 CRUD、轮换/撤销、导入导出、AES-256-GCM 加密持久化
```

### 3.3 全局状态

```rust
pub struct KeyStore {
    pub keys: HashMap<String, KeyInfo>,
    pub keyring: HashMap<String, Vec<String>>,  // user_id → key_ids
    pub revoked: HashSet<String>,
    pub locked: bool,
    pub master_key: Option<[u8; 32]>,          // 派生自 master password
}

static STORE: OnceLock<RwLock<KeyStore>> = OnceLock::new();
```

### 3.4 API 设计

所有函数通过 `ext.crypto.*` 子表暴露。

#### keygen 函数

| Lua API | Rust 函数 | 说明 |
|---------|-----------|------|
| `ext.crypto.gen_symmetric(algo)` | `keygen_symmetric` | getrandom 生成 16/32 字节 AES 密钥 |
| `ext.crypto.gen_keypair(algo)` | `keygen_keypair` | 生成 RSA/Ed25519 密钥对元数据 |
| `ext.crypto.gen_session(opts)` | `keygen_session` | 生成临时会话密钥，默认 TTL 3600s |
| `ext.crypto.derive_key(pw, salt, algo, opts)` | `keygen_derive` | PBKDF2-SHA256 派生，10 万迭代 |
| `ext.crypto.random_bytes(size)` | `keygen_random` | 返回安全随机数的 hex 字符串 |

#### keystore 函数

| Lua API | Rust 函数 | 说明 |
|---------|-----------|------|
| `ext.crypto.store(id, info, uid?)` | `store_key` | 存储密钥，关联用户密钥环 |
| `ext.crypto.get(id)` | `get_key` | 获取密钥（检查过期/撤销/锁定） |
| `ext.crypto.delete(id)` | `delete_key` | 删除密钥 |
| `ext.crypto.list(filter?)` | `list_keys` | 列出/搜索密钥 |
| `ext.crypto.rotate(id)` | `rotate_key` | 生成新密钥替换旧密钥 |
| `ext.crypto.revoke(id)` | `revoke_key` | 撤销密钥 |
| `ext.crypto.import(data, fmt, opts)` | `import_key` | 支持 JSON/JWK/RAW 格式导入 |
| `ext.crypto.export(id, fmt)` | `export_key` | 导出为 JSON/JWK/PEM |
| `ext.crypto.lock()` | `lock_store` | 锁定密钥库，清除主密钥 |
| `ext.crypto.unlock(pw)` | `unlock_store` | PBKDF2 派生主密钥解锁 |
| `ext.crypto.save(path)` | `save_store` | AES-256-GCM 加密序列化到文件 |
| `ext.crypto.load(path)` | `load_store` | 从文件加载并解密 |
| `ext.crypto.is_locked()` | `is_locked` | 查询锁定状态 |

### 3.5 AES-256-GCM 持久化格式

```
[ salt: 32 bytes ][ nonce: 12 bytes ][ encrypted: ciphertext + tag ]
```

- 加密密钥 = PBKDF2-SHA256(master_password, salt, 100000, 32)
- 密钥库序列化为 JSON 再加密
- GCM tag 嵌入密文尾部，防篡改

### 3.6 模块注册

```rust
pub fn register(lua: &Lua) -> LuaResult<()> {
    let crypto = lua.create_table()?;
    crypto.set("gen_symmetric", lua.create_function(keygen::gen_symmetric)?)?;
    crypto.set("gen_keypair",   lua.create_function(keygen::gen_keypair)?)?;
    crypto.set("gen_session",   lua.create_function(keygen::gen_session)?)?;
    crypto.set("derive_key",    lua.create_function(keygen::derive_key)?)?;
    crypto.set("random_bytes",  lua.create_function(keygen::random_bytes)?)?;
    crypto.set("store",         lua.create_function(keystore::store_key)?)?;
    crypto.set("get",           lua.create_function(keystore::get_key)?)?;
    crypto.set("delete",        lua.create_function(keystore::delete_key)?)?;
    crypto.set("list",          lua.create_function(keystore::list_keys)?)?;
    crypto.set("rotate",        lua.create_function(keystore::rotate_key)?)?;
    crypto.set("revoke",        lua.create_function(keystore::revoke_key)?)?;
    crypto.set("import",        lua.create_function(keystore::import_key)?)?;
    crypto.set("export",        lua.create_function(keystore::export_key)?)?;
    crypto.set("lock",          lua.create_function(keystore::lock_store)?)?;
    crypto.set("unlock",        lua.create_function(keystore::unlock_store)?)?;
    crypto.set("save",          lua.create_function(keystore::save_store)?)?;
    crypto.set("load",          lua.create_function(keystore::load_store)?)?;
    crypto.set("is_locked",     lua.create_function(keystore::is_locked)?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("crypto", crypto)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
```

### 3.7 Rust 已有 crypto 相关代码

项目已有 `rust/src/vault.rs`（密钥库加密存储）和 `rust/src/pgp/`（OpenPGP 实现）。新增的 `crypto/` 模块不与它们冲突——vault 是应用层密钥库，crypto 是邮件 E2EE 的密钥管理层。

---

## 4. Lua 侧设计

### 4.1 删除

| 文件 | 原因 |
|------|------|
| `XiYuanKeyManager.lua` (1136行) | 全部迁移至 Rust |
| `XiYuanKeyGenerator.lua` (283行) | 全部迁移至 Rust |

### 4.2 修改

`crypto/index.lua`：移除 Key/KeyGenerator 条目，保留 E2EE/PGP/Base64/OAuth/TLS。

### 4.3 无需适配

零外部调用方。

---

## 5. 新增依赖

```toml
getrandom = "0.2"
aes-gcm = "0.10"
```

Cargo.toml 新增 2 行。

---

## 6. 迁移步骤

### Step 1: 添加依赖 + 创建 Rust 模块组

- [ ] Cargo.toml 添加 getrandom, aes-gcm
- [ ] 新建 `rust/src/crypto/mod.rs` + `keygen.rs` + `keystore.rs`
- [ ] 实现所有 18 个函数
- [ ] `lib.rs` 添加 `pub mod crypto`，注册 `ext.crypto.*`

### Step 2: 删除旧文件 + 适配

- [ ] 删除 `XiYuanKeyManager.lua` + `XiYuanKeyGenerator.lua`
- [ ] 更新 `crypto/index.lua`（移除 Key/KeyGenerator）

### Step 3: 验证

- [ ] `cargo test --lib` 全量通过
- [ ] `cargo build` 零警告

---

## 7. 风险

| 风险 | 缓解 |
|------|------|
| aes-gcm/getrandom 编译问题（平台兼容） | 两个 crate 都是纯 Rust，支持所有主流平台 |
| Cargo.lock 增大 | 2 个 crate + 传递依赖 ~10 个，锁文件增加约 5KB |

---

## 8. 代码量预估

| 操作 | 行数 |
|------|------|
| 新增 `crypto/mod.rs` | ~60 |
| 新增 `crypto/keygen.rs` | ~200 |
| 新增 `crypto/keystore.rs` | ~350 |
| 修改 `crypto/index.lua` | -10 |
| 删除 `XiYuanKeyManager.lua` | -1136 |
| 删除 `XiYuanKeyGenerator.lua` | -283 |
| **净变化** | **~-820 行** |
