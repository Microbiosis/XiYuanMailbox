// cleanup/wizard.rs — 清理分析引擎 + 向导状态机
//
// 扫描 redb 中的邮件数据，生成清理建议。

use std::collections::HashMap;

use crate::storage::{Mail, SearchQuery, SortBy};

/// 分析结果
#[derive(Clone, Debug)]
pub struct AnalysisResult {
    pub total_mails: usize,
    pub total_size_bytes: u64,
    pub suggestions: Vec<super::CleanupSuggestion>,
    pub by_folder: HashMap<String, FolderStats>,
}

#[derive(Clone, Debug, Default)]
pub struct FolderStats {
    pub count: usize,
    pub size_bytes: u64,
    pub read_count: usize,
    pub starred_count: usize,
}

/// 分析存储中的邮件，生成清理建议
pub fn analyze(preset: &super::CleanupPreset) -> anyhow::Result<AnalysisResult> {
    let searcher = crate::api::storage::ensure_searcher()?;
    let mut all_mails = Vec::new();
    let mut by_folder: HashMap<String, FolderStats> = HashMap::new();

    // 按文件夹扫描
    for folder in &preset.target_folders {
        let q = SearchQuery {
            text: None,
            folder: Some(folder.clone()),
            is_read: None,
            is_starred: None,
            has_attachments: None,
            tags: None,
            account_id: None,
            date_from: None,
            date_to: None,
            sort_by: SortBy::DateDesc,
            limit: 10000,
            offset: 0,
        };
        let result = searcher.search(&q).map_err(|e| anyhow::anyhow!("{e}"))?;
        for mail in &result.mails {
            let stats = by_folder.entry(folder.clone()).or_default();
            stats.count += 1;
            stats.size_bytes += mail.size;
            if mail.is_read {
                stats.read_count += 1;
            }
            if mail.is_starred {
                stats.starred_count += 1;
            }
        }
        all_mails.extend(result.mails);
    }

    let total_mails = all_mails.len();
    let total_size_bytes: u64 = all_mails.iter().map(|m| m.size).sum();

    // 生成建议
    let mut suggestions = Vec::new();

    // 1. 过期已读邮件
    if let Some(max_days) = preset.max_age_days {
        let threshold = now_ts() - (max_days as i64 * 86400);
        let expired: Vec<&Mail> = all_mails
            .iter()
            .filter(|m| {
                m.is_read
                    && parse_date_ts(&m.date) < threshold
                    && (!preset.include_unstarred || !m.is_starred)
            })
            .collect();
        if !expired.is_empty() {
            let size: u64 = expired.iter().map(|m| m.size).sum();
            suggestions.push(super::CleanupSuggestion {
                cleanup_type: "expired_read".into(),
                count: expired.len(),
                size_bytes: size,
                description: format!(
                    "{} 封超过 {} 天的已读邮件 ({})",
                    expired.len(),
                    max_days,
                    format_size(size)
                ),
            });
        }
    }

    // 2. 大附件邮件
    if let Some(max_mb) = preset.max_size_mb {
        let threshold = max_mb * 1024 * 1024;
        let large: Vec<&Mail> = all_mails
            .iter()
            .filter(|m| m.has_attachments && m.size > threshold)
            .collect();
        if !large.is_empty() {
            let size: u64 = large.iter().map(|m| m.size).sum();
            suggestions.push(super::CleanupSuggestion {
                cleanup_type: "large_attachments".into(),
                count: large.len(),
                size_bytes: size,
                description: format!(
                    "{} 封大于 {}MB 的附件邮件 ({})",
                    large.len(),
                    max_mb,
                    format_size(size)
                ),
            });
        }
    }

    // 3. 未读垃圾邮件
    let junk_count = by_folder.get("Junk").map(|s| s.count).unwrap_or(0);
    if junk_count > 0 {
        let junk_size = by_folder.get("Junk").map(|s| s.size_bytes).unwrap_or(0);
        suggestions.push(super::CleanupSuggestion {
            cleanup_type: "junk_mails".into(),
            count: junk_count,
            size_bytes: junk_size,
            description: format!("{} 封垃圾邮件 ({})", junk_count, format_size(junk_size)),
        });
    }

    // 4. 已删除邮件
    let trash_count = by_folder.get("Trash").map(|s| s.count).unwrap_or(0);
    if trash_count > 0 {
        let trash_size = by_folder.get("Trash").map(|s| s.size_bytes).unwrap_or(0);
        suggestions.push(super::CleanupSuggestion {
            cleanup_type: "trash_mails".into(),
            count: trash_count,
            size_bytes: trash_size,
            description: format!("{} 封已删除邮件 ({})", trash_count, format_size(trash_size)),
        });
    }

    // 5. 重复邮件（按 message_id 检测）
    let dupes = find_duplicates(&all_mails);
    if !dupes.is_empty() {
        let size: u64 = dupes.iter().map(|m| m.size).sum();
        suggestions.push(super::CleanupSuggestion {
            cleanup_type: "duplicates".into(),
            count: dupes.len(),
            size_bytes: size,
            description: format!("{} 封重复邮件 ({})", dupes.len(), format_size(size)),
        });
    }

    Ok(AnalysisResult {
        total_mails,
        total_size_bytes,
        suggestions,
        by_folder,
    })
}

