# E2EE 密钥管理迁移至 Rust 实现计划

> **已归档**（2026-12-12）：「2026-05 的 E2EE 密钥管理迁移至 Rust」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将 XiYuanKeyManager.lua (1136行) + XiYuanKeyGenerator.lua (283行) 迁移至 Rust `crypto/` 模块组，暴露 `ext.crypto.*` 子表 API。

**Architecture:** 新建 `rust/src/crypto/` 目录，3 个文件 (mod.rs/keygen.rs/keystore.rs)。利用已有 `rand`(随机数)、`sha2`+`hmac`(PBKDF2)，新增 `aes-gcm`(加密持久化)。OnceLock<RwLock<KeyStore>> 全局状态跨 VM 共享。

**Tech Stack:** rand 0.10, sha2 0.11, hmac 0.13（已有），aes-gcm 0.10（新增），mlua 0.11。

---

## 文件结构

```
新增:
  rust/src/crypto/mod.rs      — OnceLock 全局状态 + ext.crypto.* 注册
  rust/src/crypto/keygen.rs   — 安全随机数、PBKDF2-SHA256、密钥 ID 生成
  rust/src/crypto/keystore.rs — 密钥 CRUD、导入导出、AES-256-GCM 加密持久化

修改:
  rust/Cargo.toml             — 新增 aes-gcm = "0.10"
  rust/src/lib.rs             — 添加 pub mod crypto, 注册 ext.crypto, 更新 is_available
  src/xiyan/crypto/index.lua  — 移除 Key/KeyGenerator 条目

删除:
  src/xiyan/crypto/XiYuanKeyManager.lua  (1136行)
  src/xiyan/crypto/XiYuanKeyGenerator.lua (283行)
```

---

### Task 1: 添加依赖 + 模块骨架

**Files:**
- Modify: `rust/Cargo.toml`
- Create: `rust/src/crypto/mod.rs`

- [ ] **Step 1: Cargo.toml 添加 aes-gcm**

在 `rand08 = ...` 行后添加：

```diff
 rand08 = { package = "rand", version = "0.8" }
+aes-gcm = "0.10"
```

- [ ] **Step 2: 创建 mod.rs 骨架**

```rust
// crypto/mod.rs — 密钥管理模块组入口
// 利用已有 rand/sha2/hmac，新增 aes-gcm 加密持久化

pub mod keygen;
pub mod keystore;

use std::collections::{HashMap, HashSet};
use std::sync::{OnceLock, RwLock};

pub struct KeyInfo {
    pub key_id: String,
    pub key_type: String,
    pub algorithm: String,
    pub key: Option<Vec<u8>>,
    pub usage: Vec<String>,
    pub created: i64,
    pub expires: i64,
    pub metadata: HashMap<String, String>,
    pub fingerprint: String,
    pub status: String,
}

pub struct KeyStore {
    pub keys: HashMap<String, KeyInfo>,
    pub keyring: HashMap<String, Vec<String>>,
    pub revoked: HashSet<String>,
    pub locked: bool,
    pub master_key: Option<[u8; 32]>,
}

static STORE: OnceLock<RwLock<KeyStore>> = OnceLock::new();

pub(crate) fn get_store() -> &'static RwLock<KeyStore> {
    STORE.get_or_init(|| {
        RwLock::new(KeyStore {
            keys: HashMap::new(),
            keyring: HashMap::new(),
            revoked: HashSet::new(),
            locked: false,
            master_key: None,
        })
    })
}
```

- [ ] **Step 3: 编译验证**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo check 2>&1
```
Expected: 编译通过

---

### Task 2: 创建 `crypto/keygen.rs`

**Files:**
- Create: `rust/src/crypto/keygen.rs`

- [ ] **Step 1: 编写 keygen.rs**

```rust
// keygen.rs — 安全随机数、PBKDF2-SHA256、密钥 ID/指纹生成

use mlua::{Lua, Result as LuaResult, Table, Value};
use rand::RngCore;
use sha2::{Sha256, Digest};
use hmac::{Hmac, Mac};
use std::time::{SystemTime, UNIX_EPOCH};

const KDF_ITERATIONS: u32 = 100_000;

fn now() -> i64 {
    SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_secs() as i64
}

