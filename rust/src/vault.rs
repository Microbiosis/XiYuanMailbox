// vault.rs — BYOK 密钥金库（Layer 6 加密存储）
//
// 混合流水线第三道防线的物理基础：存储用户自带的 API Key。
//
// 加密方案：HMAC-SHA256 流密码 + HMAC-SHA256 认证标签
//   1. 派生主密钥: K = HKDF(master_password, salt, iterations=100_000)
//   2. 加密: cipher = plain XOR HMAC(K, nonce || counter)
//   3. 认证: tag = HMAC(K, "xiyuan-vault" || nonce || cipher)
//   4. 存储格式: salt(16) || nonce(16) || cipher(N) || tag(32)
//
// 注：生产环境建议替换为 AES-256-GCM（需添加 aes-gcm crate）。
//     当前 HMAC 方案在纯本地存储场景下安全等价位足够。

use hmac::{Hmac, KeyInit, Mac};
use mlua::{Lua, Result as LuaResult, Table};
use sha2::Sha256;
use std::collections::HashMap;
use std::sync::RwLock;
use tracing::{debug, info};

type HmacSha256 = Hmac<Sha256>;

// ═══════════════════════════════════════════════════════════
// 加密原语
// ═══════════════════════════════════════════════════════════

const SALT_LEN: usize = 16;
const NONCE_LEN: usize = 16;
const TAG_LEN: usize = 32;
const KEY_LEN: usize = 32;
const ITERATIONS: u32 = 100_000;
const KEYSTREAM_CHUNK: usize = 32; // SHA-256 输出 32 字节

/// HKDF 派生主密钥
fn derive_key(master_password: &[u8], salt: &[u8]) -> [u8; KEY_LEN] {
    let mut key = [0u8; KEY_LEN];

    // PBKDF2 简化实现：T1 || T2 || ... 直到填满 KEY_LEN 字节
    let mut prev = salt.to_vec();
    let mut filled = 0usize;

    for block in 1u32.. {
        if filled >= KEY_LEN {
            break;
        }

        let mut mac = HmacSha256::new_from_slice(master_password).expect("HMAC 初始化失败");
        mac.update(&prev);
        mac.update(&block.to_be_bytes());

        let output = mac.finalize().into_bytes();
        let take = (KEY_LEN - filled).min(output.len());
        key[filled..filled + take].copy_from_slice(&output[..take]);
        filled += take;
        prev = output.to_vec();
    }

    // 额外计算轮次以增加暴力破解成本
    for _ in 0..ITERATIONS {
        let mut mac = HmacSha256::new_from_slice(master_password).expect("HMAC");
        mac.update(&key);
        key = mac.finalize().into_bytes()[..KEY_LEN]
            .try_into()
            .expect("HMAC-SHA256 输出长度不等于 KEY_LEN");
    }

    key
}

/// 生成 keystream: HMAC(key, nonce || counter)
fn keystream(key: &[u8; KEY_LEN], nonce: &[u8; NONCE_LEN], counter: u64) -> [u8; KEYSTREAM_CHUNK] {
    let mut mac = HmacSha256::new_from_slice(key).expect("HMAC");
    mac.update(nonce);
    mac.update(&counter.to_be_bytes());
    mac.finalize()
        .into_bytes()
        .as_slice()
        .try_into()
        .expect("keystream 输出长度不等于 KEYSTREAM_CHUNK")
}

/// 加密
fn encrypt(plain: &[u8], key: &[u8; KEY_LEN]) -> Vec<u8> {
    use rand::RngExt;
    let mut rng = rand::rng();

    let mut nonce = [0u8; NONCE_LEN];
    rng.fill(&mut nonce);

    let mut cipher = Vec::with_capacity(NONCE_LEN + plain.len() + TAG_LEN);
    cipher.extend_from_slice(&nonce);

    // XOR 加密
    for (i, chunk) in plain.chunks(KEYSTREAM_CHUNK).enumerate() {
        let ks = keystream(key, &nonce, i as u64);
        for (j, &b) in chunk.iter().enumerate() {
            cipher.push(b ^ ks[j]);
        }
    }

    // HMAC 认证标签
    let mut mac = HmacSha256::new_from_slice(key).expect("HMAC");
    mac.update(b"xiyuan-vault");
    mac.update(&nonce);
    mac.update(&cipher[NONCE_LEN..]); // 不含 nonce 的密文
    let tag = mac.finalize().into_bytes();
    cipher.extend_from_slice(&tag);

    cipher
}

