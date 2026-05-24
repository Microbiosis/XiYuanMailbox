// protocol/auth.rs — OAuth2 token refresh (skeleton)
use std::collections::HashMap;
use std::sync::Mutex;

pub struct OAuth2Store {
    tokens: Mutex<HashMap<String, OAuth2Token>>,
}

pub struct OAuth2Token {
    pub access_token: String,
    pub refresh_token: String,
    pub expires_at: i64,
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

    pub fn get_token(&self, account_id: &str) -> Option<String> {
        self.tokens
            .lock()
            .unwrap()
            .get(account_id)
            .map(|t| t.access_token.clone())
    }

    pub fn store_token(
        &self,
        account_id: &str,
        access_token: &str,
        refresh_token: &str,
        expires_in: u64,
    ) {
        let now = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs() as i64;
        self.tokens.lock().unwrap().insert(
            account_id.to_string(),
            OAuth2Token {
                access_token: access_token.to_string(),
                refresh_token: refresh_token.to_string(),
                expires_at: now + expires_in as i64,
            },
        );
    }
}