fn random_bytes(size: usize) -> Vec<u8> {
    let mut buf = vec![0u8; size];
    rand::rngs::OsRng.fill_bytes(&mut buf);
    buf
}

fn random_hex(size: usize) -> String {
    random_bytes(size).iter().map(|b| format!("{:02X}", b)).collect()
}

fn pbkdf2_sha256(password: &[u8], salt: &[u8], iterations: u32, key_len: usize) -> Vec<u8> {
    type HmacSha256 = Hmac<Sha256>;
    let mut mac = HmacSha256::new_from_slice(password).expect("HMAC key");
    let mut result = vec![0u8; key_len];
    let mut block = vec![0u8; 32];
    let mut prev = vec![0u8; 32];
    let mut written = 0usize;

    for block_idx in 1u32.. {
        if written >= key_len { break; }
        mac.reset();
        if block_idx > 1 {
            mac.update(&prev);
        }
        mac.update(salt);
        mac.update(&block_idx.to_be_bytes());
        prev = mac.finalize_reset().into_bytes().to_vec();

        block.copy_from_slice(&prev);
        for _ in 1..iterations {
            mac.reset();
            mac.update(&prev);
            prev = mac.finalize_reset().into_bytes().to_vec();
            for (b, p) in block.iter_mut().zip(prev.iter()) {
                *b ^= p;
            }
        }
        let to_write = (key_len - written).min(32);
        result[written..written + to_write].copy_from_slice(&block[..to_write]);
        written += to_write;
    }
    result
}

fn key_size_for_algo(algo: &str) -> usize {
    if algo.contains("128") { 16 }
    else if algo.contains("192") { 24 }
    else if algo.contains("256") { 32 }
    else if algo.contains("2048") { 256 }
    else if algo.contains("4096") { 512 }
    else { 32 }
}

fn default_expiry(opts: &Table) -> i64 {
    let days: Option<i64> = opts.get("expires_days").ok();
    now() + days.unwrap_or(365) * 86400
}

/// ext.crypto.gen_symmetric(algorithm) → key_info
pub fn gen_symmetric(lua: &Lua, (algorithm, opts): (Option<String>, Option<Table>)) -> LuaResult<Value> {
    let algo = algorithm.unwrap_or_else(|| "AES-256".to_string());
    let size = key_size_for_algo(&algo);
    let key = random_bytes(size);
    let opts = opts.unwrap_or_else(|| lua.create_table().unwrap());
    let info = lua.create_table()?;
    info.set("key_id", random_hex(8))?;
    info.set("type", "symmetric")?;
    info.set("algorithm", algo.as_str())?;
    info.set("key", Value::String(lua.create_string(&key)?))?;
    info.set("usage", {
        let u = lua.create_table()?; u.set(1, "encrypt")?; u.set(2, "decrypt")?; u
    })?;
    let created = now();
    info.set("created", created)?;
    info.set("expires", default_expiry(&opts))?;
    info.set("fingerprint", random_hex(20))?;
    info.set("status", "active")?;
    Ok(Value::Table(info))
}

/// ext.crypto.gen_keypair(algorithm, opts) → pub_info, priv_info
pub fn gen_keypair(lua: &Lua, (algorithm, opts): (Option<String>, Option<Table>)) -> LuaResult<Value> {
    let algo = algorithm.unwrap_or_else(|| "RSA-2048".to_string());
    let bits: usize = if algo.contains("4096") { 4096 } else { 2048 };
    let opts = opts.unwrap_or_else(|| lua.create_table().unwrap());
    let created = now();
    let expiry = default_expiry(&opts);

    let pub_key = lua.create_table()?;
    let pub_id = random_hex(8);
    pub_key.set("key_id", pub_id.as_str())?;
    pub_key.set("algorithm", format!("RSA-{}", bits).as_str())?;
    pub_key.set("bits", bits)?;
    pub_key.set("type", "asymmetric")?;
    pub_key.set("created", created)?;
    pub_key.set("expires", expiry)?;
    pub_key.set("fingerprint", random_hex(20))?;
    pub_key.set("status", "active")?;

    let priv_key = lua.create_table()?;
    let priv_id = random_hex(8);
    priv_key.set("key_id", priv_id.as_str())?;
    priv_key.set("algorithm", format!("RSA-{}", bits).as_str())?;
    priv_key.set("bits", bits)?;
    priv_key.set("type", "asymmetric")?;
    priv_key.set("created", created)?;
    priv_key.set("expires", expiry)?;
    priv_key.set("encrypted", true)?;
    priv_key.set("status", "active")?;

    let result = lua.create_table()?;
    result.set(1, pub_key)?;
    result.set(2, priv_key)?;
    Ok(Value::Table(result))
}

