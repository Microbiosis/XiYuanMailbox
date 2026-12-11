// keystore.rs — 密钥 CRUD、导入导出、AES-256-GCM 加密持久化
// 纯 Rust 密钥管理。

use crate::now;
use aes_gcm::{Aes256Gcm, KeyInit, Nonce, aead::Aead};
use rand::RngCore;
use rand::rngs::OsRng;
use std::collections::HashMap;
use std::fs;

pub fn bytes_to_hex(data: &[u8]) -> String {
    crate::encoding::hex_encode(data)
}

pub fn hex_to_bytes(hex: &str) -> Option<Vec<u8>> {
    crate::encoding::hex_decode(hex).ok()
}

/// 存储密钥（纯 Rust）
pub fn store_key(key_id: &str, info: super::KeyInfo, user_id: Option<&str>) -> Result<(), String> {
    let store = super::get_store();
    let mut s = store.write().map_err(|e| e.to_string())?;
    if s.keys.contains_key(key_id) {
        return Err("key already exists".into());
    }
    let mut owned = info.clone();
    owned.key_id = key_id.to_string();
    owned.status = "active".to_string();
    if let Some(uid) = user_id {
        s.keyring
            .entry(uid.to_string())
            .or_default()
            .push(key_id.to_string());
    }
    s.keys.insert(key_id.to_string(), owned);
    Ok(())
}

/// 获取密钥（纯 Rust）
pub fn get_key(key_id: &str) -> Result<Option<super::KeyInfo>, String> {
    let store = super::get_store();
    let s = store.read().map_err(|e| e.to_string())?;
    if s.locked {
        return Ok(None);
    }
    if s.revoked.contains(key_id) {
        return Err("key revoked".into());
    }
    match s.keys.get(key_id) {
        Some(info) => {
            if info.expires > 0 && now() > info.expires {
                return Err("key expired".into());
            }
            Ok(Some(info.clone()))
        }
        None => Ok(None),
    }
}

/// 删除密钥（纯 Rust）
pub fn delete_key(key_id: &str) -> Result<(), String> {
    let store = super::get_store();
    let mut s = store.write().map_err(|e| e.to_string())?;
    s.keys.remove(key_id);
    s.revoked.remove(key_id);
    for (_uid, ids) in s.keyring.iter_mut() {
        ids.retain(|id| id != key_id);
    }
    Ok(())
}

/// 列出密钥（纯 Rust）
pub fn list_keys(
    filter_type: Option<&str>,
    filter_status: Option<&str>,
) -> Result<Vec<String>, String> {
    let store = super::get_store();
    let s = store.read().map_err(|e| e.to_string())?;
    let mut result = Vec::new();
    for (id, info) in &s.keys {
        if let Some(ft) = filter_type {
            if info.key_type != ft {
                continue;
            }
        }
        if let Some(fs) = filter_status {
            if info.status != fs {
                continue;
            }
        }
        result.push(id.clone());
    }
    Ok(result)
}

/// 轮转密钥（纯 Rust）
pub fn rotate_key(key_id: &str) -> Result<Option<super::KeyInfo>, String> {
    let store = super::get_store();
    let mut s = store.write().map_err(|e| e.to_string())?;
    let old = match s.keys.get(key_id) {
        Some(info) => info.clone(),
        None => return Ok(None),
    };
    if let Some(info) = s.keys.get_mut(key_id) {
        info.status = "expired".to_string();
    }
    let mut ni = old;
    ni.key_id = format!("{:016X}", OsRng.next_u64());
    ni.created = now();
    ni.expires = now() + 365 * 86400;
    ni.fingerprint = format!("{:040X}", OsRng.next_u64());
    ni.status = "active".to_string();
    let result = ni.clone();
    s.keys.insert(ni.key_id.clone(), ni);
    Ok(Some(result))
}

/// 撤销密钥（纯 Rust）
pub fn revoke_key(key_id: &str) -> Result<(), String> {
    let store = super::get_store();
    let mut s = store.write().map_err(|e| e.to_string())?;
    if let Some(info) = s.keys.get_mut(key_id) {
        info.status = "revoked".to_string();
    }
    s.revoked.insert(key_id.to_string());
    Ok(())
}

/// 锁定密钥库（纯 Rust）
pub fn lock_store() -> Result<(), String> {
    let store = super::get_store();
    let mut s = store.write().map_err(|e| e.to_string())?;
    s.locked = true;
    s.master_key = None;
    s.salt = [0u8; 32];
    Ok(())
}

/// 解锁密钥库 — PBKDF2-HMAC-SHA256 密钥派生（600K 轮迭代 + 随机盐）
///
/// 盐值优先从已有 store 中读取（load_store 后设置），
/// 首次解锁（无盐）时由 save_store 生成。
pub fn unlock_store(password: &str) -> Result<(), String> {
    use pbkdf2::pbkdf2_hmac;
    use sha2::Sha256;

    const PBKDF2_ITERATIONS: u32 = 600_000;

    let store = super::get_store();
    let s = store.read().map_err(|e| e.to_string())?;
    let salt = s.salt;
    drop(s);

    let mut key = [0u8; 32];
    pbkdf2_hmac::<Sha256>(password.as_bytes(), &salt, PBKDF2_ITERATIONS, &mut key);

    let mut s = store.write().map_err(|e| e.to_string())?;
    s.master_key = Some(key);
    s.locked = false;
    Ok(())
}

