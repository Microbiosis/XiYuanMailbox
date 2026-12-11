// schema.rs — Tantivy Schema 定义 + redb Table 常量
//
// 字段分配原则:
//   TEXT   → 全文搜索 (分词 + 倒排索引)
//   STRING → 精确匹配 / Facet 字段
//   FAST   → 列式存储，排序和范围过滤
//   STORED → 仅 id (回表 key) 和 body_text (Snippet 高亮)

use tantivy::TantivyDocument;
use tantivy::schema::FacetOptions;
use tantivy::schema::*;

use redb::TableDefinition;

use crate::storage::types::Mail;

/// 邮件 Schema 封装 — 编译期绑定字段句柄
pub struct MailSchema {
    pub tantivy: Schema,

    // PK 映射 (唯一 STORED 的元数据字段)
    pub f_id: Field,

    // IMAP 协议字段
    pub f_uid: Field,
    pub f_uid_validity: Field,
    pub f_imap_flags: Field,

    // 文本字段 (全文搜索)
    pub f_folder: Field,
    pub f_account_id: Field,
    pub f_from: Field,
    pub f_to: Field,
    pub f_cc: Field,
    pub f_subject: Field,
    pub f_body: Field,

    // 数值/布尔 (排序 + 过滤)
    pub f_date: Field,
    pub f_size: Field,
    pub f_is_read: Field,
    pub f_is_starred: Field,
    pub f_has_attachments: Field,
    pub f_tags: Field,
}

impl MailSchema {
    pub fn new() -> Self {
        let mut builder = Schema::builder();

        // ── PK 映射 ──
        let f_id = builder.add_text_field("id", STRING | STORED);

        // ── IMAP 协议字段 ──
        let f_uid = builder.add_u64_field("uid", FAST);
        let f_uid_validity = builder.add_u64_field("uid_validity", FAST);
        let f_imap_flags = builder.add_text_field("imap_flags", STRING);

        // ── 文本字段 ──
        let f_folder = builder.add_text_field("folder", STRING);
        let f_account_id = builder.add_text_field("account_id", STRING);
        let f_from = builder.add_text_field("from_field", TEXT);
        let f_to = builder.add_text_field("to_field", TEXT);
        let f_cc = builder.add_text_field("cc_field", TEXT);
        let f_subject = builder.add_text_field("subject_field", TEXT);
        // body 需要 STORED 用于 SnippetGenerator 切片
        let f_body = builder.add_text_field("body_text", TEXT | STORED);

        // ── 数值/布尔 ──
        let f_date = builder.add_i64_field("date_ts", FAST);
        let f_size = builder.add_u64_field("size", FAST);
        let f_is_read = builder.add_bool_field("is_read", FAST);
        let f_is_starred = builder.add_bool_field("is_starred", FAST);
        let f_has_attachments = builder.add_bool_field("has_attachments", FAST);
        let f_tags = builder.add_text_field("tags", STRING);

        // ── Facet 注册 (分类聚合, 使用独立字段名避免与文本字段冲突) ──
        // Tantivy 0.26 不允许 add_facet_field 使用已存在的字段名
        // Source: https://docs.rs/tantivy/0.26.0/tantivy/schema/struct.SchemaBuilder.html
        let facet_opts = FacetOptions::default();
        builder.add_facet_field("facet_folder", facet_opts.clone());
        builder.add_facet_field("facet_account_id", facet_opts.clone());
        builder.add_facet_field("facet_is_read", facet_opts.clone());
        builder.add_facet_field("facet_is_starred", facet_opts.clone());
        builder.add_facet_field("facet_has_attachments", facet_opts.clone());
        builder.add_facet_field("facet_tags", facet_opts);

        let tantivy = builder.build();

        Self {
            f_id,
            f_uid,
            f_uid_validity,
            f_imap_flags,
            f_folder,
            f_account_id,
            f_from,
            f_to,
            f_cc,
            f_subject,
            f_body,
            f_date,
            f_size,
            f_is_read,
            f_is_starred,
            f_has_attachments,
            f_tags,
            tantivy,
        }
    }

