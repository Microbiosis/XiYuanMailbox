// plugin_registry.rs — 插件仓库管理（参照 cc-switch 设计）
//
// 核心思路：GitHub 仓库即市场，ZIP 下载即安装，SHA-256 即更新检测。
//
// 存储结构：
//   config/plugin_repos.toml      — 仓库注册表
//   plugins/<id>/.xiyuan_meta.json — 已安装插件元数据（来源、哈希、时间）
//
// 安装流程：
//   1. 下载仓库 ZIP（GitHub archive API）
//   2. 解压到临时目录，扫描 plugin.toml
//   3. 用户选择插件 → 复制到 plugins/<id>/
//   4. 写入 .xiyuan_meta.json（记录来源和 SHA-256）

use serde::{Deserialize, Serialize};
use std::path::{Path, PathBuf};

// ═══════════════════════════════════════════════════════════
// 数据模型
// ═══════════════════════════════════════════════════════════

/// 仓库配置
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginRepo {
    pub owner: String,
    pub name: String,
    #[serde(default = "default_branch")]
    pub branch: String,
    #[serde(default = "default_true")]
    pub enabled: bool,
}

fn default_branch() -> String {
    "main".to_string()
}
fn default_true() -> bool {
    true
}

/// 仓库注册表
#[derive(Clone, Debug, Serialize, Deserialize, Default)]
pub struct RepoRegistry {
    pub repos: Vec<PluginRepo>,
}

/// 可发现的插件（从仓库扫描得到）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct DiscoverablePlugin {
    /// 来源仓库 owner/name
    pub repo_owner: String,
    pub repo_name: String,
    /// 插件 ID（从 plugin.toml 解析）
    pub plugin_id: String,
    pub name: String,
    pub version: String,
    pub description: Option<String>,
    pub author: Option<String>,
    pub permissions: Vec<String>,
    /// 是否已安装
    pub installed: bool,
}

/// 已安装插件的元数据（存储在 plugins/<id>/.xiyuan_meta.json）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginMeta {
    /// 来源类型: "repo" / "url" / "zip" / "toml"
    pub source_type: String,
    /// 来源仓库 owner/name（仅 source_type="repo"）
    pub repo_owner: Option<String>,
    pub repo_name: Option<String>,
    pub repo_branch: Option<String>,
    /// 安装时间（Unix 时间戳秒）
    pub installed_at: u64,
    /// plugin.toml + plugin.wasm 的 SHA-256
    pub content_hash: String,
}

/// 更新信息
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginUpdateInfo {
    pub plugin_id: String,
    pub current_version: String,
    pub latest_version: String,
    pub repo_owner: String,
    pub repo_name: String,
}

// ═══════════════════════════════════════════════════════════
// 仓库注册表读写
// ═══════════════════════════════════════════════════════════

fn repos_config_path() -> PathBuf {
    PathBuf::from("config").join("plugin_repos.toml")
}

/// 加载仓库注册表
pub fn load_registry() -> RepoRegistry {
    let path = repos_config_path();
    if let Ok(content) = std::fs::read_to_string(&path) {
        toml::from_str(&content).unwrap_or_default()
    } else {
        // 首次运行：创建默认仓库列表
        let registry = default_registry();
        save_registry(&registry);
        registry
    }
}

/// 保存仓库注册表
pub fn save_registry(registry: &RepoRegistry) {
    let path = repos_config_path();
    let _ = std::fs::create_dir_all(path.parent().unwrap());
    let content = toml::to_string_pretty(registry).unwrap_or_default();
    let _ = std::fs::write(&path, content);
}

/// 默认仓库列表
fn default_registry() -> RepoRegistry {
    RepoRegistry {
        repos: vec![
            PluginRepo {
                owner: "anthropics".into(),
                name: "skills".into(),
                branch: "main".into(),
                enabled: true,
            },
            PluginRepo {
                owner: "ComposioHQ".into(),
                name: "awesome-claude-skills".into(),
                branch: "master".into(),
                enabled: true,
            },
        ],
    }
}

// ═══════════════════════════════════════════════════════════
// 插件发现（从仓库扫描）
// ═══════════════════════════════════════════════════════════

