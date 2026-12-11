// api/e2ee.rs — E2EE 密钥管理与邮件加解密 API (Flutter → Rust)
//
// 调用路径:
//   Flutter → FRB → api/e2ee.rs → pgp.rs PgpEngine + vault.rs + e2ee/protocol.rs

use serde::{Deserialize, Serialize};

use crate::e2ee::protocol;
use pgp::composed::Deserializable;
use pgp::types::KeyDetails;

/// 密钥信息（FRB 传输对象）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct E2EEKeyInfo {
    pub fingerprint: String,
    pub user_id: String,
    pub algorithm: String,
    pub key_type: String,
    pub created_at: i64,
    pub expires_at: i64,
    pub is_active: bool,
}

/// E2EE 操作结果
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct E2EEOperationResult {
    pub success: bool,
    pub message: Option<String>,
    pub data: Option<String>,
}

fn ensure_vault() -> anyhow::Result<&'static crate::vault::Vault> {
    let vault = crate::vault::global_vault();
    if !vault.is_initialized() {
        return Err(anyhow::anyhow!("Vault 未初始化，请先设置主密码"));
    }
    Ok(vault)
}

fn now_ts() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as i64
}

/// 生成 PGP 密钥对（RSA-4096）
pub fn api_e2ee_generate_keypair(
    user_id: String,
    passphrase: String,
) -> anyhow::Result<E2EEKeyInfo> {
    let engine = protocol::pgp_engine();

    // 1. 生成密钥对
    let armored = engine
        .generate_key(&user_id, &passphrase)
        .map_err(|e| anyhow::anyhow!("密钥生成失败: {e}"))?;

    // 2. 提取指纹
    let fp_secret =
        protocol::extract_secret_fingerprint(&armored).map_err(|e| anyhow::anyhow!("{e}"))?;

    // 3. 公钥 armored 与私钥相同格式存储（PGP 标准：私钥包含公钥材料）
    let pub_armored = armored.clone();

    // 4. 存入 Vault
    let vault = ensure_vault()?;
    vault
        .store(&format!("pgp:priv:{fp_secret}"), &armored)
        .map_err(|e| anyhow::anyhow!("存储私钥失败: {e}"))?;
    vault
        .store(&format!("pgp:pub:{fp_secret}"), &pub_armored)
        .map_err(|e| anyhow::anyhow!("存储公钥失败: {e}"))?;
    vault
        .store(&format!("pgp:passphrase:{fp_secret}"), &passphrase)
        .map_err(|e| anyhow::anyhow!("存储密码短语失败: {e}"))?;

    // 5. 写入 E2EEState
    let ts = now_ts();
    let meta = crate::e2ee::PgpKeyMeta {
        fingerprint: fp_secret.clone(),
        user_id: user_id.clone(),
        algorithm: "RSA-4096".to_string(),
        key_type: "private".to_string(),
        created_at: ts,
        expires_at: 0,
    };
    let pub_meta = crate::e2ee::PgpKeyMeta {
        fingerprint: fp_secret.clone(),
        user_id: user_id.clone(),
        algorithm: "RSA-4096".to_string(),
        key_type: "public".to_string(),
        created_at: ts,
        expires_at: 0,
    };
    {
        let mut store = crate::write_or_recover(crate::e2ee::get_store(), "E2eeStore");
        store.key_meta.insert(fp_secret.clone(), meta.clone());
        store.key_meta.insert(format!("{fp_secret}:pub"), pub_meta);
        store.active_secret_fingerprint = Some(fp_secret.clone());
    }

    // 6. 加载到 PgpEngine
    let _ = engine.load_secret_key(&armored, &passphrase);
    let _ = engine.load_public_key(&pub_armored);

    // 7. 发布事件
    crate::event_bus::publish(crate::event_bus::Event::KeyGenerated {
        fingerprint: fp_secret.clone(),
        user_id: user_id.clone(),
    });

    Ok(E2EEKeyInfo {
        fingerprint: fp_secret,
        user_id,
        algorithm: "RSA-4096".to_string(),
        key_type: "private".to_string(),
        created_at: ts,
        expires_at: 0,
        is_active: true,
    })
}

/// 导出公钥（armored 文本）
pub fn api_e2ee_export_public_key(fingerprint: String) -> anyhow::Result<String> {
    let vault = ensure_vault()?;
    vault
        .get(&format!("pgp:pub:{fingerprint}"))
        .map_err(|e| anyhow::anyhow!("读取公钥失败: {e}"))
}

