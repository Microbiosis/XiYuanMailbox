// schema.rs — Tantivy Schema 定义 + redb Table 常量
//
// 字段分配原则:
//   TEXT   → 全文搜索 (分词 + 倒排索引)
//   STRING → 精确匹配 / Facet 字段
//   FAST   → 列式存储，排序和范围过滤
//   STORED → 仅 id (回表 key) 和 body_text (Snippet 高亮)

use tantivy::schema::*;
use tantivy::schema::FacetOptions;

use redb::TableDefinition;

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

        // ── Facet 注册 (分类聚合) ──
        let facet_opts = FacetOptions::default();
        builder.add_facet_field("folder", facet_opts.clone());
        builder.add_facet_field("account_id", facet_opts.clone());
        builder.add_facet_field("is_read", facet_opts.clone());
        builder.add_facet_field("is_starred", facet_opts.clone());
        builder.add_facet_field("has_attachments", facet_opts.clone());
        builder.add_facet_field("tags", facet_opts);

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
}

// ── redb 表定义 ──

pub const TABLE_MAILS: TableDefinition<&str, &[u8]> = TableDefinition::new("mails");
pub const TABLE_ACCOUNTS: TableDefinition<&str, &[u8]> = TableDefinition::new("accounts");
pub const TABLE_SETTINGS: TableDefinition<&str, &str> = TableDefinition::new("settings");
pub const TABLE_META: TableDefinition<&str, u32> = TableDefinition::new("_meta");
pub const CURRENT_VERSION: u32 = 1;
