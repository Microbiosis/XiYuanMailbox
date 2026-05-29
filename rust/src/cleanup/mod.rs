// cleanup/mod.rs — 清理向导
//
// 邮件存储分析 + 清理建议生成 + 向导状态机。

pub mod wizard;

use serde::{Deserialize, Serialize};
use std::sync::{OnceLock, RwLock};

/// 清理建议
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct CleanupSuggestion {
    pub cleanup_type: String,
    pub count: usize,
    pub size_bytes: u64,
    pub description: String,
}

/// 清理预设
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct CleanupPreset {
    pub name: String,
    pub description: String,
    pub max_age_days: Option<u32>,
    pub max_size_mb: Option<u64>,
    pub include_read: bool,
    pub include_unstarred: bool,
    pub include_no_attachments: bool,
    pub target_folders: Vec<String>,
}

/// 向导状态
pub struct WizardState {
    pub step: String,
    pub preset: String,
    pub suggestions: Vec<CleanupSuggestion>,
}

static STORE: OnceLock<RwLock<WizardState>> = OnceLock::new();

pub(crate) fn get_store() -> &'static RwLock<WizardState> {
    STORE.get_or_init(|| {
        RwLock::new(WizardState {
            step: "welcome".into(),
            preset: "quick_clean".into(),
            suggestions: Vec::new(),
        })
    })
}

/// 内置预设
pub fn get_presets() -> Vec<CleanupPreset> {
    vec![
        CleanupPreset {
            name: "quick_clean".into(),
            description: "快速清理 — 删除 30 天前已读邮件".into(),
            max_age_days: Some(30),
            max_size_mb: None,
            include_read: true,
            include_unstarred: true,
            include_no_attachments: false,
            target_folders: vec!["INBOX".into()],
        },
        CleanupPreset {
            name: "deep_clean".into(),
            description: "深度清理 — 删除 90 天前未星标邮件".into(),
            max_age_days: Some(90),
            max_size_mb: None,
            include_read: true,
            include_unstarred: true,
            include_no_attachments: false,
            target_folders: vec!["INBOX".into(), "Sent".into()],
        },
        CleanupPreset {
            name: "attachment_clean".into(),
            description: "附件清理 — 删除大附件邮件释放空间".into(),
            max_age_days: None,
            max_size_mb: Some(5),
            include_read: true,
            include_unstarred: false,
            include_no_attachments: false,
            target_folders: vec!["INBOX".into()],
        },
        CleanupPreset {
            name: "spam_clean".into(),
            description: "垃圾清理 — 清空垃圾邮件和已删除邮件".into(),
            max_age_days: Some(7),
            max_size_mb: None,
            include_read: true,
            include_unstarred: true,
            include_no_attachments: false,
            target_folders: vec!["Junk".into(), "Trash".into()],
        },
    ]
}