    /// 构建 Tantivy Document — 字段定义与 doc 构建在同一 impl 块，维护不易遗漏
    pub fn build_doc(&self, mail: &Mail) -> tantivy::Result<TantivyDocument> {
        let mut doc = TantivyDocument::new();

        doc.add_text(self.f_id, &mail.id);
        doc.add_u64(self.f_uid, mail.uid);
        doc.add_u64(self.f_uid_validity, mail.uid_validity);
        doc.add_text(self.f_imap_flags, &mail.imap_flags);
        doc.add_text(self.f_folder, &mail.folder);
        doc.add_text(self.f_account_id, &mail.account_id);
        doc.add_text(self.f_from, &mail.from_field);
        doc.add_text(self.f_to, &mail.to_field);
        doc.add_text(self.f_cc, &mail.cc_field);
        doc.add_text(self.f_subject, &mail.subject_field);
        doc.add_text(self.f_body, &mail.body_text);

        let date_ts = parse_iso8601_to_ts(&mail.date);
        doc.add_i64(self.f_date, date_ts);
        doc.add_u64(self.f_size, mail.size);

        doc.add_bool(self.f_is_read, mail.is_read);
        doc.add_bool(self.f_is_starred, mail.is_starred);
        doc.add_bool(self.f_has_attachments, mail.has_attachments);

        for tag in &mail.tags {
            doc.add_text(self.f_tags, tag);
        }

        Ok(doc)
    }

    /// 获取 date_ts 字段索引
    pub fn date_field(&self) -> Field {
        self.f_date
    }
}

impl Default for MailSchema {
    fn default() -> Self {
        Self::new()
    }
}

fn parse_iso8601_to_ts(s: &str) -> i64 {
    if s.len() != 20 || s.as_bytes()[19] != b'Z' {
        return 0;
    }
    let bytes = s.as_bytes();
    let y = ((bytes[0] as i64 - 48) * 1000)
        + ((bytes[1] as i64 - 48) * 100)
        + ((bytes[2] as i64 - 48) * 10)
        + (bytes[3] as i64 - 48);
    let mo = ((bytes[5] as i64 - 48) * 10) + (bytes[6] as i64 - 48);
    let d = ((bytes[8] as i64 - 48) * 10) + (bytes[9] as i64 - 48);
    let h = ((bytes[11] as i64 - 48) * 10) + (bytes[12] as i64 - 48);
    let mi = ((bytes[14] as i64 - 48) * 10) + (bytes[15] as i64 - 48);
    let sec = ((bytes[17] as i64 - 48) * 10) + (bytes[18] as i64 - 48);

    let mut days = d - 1;
    let mdays: [i64; 13] = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334, 365];
    days += mdays[(mo - 1) as usize];
    if mo > 2 {
        let leap = (y % 4 == 0 && y % 100 != 0) || (y % 400 == 0);
        if leap {
            days += 1;
        }
    }
    days += 365 * (y - 1970);
    let leaps = (y - 1969) / 4;

    ((days + leaps) * 86400) + (h * 3600) + (mi * 60) + sec
}

// ── redb 表定义 ──

pub const TABLE_MAILS: TableDefinition<&str, &[u8]> = TableDefinition::new("mails");
pub const TABLE_ACCOUNTS: TableDefinition<&str, &[u8]> = TableDefinition::new("accounts");
pub const TABLE_CONTACTS: TableDefinition<&str, &[u8]> = TableDefinition::new("contacts");
pub const TABLE_OFFLINE: TableDefinition<&str, &[u8]> = TableDefinition::new("offline_ops");
pub const TABLE_RULES: TableDefinition<&str, &[u8]> = TableDefinition::new("rules");
pub const TABLE_SETTINGS: TableDefinition<&str, &str> = TableDefinition::new("settings");
pub const TABLE_META: TableDefinition<&str, u32> = TableDefinition::new("_meta");

// ── Sentinel 安全哨兵表 ──
pub const TABLE_SENTINEL_ACTIVITIES: TableDefinition<&str, &[u8]> =
    TableDefinition::new("sentinel_activities");
pub const TABLE_SENTINEL_POLICIES: TableDefinition<&str, &str> =
    TableDefinition::new("sentinel_policies");

pub const CURRENT_VERSION: u32 = 1;
