// keygen.rs — 安全随机数、PBKDF2-SHA256、密钥 ID/指纹生成
// 纯 Rust 密钥生成。

use crate::{now, random_bytes};
use hmac::{KeyInit, Mac};

const KDF_ITERATIONS: u32 = 100_000;

pub fn random_hex(size: usize) -> String {
    crate::encoding::hex_encode_upper(&random_bytes(size))
}

pub fn hmac_sha256(key: &[u8], data: &[u8]) -> Vec<u8> {
    type HmacSha256 = hmac::Hmac<sha2::Sha256>;
    let mut mac = HmacSha256::new_from_slice(key).expect("HMAC key");
    mac.update(data);
    mac.finalize().into_bytes().to_vec()
}

pub fn pbkdf2_sha256(password: &[u8], salt: &[u8], iterations: u32, key_len: usize) -> Vec<u8> {
    let mut result = vec![0u8; key_len];
    let mut block = [0u8; 32];
    let mut written = 0usize;

    for block_idx in 1u32.. {
        if written >= key_len {
            break;
        }
        let mut data = salt.to_vec();
        data.extend_from_slice(&block_idx.to_be_bytes());
        let mut prev = hmac_sha256(password, &data);
        block.copy_from_slice(&prev);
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

pub fn key_size_for_algo(algo: &str) -> usize {
    if algo.contains("128") {
        16
    } else if algo.contains("192") {
        24
    } else {
        32
    }
}

/// 生成对称密钥信息（纯 Rust）
pub fn gen_symmetric(algorithm: Option<&str>, expires_days: Option<i64>) -> super::KeyInfo {
    let algo = algorithm.unwrap_or("AES-256");
    let size = key_size_for_algo(algo);
    let key = random_bytes(size);
    let created = now();
    super::KeyInfo {
        key_id: random_hex(8),
        key_type: "symmetric".to_string(),
        algorithm: algo.to_string(),
        key: Some(key),
        usage: vec!["encrypt".to_string(), "decrypt".to_string()],
        created,
        expires: created + expires_days.unwrap_or(365) * 86400,
        metadata: std::collections::HashMap::new(),
        fingerprint: random_hex(20),
        status: "active".to_string(),
    }
}

/// 生成密钥对信息（纯 Rust）
pub fn gen_keypair(
    algorithm: Option<&str>,
    expires_days: Option<i64>,
) -> (super::KeyInfo, super::KeyInfo) {
    let algo = algorithm.unwrap_or("RSA-2048");
    let bits: usize = if algo.contains("4096") { 4096 } else { 2048 };
    let created = now();
    let expiry = created + expires_days.unwrap_or(365) * 86400;
    let algo_str = format!("RSA-{bits}");

    let pub_key = super::KeyInfo {
        key_id: random_hex(8),
        key_type: "asymmetric".to_string(),
        algorithm: algo_str.clone(),
        key: None,
        usage: vec!["encrypt".to_string(), "verify".to_string()],
        created,
        expires: expiry,
        metadata: std::collections::HashMap::new(),
        fingerprint: random_hex(20),
        status: "active".to_string(),
    };

    let priv_key = super::KeyInfo {
        key_id: random_hex(8),
        key_type: "asymmetric".to_string(),
        algorithm: algo_str,
        key: None,
        usage: vec!["decrypt".to_string(), "sign".to_string()],
        created,
        expires: expiry,
        metadata: std::collections::HashMap::new(),
        fingerprint: random_hex(20),
        status: "active".to_string(),
    };

    (pub_key, priv_key)
}

/// 生成会话密钥（纯 Rust）
pub fn gen_session(ttl: Option<i64>) -> super::KeyInfo {
    let key = random_bytes(32);
    let created = now();
    super::KeyInfo {
        key_id: random_hex(8),
        key_type: "session".to_string(),
        algorithm: "AES-256".to_string(),
        key: Some(key),
        usage: vec!["encrypt".to_string(), "decrypt".to_string()],
        created,
        expires: created + ttl.unwrap_or(3600),
        metadata: std::collections::HashMap::new(),
        fingerprint: String::new(),
        status: "active".to_string(),
    }
}

/// 从密码派生密钥（纯 Rust）
pub fn derive_key(
    password: &str,
    salt: Option<&str>,
    algorithm: Option<&str>,
    expires_days: Option<i64>,
) -> super::KeyInfo {
    let algo = algorithm.unwrap_or("AES-256");
    let key_size = key_size_for_algo(algo);
    let salt_bytes = match salt {
        Some(s) => s.as_bytes().to_vec(),
        None => random_bytes(32),
    };
    let derived = pbkdf2_sha256(password.as_bytes(), &salt_bytes, KDF_ITERATIONS, key_size);
    let created = now();
    let salt_hex: String = salt_bytes.iter().map(|b| format!("{:02x}", b)).collect();

    let mut metadata = std::collections::HashMap::new();
    metadata.insert("salt".to_string(), salt_hex);
    metadata.insert("iterations".to_string(), KDF_ITERATIONS.to_string());

    super::KeyInfo {
        key_id: random_hex(8),
        key_type: "symmetric".to_string(),
        algorithm: algo.to_string(),
        key: Some(derived),
        usage: vec![
            "encrypt".to_string(),
            "decrypt".to_string(),
            "derive".to_string(),
        ],
        created,
        expires: created + expires_days.unwrap_or(365) * 86400,
        metadata,
        fingerprint: String::new(),
        status: "active".to_string(),
    }
}
