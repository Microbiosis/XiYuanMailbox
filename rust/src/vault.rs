// vault.rs — BYOK 密钥金库（Layer 6 加密存储）
//
// 加密方案：AES-256-GCM 认证加密
//   1. 派生主密钥: K = PBKDF2-HMAC-SHA256(master_password, salt, iterations=600_000)
//   2. 加密: AES-256-GCM(K, nonce, plaintext) → ciphertext + tag
//   3. 存储格式: nonce(12) || ciphertext(N) || tag(16)

use aes_gcm::{Aes256Gcm, KeyInit, Nonce, aead::Aead};
use sha2::Sha256;
use std::collections::HashMap;
use std::sync::RwLock;
use tracing::{debug, info};

// ═══════════════════════════════════════════════════════════
// 加密原语
// ═══════════════════════════════════════════════════════════

const SALT_LEN: usize = 16;
const NONCE_LEN: usize = 12;
const KEY_LEN: usize = 32;
const ITERATIONS: u32 = 600_000;

/// PBKDF2-HMAC-SHA256 派生主密钥（600K 轮迭代）
fn derive_key(master_password: &[u8], salt: &[u8]) -> [u8; KEY_LEN] {
    let mut key = [0u8; KEY_LEN];
    pbkdf2::pbkdf2_hmac::<Sha256>(master_password, salt, ITERATIONS, &mut key);
    key
}

/// AES-256-GCM 加密
fn encrypt(plain: &[u8], key: &[u8; KEY_LEN]) -> Result<Vec<u8>, String> {
    use rand::RngCore;
    let cipher = Aes256Gcm::new_from_slice(key).map_err(|e| format!("AES-256-GCM key: {e}"))?;
    let mut nonce_bytes = [0u8; NONCE_LEN];
    rand::thread_rng().fill_bytes(&mut nonce_bytes);
    let nonce = &Nonce::from(nonce_bytes);
    let ciphertext = cipher
        .encrypt(nonce, plain)
        .map_err(|_| "AES-256-GCM 加密失败".to_string())?;
    // 格式: nonce(12) || ciphertext(N含tag)
    let mut result = Vec::with_capacity(NONCE_LEN + ciphertext.len());
    result.extend_from_slice(&nonce_bytes);
    result.extend_from_slice(&ciphertext);
    Ok(result)
}

/// AES-256-GCM 解密
fn decrypt(encrypted: &[u8], key: &[u8; KEY_LEN]) -> Result<Vec<u8>, String> {
    if encrypted.len() < NONCE_LEN + 16 {
        return Err("密文过短".into());
    }
    let cipher = Aes256Gcm::new_from_slice(key).map_err(|e| format!("AES key: {e}"))?;
    let nonce =
        Nonce::try_from(&encrypted[..NONCE_LEN]).map_err(|_| "nonce 长度错误".to_string())?;
    let ciphertext = &encrypted[NONCE_LEN..];
    cipher
        .decrypt(&nonce, ciphertext)
        .map_err(|_| "解密失败：密钥错误或数据已损坏".to_string())
}

/// 生成随机盐
fn random_salt() -> [u8; SALT_LEN] {
    use rand::RngCore;
    let mut salt = [0u8; SALT_LEN];
    rand::rngs::OsRng.fill_bytes(&mut salt);
    salt
}

// ═══════════════════════════════════════════════════════════
// 密钥金库
// ═══════════════════════════════════════════════════════════

pub struct Vault {
    /// 派生主密钥（可选，未初始化为 None）
    key: RwLock<Option<[u8; KEY_LEN]>>,
    /// 内存中的解密密钥缓存（启动时从 redb 加载后解密）
    cache: RwLock<HashMap<String, String>>,
    /// 盐值（用于持久化密钥派生参数）
    salt: RwLock<Option<[u8; SALT_LEN]>>,
    /// 加密后的密钥库（用于写入 redb）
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

        *crate::write_or_recover(&self.key, "Vault.key") = Some(key);
        *crate::write_or_recover(&self.salt, "Vault.salt") = Some(salt);

