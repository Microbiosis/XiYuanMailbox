// keygen.rs — 安全随机数、PBKDF2-SHA256、密钥 ID/指纹生成

use mlua::{Lua, Result as LuaResult, Table, Value};
use rand08::RngCore;
use rand08::rngs::OsRng;
use hmac::{KeyInit, Mac};
use std::time::{SystemTime, UNIX_EPOCH};

const KDF_ITERATIONS: u32 = 100_000;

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

fn random_hex(size: usize) -> String {
    random_bytes(size)
        .iter()
        .map(|b| format!("{:02X}", b))
        .collect()
}

fn hmac_sha256(key: &[u8], data: &[u8]) -> Vec<u8> {
    type HmacSha256 = hmac::Hmac<sha2::Sha256>;
    let mut mac = HmacSha256::new_from_slice(key).expect("HMAC key");
    mac.update(data);
    mac.finalize().into_bytes().to_vec()
}

fn pbkdf2_sha256(password: &[u8], salt: &[u8], iterations: u32, key_len: usize) -> Vec<u8> {
    let mut result = vec![0u8; key_len];
    let mut block = vec![0u8; 32];
    let mut written = 0usize;

    for block_idx in 1u32.. {
        if written >= key_len { break; }
        // U1 = HMAC-SHA256(password, salt || block_idx)
        let mut data = salt.to_vec();
        data.extend_from_slice(&block_idx.to_be_bytes());
        let mut prev = hmac_sha256(password, &data);
        block.copy_from_slice(&prev);
        // U2..Uc
        for _ in 1..iterations {
            prev = hmac_sha256(password, &prev);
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
    if algo.contains("128") {
        16
    } else if algo.contains("192") {
        24
    } else if algo.contains("256") {
        32
    } else {
        32
    }
}

fn default_expiry(opts: &Table) -> i64 {
    let days: Option<i64> = opts.get("expires_days").ok();
    now() + days.unwrap_or(365) * 86400
}

/// ext.crypto.gen_symmetric(algorithm, opts?) → key_info
pub fn gen_symmetric(
    lua: &Lua,
    (algorithm, opts): (Option<String>, Option<Table>),
) -> LuaResult<Value> {
    let algo = algorithm.unwrap_or_else(|| "AES-256".to_string());
    let size = key_size_for_algo(&algo);
    let key = random_bytes(size);
    let opts = opts.unwrap_or_else(|| lua.create_table().unwrap());
    let info = lua.create_table()?;
    info.set("key_id", random_hex(8))?;
    info.set("type", "symmetric")?;
    info.set("algorithm", algo.as_str())?;
    info.set("key", Value::String(lua.create_string(&key)?))?;
    let usage = lua.create_table()?;
    usage.set(1, "encrypt")?;
    usage.set(2, "decrypt")?;
    info.set("usage", usage)?;
    let created = now();
    info.set("created", created)?;
    info.set("expires", default_expiry(&opts))?;
    info.set("fingerprint", random_hex(20))?;
    info.set("status", "active")?;
    Ok(Value::Table(info))
}

/// ext.crypto.gen_keypair(algorithm, opts?) → {pub_info, priv_info}
pub fn gen_keypair(
    lua: &Lua,
    (algorithm, opts): (Option<String>, Option<Table>),
) -> LuaResult<Value> {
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

/// ext.crypto.gen_session(opts?) → key_info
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

/// ext.crypto.derive_key(password, salt?, algorithm?, opts?) → key_info
pub fn derive_key(
    lua: &Lua,
    (password, salt, algorithm, opts): (
        String,
        Option<String>,
        Option<String>,
        Option<Table>,
    ),
) -> LuaResult<Value> {
    let algo = algorithm.unwrap_or_else(|| "AES-256".to_string());
    let key_size = key_size_for_algo(&algo);
    let salt_bytes = match salt {
        Some(ref s) => s.as_bytes().to_vec(),
        None => random_bytes(32),
    };
    let derived = pbkdf2_sha256(password.as_bytes(), &salt_bytes, KDF_ITERATIONS, key_size);
    let opts = opts.unwrap_or_else(|| lua.create_table().unwrap());

    let salt_hex: String = salt_bytes.iter().map(|b| format!("{:02x}", b)).collect();

    let info = lua.create_table()?;
    info.set("key_id", random_hex(8))?;
    info.set("type", "symmetric")?;
    info.set("algorithm", algo.as_str())?;
    info.set("key", Value::String(lua.create_string(&derived)?))?;
    let usage = lua.create_table()?;
    usage.set(1, "encrypt")?;
    usage.set(2, "decrypt")?;
    usage.set(3, "derive")?;
    info.set("usage", usage)?;
    let created = now();
    info.set("created", created)?;
    info.set("expires", default_expiry(&opts))?;
    let meta = lua.create_table()?;
    meta.set("salt", salt_hex.as_str())?;
    meta.set("iterations", KDF_ITERATIONS)?;
    info.set("metadata", meta)?;
    info.set("status", "active")?;
    Ok(Value::Table(info))
}

/// ext.crypto.random_bytes(size?) → hex string
pub fn random_bytes_lua(_lua: &Lua, size: Option<usize>) -> LuaResult<Value> {
    let hex = random_hex(size.unwrap_or(32));
    Ok(Value::String(_lua.create_string(&hex)?))
}