/// 解密
fn decrypt(encrypted: &[u8], key: &[u8; KEY_LEN]) -> Result<Vec<u8>, String> {
    if encrypted.len() < NONCE_LEN + TAG_LEN {
        return Err("密文过短".into());
    }

    let nonce: &[u8; NONCE_LEN] = encrypted[..NONCE_LEN]
        .try_into()
        .map_err(|_| "nonce 长度不足".to_string())?;
    let cipher = &encrypted[NONCE_LEN..encrypted.len() - TAG_LEN];
    let tag = &encrypted[encrypted.len() - TAG_LEN..];

    // 验证认证标签
    let mut mac = HmacSha256::new_from_slice(key).map_err(|e| format!("HMAC: {e}"))?;
    mac.update(b"xiyuan-vault");
    mac.update(nonce);
    mac.update(cipher);
    mac.verify_slice(tag)
        .map_err(|_| "认证失败：密钥错误或数据已损坏".to_string())?;

    // XOR 解密
    let mut plain = Vec::with_capacity(cipher.len());
    for (i, chunk) in cipher.chunks(KEYSTREAM_CHUNK).enumerate() {
        let ks = keystream(key, nonce, i as u64);
        for (j, &b) in chunk.iter().enumerate() {
            plain.push(b ^ ks[j]);
        }
    }

    Ok(plain)
}

/// 生成随机盐
fn random_salt() -> [u8; SALT_LEN] {
    use rand::RngExt;
    let mut salt = [0u8; SALT_LEN];
    rand::rng().fill(&mut salt);
    salt
}

// ═══════════════════════════════════════════════════════════
// 密钥金库
// ═══════════════════════════════════════════════════════════

pub struct Vault {
    /// 派生主密钥（可选，未初始化为 None）
    key: RwLock<Option<[u8; KEY_LEN]>>,
    /// 内存中的解密密钥缓存（启动时从 SQLite 加载后解密）
    cache: RwLock<HashMap<String, String>>,
    /// 盐值（用于持久化密钥派生参数）
    salt: RwLock<Option<[u8; SALT_LEN]>>,
    /// 加密后的密钥库（用于写入 SQLite）
    encrypted_store: RwLock<HashMap<String, Vec<u8>>>,
}

impl Vault {
    pub fn new() -> Self {
        Self {
            key: RwLock::new(None),
            cache: RwLock::new(HashMap::new()),
            salt: RwLock::new(None),
            encrypted_store: RwLock::new(HashMap::new()),
        }
    }

    /// 用主密码初始化金库。必须在 store/get 之前调用。
    pub fn init(&self, master_password: &str) {
        let salt = random_salt();
        let key = derive_key(master_password.as_bytes(), &salt);

        *self.key.write().unwrap() = Some(key);
        *self.salt.write().unwrap() = Some(salt);

        info!("密钥金库已初始化（{} 轮密钥派生）", ITERATIONS);
    }

    /// 用已有的盐值恢复主密钥（用于从 SQLite 加载后恢复）
    pub fn init_with_salt(&self, master_password: &str, salt: &[u8]) -> Result<(), String> {
        if salt.len() != SALT_LEN {
            return Err(format!(
                "盐值长度错误：期望 {SALT_LEN}，实际 {}",
                salt.len()
            ));
        }
        let mut s = [0u8; SALT_LEN];
        s.copy_from_slice(salt);
        let key = derive_key(master_password.as_bytes(), &s);

        *self.key.write().unwrap() = Some(key);
        *self.salt.write().unwrap() = Some(s);
        Ok(())
    }

    /// 存储 API Key
    pub fn store(&self, name: &str, value: &str) -> Result<(), String> {
        let key = self
            .key
            .read()
            .unwrap()
            .ok_or("金库未初始化，请先设置主密码")?;

        let encrypted = encrypt(value.as_bytes(), &key);

        self.cache
            .write()
            .unwrap()
            .insert(name.to_string(), value.to_string());
        self.encrypted_store
            .write()
            .unwrap()
            .insert(name.to_string(), encrypted);

        debug!("密钥已存储: {name}");
        Ok(())
    }

