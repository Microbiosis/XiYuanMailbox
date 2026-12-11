// api/storage.rs — 存储引擎直通轨 (Flutter → Rust)

use super::{AttachmentInfo, MailInfo, SEARCHER, STORAGE_INIT, STORE, SearchResult};
use crate::storage::{Mail as StorageMail, MailPatch, SearchQuery, Searcher, Store};
use std::sync::Arc;

fn storage_mail_to_info(m: StorageMail) -> MailInfo {
    MailInfo {
        id: m.id,
        message_id: if m.message_id.is_empty() {
            None
        } else {
            Some(m.message_id)
        },
        from: m.from_field,
        to: m.to_field,
        cc: if m.cc_field.is_empty() {
            None
        } else {
            Some(m.cc_field)
        },
        subject: m.subject_field,
        body: if m.body_html.is_empty() {
            Some(m.body_text.clone())
        } else {
            Some(m.body_html.clone())
        },
        body_html: if m.body_html.is_empty() {
            None
        } else {
            Some(m.body_html)
        },
        body_text: if m.body_text.is_empty() {
            None
        } else {
            Some(m.body_text)
        },
        date: if m.date.is_empty() {
            None
        } else {
            Some(m.date)
        },
        is_read: m.is_read,
        is_starred: m.is_starred,
        tags: m.tags,
        attachments: m
            .attachments
            .into_iter()
            .map(|a| AttachmentInfo {
                filename: a.filename,
                mime_type: a.mime_type,
                size: a.size,
                content_id: if a.content_id.is_empty() {
                    None
                } else {
                    Some(a.content_id)
                },
            })
            .collect(),
        is_encrypted: m.is_encrypted,
        is_signed: m.is_signed,
    }
}

pub(crate) fn init_storage_engine() -> anyhow::Result<()> {
    let _lock = crate::lock_or_recover(&STORAGE_INIT, "STORAGE_INIT");
    if STORE.get().is_some() {
        return Ok(());
    }

    let data_dir = crate::paths::data_dir();
    crate::platform::fs::secure_mkdir(&data_dir)?;

    for (old, bak) in &[
        ("xiyuan.db", "xiyuan.db.v340.bak"),
        ("xiyuan_index.db", "xiyuan_index.db.v340.bak"),
    ] {
        let old = data_dir.join(old);
        let bak = data_dir.join(bak);
        match std::fs::rename(&old, &bak) {
            Ok(()) => tracing::info!("旧数据库已重命名为: {}", bak.display()),
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => {}
            Err(e) => return Err(anyhow::anyhow!("无法重命名旧数据库: {e}")),
        }
    }

    let store = Arc::new(Store::open(&data_dir).map_err(|e| anyhow::anyhow!("{e}"))?);
    let searcher = Arc::new(
        Searcher::open(
            &data_dir.join("xiyuan_index"),
            store.redb().clone(),
            store.schema.clone(),
        )
        .map_err(|e| anyhow::anyhow!("{e}"))?,
    );

    let _ = STORE.set(store);
    let _ = SEARCHER.set(searcher);
    tracing::info!("双核存储引擎已就绪 (直通轨惰性初始化)");
    Ok(())
}

pub(crate) fn ensure_store() -> anyhow::Result<&'static Arc<Store>> {
    init_storage_engine()?;
    STORE
        .get()
        .ok_or_else(|| anyhow::anyhow!("存储引擎未初始化"))
}

pub(crate) fn ensure_searcher() -> anyhow::Result<&'static Arc<Searcher>> {
    init_storage_engine()?;
    SEARCHER
        .get()
        .ok_or_else(|| anyhow::anyhow!("搜索引擎未初始化"))
}

#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_init() -> anyhow::Result<bool> {
    init_storage_engine()?;
    Ok(true)
}

#[cfg_attr(feature = "flutter", frb(ignore))]
pub fn api_storage_set_engine(store: Arc<Store>, searcher: Arc<Searcher>) {
    let _ = STORE.set(store);
    let _ = SEARCHER.set(searcher);
    tracing::info!("存储引擎已从外部注入 (CLI/Flutter 共享)");
}

pub fn api_storage_search(
    text: Option<String>,
    folder: Option<String>,
    is_read: Option<bool>,
    is_starred: Option<bool>,
    has_attachments: Option<bool>,
    limit: Option<usize>,
    offset: Option<usize>,
) -> anyhow::Result<Vec<MailInfo>> {
    let searcher = ensure_searcher()?;
    let q = SearchQuery {
        text,
        folder,
        is_read,
        is_starred,
        has_attachments,
        limit: limit.unwrap_or(50),
        offset: offset.unwrap_or(0),
        ..Default::default()
    };
    let result = searcher.search(&q).map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(result.mails.into_iter().map(storage_mail_to_info).collect())
}

#[cfg_attr(feature = "flutter", frb(ignore))]
pub fn api_storage_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    let store = ensure_store()?;
    store
        .patch_mail_meta(MailPatch {
            id: mail_id,
            is_read: Some(true),
            is_starred: None,
            imap_flags: None,
            folder: None,
            tags: None,
        })
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(true)
}

#[cfg_attr(feature = "flutter", frb(ignore))]
pub fn api_storage_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    let store = ensure_store()?;
    store
        .patch_mail_meta(MailPatch {
            id: mail_id,
            is_read: None,
            is_starred: Some(true),
            imap_flags: None,
            folder: None,
            tags: None,
        })
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(true)
}

#[cfg_attr(feature = "flutter", frb(ignore))]
pub fn api_storage_delete(mail_id: String) -> anyhow::Result<bool> {
    let store = ensure_store()?;
    store
        .delete_mail(mail_id)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(true)
}

#[cfg_attr(feature = "flutter", frb(ignore))]
pub fn api_storage_fetch_mail(mail_id: String) -> anyhow::Result<Option<MailInfo>> {
    let store = ensure_store()?;
    let mail = store
        .get_mail(&mail_id)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(mail.map(storage_mail_to_info))
}

/// 按文件夹获取邮件列表（直通轨）
#[cfg_attr(feature = "flutter", frb(ignore))]
pub fn api_storage_fetch_inbox(
    folder: String,
    limit: u32,
    offset: u32,
) -> anyhow::Result<Vec<MailInfo>> {
    let searcher = ensure_searcher()?;
    let q = SearchQuery {
        folder: Some(folder),
        limit: limit as usize,
        offset: offset as usize,
        ..Default::default()
    };
    let result = searcher.search(&q).map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(result.mails.into_iter().map(storage_mail_to_info).collect())
}

/// IMAP 风格查询字符串搜索（直通轨）
///
/// 支持语法: from:xxx to:xxx is:read has:attachment after:YYYY-MM-DD folder:xxx tag:xxx
#[cfg_attr(feature = "flutter", frb(ignore))]
pub fn api_storage_search_query(query: String) -> anyhow::Result<SearchResult> {
    let searcher = ensure_searcher()?;
    let q = crate::storage::search::parse_query_string(&query);
    let result = searcher.search(&q).map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(SearchResult {
        mails: result.mails.into_iter().map(storage_mail_to_info).collect(),
        total: result.total as u64,
    })
}
