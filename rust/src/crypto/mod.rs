// crypto/mod.rs — 密钥管理模块组入口
// 密钥管理：rand/sha2/hmac 密钥派生 + aes-gcm 密钥库加密
// 纯 Rust 数据结构和子模块。

pub mod cryptoutils;
pub mod keygen;
pub mod keystore;

use std::collections::{HashMap, HashSet};
use std::sync::{OnceLock, RwLock};

#[derive(Clone)]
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

impl Drop for KeyInfo {
    fn drop(&mut self) {
        use zeroize::Zeroize;
        if let Some(ref mut k) = self.key {
            k.zeroize();
        }
        self.key_id.zeroize();
        self.fingerprint.zeroize();
    }
}

pub struct KeyStore {
    pub keys: HashMap<String, KeyInfo>,
    pub keyring: HashMap<String, Vec<String>>,
    pub revoked: HashSet<String>,
    pub locked: bool,
    pub master_key: Option<[u8; 32]>,
    /// PBKDF2 盐值（派生主密钥时使用，保存/加载时同步到文件头）
    pub salt: [u8; 32],
}

impl Drop for KeyStore {
    fn drop(&mut self) {
        use zeroize::Zeroize;
        if let Some(ref mut k) = self.master_key {
            k.zeroize();
        }
        self.salt.zeroize();
    }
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
            salt: [0u8; 32],
        })
    })
}
