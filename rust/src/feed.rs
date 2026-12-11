// feed.rs — 去中心化订阅源引擎 + URL 安装
//
// 支持三种安装方式：
//   1. 直链 URL 安装
//   2. 订阅源聚合
//   3. 本地文件导入
//
// 订阅源格式 (JSON)：
//   {
//     "name": "汐源官方插件源",
//     "version": 1,
//     "plugins": [
//       {
//         "id": "com.github.user.plugin",
//         "name": "插件名",
//         "version": "1.0.0",
//         "description": "描述",
//         "download_url": "https://github.com/user/plugin/releases/.../plugin.lua",
//         "checksum": "sha256:abc123..."
//       }
//     ]
//   }

use crate::manifest::{self, Manifest, Permission};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;

use std::path::PathBuf;
use std::sync::RwLock;
use std::time::Duration;
use tracing::{debug, info};

const HTTP_TIMEOUT: Duration = Duration::from_secs(60);

// ═══════════════════════════════════════════════════════════
// 订阅源数据结构
// ═══════════════════════════════════════════════════════════

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct FeedEntry {
    pub id: String,
    pub name: String,
    pub version: String,
    #[serde(default)]
    pub description: Option<String>,
    pub download_url: String,
    #[serde(default)]
    pub checksum: Option<String>,
    #[serde(default)]
    pub permissions: Vec<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SubscriptionFeed {
    pub name: String,
    pub version: u32,
    pub plugins: Vec<FeedEntry>,
}

#[derive(Clone, Debug, Serialize)]
pub struct InstallResult {
    pub success: bool,
    pub plugin_id: String,
    pub message: String,
    pub risk_level: Option<u8>,
    pub permissions: Vec<String>,
}

// ═══════════════════════════════════════════════════════════
// HTTP 下载（统一走 net::http）
// ═══════════════════════════════════════════════════════════

/// 从 URL 下载文本内容（用于获取插件源码和订阅源）
fn http_get_text(url: &str) -> Result<String, String> {
    crate::net::http::get_text_with(url, HTTP_TIMEOUT, "XiYuanMailbox/3.5")
}

// ═══════════════════════════════════════════════════════════
// 插件注册表（内存中）
// ═══════════════════════════════════════════════════════════

pub struct PluginRegistry {
    /// 已安装的插件：id → (本地路径, manifest)
    pub installed: RwLock<HashMap<String, (PathBuf, Manifest)>>,
    /// 已订阅的源：url → SubscriptionFeed
    subscriptions: RwLock<HashMap<String, SubscriptionFeed>>,
    /// 插件目录
    plugin_dir: PathBuf,
}

impl PluginRegistry {
    pub fn new(plugin_dir: PathBuf) -> Self {
        Self {
            installed: RwLock::new(HashMap::new()),
            subscriptions: RwLock::new(HashMap::new()),
            plugin_dir,
        }
    }

    /// 从 URL 安装插件（统一安全管道）
    pub fn install_from_url(&self, url: &str) -> Result<InstallResult, String> {
        info!("安装插件: {url}");

        // 1. 下载源码
        let source = http_get_text(url)?;
        debug!("下载完成: {} 字节", source.len());

        // 2. 解析 manifest
        let (manifest, _clean_code) = manifest::parse(&source);

        let plugin_id = manifest.id_or("unknown");
        let plugin_name = manifest.name_or(&plugin_id);

        // 3. 域名校验
        if let Some(ref id) = manifest.id {
            let verify = manifest::verify_domain_id(id, Some(url));
            if let manifest::DomainVerify::Mismatch {
                ref declared,
                ref actual,
            } = verify
            {
                return Ok(InstallResult {
                    success: false,
                    plugin_id: id.clone(),
                    message: format!(
                        "高危拦截：声明域名 '{declared}' 与下载域名 '{actual}' 不匹配"
                    ),
                    risk_level: Some(10),
                    permissions: permissions_as_strings(&manifest.permissions),
                });
            }
        }

        // 4. 风险评分
        let risk = manifest::risk_assessment(&manifest);
        let perms: Vec<String> = manifest
            .permissions
            .iter()
            .map(|p| format!("{p:?}"))
            .collect();

        if risk >= 8 {
            return Ok(InstallResult {
                success: false,
                plugin_id,
                message: format!("风险评分 {risk}/10，需要用户手动确认"),
                risk_level: Some(risk),
                permissions: perms,
            });
        }

        // 5. 写入本地文件
        let plugin_path = self.plugin_dir.join(format!("{plugin_id}.lua"));
        if let Some(parent) = plugin_path.parent() {
            std::fs::create_dir_all(parent).map_err(|e| format!("创建目录: {e}"))?;
        }
        std::fs::write(&plugin_path, &_clean_code).map_err(|e| format!("写入文件: {e}"))?;

        // 6. 注册
        self.installed
            .write()
            .unwrap()
            .insert(plugin_id.clone(), (plugin_path.clone(), manifest));

        info!("插件已安装: {plugin_name} (风险 {risk}/10)");
        Ok(InstallResult {
            success: true,
            plugin_id,
            message: format!("{plugin_name} 安装成功"),
            risk_level: Some(risk),
            permissions: perms,
        })
    }

    /// 订阅源 URL
    pub fn subscribe(&self, feed_url: &str) -> Result<(), String> {
        info!("订阅源: {feed_url}");

        let json = http_get_text(feed_url)?;
        let feed: SubscriptionFeed =
            serde_json::from_str(&json).map_err(|e| format!("订阅源格式错误: {e}"))?;

        debug!("订阅源 '{}': {} 个插件", feed.name, feed.plugins.len());
        self.subscriptions
            .write()
            .unwrap()
            .insert(feed_url.to_string(), feed);

        Ok(())
    }

    /// 列出已安装的插件
    pub fn list_installed(&self) -> Vec<(String, Manifest)> {
        crate::read_or_recover(&self.installed, "Feed.installed")
            .iter()
            .map(|(id, (_, m))| (id.clone(), m.clone()))
            .collect()
    }

    /// 列出订阅源中的可用插件
    pub fn list_available(&self, feed_url: &str) -> Result<Vec<FeedEntry>, String> {
        let subs = crate::read_or_recover(&self.subscriptions, "Feed.subscriptions");
        subs.get(feed_url)
            .map(|f| f.plugins.clone())
            .ok_or_else(|| format!("未订阅该源: {feed_url}"))
    }

    /// 列出所有订阅源
    pub fn list_feeds(&self) -> Vec<String> {
        crate::read_or_recover(&self.subscriptions, "Feed.subscriptions")
            .keys()
            .cloned()
            .collect()
    }

    /// 从订阅源安装指定插件
    pub fn install_from_feed(
        &self,
        feed_url: &str,
        plugin_id: &str,
    ) -> Result<InstallResult, String> {
        let subs = crate::read_or_recover(&self.subscriptions, "Feed.subscriptions");
        let feed = subs
            .get(feed_url)
            .ok_or_else(|| format!("未订阅该源: {feed_url}"))?;

        let entry = feed
            .plugins
            .iter()
            .find(|p| p.id == plugin_id)
            .ok_or_else(|| format!("插件 '{plugin_id}' 不在该订阅源中"))?;

        self.install_from_url(&entry.download_url)
    }
}

fn permissions_as_strings(perms: &std::collections::HashSet<Permission>) -> Vec<String> {
    perms.iter().map(|p| format!("{p:?}")).collect()
}

// ═══════════════════════════════════════════════════════════
// 全局单例
// ═══════════════════════════════════════════════════════════

use std::sync::LazyLock;
static REGISTRY: LazyLock<PluginRegistry> =
    LazyLock::new(|| PluginRegistry::new(crate::paths::plugins_dir()));

pub fn global_registry() -> &'static PluginRegistry {
    &REGISTRY
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_manifest_parse_from_url_source() {
        let source = r#"
--@name: Test Plugin
--@id: com.github.test.plugin
--@version: 1.0.0
--@permission: network

return function() end
"#;
        let (manifest, _) = crate::manifest::parse(source);
        assert_eq!(manifest.name.as_deref(), Some("Test Plugin"));
        assert_eq!(manifest.id.as_deref(), Some("com.github.test.plugin"));
    }

    #[test]
    fn test_feed_deserialize() {
        let json = r#"{
            "name": "Test Feed",
            "version": 1,
            "plugins": [
                {
                    "id": "com.github.test.p",
                    "name": "Test P",
                    "version": "1.0.0",
                    "download_url": "https://github.com/test/p/releases/v1.lua"
                }
            ]
        }"#;
        let feed: SubscriptionFeed = serde_json::from_str(json).unwrap();
        assert_eq!(feed.name, "Test Feed");
        assert_eq!(feed.plugins.len(), 1);
        assert_eq!(feed.plugins[0].id, "com.github.test.p");
    }

    #[test]
    fn test_plugin_registry_install_list() {
        let dir = std::env::temp_dir().join("xiyan_test_registry");
        let _ = std::fs::create_dir_all(&dir);

        let reg = PluginRegistry::new(dir.clone());
        // 测试本地文件安装（模拟 source）
        let source = r#"
--@name: Test
--@id: com.test.p
--@version: 1.0
return {}
"#;
        let path = dir.join("com.test.p.lua");
        std::fs::write(&path, source).unwrap();

        // 手动注册（模拟 install 流程的步骤 6）
        let (m, _) = crate::manifest::parse(source);
        reg.installed
            .write()
            .unwrap()
            .insert("com.test.p".into(), (path, m));

        let installed = reg.list_installed();
        assert_eq!(installed.len(), 1);
        assert_eq!(installed[0].0, "com.test.p");

        let _ = std::fs::remove_dir_all(&dir);
    }
}