/// 保存密钥库到文件（AES-256-GCM 加密，纯 Rust）
pub fn save_store(path: &str) -> Result<(), String> {
    let store = super::get_store();
    let mut s = store.write().map_err(|e| e.to_string())?;
    if s.locked {
        return Err("store locked".into());
    }
    let master_key = match s.master_key {
        Some(ref k) => *k,
        None => return Err("not unlocked".into()),
    };

    // 生成随机盐值（PBKDF2 密钥派生用）并存入 KeyStore
    let mut salt = [0u8; 32];
    OsRng.fill_bytes(&mut salt);
    s.salt = salt;

    // 构建 JSON（先释放不可变借用再写入）
    let mut map = serde_json::Map::new();
    for (id, info) in s.keys.iter() {
        let mut entry = serde_json::Map::new();
        entry.insert(
            "key_id".into(),
            serde_json::Value::String(info.key_id.clone()),
        );
        entry.insert(
            "type".into(),
            serde_json::Value::String(info.key_type.clone()),
        );
        entry.insert(
            "algorithm".into(),
            serde_json::Value::String(info.algorithm.clone()),
        );
        if let Some(ref k) = info.key {
            entry.insert("key_hex".into(), serde_json::Value::String(bytes_to_hex(k)));
        }
        entry.insert(
            "created".into(),
            serde_json::Value::Number(info.created.into()),
        );
        entry.insert(
            "expires".into(),
            serde_json::Value::Number(info.expires.into()),
        );
        entry.insert(
            "status".into(),
            serde_json::Value::String(info.status.clone()),
        );
        map.insert(id.clone(), serde_json::Value::Object(entry));
    }
    let keys_json = serde_json::Value::Object(map).to_string();

    // 释放读锁后再加密写入
    drop(s);

    let cipher = Aes256Gcm::new_from_slice(&master_key).map_err(|e| format!("cipher: {e}"))?;
    let mut nonce_bytes = [0u8; 12];
    OsRng.fill_bytes(&mut nonce_bytes);
    let nonce = &Nonce::from(nonce_bytes);
    let ciphertext = cipher
        .encrypt(nonce, keys_json.as_bytes())
        .map_err(|e| format!("encrypt: {e}"))?;

    let mut file_data = Vec::new();
    file_data.extend_from_slice(&salt);
    file_data.extend_from_slice(&nonce_bytes);
    file_data.extend_from_slice(&ciphertext);
    fs::write(path, &file_data).map_err(|e| format!("write: {e}"))?;
    Ok(())
}

/// 从文件加载密钥库（AES-256-GCM 解密，纯 Rust）
///
/// 调用前须先调用 unlock_store 以派生 master_key。
/// 此函数从文件头读取盐值存入 KeyStore（save_store 同步写入）。
pub fn load_store(path: &str) -> Result<(), String> {
    let store = super::get_store();
    let mut s = store.write().map_err(|e| e.to_string())?;
    let master_key = match s.master_key {
        Some(ref k) => *k,
        None => return Err("not unlocked".into()),
    };

    let file_data = fs::read(path).map_err(|e| format!("read: {e}"))?;
    if file_data.len() < 44 {
        return Err("invalid file".into());
    }
    let (salt_bytes, rest) = file_data.split_at(32);
    let (nonce_bytes, ciphertext) = rest.split_at(12);

    // 存入盐值（供后续 unlock_store 使用）
    let mut stored_salt = [0u8; 32];
    stored_salt.copy_from_slice(salt_bytes);
    s.salt = stored_salt;

    let cipher = Aes256Gcm::new_from_slice(&master_key).map_err(|e| format!("cipher: {e}"))?;
    let nonce = Nonce::try_from(nonce_bytes).map_err(|_| "nonce 长度错误".to_string())?;
    let plaintext = cipher
        .decrypt(&nonce, ciphertext)
        .map_err(|e| format!("decrypt: {e}"))?;
    let json_str = String::from_utf8_lossy(&plaintext);
    let parsed: serde_json::Value =
        serde_json::from_str(&json_str).map_err(|e| format!("json: {e}"))?;

    if let serde_json::Value::Object(map) = parsed {
        for (id, val) in &map {
            if let serde_json::Value::Object(entry) = val {
                let info = super::KeyInfo {
                    key_id: entry
                        .get("key_id")
                        .and_then(|v| v.as_str())
                        .unwrap_or(id)
                        .to_string(),
                    key_type: entry
                        .get("type")
                        .and_then(|v| v.as_str())
                        .unwrap_or("symmetric")
                        .to_string(),
                    algorithm: entry
                        .get("algorithm")
                        .and_then(|v| v.as_str())
                        .unwrap_or("AES-256")
                        .to_string(),
                    key: entry
                        .get("key_hex")
                        .and_then(|v| v.as_str())
                        .and_then(hex_to_bytes),
                    usage: vec!["encrypt".to_string(), "decrypt".to_string()],
                    created: entry.get("created").and_then(|v| v.as_i64()).unwrap_or(0),
                    expires: entry.get("expires").and_then(|v| v.as_i64()).unwrap_or(0),
                    metadata: HashMap::new(),
                    fingerprint: String::new(),
                    status: entry
                        .get("status")
                        .and_then(|v| v.as_str())
                        .unwrap_or("active")
                        .to_string(),
                };
                s.keys.insert(info.key_id.clone(), info);
            }
        }
    }
    Ok(())
}

/// 检查密钥库是否锁定（纯 Rust）
pub fn is_locked() -> bool {
    let store = super::get_store();
    store.read().map(|s| s.locked).unwrap_or(true)
}
