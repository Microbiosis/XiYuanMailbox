// wasm/manifest.rs — WASM 插件 TOML 清单解析
// WASM 插件 TOML 清单解析

use serde::{Deserialize, Serialize};
use std::collections::HashSet;

/// WASM 插件清单 (plugin.toml)
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginManifest {
    pub plugin: PluginMeta,
    #[serde(default)]
    pub entry: EntryConfig,
    #[serde(default)]
    pub permissions: Vec<PermissionEntry>,
    #[serde(default)]
    pub dependencies: Vec<DependencySpec>,
    /// 插件声明的 UI 功能键
    #[serde(default)]
    pub actions: Vec<ActionDecl>,
}

/// 插件功能键声明 — 在 plugin.toml 中用 [[actions]] 定义
///
/// 告诉宿主「在哪里放一个按钮，点了调用哪个 WASM 函数」。
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ActionDecl {
    /// 功能键唯一 ID（同一插件内不重复）
    pub id: String,
    /// 按钮显示文本
    pub label: String,
    /// Lucide 图标名（如 "languages", "sparkles", "shield"）
    #[serde(default)]
    pub icon: Option<String>,
    /// 按钮出现的位置
    ///   "mail_detail" — 邮件详情页底部操作栏
    ///   "compose"     — 撰写页工具栏
    ///   "toolbar"     — 全局工具栏
    #[serde(default = "default_location")]
    pub location: String,
    /// 用户点击后调用的 WASM 导出函数名
    /// 函数签名: (ctx_ptr: i32, ctx_len: i32) → i32
    ///   入口: JSON 上下文（如邮件 ID、主题、正文摘要）
    ///   返回: 0 = 成功（结果通过 event_emit 回传），非 0 = 错误
    pub func: String,
    /// 是否需要用户确认后才执行（默认 false）
    #[serde(default)]
    pub confirm: bool,
    /// 快捷键（可选，如 "Ctrl+Shift+T"）
    #[serde(default)]
    pub shortcut: Option<String>,
}

fn default_location() -> String {
    "mail_detail".to_string()
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginMeta {
    pub id: String,
    pub name: String,
    pub version: String,
    #[serde(default)]
    pub description: Option<String>,
    #[serde(default)]
    pub author: Option<String>,
    #[serde(default)]
    pub url: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct EntryConfig {
    /// WASM 入口文件 (如 "plugin.wasm")
    #[serde(default)]
    pub wasm: Option<String>,
    #[serde(default)]
    pub lua: Option<String>,
}

impl Default for EntryConfig {
    fn default() -> Self {
        Self {
            wasm: Some("plugin.wasm".into()),
            lua: None,
        }
    }
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PermissionEntry {
    pub name: String,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct DependencySpec {
    pub id: String,
    pub version: Option<String>,
}

/// 权限词条
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub enum PluginPermission {
    Network,
    MailRead,
    MailWrite,
    MailSend,
    VaultRead,
    VaultWrite,
    FileRead,
    FileWrite,
    Notification,
    BayesClassify,
    BayesTrain,
}

impl PluginPermission {
    pub fn parse(s: &str) -> Option<Self> {
        match s {
            "network" => Some(Self::Network),
            "mail.read" => Some(Self::MailRead),
            "mail.write" => Some(Self::MailWrite),
            "mail.send" => Some(Self::MailSend),
            "vault.read" => Some(Self::VaultRead),
            "vault.write" => Some(Self::VaultWrite),
            "file.read" => Some(Self::FileRead),
            "file.write" => Some(Self::FileWrite),
            "notification" => Some(Self::Notification),
            "bayes.classify" => Some(Self::BayesClassify),
            "bayes.train" => Some(Self::BayesTrain),
            _ => None,
        }
    }

    pub fn danger_level(&self) -> u8 {
        match self {
            Self::Network | Self::MailSend | Self::VaultRead => 3,
            Self::VaultWrite => 4,
            Self::MailRead | Self::MailWrite | Self::FileRead | Self::FileWrite => 2,
            Self::Notification | Self::BayesClassify | Self::BayesTrain => 1,
        }
    }
}

/// 解析 TOML 清单文件
pub fn parse_manifest(content: &str) -> Result<PluginManifest, String> {
    toml::from_str::<PluginManifest>(content).map_err(|e| format!("清单解析失败: {e}"))
}

/// 从文件路径解析
pub fn parse_manifest_file(path: &std::path::Path) -> Result<PluginManifest, String> {
    let content =
        std::fs::read_to_string(path).map_err(|e| format!("无法读取清单文件 {path:?}: {e}"))?;
    parse_manifest(&content)
}

/// 验证插件 ID (反向域名格式)
pub fn validate_plugin_id(id: &str) -> Result<(), String> {
    let parts: Vec<&str> = id.split('.').collect();
    if parts.len() < 3 {
        return Err("插件 ID 必须是反向域名格式，如 com.github.user.plugin".into());
    }
    for part in &parts {
        if part.is_empty() {
            return Err("插件 ID 各部分不能为空".into());
        }
        if !part
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_')
        {
            return Err(format!("插件 ID 部分 '{part}' 包含非法字符"));
        }
    }
    Ok(())
}

/// 风险评估 (0-10)
pub fn risk_assessment(manifest: &PluginManifest) -> u8 {
    let mut score = 0u8;
    // 验证 ID
    if manifest.plugin.id.is_empty() {
        score += 3;
    } else if validate_plugin_id(&manifest.plugin.id).is_err() {
        score += 5;
    }
    // 权限危险度累加
    let perms: HashSet<PluginPermission> = manifest
        .permissions
        .iter()
        .filter_map(|p| PluginPermission::parse(&p.name))
        .collect();
    for p in &perms {
        score = score.saturating_add(p.danger_level());
    }
    score.min(10)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_basic_manifest() {
        let toml_str = r#"
[plugin]
id = "com.github.test.hello"
name = "Hello Plugin"
version = "1.0.0"
description = "A test plugin"
author = "Tester"

[entry]
wasm = "hello.wasm"

[[permissions]]
name = "mail.read"

[[permissions]]
name = "notification"
"#;
        let manifest = parse_manifest(toml_str).unwrap();
        assert_eq!(manifest.plugin.id, "com.github.test.hello");
        assert_eq!(manifest.plugin.name, "Hello Plugin");
        assert_eq!(manifest.permissions.len(), 2);
        assert_eq!(manifest.entry.wasm.as_deref(), Some("hello.wasm"));
    }

    #[test]
    fn validate_good_id() {
        assert!(validate_plugin_id("com.github.user.plugin").is_ok());
    }

    #[test]
    fn validate_bad_id() {
        assert!(validate_plugin_id("bad").is_err());
        assert!(validate_plugin_id("com..github").is_err());
    }

    #[test]
    fn risk_max_10() {
        let manifest = PluginManifest {
            plugin: PluginMeta {
                id: "bad".into(),
                name: "Risky".into(),
                version: "1.0.0".into(),
                description: None,
                author: None,
                url: None,
            },
            entry: EntryConfig::default(),
            permissions: vec![
                PermissionEntry {
                    name: "network".into(),
                },
                PermissionEntry {
                    name: "vault.write".into(),
                },
                PermissionEntry {
                    name: "mail.send".into(),
                },
            ],
            dependencies: vec![],
            actions: vec![],
        };
        let score = risk_assessment(&manifest);
        assert!(score <= 10);
    }
}