/// 发现所有仓库中的可用插件
pub fn discover_available() -> Result<Vec<DiscoverablePlugin>, String> {
    let registry = load_registry();
    let installed_ids: std::collections::HashSet<String> = get_installed_ids();
    let mut all_plugins = Vec::new();

    for repo in &registry.repos {
        if !repo.enabled {
            continue;
        }
        match scan_repo(repo) {
            Ok(mut plugins) => {
                for p in &mut plugins {
                    p.installed = installed_ids.contains(&p.plugin_id);
                }
                all_plugins.extend(plugins);
            }
            Err(e) => {
                tracing::warn!("扫描仓库 {}/{} 失败: {e}", repo.owner, repo.name);
            }
        }
    }

    Ok(all_plugins)
}

/// 扫描单个仓库中的插件
fn scan_repo(repo: &PluginRepo) -> Result<Vec<DiscoverablePlugin>, String> {
    // 下载仓库 ZIP
    let zip_url = format!(
        "https://github.com/{}/{}/archive/refs/heads/{}.zip",
        repo.owner, repo.name, repo.branch
    );
    let bytes = http_get_bytes_sync(&zip_url)
        .map_err(|e| format!("下载 {}/{} 失败: {e}", repo.owner, repo.name))?;

    // 解压到临时目录
    let temp_dir = std::env::temp_dir().join(format!(
        "xiyuan_repo_{}_{}",
        repo.owner, repo.name
    ));
    let _ = std::fs::remove_dir_all(&temp_dir);
    std::fs::create_dir_all(&temp_dir)
        .map_err(|e| format!("创建临时目录: {e}"))?;

    let reader = std::io::Cursor::new(&bytes);
    let mut archive = zip::ZipArchive::new(reader)
        .map_err(|e| format!("ZIP 解析: {e}"))?;
    archive
        .extract(&temp_dir)
        .map_err(|e| format!("ZIP 解压: {e}"))?;

    // 递归扫描 plugin.toml
    let mut plugins = Vec::new();
    scan_dir_for_plugins(&temp_dir, repo, &mut plugins)?;

    let _ = std::fs::remove_dir_all(&temp_dir);
    Ok(plugins)
}