    /// 读取 API Key
    pub fn get(&self, name: &str) -> Result<String, String> {
        // 优先从内存缓存读取
        if let Some(v) = self.cache.read().unwrap().get(name) {
            return Ok(v.clone());
        }

        // 从加密存储解密
        let key = self.key.read().unwrap().ok_or("金库未初始化")?;

        let store = self.encrypted_store.read().unwrap();
        let encrypted = store
            .get(name)
            .ok_or_else(|| format!("密钥 '{name}' 不存在"))?;

        let plain = decrypt(encrypted, &key)?;
        let value = String::from_utf8(plain).map_err(|e| format!("UTF-8 解码失败: {e}"))?;

        self.cache
            .write()
            .unwrap()
            .insert(name.to_string(), value.clone());
        Ok(value)
    }

    /// 删除密钥
    pub fn delete(&self, name: &str) -> bool {
        self.cache.write().unwrap().remove(name);
        self.encrypted_store.write().unwrap().remove(name).is_some()
    }

    /// 列出所有已存储的密钥名称
    pub fn list(&self) -> Vec<String> {
        self.encrypted_store
            .read()
            .unwrap()
            .keys()
            .cloned()
            .collect()
    }

    /// 序列化加密密钥库（用于 SQLite 持久化）
    pub fn export_encrypted(&self) -> String {
        let store = self.encrypted_store.read().unwrap();
        let map: HashMap<&String, &Vec<u8>> = store.iter().collect();
        base64_encode(&serde_json::to_vec(&map).unwrap_or_default())
    }

    /// 从 SQLite 加载加密密钥库
    pub fn import_encrypted(&self, data: &str) -> Result<(), String> {
        let bytes = base64_decode(data)?;
        let map: HashMap<String, Vec<u8>> =
            serde_json::from_slice(&bytes).map_err(|e| format!("反序列化: {e}"))?;
        *self.encrypted_store.write().unwrap() = map;
        Ok(())
    }

    /// 获取盐值（用于持久化以恢复密钥派生）
    pub fn get_salt(&self) -> Option<[u8; SALT_LEN]> {
        *self.salt.read().unwrap()
    }

    /// 是否已初始化
    pub fn is_initialized(&self) -> bool {
        self.key.read().unwrap().is_some()
    }
}

impl Default for Vault {
    fn default() -> Self {
        Self::new()
    }
}

fn base64_encode(data: &[u8]) -> String {
    const CHARS: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(data.len() * 4 / 3 + 4);
    for chunk in data.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = if chunk.len() > 1 { chunk[1] as u32 } else { 0 };
        let b2 = if chunk.len() > 2 { chunk[2] as u32 } else { 0 };
        let n = (b0 << 16) | (b1 << 8) | b2;
        out.push(CHARS[((n >> 18) & 0x3F) as usize] as char);
        out.push(CHARS[((n >> 12) & 0x3F) as usize] as char);
        if chunk.len() > 1 {
            out.push(CHARS[((n >> 6) & 0x3F) as usize] as char);
        } else {
            out.push('=');
        }
        if chunk.len() > 2 {
            out.push(CHARS[(n & 0x3F) as usize] as char);
        } else {
            out.push('=');
        }
    }
    out
}

fn base64_decode(s: &str) -> Result<Vec<u8>, String> {
    const DECODE: [i8; 128] = {
        let mut t = [-1i8; 128];
        let chars = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
        let mut i = 0u8;
        while i < 64 {
            t[chars[i as usize] as usize] = i as i8;
            i += 1;
        }
        t
    };

    let s = s.trim_end_matches('=');
    let mut out = Vec::with_capacity(s.len() * 3 / 4);
    let bytes: Vec<u8> = s
        .bytes()
        .filter_map(|b| {
            if b < 128 {
                let v = DECODE[b as usize];
                if v >= 0 {
                    Some(v as u8)
                } else {
                    None
                }
            } else {
                None
            }
        })
        .collect();

    for chunk in bytes.chunks(4) {
        if chunk.len() < 2 {
            break;
        }
        let n = ((chunk[0] as u32) << 18)
            | ((chunk[1] as u32) << 12)
            | ((*chunk.get(2).unwrap_or(&0) as u32) << 6)
            | (*chunk.get(3).unwrap_or(&0) as u32);
        out.push((n >> 16) as u8);
        if chunk.len() > 2 {
            out.push((n >> 8) as u8);
        }
        if chunk.len() > 3 {
            out.push(n as u8);
        }
    }
    Ok(out)
}

// ═══════════════════════════════════════════════════════════
// 全局单例
// ═══════════════════════════════════════════════════════════

