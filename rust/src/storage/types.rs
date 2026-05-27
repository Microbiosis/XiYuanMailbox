// types.rs — 跨模块共享数据结构
//
// 序列化: serde (bincode) → redb blob 存储
// Lua 桥接: Mail::to_lua_table() / Mail::from_lua_table() (字段映射唯一权威源)

use mlua::{Lua, Table};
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
    pub from_field: String,    // 发件人 (字段名 from_field 兼容 Lua)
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
            tags: Vec::new(),
            attachments: Vec::new(),
        }
    }
}

// ── Lua 桥接 — Mail 字段映射的唯一权威源 ──
// 新增字段时只需修改此处，lua_api 和 api 模块通过
// Mail::to_lua_table() / Mail::from_lua_table() 自动同步。

impl Mail {
    /// Rust Mail → Lua Table（字段名与 Lua 业务层契约一致）
    pub fn to_lua_table(&self, lua: &Lua) -> mlua::Result<Table> {
        let t = lua.create_table()?;

        t.set("id", self.id.as_str())?;
        t.set("message_id", self.message_id.as_str())?;
        t.set("account_id", self.account_id.as_str())?;
        t.set("folder", self.folder.as_str())?;
        t.set("from_field", self.from_field.as_str())?;
        t.set("to_field", self.to_field.as_str())?;
        t.set("cc_field", self.cc_field.as_str())?;
        t.set("subject_field", self.subject_field.as_str())?;
        t.set("body_html", self.body_html.as_str())?;
        t.set("body_text", self.body_text.as_str())?;
        t.set("date", self.date.as_str())?;
        t.set("size", self.size)?;
        t.set("is_read", self.is_read)?;
        t.set("is_starred", self.is_starred)?;
        t.set("has_attachments", self.has_attachments)?;

        let tags_tbl = lua.create_table_with_capacity(self.tags.len(), 0)?;
        for (i, tag) in self.tags.iter().enumerate() {
            tags_tbl.set(i + 1, tag.as_str())?;
        }
        t.set("tags", tags_tbl)?;

        t.set("uid", self.uid)?;
        t.set("uid_validity", self.uid_validity)?;
        t.set("imap_flags", self.imap_flags.as_str())?;

        let att_tbl = lua.create_table_with_capacity(self.attachments.len(), 0)?;
        for (i, att) in self.attachments.iter().enumerate() {
            let row = lua.create_table()?;
            row.set("filename", att.filename.as_str())?;
            row.set("mime_type", att.mime_type.as_str())?;
            row.set("size", att.size)?;
            row.set("content_id", att.content_id.as_str())?;
            att_tbl.set(i + 1, row)?;
        }
        t.set("attachments", att_tbl)?;

        Ok(t)
    }

    /// Lua Table → Rust Mail（结构体构造强制所有字段必须覆盖，编译器保证不遗漏）
    pub fn from_lua_table(t: &Table) -> mlua::Result<Self> {
        let tags = {
            let tbl: Option<Table> = t.get("tags").ok();
            tbl.map(|tbl| lua_table_to_vec(&tbl).unwrap_or_default())
                .unwrap_or_default()
        };
        let attachments = {
            let tbl: Option<Table> = t.get("attachments").ok();
            match tbl {
                Some(tbl) => {
                    let mut v = Vec::new();
                    for i in 1..=tbl.len().unwrap_or(0) {
                        if let Ok(row) = tbl.get::<Table>(i) {
                            let content_b64: String = row.get("content").unwrap_or_default();
                    let content = if content_b64.is_empty() {
                        Vec::new()
                    } else {
                        crate::encoding::base64_decode(&content_b64).unwrap_or_default()
                    };
                    v.push(Attachment {
                                filename: row.get("filename").unwrap_or_default(),
                                mime_type: row.get("mime_type").unwrap_or_default(),
                                size: row.get("size").unwrap_or(0),
                                content_id: row.get("content_id").unwrap_or_default(),
                                content,
                            });
                        }
                    }
                    v
                }
                None => Vec::new(),
            }
        };

        Ok(Mail {
            id: t.get("id").unwrap_or_default(),
            message_id: t.get("message_id").unwrap_or_default(),
            account_id: t.get("account_id").unwrap_or_default(),
            folder: t.get("folder").unwrap_or_else(|_| "INBOX".into()),
            uid: t.get("uid").unwrap_or(0),
            uid_validity: t.get("uid_validity").unwrap_or(0),
            imap_flags: t.get("imap_flags").unwrap_or_default(),
            from_field: t.get("from_field").unwrap_or_default(),
            to_field: t.get("to_field").unwrap_or_default(),
            cc_field: t.get("cc_field").unwrap_or_default(),
            subject_field: t.get("subject_field").unwrap_or_default(),
            body_html: t.get("body_html").unwrap_or_default(),
            body_text: t.get("body_text").unwrap_or_default(),
            date: t.get("date").unwrap_or_default(),
            size: t.get("size").unwrap_or(0),
            is_read: t.get("is_read").unwrap_or(false),
            is_starred: t.get("is_starred").unwrap_or(false),
            has_attachments: t.get("has_attachments").unwrap_or(false),
            tags,
            attachments,
        })
    }
}

pub(crate) fn lua_table_to_vec<T: mlua::FromLua>(tbl: &Table) -> mlua::Result<Vec<T>> {
    let mut v = Vec::new();
    for i in 1..=tbl.len().unwrap_or(0) {
        if let Ok(val) = tbl.get::<T>(i) {
            v.push(val);
        }
    }
    Ok(v)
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

/// 搜索查询 (Lua → Rust)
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