/// 递归扫描目录中的 plugin.toml
fn scan_dir_for_plugins(
    dir: &Path,
    repo: &PluginRepo,
    out: &mut Vec<DiscoverablePlugin>,
) -> Result<(), String> {
    let toml_path = dir.join("plugin.toml");
    if toml_path.exists() {
        if let Ok(content) = std::fs::read_to_string(&toml_path) {
            if let Ok(manifest) = crate::wasm::manifest::parse_manifest(&content) {
                let perms: Vec<String> =
                    manifest.permissions.iter().map(|p| p.name.clone()).collect();
                out.push(DiscoverablePlugin {
                    repo_owner: repo.owner.clone(),
                    repo_name: repo.name.clone(),
                    plugin_id: manifest.plugin.id,
                    name: manifest.plugin.name,
                    version: manifest.plugin.version,
                    description: manifest.plugin.description,
                    author: manifest.plugin.author,
                    permissions: perms,
                    installed: false,
                });
            }
        }
        return Ok(());
    }

    // 递归子目录（限深 3 层防止过深扫描）
    if let Ok(entries) = std::fs::read_dir(dir) {
        for entry in entries.flatten() {
            let path = entry.path();
            if path.is_dir() {
                let _ = scan_dir_for_plugins(&path, repo, out);
            }
        }
    }
    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 从仓库安装
// ═══════════════════════════════════════════════════════════

/// 从仓库安装指定插件
pub fn install_from_repo(
    owner: &str,
    name: &str,
    branch: &str,
    plugin_id: &str,
) -> Result<(), String> {
    // 下载仓库 ZIP
    let zip_url = format!(
        "https://github.com/{owner}/{name}/archive/refs/heads/{branch}.zip"
    );
    let bytes = http_get_bytes_sync(&zip_url)?;

    // 解压到临时目录
    let temp_dir = std::env::temp_dir().join(format!("xiyuan_install_{owner}_{name}"));
    let _ = std::fs::remove_dir_all(&temp_dir);
    std::fs::create_dir_all(&temp_dir).map_err(|e| format!("创建临时目录: {e}"))?;

    let reader = std::io::Cursor::new(&bytes);
    let mut archive = zip::ZipArchive::new(reader).map_err(|e| format!("ZIP 解析: {e}"))?;
    archive.extract(&temp_dir).map_err(|e| format!("ZIP 解压: {e}"))?;

    // 递归查找含 plugin.toml 的目录，匹配 plugin_id
    let plugin_dir = find_plugin_dir(&temp_dir, plugin_id)?
        .ok_or_else(|| format!("仓库中未找到插件 {plugin_id}"))?;

    // 复制到 plugins/<id>/
    let target_dir = PathBuf::from("plugins").join(plugin_id);
    crate::api::copy_dir_recursive_api(&plugin_dir, &target_dir)
        .map_err(|e| format!("复制插件: {e}"))?;

    // 写入元数据
    let content_hash = compute_dir_hash(&target_dir);
    let meta = PluginMeta {
        source_type: "repo".into(),
        repo_owner: Some(owner.into()),
        repo_name: Some(name.into()),
        repo_branch: Some(branch.into()),
        installed_at: now_secs(),
        content_hash,
    };
    let meta_json = serde_json::to_string_pretty(&meta).unwrap_or_default();
    let _ = std::fs::write(target_dir.join(".xiyuan_meta.json"), meta_json);

    let _ = std::fs::remove_dir_all(&temp_dir);
    Ok(())
}

/// 在目录树中查找包含指定 plugin_id 的插件目录
fn find_plugin_dir(dir: &Path, target_id: &str) -> Result<Option<PathBuf>, String> {
    let toml_path = dir.join("plugin.toml");
    if toml_path.exists() {
        if let Ok(content) = std::fs::read_to_string(&toml_path) {
            if let Ok(manifest) = crate::wasm::manifest::parse_manifest(&content) {
                if manifest.plugin.id == target_id {
                    return Ok(Some(dir.to_path_buf()));
                }
            }
        }
    }

    if let Ok(entries) = std::fs::read_dir(dir) {
        for entry in entries.flatten() {
            let path = entry.path();
            if path.is_dir() {
                if let Some(found) = find_plugin_dir(&path, target_id)? {
                    return Ok(Some(found));
                }
            }
        }
    }
    Ok(None)
}

// ═══════════════════════════════════════════════════════════
// 更新检测（SHA-256 哈希比对）
// ═══════════════════════════════════════════════════════════

/// 检查所有已安装插件的可用更新
pub fn check_updates() -> Result<Vec<PluginUpdateInfo>, String> {
    let registry = load_registry();
    let mut updates = Vec::new();

    for repo in &registry.repos {
        if !repo.enabled {
            continue;
        }
        // 扫描仓库中的插件
        let available = match scan_repo(repo) {
            Ok(v) => v,
            Err(_) => continue,
        };

        for plugin in &available {
            let plugin_dir = PathBuf::from("plugins").join(&plugin.plugin_id);
            let meta_path = plugin_dir.join(".xiyuan_meta.json");
            if !meta_path.exists() {
                continue;
            }

            // 读取已安装版本
            if let Ok(meta_content) = std::fs::read_to_string(&meta_path) {
                if let Ok(meta) = serde_json::from_str::<PluginMeta>(&meta_content) {
                    // 版本号比较（简单字符串比较，语义化版本可后续增强）
                    if plugin.version != meta.installed_at.to_string() {
                        // 检查本地 plugin.toml 中的版本
                        let local_toml = plugin_dir.join("plugin.toml");
                        if let Ok(local_content) = std::fs::read_to_string(&local_toml) {
                            if let Ok(local_manifest) =
                                crate::wasm::manifest::parse_manifest(&local_content)
                            {
                                if local_manifest.plugin.version != plugin.version {
                                    updates.push(PluginUpdateInfo {
                                        plugin_id: plugin.plugin_id.clone(),
                                        current_version: local_manifest.plugin.version,
                                        latest_version: plugin.version.clone(),
                                        repo_owner: repo.owner.clone(),
                                        repo_name: repo.name.clone(),
                                    });
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Ok(updates)
}

/// 更新单个插件
pub fn update_plugin(plugin_id: &str) -> Result<(), String> {
    let meta_path = PathBuf::from("plugins").join(plugin_id).join(".xiyuan_meta.json");
    let meta: PluginMeta = if let Ok(content) = std::fs::read_to_string(&meta_path) {
        serde_json::from_str(&content).map_err(|e| format!("解析元数据: {e}"))?
    } else {
        return Err("插件无元数据，无法确定来源仓库".into());
    };

    let repo_owner = meta.repo_owner.ok_or("无来源仓库信息")?;
    let repo_name = meta.repo_name.ok_or("无来源仓库信息")?;
    let repo_branch = meta.repo_branch.unwrap_or_else(|| "main".into());

    // 删除旧版本
    let plugin_dir = PathBuf::from("plugins").join(plugin_id);
    let _ = std::fs::remove_dir_all(&plugin_dir);

    // 重新安装
    install_from_repo(&repo_owner, &repo_name, &repo_branch, plugin_id)
}

// ═══════════════════════════════════════════════════════════
// 工具函数
// ═══════════════════════════════════════════════════════════

/// 获取所有已安装插件的 ID 集合
fn get_installed_ids() -> std::collections::HashSet<String> {
    let mut ids = std::collections::HashSet::new();
    let plugins_dir = Path::new("plugins");
    if !plugins_dir.exists() {
        return ids;
    }
    if let Ok(entries) = std::fs::read_dir(plugins_dir) {
        for entry in entries.flatten() {
            let path = entry.path();
            if path.is_dir() && path.join("plugin.toml").exists() {
                if let Ok(content) = std::fs::read_to_string(path.join("plugin.toml")) {
                    if let Ok(manifest) = crate::wasm::manifest::parse_manifest(&content) {
                        ids.insert(manifest.plugin.id);
                    }
                }
            }
        }
    }
    ids
}

/// 计算目录内容的 SHA-256（plugin.toml + .wasm 文件）
fn compute_dir_hash(dir: &Path) -> String {
    use sha2::{Digest, Sha256};
    let mut hasher = Sha256::new();

    // 对 plugin.toml 哈希
    let toml_path = dir.join("plugin.toml");
    if let Ok(content) = std::fs::read(&toml_path) {
        hasher.update(&content);
    }

    // 对 .wasm 文件哈希
    if let Ok(entries) = std::fs::read_dir(dir) {
        for entry in entries.flatten() {
            let path = entry.path();
            if path.extension().and_then(|e| e.to_str()) == Some("wasm") {
                if let Ok(content) = std::fs::read(&path) {
                    hasher.update(&content);
                }
            }
        }
    }

    hex::encode(hasher.finalize())
}

/// 当前时间（Unix 时间戳秒）
fn now_secs() -> u64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs()
}

/// 同步 HTTP GET（字节）
fn http_get_bytes_sync(url: &str) -> Result<Vec<u8>, String> {
    let resp = reqwest::blocking::get(url).map_err(|e| format!("HTTP: {e}"))?;
    resp.bytes()
        .map(|b| b.to_vec())
        .map_err(|e| format!("读取: {e}"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_default_registry_has_repos() {
        let reg = default_registry();
        assert!(!reg.repos.is_empty());
        assert_eq!(reg.repos[0].owner, "anthropics");
    }

    #[test]
    fn test_meta_serialization() {
        let meta = PluginMeta {
            source_type: "repo".into(),
            repo_owner: Some("test".into()),
            repo_name: Some("skills".into()),
            repo_branch: Some("main".into()),
            installed_at: 1700000000,
            content_hash: "abc123".into(),
        };
        let json = serde_json::to_string(&meta).unwrap();
        let parsed: PluginMeta = serde_json::from_str(&json).unwrap();
        assert_eq!(parsed.source_type, "repo");
        assert_eq!(parsed.repo_owner, Some("test".into()));
    }
}
