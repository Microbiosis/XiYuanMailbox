// types.rs — 跨模块共享数据结构
//
// 序列化: serde (bincode) → redb blob 存储

use serde::{Deserialize, Serialize};

/// 邮件主体
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Mail {
    // ── 核心标识 ──
    pub id: String,         // 主键 UUID
    pub message_id: String, // RFC 5322 Message-ID
    pub account_id: String, // 所属账户

    // ── IMAP 协议字段 ──
    pub folder: String,     // 文件夹 (INBOX/Sent/Drafts)
    pub uid: u64,           // IMAP UID
    pub uid_validity: u64,  // 文件夹 UIDVALIDITY
    pub imap_flags: String, // 原始 IMAP FLAGS

    // ── 邮件头部 ──
    pub from_field: String,    // 发件人
    pub to_field: String,      // 收件人
    pub cc_field: String,      // 抄送 (空字符串 = 无)
    pub subject_field: String, // 主题

    // ── 正文 ──
    pub body_html: String, // HTML 原文 (渲染用，不进 Tantivy)
    pub body_text: String, // 纯文本 (搜索索引用)

    // ── 元数据 ──
    pub date: String, // ISO 8601 "2026-05-15T10:00:00Z"
    pub size: u64,    // 字节数

    // ── 状态标志 (高频更新，绝不 STORED 在 Tantivy) ──
    pub is_read: bool,
    pub is_starred: bool,
    pub has_attachments: bool,

    // ── 加密状态 ──
    #[serde(default)]
    pub is_encrypted: bool,
    #[serde(default)]
    pub is_signed: bool,

    // ── 标签 / 附件 ──
    pub tags: Vec<String>,
    pub attachments: Vec<Attachment>,
}

impl Default for Mail {
    fn default() -> Self {
        Self {
            id: String::new(),
            message_id: String::new(),
            account_id: String::new(),
            folder: "INBOX".into(),
            uid: 0,
            uid_validity: 0,
            imap_flags: String::new(),
            from_field: String::new(),
            to_field: String::new(),
            cc_field: String::new(),
            subject_field: String::new(),
            body_html: String::new(),
            body_text: String::new(),
            date: String::new(),
            size: 0,
            is_read: false,
            is_starred: false,
            has_attachments: false,
            is_encrypted: false,
            is_signed: false,
            tags: Vec::new(),
            attachments: Vec::new(),
        }
    }
}

/// 邮件附件
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Attachment {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    pub content_id: String,
    /// 附件二进制内容（base64 编码或原始字节）
    #[serde(default)]
    pub content: Vec<u8>,
}

/// 轻量邮件更新（patch_mail_meta 用）
#[derive(Debug, Clone)]
pub struct MailPatch {
    pub id: String,
    pub is_read: Option<bool>,
    pub is_starred: Option<bool>,
    pub imap_flags: Option<String>,
    pub folder: Option<String>,
    pub tags: Option<Vec<String>>,
}

/// 邮件账户
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Account {
    pub id: String,
    pub email: String,
    pub name: String,
    pub imap_host: String,
    pub imap_port: u16,
    pub smtp_host: String,
    pub smtp_port: u16,
    pub auth_type: String, // "password" | "oauth2"
    pub created_at: i64,
    pub updated_at: i64,
}

/// 联系人
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Contact {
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

/// 搜索查询
#[derive(Debug, Clone)]
pub struct SearchQuery {
    pub text: Option<String>,
    pub folder: Option<String>,
    pub account_id: Option<String>,
    pub is_read: Option<bool>,
    pub is_starred: Option<bool>,
    pub has_attachments: Option<bool>,
    pub tags: Option<Vec<String>>,
    pub date_from: Option<i64>,
    pub date_to: Option<i64>,
    pub limit: usize,
    pub offset: usize,
    pub sort_by: SortBy,
}

#[derive(Debug, Clone)]
pub enum SortBy {
    DateDesc,
    DateAsc,
    Relevance,
}

impl Default for SearchQuery {
    fn default() -> Self {
        Self {
            text: None,
            folder: None,
            account_id: None,
            is_read: None,
            is_starred: None,
            has_attachments: None,
            tags: None,
            date_from: None,
            date_to: None,
            limit: 50,
            offset: 0,
            sort_by: SortBy::DateDesc,
        }
    }
}

/// 搜索结果
#[derive(Debug, Clone)]
pub struct SearchResult {
    pub mails: Vec<Mail>,
    pub highlights: Vec<String>,
    pub total: usize,
    pub facets: FacetCounts,
}

/// Facet 聚合计数
#[derive(Debug, Clone, Default)]
pub struct FacetCounts {
    pub folder_counts: Vec<(String, u64)>,
    pub unread_count: u64,
    pub starred_count: u64,
    pub attachment_count: u64,
}
