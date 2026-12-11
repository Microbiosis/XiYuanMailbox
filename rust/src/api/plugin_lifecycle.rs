// api/plugin_lifecycle.rs — 插件列表、卸载、启用/禁用与运行时加载

use serde::{Deserialize, Serialize};

/// 已安装插件信息（从 plugins/ 目录扫描）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginInstalledInfo {
    pub id: String,
    pub name: String,
    pub version: String,
    pub description: Option<String>,
    pub author: Option<String>,
    pub permissions: Vec<String>,
    pub risk_level: u8,
    pub enabled: bool,
    pub has_actions: bool,
    /// 插件目录绝对路径
    pub path: String,
}

/// 列出所有已安装插件
///
/// 扫描 plugins/ 目录，读取每个插件的 plugin.toml，
/// 结合启用状态配置返回完整列表。
pub fn api_plugin_list() -> anyhow::Result<Vec<PluginInstalledInfo>> {
    let plugin_dirs = crate::plugin_loader::default_plugin_dirs();
    let mut plugins = Vec::new();
    let disabled = load_disabled_set();

    for dir in &plugin_dirs {
        if !dir.exists() {
            continue;
        }
        if let Ok(entries) = std::fs::read_dir(dir) {
            for entry in entries.flatten() {
                let path = entry.path();
                if !path.is_dir() {
                    continue;
                }
                let toml_path = path.join("plugin.toml");
                if !toml_path.exists() {
                    continue;
                }
                let content = match std::fs::read_to_string(&toml_path) {
                    Ok(c) => c,
                    Err(_) => continue,
                };
                let manifest = match crate::wasm::manifest::parse_manifest(&content) {
                    Ok(m) => m,
                    Err(_) => continue,
                };
                let perms: Vec<String> = manifest
                    .permissions
                    .iter()
                    .map(|p| p.name.clone())
                    .collect();
                let risk = crate::wasm::manifest::risk_assessment(&manifest);
                let enabled = !disabled.contains(&manifest.plugin.id);
                plugins.push(PluginInstalledInfo {
                    id: manifest.plugin.id,
                    name: manifest.plugin.name,
                    version: manifest.plugin.version,
                    description: manifest.plugin.description,
                    author: manifest.plugin.author,
                    permissions: perms,
                    risk_level: risk,
                    enabled,
                    has_actions: !manifest.actions.is_empty(),
                    path: path.to_string_lossy().to_string(),
                });
            }
        }
    }
    Ok(plugins)
}

/// 卸载插件（删除插件目录）
pub fn api_plugin_uninstall(plugin_id: String) -> anyhow::Result<bool> {
    let plugin_dirs = crate::plugin_loader::default_plugin_dirs();
    for dir in &plugin_dirs {
        let target = dir.join(&plugin_id);
        if target.exists() {
            // 从运行时卸载
            let rt = crate::wasm::get_wasm_runtime();
            let guard = rt
                .read()
                .map_err(|e| anyhow::anyhow!("运行时锁中毒: {e}"))?;
            guard.unload_plugin(&plugin_id);
            drop(guard);

            // 删除目录
            std::fs::remove_dir_all(&target)
                .map_err(|e| anyhow::anyhow!("删除插件目录失败: {e}"))?;
            return Ok(true);
        }
    }
    Err(anyhow::anyhow!("插件 {plugin_id} 未找到"))
}

/// 启用插件
pub fn api_plugin_enable(plugin_id: String) -> anyhow::Result<bool> {
    let mut disabled = load_disabled_set();
    disabled.remove(&plugin_id);
    save_disabled_set(&disabled);

    // 尝试加载到 WASM 运行时
    load_plugin_to_runtime(&plugin_id);
    Ok(true)
}

/// 禁用插件（不删除，仅停止运行）
pub fn api_plugin_disable(plugin_id: String) -> anyhow::Result<bool> {
    let mut disabled = load_disabled_set();
    disabled.insert(plugin_id.clone());
    save_disabled_set(&disabled);

    // 从运行时卸载
    let rt = crate::wasm::get_wasm_runtime();
    let guard = rt
        .read()
        .map_err(|e| anyhow::anyhow!("运行时锁中毒: {e}"))?;
    guard.unload_plugin(&plugin_id);
    Ok(true)
}

// ── 插件启用状态持久化（disabled 集合存入 config） ──

fn disabled_config_path() -> std::path::PathBuf {
    crate::paths::config_dir().join("disabled_plugins.json")
}

pub(crate) fn load_disabled_set() -> std::collections::HashSet<String> {
    let path = disabled_config_path();
    if let Ok(content) = std::fs::read_to_string(&path) {
        serde_json::from_str(&content).unwrap_or_default()
    } else {
        std::collections::HashSet::new()
    }
}

fn save_disabled_set(set: &std::collections::HashSet<String>) {
    let path = disabled_config_path();
    if let Some(parent) = path.parent() {
        let _ = std::fs::create_dir_all(parent);
    }
    let _ = std::fs::write(&path, serde_json::to_string(set).unwrap_or_default());
}

/// 将单个插件加载到 WASM 运行时
pub(crate) fn load_plugin_to_runtime(plugin_id: &str) {
    let plugin_dirs = crate::plugin_loader::default_plugin_dirs();
    for dir in &plugin_dirs {
        let plugin_dir = dir.join(plugin_id);
        let toml_path = plugin_dir.join("plugin.toml");
        if !toml_path.exists() {
            continue;
        }
        let content = match std::fs::read_to_string(&toml_path) {
            Ok(c) => c,
            Err(_) => continue,
        };
        let manifest = match crate::wasm::manifest::parse_manifest(&content) {
            Ok(m) => m,
            Err(_) => continue,
        };
        let wasm_filename = manifest.entry.wasm.as_deref().unwrap_or("plugin.wasm");
        let wasm_path = plugin_dir.join(wasm_filename);
        if !wasm_path.exists() {
            tracing::warn!("WASM 文件不存在: {}", wasm_path.display());
            continue;
        }
        let data_dir = plugin_dir.join("data").to_string_lossy().to_string();
        let rt = crate::wasm::get_wasm_runtime();
        if let Ok(guard) = rt.read() {
            let _ = guard.load_plugin(plugin_id, &wasm_path, &manifest, &data_dir);
        }
        return;
    }
}
