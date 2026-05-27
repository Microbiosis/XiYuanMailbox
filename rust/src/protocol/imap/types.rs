// protocol/imap/types.rs
use serde::Serialize;

#[derive(Clone, Debug, Serialize)]
pub struct ImapMail {
    pub id: String,
    pub from: String,
    pub to: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub cc: Option<String>,
    pub subject: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub body: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub date: Option<String>,
    #[serde(default)]
    pub flags: Vec<String>,
    #[serde(default)]
    pub attachments: Vec<AttachmentInfo>,
}

#[derive(Clone, Debug, Serialize)]
pub struct AttachmentInfo {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub content_id: Option<String>,
    /// 附件二进制内容（从 MIME 解析后保留，用于落盘存储）
    #[serde(skip)]
    pub content: Vec<u8>,
}

#[derive(Clone, Debug)]
pub struct FetchOptions {
    pub limit: u32,
    pub offset: u32,
}