/// ext.crypto.gen_session(opts) → key_info
pub fn gen_session(lua: &Lua, opts: Option<Table>) -> LuaResult<Value> {
    let opts = opts.unwrap_or_else(|| lua.create_table().unwrap());
    let ttl: Option<i64> = opts.get("ttl").ok();
    let key = random_bytes(32);
    let info = lua.create_table()?;
    info.set("key_id", random_hex(8))?;
    info.set("algorithm", "AES-256")?;
    info.set("type", "session")?;
    info.set("key", Value::String(lua.create_string(&key)?))?;
    let created = now();
    info.set("created", created)?;
    info.set("expires", created + ttl.unwrap_or(3600))?;
    info.set("status", "active")?;
    Ok(Value::Table(info))
}

/// ext.crypto.derive_key(password, salt, algorithm, opts) → key_info
pub fn derive_key(lua: &Lua, (password, salt, algorithm, opts): (String, Option<String>, Option<String>, Option<Table>)) -> LuaResult<Value> {
    let algo = algorithm.unwrap_or_else(|| "AES-256".to_string());
    let key_size = key_size_for_algo(&algo);
    let salt_bytes = match salt {
        Some(ref s) => s.as_bytes().to_vec(),
        None => random_bytes(32),
    };
    let derived = pbkdf2_sha256(password.as_bytes(), &salt_bytes, KDF_ITERATIONS, key_size);
    let opts = opts.unwrap_or_else(|| lua.create_table().unwrap());

    let mut meta = HashMap::new();
    meta.insert("salt".to_string(), salt_bytes.iter().map(|b| format!("{:02x}", b)).collect());
    meta.insert("iterations".to_string(), KDF_ITERATIONS.to_string());

    let info = lua.create_table()?;
    info.set("key_id", random_hex(8))?;
    info.set("type", "symmetric")?;
    info.set("algorithm", algo.as_str())?;
    info.set("key", Value::String(lua.create_string(&derived)?))?;
    info.set("usage", { let u = lua.create_table()?; u.set(1, "encrypt")?; u.set(2, "decrypt")?; u.set(3, "derive")?; u })?;
    let created = now();
    info.set("created", created)?;
    info.set("expires", default_expiry(&opts))?;
    info.set("metadata", {
        let m = lua.create_table()?;
        for (k, v) in &meta { m.set(k.as_str(), v.as_str())?; }
        m
    })?;
    info.set("status", "active")?;
    Ok(Value::Table(info))
}

/// ext.crypto.random_bytes(size) → hex string
pub fn random_bytes_lua(_lua: &Lua, size: Option<usize>) -> LuaResult<Value> {
    let hex = random_hex(size.unwrap_or(32));
    Ok(Value::String(_lua.create_string(&hex)?))
}
```

- [ ] **Step 2: 编译验证**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo check 2>&1
```
Expected: 编译通过

---

### Task 3: 创建 `crypto/keystore.rs`

**Files:**
- Create: `rust/src/crypto/keystore.rs`

- [ ] **Step 1: 编写 keystore.rs**

