// plugin_registry.rs — 插件仓库管理（GitHub Release 分发模型）
//
// 核心设计参照 GitHub-Store：用 GitHub Release 分发编译好的 .wasm 二进制，
// 不下载源码 ZIP。版本管理依赖 GitHub 原生 tag/Release，SHA-256 校验下载内容。
//
// 发现流程：
//   1. GitHub API 查询仓库 Release 列表
//   2. 每个 Release 的 assets 中查找 .wasm 文件
//   3. 下载 .wasm + Release body 中嵌入的 plugin.toml 元数据
//
// 安装流程：
//   1. 从 Release 下载 .wasm 资产（仅几百 KB，非整个仓库 ZIP）
//   2. 从 Release body 或 assets 中获取 plugin.toml
//   3. 写入 plugins/<id>/，记录版本 tag + SHA-256
//   4. 加载到 WASM 运行时
//
// 镜像支持：下载 URL 可通过镜像模板重写（如 gh-proxy）

use serde::{Deserialize, Serialize};
use std::path::{Path, PathBuf};

// ═══════════════════════════════════════════════════════════
// 数据模型
// ═══════════════════════════════════════════════════════════

/// 仓库配置（用户自行添加的订阅源）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginRepo {
    pub owner: String,
    pub name: String,
    #[serde(default = "default_branch")]
    pub branch: String,
    #[serde(default = "default_true")]
    pub enabled: bool,
    /// API 基础 URL（默认 GitHub，自建服务器填自己的地址）
    /// 例: "https://git.example.com/api/v1"（Gitea/Forgejo）
    ///     "https://api.github.com"（GitHub，默认）
    #[serde(default = "default_base_url")]
    pub base_url: String,
}

fn default_branch() -> String {
    "main".to_string()
}
fn default_true() -> bool {
    true
}
fn default_base_url() -> String {
    "https://api.github.com".to_string()
}

/// 仓库注册表
#[derive(Clone, Debug, Serialize, Deserialize, Default)]
pub struct RepoRegistry {
    pub repos: Vec<PluginRepo>,
}

/// GitHub Release API 响应（精简字段）
#[derive(Debug, Deserialize)]
struct GhRelease {
    tag_name: String,
    name: Option<String>,
    body: Option<String>,
    assets: Vec<GhAsset>,
    draft: bool,
    prerelease: bool,
}

/// GitHub Release Asset
#[derive(Debug, Deserialize)]
struct GhAsset {
    name: String,
    browser_download_url: String,
    size: u64,
}

/// 可发现的插件（从 Release 扫描得到）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct DiscoverablePlugin {
    pub repo_owner: String,
    pub repo_name: String,
    pub plugin_id: String,
    pub name: String,
    pub version: String,
    pub description: Option<String>,
    pub author: Option<String>,
    pub permissions: Vec<String>,
    pub installed: bool,
    /// .wasm 资产下载 URL
    pub download_url: String,
    /// 资产文件大小（字节）
    pub asset_size: u64,
    /// Release tag
    pub release_tag: String,
    /// 是否为预发布版本
    pub prerelease: bool,
}

/// 已安装插件的元数据
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginMeta {
    /// 来源类型: "release" / "url" / "zip" / "toml" / "dir"
    pub source_type: String,
    /// 来源仓库 owner/name
    pub repo_owner: Option<String>,
    pub repo_name: Option<String>,
    /// 安装时的 Release tag（版本标识）
    pub release_tag: Option<String>,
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
    pub download_url: String,
    pub release_tag: String,
}

// ═══════════════════════════════════════════════════════════
// 仓库注册表读写
// ═══════════════════════════════════════════════════════════

/// 从仓库 URL 解析出 owner/name/base_url
///
/// 支持格式：
///   https://github.com/owner/repo
///   https://github.com/owner/repo.git
///   https://github.com/owner/repo/
///   https://git.example.com/owner/repo  （Gitea/Forgejo/GitLab）
pub fn parse_repo_url(url: &str) -> Result<PluginRepo, String> {
    let url = url.trim().trim_end_matches('/').trim_end_matches(".git");

    // 找到 host 和路径
    let after_scheme = url
        .find("://")
        .map(|i| &url[i + 3..])
        .ok_or_else(|| format!("无效 URL: {url}"))?;

    let slash_pos = after_scheme
        .find('/')
        .ok_or_else(|| format!("URL 中找不到 owner/name: {url}"))?;
    let host = &after_scheme[..slash_pos];
    let path = after_scheme[slash_pos + 1..].trim_matches('/');

    let parts: Vec<&str> = path.split('/').collect();
    if parts.len() < 2 {
        return Err(format!("URL 路径需要至少 owner/name: {url}"));
    }
    let owner = parts[0].to_string();
    let name = parts[1].to_string();

    // 判断是否 GitHub
    let base_url = if host == "github.com" {
        "https://api.github.com".to_string()
    } else {
        format!("https://{host}/api/v1")
    };

    Ok(PluginRepo {
        owner,
        name,
        branch: "main".to_string(),
        enabled: true,
        base_url,
    })
}

