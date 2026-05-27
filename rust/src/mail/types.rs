// mail/types.rs — 邮件数据结构 (纯 Rust, 无 Lua 依赖)

use std::collections::HashMap;

/// 邮件地址
#[derive(Clone, Debug, Default)]
pub struct MailAddress {
    pub name: Option<String>,
    pub email: String,
    pub raw: String,
}

/// 邮件附件
#[derive(Clone, Debug, Default)]
pub struct MailAttachment {
    pub filename: Option<String>,
    pub content_type: String,
    pub encoding: String,
    pub content: Vec<u8>,
    pub size: usize,
    pub content_id: Option<String>,
}

/// MIME 部件 (递归结构)
#[derive(Clone, Debug, Default)]
pub struct MailPart {
    pub content_type: String,
    pub encoding: String,
    pub content: Vec<u8>,
    pub headers: HashMap<String, String>,
    pub filename: Option<String>,
    pub content_id: Option<String>,
    pub parts: Vec<MailPart>,
}

/// 邮件消息 (完整结构)
#[derive(Clone, Debug, Default)]
pub struct MailMessage {
    pub from: Option<String>,
    pub to: Option<String>,
    pub cc: Option<String>,
    pub bcc: Option<String>,
    pub subject: Option<String>,
    pub date: Option<String>,
    pub message_id: Option<String>,
    pub in_reply_to: Option<String>,
    pub references: Option<String>,
    pub body: Option<String>,
    pub body_html: Option<String>,
    pub headers: HashMap<String, String>,
    pub parts: Vec<MailPart>,
    pub attachments: Vec<MailAttachment>,
}

/// 回复参数
#[derive(Clone, Debug, Default)]
pub struct ReplyParams {
    pub body: Option<String>,
    pub include_original: bool,
    pub in_reply_to: Option<String>,
}

/// 转发参数
#[derive(Clone, Debug, Default)]
pub struct ForwardParams {
    pub to: String,
    pub body: Option<String>,
    pub include_attachments: bool,
}