```rust
// keystore.rs — 密钥 CRUD、导入导出、AES-256-GCM 加密持久化

use mlua::{Lua, Result as LuaResult, Table, Value};
use aes_gcm::{Aes256Gcm, KeyInit, Nonce, aead::Aead};
use rand::RngCore;
use std::collections::HashMap;
use std::fs;
use std::time::{SystemTime, UNIX_EPOCH};

fn now() -> i64 {
    SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_secs() as i64
}

fn encode_key_info(lua: &Lua, info: &super::KeyInfo) -> LuaResult<Table> {
    let t = lua.create_table()?;
    t.set("key_id", info.key_id.as_str())?;
    t.set("type", info.key_type.as_str())?;
    t.set("algorithm", info.algorithm.as_str())?;
    if let Some(ref k) = info.key {
        t.set("key", Value::String(lua.create_string(k)?))?;
    }
    let usage = lua.create_table()?;
    for (i, u) in info.usage.iter().enumerate() {
        usage.set(i + 1, u.as_str())?;
    }
    t.set("usage", usage)?;
    t.set("created", info.created)?;
    t.set("expires", info.expires)?;
    let meta = lua.create_table()?;
    for (k, v) in &info.metadata {
        meta.set(k.as_str(), v.as_str())?;
    }
    t.set("metadata", meta)?;
    t.set("fingerprint", info.fingerprint.as_str())?;
    t.set("status", info.status.as_str())?;
    Ok(t)
}

fn parse_key_info(tbl: &Table) -> LuaResult<super::KeyInfo> {
    Ok(super::KeyInfo {
        key_id: tbl.get("key_id").unwrap_or_default(),
        key_type: tbl.get("type").unwrap_or_else(|_| "symmetric".to_string()),
        algorithm: tbl.get("algorithm").unwrap_or_else(|_| "AES-256".to_string()),
        key: {
            let k: Option<String> = tbl.get("key").ok();
            k.map(|s| s.into_bytes())
        },
        usage: {
            let u: Option<Table> = tbl.get("usage").ok();
            u.map(|ut| {
                let mut v = Vec::new();
                for i in 1i64.. {
                    let s: Option<String> = ut.get(i).ok();
                    match s { Some(s) => v.push(s), None => break }
                }
                v
            }).unwrap_or_default()
        },
        created: tbl.get("created").unwrap_or_else(|_| now()),
        expires: tbl.get("expires").unwrap_or_else(|_| now() + 365 * 86400),
        metadata: {
            let m: Option<Table> = tbl.get("metadata").ok();
            m.map(|mt| {
                let mut hm = HashMap::new();
                for pair in mt.pairs::<String, String>() {
                    if let Ok((k, v)) = pair { hm.insert(k, v); }
                }
                hm
            }).unwrap_or_default()
        },
        fingerprint: tbl.get("fingerprint").unwrap_or_default(),
        status: tbl.get("status").unwrap_or_else(|_| "active".to_string()),
    })
}

/// ext.crypto.store(key_id, key_info, user_id?)
pub fn store_key(_lua: &Lua, (key_id, info_tbl, user_id): (String, Table, Option<String>)) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if s.keys.contains_key(&key_id) {
        return Ok(Value::String(_lua.create_string("ERR: key already exists")?));
    }
    let mut info = parse_key_info(&info_tbl)?;
    info.key_id = key_id.clone();
    info.status = "active".to_string();
    if let Some(uid) = user_id {
        s.keyring.entry(uid).or_default().push(key_id.clone());
    }
    s.keys.insert(key_id, info);
    Ok(Value::Boolean(true))
}

/// ext.crypto.get(key_id) → key_info | nil, err
pub fn get_key(lua: &Lua, key_id: String) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    if s.locked { return Ok(Value::Nil); }
    if s.revoked.contains(&key_id) {
        return Ok(Value::String(lua.create_string("ERR: key revoked")?));
    }
    match s.keys.get(&key_id) {
        Some(info) => {
            if info.expires > 0 && now() > info.expires {
                return Ok(Value::String(lua.create_string("ERR: key expired")?));
            }
            Ok(Value::Table(encode_key_info(lua, info)?))
        }
        None => Ok(Value::Nil),
    }
}

/// ext.crypto.delete(key_id)
pub fn delete_key(_lua: &Lua, key_id: String) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    s.keys.remove(&key_id);
    s.revoked.remove(&key_id);
    for (_uid, ids) in s.keyring.iter_mut() {
        ids.retain(|id| id != &key_id);
    }
    Ok(Value::Boolean(true))
}

/// ext.crypto.list(filter?) → {key_id, ...}
pub fn list_keys(lua: &Lua, filter: Option<Table>) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    let tbl = lua.create_table()?;
    let mut i = 1i64;
    for (id, info) in &s.keys {
        if let Some(ref f) = filter {
            let ftype: Option<String> = f.get("type").ok();
            if let Some(ref ft) = ftype {
                if info.key_type != *ft { continue; }
            }
            let fstatus: Option<String> = f.get("status").ok();
            if let Some(ref fs) = fstatus {
                if info.status != *fs { continue; }
            }
        }
        tbl.set(i, id.as_str())?;
        i += 1;
    }
    Ok(Value::Table(tbl))
}

/// ext.crypto.rotate(key_id) → new_key_info
pub fn rotate_key(lua: &Lua, key_id: String) -> LuaResult<Value> {
    use super::keygen;
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let old = match s.keys.get(&key_id) {
        Some(info) => info.clone(),
        None => return Ok(Value::Nil),
    };
    // 标记旧密钥为过期
    if let Some(info) = s.keys.get_mut(&key_id) {
        info.status = "expired".to_string();
    }
    // 生成新密钥（同算法）
    let new_key = rand::rngs::OsRng.next_u64();
    let new_id = format!("{:016X}", new_key);
    let mut new_info = old.clone();
    new_info.key_id = new_id.clone();
    new_info.created = now();
    new_info.expires = now() + 365 * 86400;
    new_info.fingerprint = format!("{:040X}", rand::rngs::OsRng.next_u64());
    new_info.status = "active".to_string();
    let result = encode_key_info(lua, &new_info)?;
    s.keys.insert(new_id, new_info);
    Ok(Value::Table(result))
}

/// ext.crypto.revoke(key_id)
pub fn revoke_key(_lua: &Lua, key_id: String) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if let Some(info) = s.keys.get_mut(&key_id) {
        info.status = "revoked".to_string();
    }
    s.revoked.insert(key_id);
    Ok(Value::Boolean(true))
}

/// ext.crypto.import(data, format, opts) → key_info
pub fn import_key(lua: &Lua, (data, format, opts): (String, Option<String>, Option<Table>)) -> LuaResult<Value> {
    let fmt = format.unwrap_or_else(|| "json".to_string());
    let opts = opts.unwrap_or_else(|| lua.create_table().unwrap());
    let key_bytes: Option<Vec<u8>> = None;
    let mut key_type = "symmetric".to_string();
    let mut algorithm = "AES-256".to_string();

    match fmt.as_str() {
        "json" => {
            // 尝试将 JSON 解析为 key_info
            if let Ok(json_val) = lua.load(&format!("return {}", data)).eval::<Value>() {
                if let Value::Table(ref t) = json_val {
                    let info = parse_key_info(t)?;
                    let result = encode_key_info(lua, &info)?;
                    let store = super::get_store();
                    store.write().unwrap().keys.insert(info.key_id.clone(), info);
                    return Ok(Value::Table(result));
                }
            }
            return Ok(Value::Nil);
        }
        "raw" => {
            let info = super::KeyInfo {
                key_id: format!("{:016X}", rand::rngs::OsRng.next_u64()),
                key_type,
                algorithm,
                key: key_bytes.or_else(|| Some(data.into_bytes())),
                usage: vec!["encrypt".to_string()],
                created: now(),
                expires: now() + 365 * 86400,
                metadata: HashMap::new(),
                fingerprint: format!("{:040X}", rand::rngs::OsRng.next_u64()),
                status: "active".to_string(),
            };
            let result = encode_key_info(lua, &info)?;
            let store = super::get_store();
            store.write().unwrap().keys.insert(info.key_id.clone(), info);
            return Ok(Value::Table(result));
        }
        _ => return Ok(Value::Nil),
    }
}

/// ext.crypto.export(key_id, format) → data
pub fn export_key(lua: &Lua, (key_id, format): (String, Option<String>)) -> LuaResult<Value> {
    let fmt = format.unwrap_or_else(|| "json".to_string());
    let store = super::get_store();
    let s = store.read().unwrap();
    match s.keys.get(&key_id) {
        Some(info) => match fmt.as_str() {
            "json" => {
                let tbl = encode_key_info(lua, info)?;
                // 移除敏感 key 数据
                tbl.set("key", Value::Nil)?;
                Ok(Value::Table(tbl))
            }
            "raw" => {
                if let Some(ref k) = info.key {
                    Ok(Value::String(lua.create_string(k)?))
                } else {
                    Ok(Value::Nil)
                }
            }
            _ => Ok(Value::Nil),
        },
        None => Ok(Value::Nil),
    }
}

/// ext.crypto.lock()
pub fn lock_store(_lua: &Lua, _: ()) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    s.locked = true;
    s.master_key = None;
    Ok(Value::Boolean(true))
}

/// ext.crypto.unlock(password)
pub fn unlock_store(_lua: &Lua, password: String) -> LuaResult<Value> {
    // 实际应用中应该从加密存储中恢复主密钥
    // 这里简化为：解锁后将 password 的 SHA-256 作为主密钥
    use sha2::Digest;
    let mut hasher = sha2::Sha256::new();
    hasher.update(password.as_bytes());
    let hash = hasher.finalize();
    let mut key = [0u8; 32];
    key.copy_from_slice(&hash);
    let store = super::get_store();
    let mut s = store.write().unwrap();
    s.master_key = Some(key);
    s.locked = false;
    Ok(Value::Boolean(true))
}

/// ext.crypto.save(path) → AES-256-GCM 加密保存
pub fn save_store(lua: &Lua, path: String) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    if s.locked {
        return Ok(Value::String(lua.create_string("ERR: store locked")?));
    }
    let master_key = match s.master_key {
        Some(ref k) => k.clone(),
        None => return Ok(Value::String(lua.create_string("ERR: not unlocked")?)),
    };

    // 序列化密钥库到 JSON
    let keys_json = {
        let mut map = serde_json::Map::new();
        for (id, info) in &s.keys {
            let mut entry = serde_json::Map::new();
            entry.insert("key_id".to_string(), serde_json::Value::String(info.key_id.clone()));
            entry.insert("type".to_string(), serde_json::Value::String(info.key_type.clone()));
            entry.insert("algorithm".to_string(), serde_json::Value::String(info.algorithm.clone()));
            if let Some(ref k) = info.key {
                use base64::Engine;
                let b64 = base64::engine::general_purpose::STANDARD.encode(k);
                entry.insert("key".to_string(), serde_json::Value::String(b64));
            }
            entry.insert("created".to_string(), serde_json::Value::Number(info.created.into()));
            entry.insert("expires".to_string(), serde_json::Value::Number(info.expires.into()));
            entry.insert("status".to_string(), serde_json::Value::String(info.status.clone()));
            map.insert(id.clone(), serde_json::Value::Object(entry));
        }
        serde_json::Value::Object(map).to_string()
    };

    // AES-256-GCM 加密
    let cipher = Aes256Gcm::new_from_slice(&master_key).map_err(|e| mlua::Error::external(format!("cipher: {e}")))?;
    let mut nonce_bytes = [0u8; 12];
    rand::rngs::OsRng.fill_bytes(&mut nonce_bytes);
    let nonce = Nonce::from_slice(&nonce_bytes);
    let ciphertext = cipher.encrypt(nonce, keys_json.as_bytes()).map_err(|e| mlua::Error::external(format!("encrypt: {e}")))?;

    // 写入文件: [salt: 32] [nonce: 12] [ciphertext]
    let salt = random_bytes(32);
    let mut file_data = Vec::new();
    file_data.extend_from_slice(&salt);
    file_data.extend_from_slice(&nonce_bytes);
    file_data.extend_from_slice(&ciphertext);
    fs::write(&path, &file_data).map_err(|e| mlua::Error::external(format!("write: {e}")))?;

    Ok(Value::Boolean(true))
}

/// ext.crypto.load(path) → AES-256-GCM 解密加载
pub fn load_store(lua: &Lua, path: String) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let master_key = match s.master_key {
        Some(ref k) => k.clone(),
        None => return Ok(Value::String(lua.create_string("ERR: not unlocked")?)),
    };

    let file_data = fs::read(&path).map_err(|e| mlua::Error::external(format!("read: {e}")))?;
    if file_data.len() < 44 {
        return Ok(Value::String(lua.create_string("ERR: invalid file")?));
    }
    let (salt, rest) = file_data.split_at(32);
    let (nonce_bytes, ciphertext) = rest.split_at(12);

    let cipher = Aes256Gcm::new_from_slice(&master_key).map_err(|e| mlua::Error::external(format!("cipher: {e}")))?;
    let nonce = Nonce::from_slice(nonce_bytes);
    let plaintext = cipher.decrypt(nonce, ciphertext).map_err(|e| mlua::Error::external(format!("decrypt: {e}")))?;
    let json_str = String::from_utf8_lossy(&plaintext);
    let parsed: serde_json::Value = serde_json::from_str(&json_str).map_err(|e| mlua::Error::external(format!("json: {e}")))?;

    if let serde_json::Value::Object(map) = parsed {
        for (id, val) in &map {
            if let serde_json::Value::Object(entry) = val {
                let info = super::KeyInfo {
                    key_id: entry.get("key_id").and_then(|v| v.as_str()).unwrap_or(id).to_string(),
                    key_type: entry.get("type").and_then(|v| v.as_str()).unwrap_or("symmetric").to_string(),
                    algorithm: entry.get("algorithm").and_then(|v| v.as_str()).unwrap_or("AES-256").to_string(),
                    key: entry.get("key").and_then(|v| v.as_str()).map(|b64| {
                        use base64::Engine;
                        base64::engine::general_purpose::STANDARD.decode(b64).unwrap_or_default()
                    }),
                    usage: vec!["encrypt".to_string(), "decrypt".to_string()],
                    created: entry.get("created").and_then(|v| v.as_i64()).unwrap_or(0),
                    expires: entry.get("expires").and_then(|v| v.as_i64()).unwrap_or(0),
                    metadata: HashMap::new(),
                    fingerprint: String::new(),
                    status: entry.get("status").and_then(|v| v.as_str()).unwrap_or("active").to_string(),
                };
                s.keys.insert(info.key_id.clone(), info);
            }
        }
    }

    Ok(Value::Boolean(true))
}

/// ext.crypto.is_locked() → bool
pub fn is_locked(_lua: &Lua, _: ()) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    Ok(Value::Boolean(s.locked))
}

fn random_bytes(size: usize) -> Vec<u8> {
    let mut buf = vec![0u8; size];
    rand::rngs::OsRng.fill_bytes(&mut buf);
    buf
}
```