fn repos_config_path() -> PathBuf {
    crate::paths::config_dir().join("plugin_repos.toml")
}

pub fn load_registry() -> RepoRegistry {
    let path = repos_config_path();
    if let Ok(content) = std::fs::read_to_string(&path) {
        toml::from_str(&content).unwrap_or_default()
    } else {
        let registry = default_registry();
        save_registry(&registry);
        registry
    }
}

pub fn save_registry(registry: &RepoRegistry) {
    let path = repos_config_path();
    let _ = std::fs::create_dir_all(path.parent().unwrap());
    let content = toml::to_string_pretty(registry).unwrap_or_default();
    let _ = std::fs::write(&path, content);
}

fn default_registry() -> RepoRegistry {
    RepoRegistry { repos: Vec::new() }
}

// ═══════════════════════════════════════════════════════════
// 插件发现（GitHub Release API）
// ═══════════════════════════════════════════════════════════

/// 发现所有仓库中的可用插件
pub fn discover_available() -> Result<Vec<DiscoverablePlugin>, String> {
    let registry = load_registry();
    let installed = get_installed_meta();
    let mut all_plugins = Vec::new();

    for repo in &registry.repos {
        if !repo.enabled {
            continue;
        }
        match scan_releases(repo) {
            Ok(mut plugins) => {
                for p in &mut plugins {
                    if let Some(meta) = installed.get(&p.plugin_id) {
                        p.installed = meta.release_tag.as_deref() == Some(&p.release_tag);
                    }
                }
                all_plugins.extend(plugins);
            }
            Err(e) => {
                tracing::warn!("扫描 {}/{} Releases 失败: {e}", repo.owner, repo.name);
            }
        }
    }

    Ok(all_plugins)
}

/// 查询 Releases API，从 .wasm 资产中发现插件
///
/// 支持 GitHub / Gitea / Forgejo / GitLab 等兼容 API 端点。
/// base_url 决定实际请求地址：
///   GitHub:    https://api.github.com/repos/{owner}/{name}/releases
///   Gitea:     https://git.example.com/api/v1/repos/{owner}/{name}/releases
fn scan_releases(repo: &PluginRepo) -> Result<Vec<DiscoverablePlugin>, String> {
    let base = repo.base_url.trim_end_matches('/');
    let api_url = format!("{}/repos/{}/{}/releases", base, repo.owner, repo.name);

    let body = http_get_json(&api_url)?;
    let releases: Vec<GhRelease> =
        serde_json::from_str(&body).map_err(|e| format!("解析 Release JSON: {e}"))?;

    let mut plugins = Vec::new();

    for release in &releases {
        if release.draft {
            continue;
        }

        // 在 assets 中查找 plugin.toml 和 .wasm 文件
        let toml_asset = release.assets.iter().find(|a| a.name == "plugin.toml");
        let wasm_asset = release.assets.iter().find(|a| a.name.ends_with(".wasm"));

        // 方式 1：Release 同时包含 plugin.toml 和 .wasm 资产
        if let (Some(toml_a), Some(wasm_a)) = (toml_asset, wasm_asset) {
            let toml_url = &toml_a.browser_download_url;
            let wasm_url = &wasm_a.browser_download_url;

            if let Ok(toml_content) = http_get_text(&toml_url) {
                if let Ok(manifest) = crate::wasm::manifest::parse_manifest(&toml_content) {
                    let perms: Vec<String> = manifest
                        .permissions
                        .iter()
                        .map(|p| p.name.clone())
                        .collect();
                    plugins.push(DiscoverablePlugin {
                        repo_owner: repo.owner.clone(),
                        repo_name: repo.name.clone(),
                        plugin_id: manifest.plugin.id,
                        name: manifest.plugin.name,
                        version: manifest.plugin.version,
                        description: manifest.plugin.description,
                        author: manifest.plugin.author,
                        permissions: perms,
                        installed: false,
                        download_url: wasm_url.clone(),
                        asset_size: wasm_a.size,
                        release_tag: release.tag_name.clone(),
                        prerelease: release.prerelease,
                    });
                    continue;
                }
            }
        }

        // 方式 2：Release body 中嵌入 plugin.toml 元数据（TOML 代码块）
        if let (Some(body), Some(wasm_a)) = (&release.body, wasm_asset) {
            if let Some(toml_content) = extract_toml_from_body(body) {
                if let Ok(manifest) = crate::wasm::manifest::parse_manifest(&toml_content) {
                    let perms: Vec<String> = manifest
                        .permissions
                        .iter()
                        .map(|p| p.name.clone())
                        .collect();
                    let wasm_url = &wasm_a.browser_download_url;
                    plugins.push(DiscoverablePlugin {
                        repo_owner: repo.owner.clone(),
                        repo_name: repo.name.clone(),
                        plugin_id: manifest.plugin.id,
                        name: manifest.plugin.name,
                        version: manifest.plugin.version,
                        description: manifest.plugin.description.or_else(|| release.name.clone()),
                        author: manifest.plugin.author,
                        permissions: perms,
                        installed: false,
                        download_url: wasm_url.clone(),
                        asset_size: wasm_a.size,
                        release_tag: release.tag_name.clone(),
                        prerelease: release.prerelease,
                    });
                }
            }
        }
    }

    Ok(plugins)
}

