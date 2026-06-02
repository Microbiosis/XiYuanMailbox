// keystore.rs — 密钥 CRUD、导入导出、AES-256-GCM 加密持久化
// 纯 Rust 密钥管理。

use crate::{now, random_bytes};
use aes_gcm::{Aes256Gcm, KeyInit, Nonce, aead::Aead};
use rand08::RngCore;
use rand08::rngs::OsRng;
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
    Ok(())
}

/// 解锁密钥库（纯 Rust）
pub fn unlock_store(password: &str) -> Result<(), String> {
    use sha2::Digest;
    let mut hasher = sha2::Sha256::new();
    hasher.update(password.as_bytes());
    let hash = hasher.finalize();
    let mut key = [0u8; 32];
    key.copy_from_slice(&hash);
    let store = super::get_store();
    let mut s = store.write().map_err(|e| e.to_string())?;
    s.master_key = Some(key);
    s.locked = false;
    Ok(())
}

/// 保存密钥库到文件（AES-256-GCM 加密，纯 Rust）
pub fn save_store(path: &str) -> Result<(), String> {
    let store = super::get_store();
    let s = store.read().map_err(|e| e.to_string())?;
    if s.locked {
        return Err("store locked".into());
    }
    let master_key = match s.master_key {
        Some(ref k) => *k,
        None => return Err("not unlocked".into()),
    };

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

    let cipher = Aes256Gcm::new_from_slice(&master_key).map_err(|e| format!("cipher: {e}"))?;
    let mut nonce_bytes = [0u8; 12];
    OsRng.fill_bytes(&mut nonce_bytes);
    let nonce = Nonce::from_slice(&nonce_bytes);
    let ciphertext = cipher
        .encrypt(nonce, keys_json.as_bytes())
        .map_err(|e| format!("encrypt: {e}"))?;

    let salt = random_bytes(32);
    let mut file_data = Vec::new();
    file_data.extend_from_slice(&salt);
    file_data.extend_from_slice(&nonce_bytes);
    file_data.extend_from_slice(&ciphertext);
    fs::write(path, &file_data).map_err(|e| format!("write: {e}"))?;
    Ok(())
}

/// 从文件加载密钥库（AES-256-GCM 解密，纯 Rust）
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
    let (_salt, rest) = file_data.split_at(32);
    let (nonce_bytes, ciphertext) = rest.split_at(12);

    let cipher = Aes256Gcm::new_from_slice(&master_key).map_err(|e| format!("cipher: {e}"))?;
    let nonce = Nonce::from_slice(nonce_bytes);
    let plaintext = cipher
        .decrypt(nonce, ciphertext)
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
