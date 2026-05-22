// keystore.rs — 密钥 CRUD、导入导出、AES-256-GCM 加密持久化

use aes_gcm::{aead::Aead, Aes256Gcm, KeyInit, Nonce};
use mlua::{Lua, Result as LuaResult, Table, Value};
use rand08::RngCore;
use rand08::rngs::OsRng;
use std::collections::HashMap;
use std::fs;
use std::time::{SystemTime, UNIX_EPOCH};

fn now() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as i64
}

fn random_bytes(size: usize) -> Vec<u8> {
    let mut buf = vec![0u8; size];
    OsRng.fill_bytes(&mut buf);
    buf
}

fn bytes_to_hex(data: &[u8]) -> String {
    data.iter().map(|b| format!("{:02x}", b)).collect()
}

fn hex_to_bytes(hex: &str) -> Option<Vec<u8>> {
    (0..hex.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(&hex[i..i + 2], 16).ok())
        .collect()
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
        key_type: tbl
            .get("type")
            .unwrap_or_else(|_| "symmetric".to_string()),
        algorithm: tbl
            .get("algorithm")
            .unwrap_or_else(|_| "AES-256".to_string()),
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
                    match s {
                        Some(s) => v.push(s),
                        None => break,
                    }
                }
                v
            })
            .unwrap_or_default()
        },
        created: tbl.get("created").unwrap_or_else(|_| now()),
        expires: tbl
            .get("expires")
            .unwrap_or_else(|_| now() + 365 * 86400),
        metadata: {
            let m: Option<Table> = tbl.get("metadata").ok();
            m.map(|mt| {
                let mut hm = HashMap::new();
                for pair in mt.pairs::<String, String>() {
                    if let Ok((k, v)) = pair {
                        hm.insert(k, v);
                    }
                }
                hm
            })
            .unwrap_or_default()
        },
        fingerprint: tbl.get("fingerprint").unwrap_or_default(),
        status: tbl
            .get("status")
            .unwrap_or_else(|_| "active".to_string()),
    })
}

/// ext.crypto.store(key_id, key_info, user_id?)
pub fn store_key(
    _lua: &Lua,
    (key_id, info_tbl, user_id): (String, Table, Option<String>),
) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if s.keys.contains_key(&key_id) {
        return Ok(Value::String(
            _lua.create_string("ERR: key already exists")?,
        ));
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

/// ext.crypto.get(key_id) → key_info | nil/err
pub fn get_key(lua: &Lua, key_id: String) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    if s.locked {
        return Ok(Value::Nil);
    }
    if s.revoked.contains(&key_id) {
        return Ok(Value::String(
            lua.create_string("ERR: key revoked")?,
        ));
    }
    match s.keys.get(&key_id) {
        Some(info) => {
            if info.expires > 0 && now() > info.expires {
                return Ok(Value::String(
                    lua.create_string("ERR: key expired")?,
                ));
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
                if info.key_type != *ft {
                    continue;
                }
            }
            let fstatus: Option<String> = f.get("status").ok();
            if let Some(ref fs) = fstatus {
                if info.status != *fs {
                    continue;
                }
            }
        }
        tbl.set(i, id.as_str())?;
        i += 1;
    }
    Ok(Value::Table(tbl))
}

/// ext.crypto.rotate(key_id) → new_key_info
pub fn rotate_key(lua: &Lua, key_id: String) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    let old = match s.keys.get(&key_id) {
        Some(info) => info.clone(),
        None => return Ok(Value::Nil),
    };
    if let Some(info) = s.keys.get_mut(&key_id) {
        info.status = "expired".to_string();
    }
    let mut ni = old;
    ni.key_id = format!("{:016X}", OsRng.next_u64());
    ni.created = now();
    ni.expires = now() + 365 * 86400;
    ni.fingerprint = format!("{:040X}", OsRng.next_u64());
    ni.status = "active".to_string();

    let new_id = ni.key_id.clone();
    let result = encode_key_info(lua, &ni)?;
    s.keys.insert(new_id, ni);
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

