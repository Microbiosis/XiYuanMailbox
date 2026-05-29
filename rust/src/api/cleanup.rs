// api/cleanup.rs — 清理向导 API (Flutter → Rust)
//
// 存储分析 + 清理建议 + 执行清理。

use serde::{Deserialize, Serialize};
use std::collections::HashMap;

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct CleanupSuggestionInfo {
    pub cleanup_type: String,
    pub count: usize,
    pub size_bytes: u64,
    pub description: String,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct CleanupPresetInfo {
    pub name: String,
    pub description: String,
    pub max_age_days: Option<u32>,
    pub max_size_mb: Option<u64>,
    pub include_read: bool,
    pub include_unstarred: bool,
    pub target_folders: Vec<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct CleanupAnalysisResult {
    pub total_mails: usize,
    pub total_size_bytes: u64,
    pub suggestions: Vec<CleanupSuggestionInfo>,
    pub by_folder: HashMap<String, FolderStatsInfo>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct FolderStatsInfo {
    pub count: usize,
    pub size_bytes: u64,
    pub read_count: usize,
    pub starred_count: usize,
}

fn preset_from_name(name: &str) -> crate::cleanup::CleanupPreset {
    crate::cleanup::get_presets()
        .into_iter()
        .find(|p| p.name == name)
        .unwrap_or_else(|| crate::cleanup::get_presets().remove(0))
}

/// 获取可用预设列表
pub fn api_cleanup_presets() -> anyhow::Result<Vec<CleanupPresetInfo>> {
    Ok(crate::cleanup::get_presets()
        .iter()
        .map(|p| CleanupPresetInfo {
            name: p.name.clone(),
            description: p.description.clone(),
            max_age_days: p.max_age_days,
            max_size_mb: p.max_size_mb,
            include_read: p.include_read,
            include_unstarred: p.include_unstarred,
            target_folders: p.target_folders.clone(),
        })
        .collect())
}

/// 分析存储，返回清理建议
pub fn api_cleanup_analyze(preset_name: String) -> anyhow::Result<CleanupAnalysisResult> {
    let preset = preset_from_name(&preset_name);
    let result = crate::cleanup::wizard::analyze(&preset)?;
    Ok(CleanupAnalysisResult {
        total_mails: result.total_mails,
        total_size_bytes: result.total_size_bytes,
        suggestions: result
            .suggestions
            .iter()
            .map(|s| CleanupSuggestionInfo {
                cleanup_type: s.cleanup_type.clone(),
                count: s.count,
                size_bytes: s.size_bytes,
                description: s.description.clone(),
            })
            .collect(),
        by_folder: result
            .by_folder
            .iter()
            .map(|(k, v)| {
                (
                    k.clone(),
                    FolderStatsInfo {
                        count: v.count,
                        size_bytes: v.size_bytes,
                        read_count: v.read_count,
                        starred_count: v.starred_count,
                    },
                )
            })
            .collect(),
    })
}

/// 执行清理
pub fn api_cleanup_execute(preset_name: String) -> anyhow::Result<u32> {
    let preset = preset_from_name(&preset_name);
    let deleted = crate::cleanup::wizard::execute_cleanup(&preset)?;
    Ok(deleted.len() as u32)
}

/// 估算可释放空间
pub fn api_cleanup_estimate(preset_name: String) -> anyhow::Result<u64> {
    let preset = preset_from_name(&preset_name);
    let result = crate::cleanup::wizard::analyze(&preset)?;
    Ok(result.suggestions.iter().map(|s| s.size_bytes).sum())
}