/// 从 Release body 中提取 ```toml ... ``` 代码块
fn extract_toml_from_body(body: &str) -> Option<String> {
    let start_marker = "```toml";
    let end_marker = "```";

    let start = body.find(start_marker)? + start_marker.len();
    let end = body[start..].find(end_marker)? + start;
    let content = body[start..end].trim();
    if content.contains("[plugin]") {
        Some(content.to_string())
    } else {
        None
    }
}

// ═══════════════════════════════════════════════════════════
// 从 Release 安装
// ═══════════════════════════════════════════════════════════

/// 从仓库 Release 安装指定插件
pub fn install_from_repo(
    owner: &str,
    name: &str,
    plugin_id: &str,
    download_url: &str,
    release_tag: &str,
) -> Result<(), String> {
    // 1. 下载 .wasm 文件
    let wasm_bytes = http_get_bytes(download_url)?;
    tracing::info!(
        "下载 {}/{} Release {} 的 .wasm: {} 字节",
        owner,
        name,
        release_tag,
        wasm_bytes.len()
    );

    // 2. 从同 Release 获取 plugin.toml
    let toml_url = download_url
        .rsplit_once('/')
        .map(|(base, _)| format!("{}/plugin.toml", base))
        .unwrap_or_default();
    let toml_content =
        http_get_text(&toml_url).map_err(|e| format!("下载 plugin.toml 失败: {e}"))?;

    // 3. 写入 plugins/<id>/
    let target_dir = crate::paths::plugins_dir().join(plugin_id);
    std::fs::create_dir_all(&target_dir).map_err(|e| format!("创建目录: {e}"))?;

    let manifest = crate::wasm::manifest::parse_manifest(&toml_content)
        .map_err(|e| format!("解析 plugin.toml: {e}"))?;
    let wasm_filename = manifest.entry.wasm.as_deref().unwrap_or("plugin.wasm");

    std::fs::write(target_dir.join("plugin.toml"), &toml_content)
        .map_err(|e| format!("写入 plugin.toml: {e}"))?;
    std::fs::write(target_dir.join(wasm_filename), &wasm_bytes)
        .map_err(|e| format!("写入 {wasm_filename}: {e}"))?;

    // 4. 写入元数据（版本 tag + SHA-256）
    let content_hash = compute_dir_hash(&target_dir);
    let meta = PluginMeta {
        source_type: "release".into(),
        repo_owner: Some(owner.into()),
        repo_name: Some(name.into()),
        release_tag: Some(release_tag.into()),
        installed_at: now_secs(),
        content_hash,
    };
    let meta_json = serde_json::to_string_pretty(&meta).unwrap_or_default();
    let _ = std::fs::write(target_dir.join(".xiyuan_meta.json"), meta_json);

    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 更新检测（版本 tag 比对）
// ═══════════════════════════════════════════════════════════

/// 检查所有已安装插件的可用更新
pub fn check_updates() -> Result<Vec<PluginUpdateInfo>, String> {
    let available = discover_available()?;
    let installed = get_installed_meta();
    let mut updates = Vec::new();

    for plugin in &available {
        if let Some(meta) = installed.get(&plugin.plugin_id) {
            let current_tag = meta.release_tag.as_deref().unwrap_or("");
            if !current_tag.is_empty() && current_tag != plugin.release_tag {
                updates.push(PluginUpdateInfo {
                    plugin_id: plugin.plugin_id.clone(),
                    current_version: current_tag.to_string(),
                    latest_version: plugin.release_tag.clone(),
                    repo_owner: plugin.repo_owner.clone(),
                    repo_name: plugin.repo_name.clone(),
                    download_url: plugin.download_url.clone(),
                    release_tag: plugin.release_tag.clone(),
                });
            }
        }
    }

    Ok(updates)
}

/// 更新单个插件（从 Release 重新下载）
pub fn update_plugin(plugin_id: &str, download_url: &str, release_tag: &str) -> Result<(), String> {
    let meta_path = crate::paths::plugins_dir()
        .join(plugin_id)
        .join(".xiyuan_meta.json");
    let meta: PluginMeta = if let Ok(content) = std::fs::read_to_string(&meta_path) {
        serde_json::from_str(&content).map_err(|e| format!("解析元数据: {e}"))?
    } else {
        return Err("插件无元数据".into());
    };

    let repo_owner = meta.repo_owner.ok_or("无来源仓库")?;
    let repo_name = meta.repo_name.ok_or("无来源仓库")?;

    // 删除旧版本
    let _ = std::fs::remove_dir_all(crate::paths::plugins_dir().join(plugin_id));

    // 重新安装
    install_from_repo(
        &repo_owner,
        &repo_name,
        plugin_id,
        download_url,
        release_tag,
    )
}

// ═══════════════════════════════════════════════════════════
// 镜像 URL 重写
// ═══════════════════════════════════════════════════════════
// 工具函数
// ═══════════════════════════════════════════════════════════

/// 获取所有已安装插件的元数据（plugin_id → meta）
fn get_installed_meta() -> std::collections::HashMap<String, PluginMeta> {
    let mut map = std::collections::HashMap::new();
    let plugins_dir = Path::new("plugins");
    if !plugins_dir.exists() {
        return map;
    }
    if let Ok(entries) = std::fs::read_dir(plugins_dir) {
        for entry in entries.flatten() {
            let path = entry.path();
            let meta_path = path.join(".xiyuan_meta.json");
            let toml_path = path.join("plugin.toml");
            if toml_path.exists() {
                if let Ok(content) = std::fs::read_to_string(&toml_path) {
                    if let Ok(manifest) = crate::wasm::manifest::parse_manifest(&content) {
                        let meta = if let Ok(mc) = std::fs::read_to_string(&meta_path) {
                            serde_json::from_str(&mc).unwrap_or(PluginMeta {
                                source_type: "unknown".into(),
                                repo_owner: None,
                                repo_name: None,
                                release_tag: None,
                                installed_at: 0,
                                content_hash: String::new(),
                            })
                        } else {
                            PluginMeta {
                                source_type: "unknown".into(),
                                repo_owner: None,
                                repo_name: None,
                                release_tag: None,
                                installed_at: 0,
                                content_hash: String::new(),
                            }
                        };
                        map.insert(manifest.plugin.id, meta);
                    }
                }
            }
        }
    }
    map
}

/// 计算目录内容的 SHA-256（plugin.toml + .wasm 文件）
fn compute_dir_hash(dir: &Path) -> String {
    use sha2::{Digest, Sha256};
    let mut hasher = Sha256::new();

    let toml_path = dir.join("plugin.toml");
    if let Ok(content) = std::fs::read(&toml_path) {
        hasher.update(&content);
    }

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

fn now_secs() -> u64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs()
}

/// HTTP GET JSON（GitHub API 风格，带 User-Agent）
fn http_get_json(url: &str) -> Result<String, String> {
    let client = reqwest::blocking::Client::new();
    let resp = client
        .get(url)
        .header("User-Agent", "XiYuanMailbox-PluginRegistry/1.0")
        .header("Accept", "application/vnd.github.v3+json")
        .send()
        .map_err(|e| format!("HTTP: {e}"))?;

    if resp.status().is_success() {
        resp.text().map_err(|e| format!("读取: {e}"))
    } else {
        Err(format!("HTTP {}: {}", resp.status(), url))
    }
}

/// HTTP GET 文本
fn http_get_text(url: &str) -> Result<String, String> {
    let resp = reqwest::blocking::get(url).map_err(|e| format!("HTTP: {e}"))?;
    if resp.status().is_success() {
        resp.text().map_err(|e| format!("读取: {e}"))
    } else {
        Err(format!("HTTP {}: {}", resp.status(), url))
    }
}

/// HTTP GET 字节
fn http_get_bytes(url: &str) -> Result<Vec<u8>, String> {
    let resp = reqwest::blocking::get(url).map_err(|e| format!("HTTP: {e}"))?;
    if resp.status().is_success() {
        resp.bytes()
            .map(|b| b.to_vec())
            .map_err(|e| format!("读取: {e}"))
    } else {
        Err(format!("HTTP {}: {}", resp.status(), url))
    }
}

// ═══════════════════════════════════════════════════════════
// 向后兼容：旧的 ZIP 扫描接口（标记废弃）
// ═══════════════════════════════════════════════════════════

/// [废弃] 从本地目录安装，委托到 api::install_from_prepared_dir
pub fn install_from_dir(dir: &Path) -> Result<(), String> {
    crate::api::copy_dir_recursive_api(
        dir,
        &crate::paths::plugins_dir().join(dir.file_name().unwrap_or_default()),
    )
    .map_err(|e| format!("复制目录: {e}"))?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_extract_toml_from_body() {
        let body = r#"Some text before

```toml
[plugin]
id = "com.example.test"
name = "Test Plugin"
version = "1.0.0"

[entry]
wasm = "plugin.wasm"
```

Some text after"#;

        let toml = extract_toml_from_body(body).unwrap();
        assert!(toml.contains("[plugin]"));
        assert!(toml.contains("com.example.test"));
    }

    #[test]
    fn test_extract_toml_no_block() {
        assert!(extract_toml_from_body("no code blocks here").is_none());
    }

    #[test]
    fn test_extract_toml_wrong_language() {
        let body = "```rust\nfn main() {}\n```";
        assert!(extract_toml_from_body(body).is_none());
    }

    #[test]
    fn test_meta_serialization() {
        let meta = PluginMeta {
            source_type: "release".into(),
            repo_owner: Some("test".into()),
            repo_name: Some("repo".into()),
            release_tag: Some("v1.0.0".into()),
            installed_at: 1700000000,
            content_hash: "abc123".into(),
        };
        let json = serde_json::to_string(&meta).unwrap();
        let parsed: PluginMeta = serde_json::from_str(&json).unwrap();
        assert_eq!(parsed.release_tag, Some("v1.0.0".into()));
    }

    #[test]
    fn test_parse_github_url() {
        let repo = parse_repo_url("https://github.com/Microbiosis/xiyuan-plugins").unwrap();
        assert_eq!(repo.owner, "Microbiosis");
        assert_eq!(repo.name, "xiyuan-plugins");
        assert_eq!(repo.base_url, "https://api.github.com");
        assert_eq!(repo.branch, "main");
    }

    #[test]
    fn test_parse_github_url_with_git_suffix() {
        let repo = parse_repo_url("https://github.com/Microbiosis/xiyuan-plugins.git").unwrap();
        assert_eq!(repo.owner, "Microbiosis");
        assert_eq!(repo.name, "xiyuan-plugins");
    }

    #[test]
    fn test_parse_github_url_with_trailing_slash() {
        let repo = parse_repo_url("https://github.com/Microbiosis/xiyuan-plugins/").unwrap();
        assert_eq!(repo.owner, "Microbiosis");
        assert_eq!(repo.name, "xiyuan-plugins");
    }

    #[test]
    fn test_parse_gitea_url() {
        let repo = parse_repo_url("https://git.example.com/user/plugins").unwrap();
        assert_eq!(repo.owner, "user");
        assert_eq!(repo.name, "plugins");
        assert_eq!(repo.base_url, "https://git.example.com/api/v1");
    }

    #[test]
    fn test_parse_invalid_url() {
        assert!(parse_repo_url("not-a-url").is_err());
        assert!(parse_repo_url("https://github.com/only-owner").is_err());
    }
}