/// 导入公钥（armored 文本）
pub fn api_e2ee_import_public_key(armored_key: String) -> anyhow::Result<E2EEKeyInfo> {
    let engine = protocol::pgp_engine();

    // 1. 解析并加载公钥
    engine
        .load_public_key(&armored_key)
        .map_err(|e| anyhow::anyhow!("公钥解析失败: {e}"))?;

    // 2. 提取信息
    let (pub_key, _) = pgp::composed::SignedPublicKey::from_string(&armored_key)
        .map_err(|e| anyhow::anyhow!("解析公钥失败: {e}"))?;
    let fingerprint: String = pub_key
        .fingerprint()
        .as_bytes()
        .iter()
        .map(|b| format!("{:02X}", b))
        .collect();
    let user_id = pub_key
        .details
        .users
        .first()
        .map(|u| String::from_utf8_lossy(u.id.id()).to_string())
        .unwrap_or_else(|| "unknown".to_string());

    // 3. 存入 Vault
    let vault = ensure_vault()?;
    vault
        .store(&format!("pgp:pub:{fingerprint}"), &armored_key)
        .map_err(|e| anyhow::anyhow!("存储公钥失败: {e}"))?;

    // 4. 写入 E2EEState
    let ts = now_ts();
    let meta = crate::e2ee::PgpKeyMeta {
        fingerprint: fingerprint.clone(),
        user_id: user_id.clone(),
        algorithm: "RSA-4096".to_string(),
        key_type: "public".to_string(),
        created_at: ts,
        expires_at: 0,
    };
    {
        let mut store = crate::write_or_recover(crate::e2ee::get_store(), "E2eeStore");
        store.key_meta.insert(format!("{fingerprint}:pub"), meta);
    }

    // 5. 发布事件
    crate::event_bus::publish(crate::event_bus::Event::KeyImported {
        fingerprint: fingerprint.clone(),
        user_id: user_id.clone(),
    });

    Ok(E2EEKeyInfo {
        fingerprint,
        user_id,
        algorithm: "RSA-4096".to_string(),
        key_type: "public".to_string(),
        created_at: ts,
        expires_at: 0,
        is_active: false,
    })
}

/// 加载私钥到 PgpEngine
pub fn api_e2ee_load_private_key(
    fingerprint: String,
    passphrase: String,
) -> anyhow::Result<E2EEOperationResult> {
    let vault = ensure_vault()?;
    let armored = vault
        .get(&format!("pgp:priv:{fingerprint}"))
        .map_err(|e| anyhow::anyhow!("读取私钥失败: {e}"))?;

    let engine = protocol::pgp_engine();
    engine
        .load_secret_key(&armored, &passphrase)
        .map_err(|e| anyhow::anyhow!("加载私钥失败: {e}"))?;

    // 更新活跃私钥
    {
        let mut store = crate::write_or_recover(crate::e2ee::get_store(), "E2eeStore");
        store.active_secret_fingerprint = Some(fingerprint);
    }

    Ok(E2EEOperationResult {
        success: true,
        message: Some("私钥已加载".to_string()),
        data: None,
    })
}

/// 列出所有已知密钥
pub fn api_e2ee_list_keys() -> anyhow::Result<Vec<E2EEKeyInfo>> {
    let store = crate::read_or_recover(crate::e2ee::get_store(), "E2eeStore");
    let active_fp = store.active_secret_fingerprint.clone();
    Ok(store
        .key_meta
        .values()
        .map(|m| E2EEKeyInfo {
            fingerprint: m.fingerprint.clone(),
            user_id: m.user_id.clone(),
            algorithm: m.algorithm.clone(),
            key_type: m.key_type.clone(),
            created_at: m.created_at,
            expires_at: m.expires_at,
            is_active: m.key_type == "private" && active_fp.as_ref() == Some(&m.fingerprint),
        })
        .collect())
}

/// 删除密钥
pub fn api_e2ee_delete_key(fingerprint: String) -> anyhow::Result<E2EEOperationResult> {
    let vault = ensure_vault()?;
    vault.delete(&format!("pgp:priv:{fingerprint}"));
    vault.delete(&format!("pgp:pub:{fingerprint}"));
    vault.delete(&format!("pgp:passphrase:{fingerprint}"));

    let mut store = crate::write_or_recover(crate::e2ee::get_store(), "E2eeStore");
    store.key_meta.remove(&fingerprint);
    store.key_meta.remove(&format!("{fingerprint}:pub"));
    if store.active_secret_fingerprint.as_ref() == Some(&fingerprint) {
        store.active_secret_fingerprint = None;
    }

    Ok(E2EEOperationResult {
        success: true,
        message: Some("密钥已删除".to_string()),
        data: None,
    })
}

/// 加密邮件正文
pub fn api_e2ee_encrypt_mail(plaintext: String, recipient_email: String) -> anyhow::Result<String> {
    // 查找收件人公钥
    let pub_key = protocol::find_recipient_pubkey(&recipient_email)
        .ok_or_else(|| anyhow::anyhow!("未找到收件人 {recipient_email} 的 PGP 公钥"))?;

    // 获取发件人密码短语
    let passphrase = protocol::get_active_passphrase().unwrap_or_default();

    let encrypted = protocol::encrypt_mail_body(&plaintext, &pub_key, &passphrase)
        .map_err(|e| anyhow::anyhow!("加密失败: {e}"))?;

    crate::event_bus::publish(crate::event_bus::Event::MailEncrypted {
        recipient: recipient_email,
    });

    Ok(encrypted)
}

/// 解密邮件正文
pub fn api_e2ee_decrypt_mail(ciphertext: String) -> anyhow::Result<String> {
    let passphrase =
        protocol::get_active_passphrase().map_err(|e| anyhow::anyhow!("获取密码短语失败: {e}"))?;

    let decrypted = protocol::decrypt_mail_body(&ciphertext, &passphrase)
        .map_err(|e| anyhow::anyhow!("解密失败: {e}"))?;

    crate::event_bus::publish(crate::event_bus::Event::MailDecrypted {
        sender: None,
        verified: false,
    });

    Ok(decrypted)
}