/// 根据建议执行清理，返回删除的邮件 ID 列表
pub fn execute_cleanup(preset: &super::CleanupPreset) -> anyhow::Result<Vec<String>> {
    let analysis = analyze(preset)?;
    let searcher = crate::api::storage::ensure_searcher()?;
    let store = crate::api::storage::ensure_store()?;
    let mut deleted_ids = Vec::new();

    for folder in &preset.target_folders {
        let q = SearchQuery {
            text: None,
            folder: Some(folder.clone()),
            is_read: None,
            is_starred: None,
            has_attachments: None,
            tags: None,
            account_id: None,
            date_from: None,
            date_to: None,
            sort_by: SortBy::DateDesc,
            limit: 10000,
            offset: 0,
        };
        let result = searcher.search(&q).map_err(|e| anyhow::anyhow!("{e}"))?;

        for mail in &result.mails {
            let should_delete = should_delete_mail(mail, preset);
            if should_delete {
                if store.delete_mail(mail.id.clone()).is_ok() {
                    deleted_ids.push(mail.id.clone());
                }
            }
        }
    }

    // 更新向导状态
    {
        let mut state = crate::write_or_recover(super::get_store(), "CleanupStore");
        state.step = "completed".into();
        state.suggestions = analysis.suggestions;
    }

    Ok(deleted_ids)
}

fn should_delete_mail(mail: &Mail, preset: &super::CleanupPreset) -> bool {
    // 已星标的不删
    if mail.is_starred {
        return false;
    }

    // 检查年龄
    if let Some(max_days) = preset.max_age_days {
        let threshold = now_ts() - (max_days as i64 * 86400);
        if parse_date_ts(&mail.date) >= threshold {
            return false;
        }
    }

    // 检查已读状态
    if preset.include_read && !mail.is_read {
        return false;
    }

    // 检查大小
    if let Some(max_mb) = preset.max_size_mb {
        if mail.size <= max_mb * 1024 * 1024 {
            return false;
        }
    }

    true
}

fn find_duplicates(mails: &[Mail]) -> Vec<&Mail> {
    use std::collections::HashSet;
    let mut seen = HashSet::new();
    let mut dupes = Vec::new();
    for m in mails {
        if m.message_id.is_empty() {
            continue;
        }
        if !seen.insert(&m.message_id) {
            dupes.push(m);
        }
    }
    dupes
}

fn parse_date_ts(date: &str) -> i64 {
    // 简单解析 ISO 8601 日期（取前 10 位即可比较天数）
    // 格式: "2026-05-15T10:00:00Z"
    if date.len() < 10 {
        return 0;
    }
    // 将日期转为近似时间戳用于比较
    let parts: Vec<&str> = date[..10].split('-').collect();
    if parts.len() != 3 {
        return 0;
    }
    let year: i64 = parts[0].parse().unwrap_or(1970);
    let month: i64 = parts[1].parse().unwrap_or(1);
    let day: i64 = parts[2].parse().unwrap_or(1);
    // 简化计算：不精确但足够用于比较
    let days_since_epoch = (year - 1970) * 365 + (month - 1) * 30 + (day - 1);
    days_since_epoch * 86400
}

fn now_ts() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as i64
}

fn format_size(bytes: u64) -> String {
    if bytes >= 1024 * 1024 * 1024 {
        format!("{:.1} GB", bytes as f64 / (1024.0 * 1024.0 * 1024.0))
    } else if bytes >= 1024 * 1024 {
        format!("{:.1} MB", bytes as f64 / (1024.0 * 1024.0))
    } else if bytes >= 1024 {
        format!("{:.1} KB", bytes as f64 / 1024.0)
    } else {
        format!("{bytes} B")
    }
}