/// ext.crypto.import(data, format?, opts?) → key_info
pub fn import_key(
    lua: &Lua,
    (data, format, _opts): (String, Option<String>, Option<Table>),
) -> LuaResult<Value> {
    let fmt = format.unwrap_or_else(|| "json".to_string());
    match fmt.as_str() {
        "json" => {
            if let Ok(json_val) = lua.load(&format!("return {}", data)).eval::<Value>() {
                if let Value::Table(ref t) = json_val {
                    let info = parse_key_info(t)?;
                    let result = encode_key_info(lua, &info)?;
                    let store = super::get_store();
                    store
                        .write()
                        .unwrap()
                        .keys
                        .insert(info.key_id.clone(), info);
                    return Ok(Value::Table(result));
                }
            }
            Ok(Value::Nil)
        }
        "raw" => {
            let info = super::KeyInfo {
                key_id: format!("{:016X}", OsRng.next_u64()),
                key_type: "symmetric".to_string(),
                algorithm: "AES-256".to_string(),
                key: Some(data.into_bytes()),
                usage: vec!["encrypt".to_string()],
                created: now(),
                expires: now() + 365 * 86400,
                metadata: HashMap::new(),
                fingerprint: format!("{:040X}", OsRng.next_u64()),
                status: "active".to_string(),
            };
            let result = encode_key_info(lua, &info)?;
            let store = super::get_store();
            store
                .write()
                .unwrap()
                .keys
                .insert(info.key_id.clone(), info);
            Ok(Value::Table(result))
        }
        _ => Ok(Value::Nil),
    }
}

/// ext.crypto.export(key_id, format?) → data
pub fn export_key(lua: &Lua, (key_id, format): (String, Option<String>)) -> LuaResult<Value> {
    let fmt = format.unwrap_or_else(|| "json".to_string());
    let store = super::get_store();
    let s = store.read().unwrap();
    match s.keys.get(&key_id) {
        Some(info) => match fmt.as_str() {
            "json" => {
                let tbl = encode_key_info(lua, info)?;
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
        return Ok(Value::String(
            lua.create_string("ERR: store locked")?,
        ));
    }
    let master_key = match s.master_key {
        Some(ref k) => *k,
        None => {
            return Ok(Value::String(
                lua.create_string("ERR: not unlocked")?,
            ))
        }
    };

    // 序列化密钥库（key 用 hex 编码）
    let mut map = serde_json::Map::new();
    for (id, info) in s.keys.iter() {
        let mut entry = serde_json::Map::new();
        entry.insert(
            "key_id".to_string(),
            serde_json::Value::String(info.key_id.clone()),
        );
        entry.insert(
            "type".to_string(),
            serde_json::Value::String(info.key_type.clone()),
        );
        entry.insert(
            "algorithm".to_string(),
            serde_json::Value::String(info.algorithm.clone()),
        );
        if let Some(ref k) = info.key {
            entry.insert(
                "key_hex".to_string(),
                serde_json::Value::String(bytes_to_hex(k)),
            );
        }
        entry.insert(
            "created".to_string(),
            serde_json::Value::Number(info.created.into()),
        );
        entry.insert(
            "expires".to_string(),
            serde_json::Value::Number(info.expires.into()),
        );
        entry.insert(
            "status".to_string(),
            serde_json::Value::String(info.status.clone()),
        );
        map.insert(id.clone(), serde_json::Value::Object(entry));
    }
    let keys_json = serde_json::Value::Object(map).to_string();

    // AES-256-GCM 加密
    let cipher = Aes256Gcm::new_from_slice(&master_key)
        .map_err(|e| mlua::Error::external(format!("cipher: {e}")))?;
    let mut nonce_bytes = [0u8; 12];
    OsRng.fill_bytes(&mut nonce_bytes);
    let nonce = Nonce::from_slice(&nonce_bytes);
    let ciphertext = cipher
        .encrypt(nonce, keys_json.as_bytes())
        .map_err(|e| mlua::Error::external(format!("encrypt: {e}")))?;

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
        Some(ref k) => *k,
        None => {
            return Ok(Value::String(
                lua.create_string("ERR: not unlocked")?,
            ))
        }
    };

    let file_data =
        fs::read(&path).map_err(|e| mlua::Error::external(format!("read: {e}")))?;
    if file_data.len() < 44 {
        return Ok(Value::String(
            lua.create_string("ERR: invalid file")?,
        ));
    }
    let (_salt, rest) = file_data.split_at(32);
    let (nonce_bytes, ciphertext) = rest.split_at(12);

    let cipher = Aes256Gcm::new_from_slice(&master_key)
        .map_err(|e| mlua::Error::external(format!("cipher: {e}")))?;
    let nonce = Nonce::from_slice(nonce_bytes);
    let plaintext = cipher
        .decrypt(nonce, ciphertext)
        .map_err(|e| mlua::Error::external(format!("decrypt: {e}")))?;
    let json_str = String::from_utf8_lossy(&plaintext);
    let parsed: serde_json::Value =
        serde_json::from_str(&json_str).map_err(|e| mlua::Error::external(format!("json: {e}")))?;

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
                        .and_then(|h| hex_to_bytes(h)),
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

    Ok(Value::Boolean(true))
}

/// ext.crypto.is_locked() → bool
pub fn is_locked(_lua: &Lua, _: ()) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    Ok(Value::Boolean(s.locked))
}
