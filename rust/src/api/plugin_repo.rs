// api/plugin_repo.rs — 插件仓库管理与发现/安装/更新

use serde::{Deserialize, Serialize};

use super::plugin_lifecycle::load_plugin_to_runtime;

/// 仓库信息
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct RepoInfo {
    pub owner: String,
    pub name: String,
    pub branch: String,
    pub enabled: bool,
    pub base_url: String,
}

/// 可发现的插件信息
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct DiscoverablePluginInfo {
    pub repo_owner: String,
    pub repo_name: String,
    pub plugin_id: String,
    pub name: String,
    pub version: String,
    pub description: Option<String>,
    pub author: Option<String>,
    pub permissions: Vec<String>,
    pub installed: bool,
    pub download_url: String,
    pub asset_size: u64,
    pub release_tag: String,
    pub prerelease: bool,
}

/// 更新信息
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginUpdateInfoResult {
    pub plugin_id: String,
    pub current_version: String,
    pub latest_version: String,
    pub repo_owner: String,
    pub repo_name: String,
    pub download_url: String,
    pub release_tag: String,
}

/// 列出已配置的仓库
pub fn api_plugin_repo_list() -> anyhow::Result<Vec<RepoInfo>> {
    let registry = crate::plugin_registry::load_registry();
    Ok(registry
        .repos
        .iter()
        .map(|r| RepoInfo {
            owner: r.owner.clone(),
            name: r.name.clone(),
            branch: r.branch.clone(),
            enabled: r.enabled,
            base_url: r.base_url.clone(),
        })
        .collect())
}

/// 添加仓库
pub fn api_plugin_repo_add(
    owner: String,
    name: String,
    branch: Option<String>,
    base_url: Option<String>,
) -> anyhow::Result<bool> {
    let mut registry = crate::plugin_registry::load_registry();
    if registry
        .repos
        .iter()
        .any(|r| r.owner == owner && r.name == name)
    {
        return Err(anyhow::anyhow!("仓库 {owner}/{name} 已存在"));
    }
    registry.repos.push(crate::plugin_registry::PluginRepo {
        owner,
        name,
        branch: branch.unwrap_or_else(|| "main".into()),
        enabled: true,
        base_url: base_url.unwrap_or_else(|| "https://api.github.com".into()),
    });
    crate::plugin_registry::save_registry(&registry);
    Ok(true)
}

/// 从 URL 添加仓库（一键导入）
pub fn api_plugin_repo_add_from_url(url: String) -> anyhow::Result<bool> {
    let repo = crate::plugin_registry::parse_repo_url(&url).map_err(|e| anyhow::anyhow!("{e}"))?;
    let mut registry = crate::plugin_registry::load_registry();
    if registry
        .repos
        .iter()
        .any(|r| r.owner == repo.owner && r.name == repo.name)
    {
        return Err(anyhow::anyhow!("仓库 {}/{} 已存在", repo.owner, repo.name));
    }
    registry.repos.push(repo);
    crate::plugin_registry::save_registry(&registry);
    Ok(true)
}

/// 删除仓库
pub fn api_plugin_repo_remove(owner: String, name: String) -> anyhow::Result<bool> {
    let mut registry = crate::plugin_registry::load_registry();
    registry
        .repos
        .retain(|r| !(r.owner == owner && r.name == name));
    crate::plugin_registry::save_registry(&registry);
    Ok(true)
}

/// 切换仓库启用状态
pub fn api_plugin_repo_toggle(owner: String, name: String, enabled: bool) -> anyhow::Result<bool> {
    let mut registry = crate::plugin_registry::load_registry();
    if let Some(repo) = registry
        .repos
        .iter_mut()
        .find(|r| r.owner == owner && r.name == name)
    {
        repo.enabled = enabled;
        crate::plugin_registry::save_registry(&registry);
        Ok(true)
    } else {
        Err(anyhow::anyhow!("仓库 {owner}/{name} 未找到"))
    }
}

/// 发现所有仓库中的可用插件
pub fn api_plugin_discover() -> anyhow::Result<Vec<DiscoverablePluginInfo>> {
    let plugins =
        crate::plugin_registry::discover_available().map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(plugins
        .into_iter()
        .map(|p| DiscoverablePluginInfo {
            repo_owner: p.repo_owner,
            repo_name: p.repo_name,
            plugin_id: p.plugin_id,
            name: p.name,
            version: p.version,
            description: p.description,
            author: p.author,
            permissions: p.permissions,
            installed: p.installed,
            download_url: p.download_url,
            asset_size: p.asset_size,
            release_tag: p.release_tag,
            prerelease: p.prerelease,
        })
        .collect())
}

/// 从仓库 Release 安装插件
pub fn api_plugin_install_from_repo(
    owner: String,
    name: String,
    plugin_id: String,
    download_url: String,
    release_tag: String,
) -> anyhow::Result<bool> {
    crate::plugin_registry::install_from_repo(
        &owner,
        &name,
        &plugin_id,
        &download_url,
        &release_tag,
    )
    .map_err(|e| anyhow::anyhow!("{e}"))?;

    load_plugin_to_runtime(&plugin_id);
    Ok(true)
}

/// 检查可用更新
pub fn api_plugin_check_updates() -> anyhow::Result<Vec<PluginUpdateInfoResult>> {
    let updates = crate::plugin_registry::check_updates().map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(updates
        .into_iter()
        .map(|u| PluginUpdateInfoResult {
            plugin_id: u.plugin_id,
            current_version: u.current_version,
            latest_version: u.latest_version,
            repo_owner: u.repo_owner,
            repo_name: u.repo_name,
            download_url: u.download_url,
            release_tag: u.release_tag,
        })
        .collect())
}

/// 更新插件（从 Release 重新下载）
pub fn api_plugin_update(
    plugin_id: String,
    download_url: String,
    release_tag: String,
) -> anyhow::Result<bool> {
    crate::plugin_registry::update_plugin(&plugin_id, &download_url, &release_tag)
        .map_err(|e| anyhow::anyhow!("{e}"))?;

    load_plugin_to_runtime(&plugin_id);
    Ok(true)
}
