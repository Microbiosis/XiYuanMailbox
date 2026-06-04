// protocol/account.rs
use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AccountConfig {
    pub email: String,
    #[serde(default)]
    pub name: String,
    pub imap_host: String,
    pub imap_port: u16,
    pub smtp_host: String,
    pub smtp_port: u16,
    pub auth: AuthMethod,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(tag = "type")]
pub enum AuthMethod {
    #[serde(rename = "password")]
    Password {
        username: String,
        #[serde(skip_serializing)]
        password: String,
    },
    #[serde(rename = "oauth2")]
    OAuth2 {
        #[serde(skip_serializing)]
        access_token: String,
        #[serde(skip_serializing)]
        refresh_token: Option<String>,
        token_url: String,
    },
}
