// protocol/auth.rs — OAuth2 token 存储与自动刷新
//
// 问题：Access Token 通常 1 小时过期，无自动刷新会导致账号瘫痪。
// 方案：存储 refresh_token，在 connect 时检查过期时间，过期则自动刷新。
use std::collections::HashMap;
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};

pub struct OAuth2Store {
    tokens: Mutex<HashMap<String, OAuth2Token>>,
}

#[derive(Clone, Debug)]
pub struct OAuth2Token {
    pub access_token: String,
    pub refresh_token: String,
    pub expires_at: u64,
}

impl Default for OAuth2Store {
    fn default() -> Self {
        Self::new()
    }
}

impl OAuth2Store {
    pub fn new() -> Self {
        Self {
            tokens: Mutex::new(HashMap::new()),
        }
    }

    /// 获取 token（如果存在且未过期，提前 5 分钟视为过期）
    pub fn get_token(&self, account_id: &str) -> Option<OAuth2Token> {
        let now = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs();
        self.tokens
            .lock()
            .unwrap()
            .get(account_id)
            .filter(|t| t.expires_at > now + 300) // 5 分钟缓冲
            .cloned()
    }

    /// 存储 token
    pub fn store_token(
        &self,
        account_id: &str,
        access_token: &str,
        refresh_token: &str,
        expires_in: u64,
    ) {
        let now = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs();
        self.tokens.lock().unwrap().insert(
            account_id.to_string(),
            OAuth2Token {
                access_token: access_token.to_string(),
                refresh_token: refresh_token.to_string(),
                expires_at: now + expires_in,
            },
        );
    }

    /// 更新 access_token（保留原 refresh_token）
    pub fn update_access_token(&self, account_id: &str, access_token: &str, expires_in: u64) {
        let now = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs();
        if let Some(token) = self.tokens.lock().unwrap().get_mut(account_id) {
            token.access_token = access_token.to_string();
            token.expires_at = now + expires_in;
        }
    }

    /// 获取 refresh_token（用于手动刷新）
    pub fn get_refresh_token(&self, account_id: &str) -> Option<String> {
        self.tokens
            .lock()
            .unwrap()
            .get(account_id)
            .map(|t| t.refresh_token.clone())
    }
}

/// 异步刷新 Access Token
///
/// POST token_url with:
///   grant_type=refresh_token
///   refresh_token=<token>
///   client_id=<optional>
///
/// 响应 JSON: { "access_token": "...", "expires_in": 3600, ... }
pub async fn refresh_access_token(
    token_url: &str,
    refresh_token: &str,
    client_id: Option<&str>,
) -> Result<(String, u64), String> {
    let client = reqwest::Client::new();

    let mut params = HashMap::new();
    params.insert("grant_type", "refresh_token");
    params.insert("refresh_token", refresh_token);
    if let Some(cid) = client_id {
        params.insert("client_id", cid);
    }

    let resp = client
        .post(token_url)
        .form(&params)
        .send()
        .await
        .map_err(|e| format!("OAuth2 refresh request: {e}"))?;

    if !resp.status().is_success() {
        let status = resp.status();
        let body = resp.text().await.unwrap_or_default();
        return Err(format!("OAuth2 refresh failed ({status}): {body}"));
    }

    let json: serde_json::Value = resp
        .json()
        .await
        .map_err(|e| format!("OAuth2 refresh parse: {e}"))?;

    let access_token = json["access_token"]
        .as_str()
        .ok_or("OAuth2 response missing access_token")?
        .to_string();
    let expires_in = json["expires_in"].as_u64().unwrap_or(3600);

    Ok((access_token, expires_in))
}

/// 同步版 refresh（用于已阻塞的上下文）
pub fn refresh_access_token_blocking(
    token_url: &str,
    refresh_token: &str,
    client_id: Option<&str>,
) -> Result<(String, u64), String> {
    let rt = tokio::runtime::Handle::try_current()
        .map_err(|_| "no tokio runtime for OAuth2 refresh".to_string())?;
    rt.block_on(refresh_access_token(token_url, refresh_token, client_id))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_store_and_get_token() {
        let store = OAuth2Store::new();
        store.store_token("acc1", "at_123", "rt_456", 3600);
        let token = store.get_token("acc1").unwrap();
        assert_eq!(token.access_token, "at_123");
        assert_eq!(token.refresh_token, "rt_456");
    }

    #[test]
    fn test_expired_token_filtered() {
        let store = OAuth2Store::new();
        // expires_at = 0 → 已过期
        store.tokens.lock().unwrap().insert(
            "acc1".to_string(),
            OAuth2Token {
                access_token: "old".to_string(),
                refresh_token: "rt".to_string(),
                expires_at: 0,
            },
        );
        assert!(store.get_token("acc1").is_none());
    }

    #[test]
    fn test_update_access_token() {
        let store = OAuth2Store::new();
        store.store_token("acc1", "old_at", "rt_456", 3600);
        store.update_access_token("acc1", "new_at", 7200);
        let token = store.get_token("acc1").unwrap();
        assert_eq!(token.access_token, "new_at");
        assert_eq!(token.refresh_token, "rt_456"); // 保留
    }
}