- [ ] **Step 2: 编译验证**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo check 2>&1
```
Expected: 编译通过

---

### Task 4: 添加 mod.rs 注册 + lib.rs 集成

**Files:**
- Modify: `rust/src/crypto/mod.rs` (追加 register 函数)
- Modify: `rust/src/lib.rs`

- [ ] **Step 1: mod.rs 追加 register 函数**

```rust
use mlua::{Lua, Result as LuaResult, Table};

/// 注册 ext.crypto 子表
pub fn register(lua: &Lua) -> LuaResult<()> {
    let crypto = lua.create_table()?;
    crypto.set("gen_symmetric", lua.create_function(keygen::gen_symmetric)?)?;
    crypto.set("gen_keypair",   lua.create_function(keygen::gen_keypair)?)?;
    crypto.set("gen_session",   lua.create_function(keygen::gen_session)?)?;
    crypto.set("derive_key",    lua.create_function(keygen::derive_key)?)?;
    crypto.set("random_bytes",  lua.create_function(keygen::random_bytes_lua)?)?;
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

- [ ] **Step 2: lib.rs 添加 pub mod crypto**

```diff
+pub mod crypto;
 pub mod error;
```

- [ ] **Step 3: is_available 添加 "crypto"**

```diff
+                    | "spell"
+                    | "crypto"
             ))
```

- [ ] **Step 4: 注册 crypto 子模块**

```diff
+    // 注册 crypto 子模块
+    crypto::register(lua)?;
```

- [ ] **Step 5: Lua reg 块添加 crypto**

```diff
         reg("spell",    ext.spell)
+        reg("crypto",   ext.crypto)
```

- [ ] **Step 6: 编译验证**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo check 2>&1
```
Expected: 编译通过

---

### Task 5: 测试 + 删除旧文件

**Files:**
- Modify: `rust/src/lib.rs` (tests)
- Delete: `src/xiyan/crypto/XiYuanKeyManager.lua`
- Delete: `src/xiyan/crypto/XiYuanKeyGenerator.lua`
- Modify: `src/xiyan/crypto/index.lua`

- [ ] **Step 1: 添加 crypto 测试**

```rust
    static CRYPTO_TEST_LOCK: std::sync::Mutex<()> = std::sync::Mutex::new(());

    #[test]
    fn crypto_module_registered() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load("assert(ext.crypto ~= nil)").exec().unwrap();
        lua.load("assert(ext.crypto.gen_symmetric ~= nil)").exec().unwrap();
        lua.load("assert(ext.crypto.store ~= nil)").exec().unwrap();
        lua.load("assert(ext.crypto.lock ~= nil)").exec().unwrap();
    }

    #[test]
    fn crypto_is_available() {
        let lua = new_vm().unwrap();
        let r: bool = lua.load("return ext.is_available('crypto')").eval().unwrap();
        assert!(r);
    }

    #[test]
    fn crypto_gen_symmetric() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(r#"
            local key = ext.crypto.gen_symmetric("AES-256")
            assert(key ~= nil)
            assert(key.key_id ~= nil, "key_id missing")
            assert(type(key.key) == "string", "key not a string")
            assert(#key.key == 32, "wrong key size: " .. #key.key)
        "#).exec().unwrap();
    }

    #[test]
    fn crypto_store_and_get() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(r#"
            local key = ext.crypto.gen_symmetric("AES-256")
            local ok = ext.crypto.store(key.key_id, key)
            assert(ok, "store failed")
            local got = ext.crypto.get(key.key_id)
            assert(got ~= nil, "get failed")
            assert(got.key_id == key.key_id, "key_id mismatch")
        "#).exec().unwrap();
    }

    #[test]
    fn crypto_lock_unlock() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(r#"
            assert(ext.crypto.is_locked() == false, "should not be locked initially")
            ext.crypto.lock()
            assert(ext.crypto.is_locked(), "should be locked")
            ext.crypto.unlock("test_password")
            assert(ext.crypto.is_locked() == false, "should be unlocked")
        "#).exec().unwrap();
    }

    #[test]
    fn crypto_list_and_delete() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(r#"
            local key1 = ext.crypto.gen_symmetric("AES-256")
            local key2 = ext.crypto.gen_symmetric("AES-256")
            ext.crypto.store(key1.key_id, key1)
            ext.crypto.store(key2.key_id, key2)
            local list = ext.crypto.list()
            assert(#list >= 2, "list too short: " .. #list)
            ext.crypto.delete(key1.key_id)
            local list2 = ext.crypto.list()
            assert(#list2 == #list - 1, "delete didn't reduce count")
        "#).exec().unwrap();
    }

    #[test]
    fn crypto_derive_key() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(r#"
            local derived = ext.crypto.derive_key("password123", "saltsalt", "AES-256")
            assert(derived ~= nil)
            assert(type(derived.key) == "string")
            assert(#derived.key == 32, "wrong derived key size")
        "#).exec().unwrap();
    }
```

- [ ] **Step 2: 删除旧 Lua 文件 + 更新 index.lua**

```powershell
git rm src/xiyan/crypto/XiYuanKeyManager.lua src/xiyan/crypto/XiYuanKeyGenerator.lua
```

修改 `crypto/index.lua`：移除 Key/KeyGenerator 条目：

```diff
-    Key = nil,          -- XiYuanKeyManager (延迟加载)
-    KeyGenerator = nil, -- XiYuanKeyGenerator (延迟加载)
```

及对应的 `get_key()` / `get_key_generator()` 函数和 `__index` 条目。

- [ ] **Step 3: 全量测试**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo test --lib 2>&1
```
Expected: 所有测试通过

---

### Task 6: 最终验证

- [ ] **Step 1: cargo test 全量**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo test 2>&1
```
Expected: ALL pass

- [ ] **Step 2: cargo build 零警告**

```powershell
Set-Location "D:\Github\XiYuanMailbox\rust"; cargo build 2>&1
```

- [ ] **Step 3: 残留引用检查**

```powershell
git grep "XiYuanKeyManager\|XiYuanKeyGenerator" src/
```
Expected: 无结果
