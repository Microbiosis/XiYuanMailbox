// api/models.rs — FRB 传输数据模型（MailInfo / AccountInfo / SearchResult 等）

use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct MailInfo {
    pub id: String,
    #[serde(default)]
    pub message_id: Option<String>,
    pub from: String,
    pub to: String,
    #[serde(default)]
    pub cc: Option<String>,
    pub subject: String,
    #[serde(default)]
    pub body: Option<String>,
    /// HTML 正文（有 HTML 邮件时非空，供 WebView 渲染）
    #[serde(default)]
    pub body_html: Option<String>,
    /// 纯文本正文（始终可用，供 AI / 回复引用 / 搜索）
    #[serde(default)]
    pub body_text: Option<String>,
    #[serde(default)]
    pub date: Option<String>,
    #[serde(default)]
    pub is_read: bool,
    #[serde(default)]
    pub is_starred: bool,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub attachments: Vec<AttachmentInfo>,
    #[serde(default)]
    pub is_encrypted: bool,
    #[serde(default)]
    pub is_signed: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AttachmentInfo {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    #[serde(default)]
    pub content_id: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AccountInfo {
    pub name: String,
    pub email: String,
    pub provider: String,
    pub connected: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize, Default)]
pub struct SearchResult {
    #[serde(default)]
    pub mails: Vec<MailInfo>,
    pub total: u64,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SendResult {
    pub success: bool,
    pub message: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ContactInfo {
    pub id: String,
    pub name: String,
    pub email: String,
    #[serde(default)]
    pub phone: Option<String>,
    #[serde(default)]
    pub group_name: Option<String>,
    #[serde(default)]
    pub avatar_url: Option<String>,
}
