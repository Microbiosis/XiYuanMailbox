// cleanup/mod.rs — 清理向导
// 纯 Rust 数据结构。

use std::sync::{OnceLock, RwLock};

pub struct WizardState {
    pub step: String,
    pub preset: String,
    pub suggestions: Vec<CleanupSuggestion>,
}

#[derive(Clone)]
pub struct CleanupSuggestion {
    pub cleanup_type: String,
    pub count: usize,
    pub size_bytes: u64,
    pub description: String,
}

static STORE: OnceLock<RwLock<WizardState>> = OnceLock::new();

pub fn get_store() -> &'static RwLock<WizardState> {
    STORE.get_or_init(|| {
        RwLock::new(WizardState {
            step: "welcome".into(),
            preset: "quick_clean".into(),
            suggestions: Vec::new(),
        })
    })
}