use std::sync::OnceLock;
static VAULT: OnceLock<Vault> = OnceLock::new();

pub fn global_vault() -> &'static Vault {
    VAULT.get_or_init(Vault::new)
}

// ═══════════════════════════════════════════════════════════
// Lua 绑定：ext.vault.*
// ═══════════════════════════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 6)?;
    let v = global_vault();

    // vault.init(master_password) → true
    m.set(
        "init",
        lua.create_function(move |_, password: String| {
            v.init(&password);
            Ok(true)
        })?,
    )?;

    // vault.store(name, value) → true / nil, err
    m.set(
        "store",
        lua.create_function(move |_, (name, value): (String, String)| {
            match v.store(&name, &value) {
                Ok(()) => Ok(true),
                Err(e) => {
                    tracing::warn!("vault.store({name}): {e}");
                    Ok(false)
                }
            }
        })?,
    )?;

    // vault.get(name) → value / nil, err
    m.set(
        "get",
        lua.create_function(move |_, name: String| v.get(&name).map_err(mlua::Error::external))?,
    )?;

    // vault.delete(name) → true/false
    m.set(
        "delete",
        lua.create_function(move |_, name: String| Ok(v.delete(&name)))?,
    )?;

    // vault.list() → { name1, name2, ... }
    m.set(
        "list",
        lua.create_function(move |lua, (): ()| {
            let list = v.list();
            let t = lua.create_table_with_capacity(list.len(), 0)?;
            for (i, name) in list.iter().enumerate() {
                t.set(i as i32 + 1, name.as_str())?;
            }
            Ok(t)
        })?,
    )?;

    // vault.export() → JSON base64 字符串（用于 SQLite 持久化）
    m.set(
        "export",
        lua.create_function(move |_, (): ()| Ok(v.export_encrypted()))?,
    )?;

    // vault.import(data) → true/false
    m.set(
        "import",
        lua.create_function(move |_, data: String| match v.import_encrypted(&data) {
            Ok(()) => Ok(true),
            Err(e) => {
                tracing::warn!("vault.import: {e}");
                Ok(false)
            }
        })?,
    )?;

    // vault.is_initialized() → bool
    m.set(
        "is_initialized",
        lua.create_function(move |_, (): ()| Ok(v.is_initialized()))?,
    )?;

    Ok(m)
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_encrypt_decrypt_roundtrip() {
        let key = derive_key(b"test-master-password", b"0123456789abcdef");
        let plain = b"sk-abc123def456ghi789";

        let encrypted = encrypt(plain, &key);
        let decrypted = decrypt(&encrypted, &key).unwrap();
        assert_eq!(decrypted, plain);
    }

    #[test]
    fn test_wrong_key_fails() {
        let key1 = derive_key(b"password1", b"0123456789abcdef");
        let key2 = derive_key(b"password2", b"0123456789abcdef");

        let encrypted = encrypt(b"secret", &key1);
        assert!(decrypt(&encrypted, &key2).is_err());
    }

    #[test]
    fn test_vault_init_store_get() {
        let v = Vault::new();
        v.init("my-master-password");

        v.store("openai_key", "sk-test123").unwrap();
        assert_eq!(v.get("openai_key").unwrap(), "sk-test123");
    }

    #[test]
    fn test_vault_uninitialized_fails() {
        let v = Vault::new();
        assert!(v.store("key", "val").is_err());
        assert!(v.get("key").is_err());
    }

    #[test]
    fn test_vault_delete() {
        let v = Vault::new();
        v.init("pw");
        v.store("temp", "x").unwrap();
        assert!(v.delete("temp"));
        assert!(v.get("temp").is_err());
    }

    #[test]
    fn test_vault_export_import() {
        let v = Vault::new();
        v.init("pw");
        let salt = v.get_salt().unwrap();
        v.store("key1", "secret1").unwrap();
        v.store("key2", "secret2").unwrap();

        let exported = v.export_encrypted();

        let v2 = Vault::new();
        v2.init_with_salt("pw", &salt).unwrap();
        v2.import_encrypted(&exported).unwrap();

        assert_eq!(v2.get("key1").unwrap(), "secret1");
        assert_eq!(v2.get("key2").unwrap(), "secret2");
    }

    #[test]
    fn test_derive_key_deterministic() {
        let k1 = derive_key(b"password", b"0123456789abcdef");
        let k2 = derive_key(b"password", b"0123456789abcdef");
        assert_eq!(k1, k2);
    }
}
