// api/export.rs — 数据导出 API (Flutter → Rust)
//
// 邮件导出：CSV / HTML / JSON
// 联系人导出：vCard / CSV / JSON

/// 导出邮件为 CSV
pub fn api_export_mails_csv(
    folder: Option<String>,
    limit: Option<u32>,
) -> anyhow::Result<String> {
    let mails = fetch_mails(folder, limit)?;
    Ok(crate::export::export_mails_csv(&mails))
}

/// 导出邮件为 HTML
pub fn api_export_mails_html(
    folder: Option<String>,
    limit: Option<u32>,
) -> anyhow::Result<String> {
    let mails = fetch_mails(folder, limit)?;
    Ok(crate::export::export_mails_html(&mails))
}

/// 导出邮件为 JSON
pub fn api_export_mails_json(
    folder: Option<String>,
    limit: Option<u32>,
) -> anyhow::Result<String> {
    let mails = fetch_mails(folder, limit)?;
    crate::export::export_mails_json(&mails).map_err(|e| anyhow::anyhow!("{e}"))
}

/// 导出联系人为 vCard
pub fn api_export_contacts_vcf() -> anyhow::Result<String> {
    let store = super::storage::ensure_store()?;
    let contacts = store.get_contacts().map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(crate::export::export_contacts_vcf(&contacts))
}

/// 导出联系人为 CSV
pub fn api_export_contacts_csv() -> anyhow::Result<String> {
    let store = super::storage::ensure_store()?;
    let contacts = store.get_contacts().map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(crate::export::export_contacts_csv(&contacts))
}

/// 导出联系人为 JSON
pub fn api_export_contacts_json() -> anyhow::Result<String> {
    let store = super::storage::ensure_store()?;
    let contacts = store.get_contacts().map_err(|e| anyhow::anyhow!("{e}"))?;
    crate::export::export_contacts_json(&contacts).map_err(|e| anyhow::anyhow!("{e}"))
}

fn fetch_mails(
    folder: Option<String>,
    limit: Option<u32>,
) -> anyhow::Result<Vec<crate::storage::Mail>> {
    let _store = super::storage::ensure_store()?;
    let searcher = super::storage::ensure_searcher()?;
    let q = crate::storage::SearchQuery {
        text: None,
        folder: Some(folder.unwrap_or_else(|| "INBOX".into())),
        is_read: None,
        is_starred: None,
        has_attachments: None,
        tags: None,
        account_id: None,
        date_from: None,
        date_to: None,
        sort_by: crate::storage::SortBy::DateDesc,
        limit: limit.unwrap_or(1000) as usize,
        offset: 0,
    };
    let result = searcher.search(&q).map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(result.mails)
}