        info!("密钥金库已初始化（{} 轮密钥派生）", ITERATIONS);
    }

    /// 用已有的盐值恢复主密钥（用于从 redb 加载后恢复）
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

        *crate::write_or_recover(&self.key, "Vault.key") = Some(key);
        *crate::write_or_recover(&self.salt, "Vault.salt") = Some(s);
        Ok(())
    }

    /// 存储 API Key
    pub fn store(&self, name: &str, value: &str) -> Result<(), String> {
        let key =
            crate::read_or_recover(&self.key, "Vault.key").ok_or("金库未初始化，请先设置主密码")?;

        let encrypted = encrypt(value.as_bytes(), &key)?;

        crate::write_or_recover(&self.cache, "Vault.cache")
            .insert(name.to_string(), value.to_string());
        crate::write_or_recover(&self.encrypted_store, "Vault.encrypted_store")
            .insert(name.to_string(), encrypted);

        debug!("密钥已存储: {name}");
        Ok(())
    }

    /// 读取 API Key
    pub fn get(&self, name: &str) -> Result<String, String> {
        // 优先从内存缓存读取
        if let Some(v) = crate::read_or_recover(&self.cache, "Vault.cache").get(name) {
            return Ok(v.clone());
        }

        // 从加密存储解密
        let key = crate::read_or_recover(&self.key, "Vault.key").ok_or("金库未初始化")?;

        let store = crate::read_or_recover(&self.encrypted_store, "Vault.encrypted_store");
        let encrypted = store
            .get(name)
            .ok_or_else(|| format!("密钥 '{name}' 不存在"))?;

        let plain = decrypt(encrypted, &key)?;
        let value = String::from_utf8(plain).map_err(|e| format!("UTF-8 解码失败: {e}"))?;

        crate::write_or_recover(&self.cache, "Vault.cache").insert(name.to_string(), value.clone());
        Ok(value)
    }

    /// 删除密钥
    pub fn delete(&self, name: &str) -> bool {
        crate::write_or_recover(&self.cache, "Vault.cache").remove(name);
        crate::write_or_recover(&self.encrypted_store, "Vault.encrypted_store")
            .remove(name)
            .is_some()
    }

    /// 列出所有已存储的密钥名称
    pub fn list(&self) -> Vec<String> {
        crate::read_or_recover(&self.encrypted_store, "Vault.encrypted_store")
            .keys()
            .cloned()
            .collect()
    }

    /// 序列化加密密钥库（用于 redb 持久化）
    pub fn export_encrypted(&self) -> String {
        let store = crate::read_or_recover(&self.encrypted_store, "Vault.encrypted_store");
        let map: HashMap<&String, &Vec<u8>> = store.iter().collect();
        crate::encoding::base64_encode(&serde_json::to_vec(&map).unwrap_or_default())
    }

    /// 从 redb 加载加密密钥库
    pub fn import_encrypted(&self, data: &str) -> Result<(), String> {
        let bytes = crate::encoding::base64_decode(data).map_err(|e| format!("base64: {e}"))?;
        let map: HashMap<String, Vec<u8>> =
            serde_json::from_slice(&bytes).map_err(|e| format!("反序列化: {e}"))?;
        *crate::write_or_recover(&self.encrypted_store, "Vault.encrypted_store") = map;
        Ok(())
    }

    /// 获取盐值（用于持久化以恢复密钥派生）
    pub fn get_salt(&self) -> Option<[u8; SALT_LEN]> {
        *crate::read_or_recover(&self.salt, "Vault.salt")
    }

    /// 验证主密码是否正确。
    /// 若金库已存在加密条目，则尝试解密第一个条目验证 key；
    /// 若金库为空（首次初始化），则返回 true。
    pub fn verify_password(&self, master_password: &str, salt: &[u8]) -> Result<bool, String> {
        let key = derive_key(master_password.as_bytes(), salt);
        let store = crate::read_or_recover(&self.encrypted_store, "Vault.encrypted_store");
        if let Some((_, encrypted)) = store.iter().next() {
            decrypt(encrypted, &key).map(|_| true).or(Ok(false))
        } else {
            Ok(true)
        }
    }

    /// 是否已初始化
    pub fn is_initialized(&self) -> bool {
        crate::read_or_recover(&self.key, "Vault.key").is_some()
    }
}

impl Default for Vault {
    fn default() -> Self {
        Self::new()
    }
}

/// Drop 时清零所有敏感数据（密钥、缓存中的密码/Token）
impl Drop for Vault {
    fn drop(&mut self) {
        use zeroize::Zeroize;
        // 清零主密钥（毒化时也要擦除）
        {
            let mut guard = crate::write_or_recover(&self.key, "Vault.key");
            if let Some(ref mut k) = *guard {
                k.zeroize();
            }
            *guard = None;
        }
        // 清零缓存中的所有明文凭据
        {
            let mut cache = crate::write_or_recover(&self.cache, "Vault.cache");
            for val in cache.values_mut() {
                val.zeroize();
            }
            cache.clear();
        }
        // 清零加密存储
        {
            let mut store = crate::write_or_recover(&self.encrypted_store, "Vault.encrypted_store");
            for val in store.values_mut() {
                val.zeroize();
            }
            store.clear();
        }
    }
}

// ═══════════════════════════════════════════════════════════
// 全局单例
// ═══════════════════════════════════════════════════════════

use std::sync::LazyLock;
static VAULT: LazyLock<Vault> = LazyLock::new(Vault::new);

pub fn global_vault() -> &'static Vault {
    &VAULT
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

        let encrypted = encrypt(plain, &key).unwrap();
        let decrypted = decrypt(&encrypted, &key).unwrap();
        assert_eq!(decrypted, plain);
    }

    #[test]
    fn test_wrong_key_fails() {
        let key1 = derive_key(b"password1", b"0123456789abcdef");
        let key2 = derive_key(b"password2", b"0123456789abcdef");

        let encrypted = encrypt(b"secret", &key1).unwrap();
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
