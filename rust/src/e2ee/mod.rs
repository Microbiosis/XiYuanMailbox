// e2ee/mod.rs — E2EE 协议层 (PGP/MIME)
//
// PGP 密钥管理 + 邮件加解密协议。
// 存储策略：密钥 armored 文本 → Vault，元数据 → E2EEState。

pub mod protocol;

use std::collections::HashMap;
use std::sync::{OnceLock, RwLock};

/// PGP 密钥元数据（轻量，用于列表展示和查找）
#[derive(Clone, Debug, serde::Serialize, serde::Deserialize)]
pub struct PgpKeyMeta {
    /// 40 字符十六进制指纹
    pub fingerprint: String,
    /// "Alice <alice@example.com>"
    pub user_id: String,
    /// "RSA-4096"
    pub algorithm: String,
    /// "public" | "private"
    pub key_type: String,
    /// Unix 时间戳
    pub created_at: i64,
    /// 0 = 永不过期
    pub expires_at: i64,
}

/// E2EE 全局状态
pub struct E2EEState {
    /// 已知的 PGP 密钥元数据（指纹 → 元数据）
    pub key_meta: HashMap<String, PgpKeyMeta>,
    /// 当前活跃的私钥指纹
    pub active_secret_fingerprint: Option<String>,
}

static STORE: OnceLock<RwLock<E2EEState>> = OnceLock::new();

pub(crate) fn get_store() -> &'static RwLock<E2EEState> {
    STORE.get_or_init(|| {
        RwLock::new(E2EEState {
            key_meta: HashMap::new(),
            active_secret_fingerprint: None,
        })
    })
}
