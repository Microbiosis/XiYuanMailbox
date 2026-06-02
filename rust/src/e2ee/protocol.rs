// protocol.rs — PGP/MIME 加密协议
//
// 用 PgpEngine 替换不安全的 XOR 流密码。
// 邮件加解密、密钥查找、密码短语管理。

use crate::pgp::PgpEngine;
use pgp::composed::Deserializable;
use pgp::types::KeyDetails;
use std::sync::OnceLock;

/// 全局 PgpEngine 单例
static PGP: OnceLock<PgpEngine> = OnceLock::new();

pub fn pgp_engine() -> &'static PgpEngine {
    PGP.get_or_init(PgpEngine::new)
}

/// 检测文本是否为 PGP 加密消息
pub fn is_pgp_encrypted(body: &str) -> bool {
    body.contains("-----BEGIN PGP MESSAGE-----")
}

/// 检测文本是否为 PGP 签名消息
pub fn is_pgp_signed(body: &str) -> bool {
    body.contains("-----BEGIN PGP SIGNED MESSAGE-----")
}

/// 加密邮件正文（使用收件人公钥加密 + 发件人私钥签名）
pub fn encrypt_mail_body(
    plaintext: &str,
    recipient_pubkey_armored: &str,
    sender_passphrase: &str,
) -> Result<String, String> {
    let engine = pgp_engine();
    let encrypted = engine.encrypt(plaintext, recipient_pubkey_armored)?;
    // 签名失败不阻塞加密（私钥可能未加载）
    let signed = engine
        .sign(&encrypted, sender_passphrase)
        .unwrap_or(encrypted);
    Ok(signed)
}

/// 解密邮件正文（使用自己私钥解密）
pub fn decrypt_mail_body(ciphertext: &str, passphrase: &str) -> Result<String, String> {
    let engine = pgp_engine();
    engine.decrypt(ciphertext, passphrase)
}

/// 从收件人邮箱地址查找公钥
pub fn find_recipient_pubkey(recipient_email: &str) -> Option<String> {
    let store = super::get_store();
    let guard = store.read().ok()?;
    for (fp, meta) in &guard.key_meta {
        if meta.key_type == "public" && meta.user_id.contains(recipient_email) {
            let vault_key = format!("pgp:pub:{fp}");
            if let Ok(armored) = crate::vault::global_vault().get(&vault_key) {
                return Some(armored);
            }
        }
    }
    None
}

/// 获取当前活跃私钥的密码短语
pub fn get_active_passphrase() -> Result<String, String> {
    let store = super::get_store();
    let guard = store.read().map_err(|e| e.to_string())?;
    let fp = guard
        .active_secret_fingerprint
        .as_ref()
        .ok_or("未设置活跃私钥")?;
    let vault_key = format!("pgp:passphrase:{fp}");
    crate::vault::global_vault().get(&vault_key)
}

/// 从 PGP 公钥 armored 文本提取指纹
pub fn extract_fingerprint(armored: &str) -> Result<String, String> {
    let (key, _) = pgp::composed::SignedPublicKey::from_string(armored)
        .map_err(|e| format!("解析公钥失败: {e}"))?;
    Ok(key
        .fingerprint()
        .as_bytes()
        .iter()
        .map(|b| format!("{:02X}", b))
        .collect())
}

/// 从 PGP 私钥 armored 文本提取指纹
pub fn extract_secret_fingerprint(armored: &str) -> Result<String, String> {
    let (key, _) = pgp::composed::SignedSecretKey::from_string(armored)
        .map_err(|e| format!("解析私钥失败: {e}"))?;
    Ok(key
        .fingerprint()
        .as_bytes()
        .iter()
        .map(|b| format!("{:02X}", b))
        .collect())
}
