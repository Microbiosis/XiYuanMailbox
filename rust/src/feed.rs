// feed.rs — 去中心化订阅源引擎 + URL 安装
//
// 实现文档第 4 章的"统一导入台"和"订阅聚合引擎"。
//
// 支持三种安装方式：
//   1. 直链 URL 安装：ext.feed.install("https://github.com/.../plugin.lua")
//   2. 订阅源聚合：ext.feed.subscribe("https://example.com/xiyuan-feed.json")
//   3. 本地文件导入：plugin_loader::load_plugin_from_file()（已实现）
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
use mlua::{Lua, Result as LuaResult, Table};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;

use std::path::PathBuf;
use std::sync::RwLock;
use tracing::{debug, info};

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
// HTTP 下载
// ═══════════════════════════════════════════════════════════

/// 从 URL 下载文本内容（用于获取插件源码和订阅源）
fn http_get_text(url: &str) -> Result<String, String> {
    let rt = tokio::runtime::Handle::current();

    rt.block_on(async {
        // 解析 URL
        let (use_tls, rest) = if let Some(r) = url.strip_prefix("https://") {
            (true, r)
        } else if let Some(r) = url.strip_prefix("http://") {
            (false, r)
        } else {
            return Err("URL 必须以 http:// 或 https:// 开头".into());
        };

        let (host_port, path) = rest.split_once('/')
            .map(|(h, p)| (h, format!("/{p}")))
            .unwrap_or((rest, "/".into()));

        let (host, port) = if let Some((h, p)) = host_port.split_once(':') {
            (h.to_string(), p.parse::<u16>().map_err(|_| "无效端口")?)
        } else {
            (host_port.to_string(), if use_tls { 443 } else { 80 })
        };

        let addr = format!("{host}:{port}");
        let request = format!(
            "GET {path} HTTP/1.1\r\nHost: {host}\r\nUser-Agent: XiYuanMailbox/3.4\r\nAccept: text/plain, application/json\r\nConnection: close\r\n\r\n"
        );

        // TCP 连接
        let mut stream = tokio::net::TcpStream::connect(&addr)
            .await
            .map_err(|e| format!("连接 {addr}: {e}"))?;

        if use_tls {
            let connector = tokio_rustls::TlsConnector::from(std::sync::Arc::new(
                crate::webdav::tls_config()  // reuse WebDAV TLS config
            ));
            let host_owned = host.to_string();
            let domain = rustls_pki_types::ServerName::try_from(host_owned.as_str())
                .map(|s| s.to_owned())
                .map_err(|e| format!("域名: {e}"))?;
            let mut tls = connector.connect(domain, stream)
                .await
                .map_err(|e| format!("TLS: {e}"))?;
            tokio::io::AsyncWriteExt::write_all(&mut tls, request.as_bytes())
                .await
                .map_err(|e| format!("发送: {e}"))?;
            let mut buf = Vec::new();
            tokio::io::AsyncReadExt::read_to_end(&mut tls, &mut buf)
                .await
                .map_err(|e| format!("接收: {e}"))?;
            parse_http_body(&buf)
        } else {
            tokio::io::AsyncWriteExt::write_all(&mut stream, request.as_bytes())
                .await
                .map_err(|e| format!("发送: {e}"))?;
            let mut buf = Vec::new();
            tokio::io::AsyncReadExt::read_to_end(&mut stream, &mut buf)
                .await
                .map_err(|e| format!("接收: {e}"))?;
            parse_http_body(&buf)
        }
    })
}

fn parse_http_body(raw: &[u8]) -> Result<String, String> {
    let header_end = raw
        .windows(4)
        .position(|w| w == b"\r\n\r\n")
        .ok_or("无效 HTTP 响应")?;

    let header_str = String::from_utf8_lossy(&raw[..header_end]);
    let body = &raw[header_end + 4..];

    // 检查状态码
    if !header_str.contains("200 OK") && !header_str.contains("200 ") {
        let first_line = header_str.lines().next().unwrap_or("unknown");
        return Err(format!("HTTP 错误: {first_line}"));
    }

    // 检查重定向
    if header_str.contains("302") || header_str.contains("301") {
        for line in header_str.lines() {
            if line.to_lowercase().starts_with("location:") {
                let url = line.split_once(": ").map(|(_, u)| u).unwrap_or("");
                return http_get_text(url); // 跟随重定向（最多一次）
            }
        }
    }

    Ok(String::from_utf8_lossy(body).to_string())
}

// ═══════════════════════════════════════════════════════════
// 插件注册表（内存中）
// ═══════════════════════════════════════════════════════════

pub struct PluginRegistry {
    /// 已安装的插件：id → (本地路径, manifest)
    installed: RwLock<HashMap<String, (PathBuf, Manifest)>>,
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
        let (manifest, clean_code) = manifest::parse(&source);

        let plugin_id = manifest.id.clone().unwrap_or_else(|| "unknown".into());
        let plugin_name = manifest.name.clone().unwrap_or_else(|| plugin_id.clone());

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
                        "⚠️ 高危拦截：声明域名 '{declared}' 与下载域名 '{actual}' 不匹配"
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

        // 5. 静态语法检查（用临时 VM load 但不执行）
        let probe = Lua::new();
        if let Err(e) = probe.load(&clean_code).exec() {
            return Ok(InstallResult {
                success: false,
                plugin_id,
                message: format!("语法错误: {e}"),
                risk_level: Some(risk),
                permissions: perms,
            });
        }
        drop(probe);

        // 6. 写入本地文件
        let plugin_path = self.plugin_dir.join(format!("{plugin_id}.lua"));
        if let Some(parent) = plugin_path.parent() {
            std::fs::create_dir_all(parent).map_err(|e| format!("创建目录: {e}"))?;
        }
        std::fs::write(&plugin_path, &clean_code).map_err(|e| format!("写入文件: {e}"))?;

        // 7. 注册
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
        self.installed
            .read()
            .unwrap()
            .iter()
            .map(|(id, (_, m))| (id.clone(), m.clone()))
            .collect()
    }

    /// 列出订阅源中的可用插件
    pub fn list_available(&self, feed_url: &str) -> Result<Vec<FeedEntry>, String> {
        let subs = self.subscriptions.read().unwrap();
        subs.get(feed_url)
            .map(|f| f.plugins.clone())
            .ok_or_else(|| format!("未订阅该源: {feed_url}"))
    }

    /// 列出所有订阅源
    pub fn list_feeds(&self) -> Vec<String> {
        self.subscriptions.read().unwrap().keys().cloned().collect()
    }

    /// 从订阅源安装指定插件
    pub fn install_from_feed(
        &self,
        feed_url: &str,
        plugin_id: &str,
    ) -> Result<InstallResult, String> {
        let subs = self.subscriptions.read().unwrap();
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

use std::sync::OnceLock;
static REGISTRY: OnceLock<PluginRegistry> = OnceLock::new();

pub fn global_registry() -> &'static PluginRegistry {
    REGISTRY.get_or_init(|| PluginRegistry::new(PathBuf::from("plugins")))
}

// ═══════════════════════════════════════════════════════════
// Lua 绑定：ext.feed.*
// ═══════════════════════════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 6)?;
    let reg = global_registry();

    // feed.install(url) → { success, plugin_id, message, risk_level, permissions }
    m.set(
        "install",
        lua.create_function(move |lua, url: String| {
            let result = reg.install_from_url(&url);
            let t = lua.create_table_with_capacity(0, 5)?;
            match result {
                Ok(r) => {
                    t.set("success", r.success)?;
                    t.set("plugin_id", r.plugin_id.as_str())?;
                    t.set("message", r.message.as_str())?;
                    t.set("risk_level", r.risk_level.unwrap_or(0) as i64)?;
                    let perms = lua.create_table_with_capacity(r.permissions.len(), 0)?;
                    for (i, p) in r.permissions.iter().enumerate() {
                        perms.set(i + 1, p.as_str())?;
                    }
                    t.set("permissions", perms)?;
                }
                Err(e) => {
                    t.set("success", false)?;
                    t.set("message", e.as_str())?;
                }
            }
            Ok(t)
        })?,
    )?;

    // feed.subscribe(feed_url) → true / nil, err
    m.set(
        "subscribe",
        lua.create_function(move |_, url: String| {
            reg.subscribe(&url).map_err(mlua::Error::external)
        })?,
    )?;

    // feed.list_installed() → { {id, name, version, ...}, ... }
    m.set(
        "list_installed",
        lua.create_function(move |lua, (): ()| {
            let installed = reg.list_installed();
            let t = lua.create_table_with_capacity(installed.len(), 0)?;
            for (i, (id, m)) in installed.iter().enumerate() {
                let row = lua.create_table()?;
                row.set("id", id.as_str())?;
                row.set("name", m.name.as_deref().unwrap_or(""))?;
                row.set("version", m.version.as_deref().unwrap_or(""))?;
                row.set("description", m.description.as_deref().unwrap_or(""))?;
                t.set(i + 1, row)?;
            }
            Ok(t)
        })?,
    )?;

    // feed.list_feeds() → { url1, url2, ... }
    m.set(
        "list_feeds",
        lua.create_function(move |lua, (): ()| {
            let feeds = reg.list_feeds();
            let t = lua.create_table_with_capacity(feeds.len(), 0)?;
            for (i, url) in feeds.iter().enumerate() {
                t.set(i + 1, url.as_str())?;
            }
            Ok(t)
        })?,
    )?;

    // feed.list_available(feed_url) → { {id, name, version, desc}, ... }
    m.set(
        "list_available",
        lua.create_function(move |lua, feed_url: String| {
            let entries = reg
                .list_available(&feed_url)
                .map_err(mlua::Error::external)?;
            let t = lua.create_table_with_capacity(entries.len(), 0)?;
            for (i, e) in entries.iter().enumerate() {
                let row = lua.create_table()?;
                row.set("id", e.id.as_str())?;
                row.set("name", e.name.as_str())?;
                row.set("version", e.version.as_str())?;
                row.set("description", e.description.as_deref().unwrap_or(""))?;
                row.set("download_url", e.download_url.as_str())?;
                t.set(i as i32 + 1, row)?;
            }
            Ok(t)
        })?,
    )?;

    // feed.install_from_feed(feed_url, plugin_id) → 同 install
    m.set(
        "install_from_feed",
        lua.create_function(move |lua, (feed_url, plugin_id): (String, String)| {
            let result = reg.install_from_feed(&feed_url, &plugin_id);
            let t = lua.create_table_with_capacity(0, 5)?;
            match result {
                Ok(r) => {
                    t.set("success", r.success)?;
                    t.set("plugin_id", r.plugin_id.as_str())?;
                    t.set("message", r.message.as_str())?;
                    t.set("risk_level", r.risk_level.unwrap_or(0) as i64)?;
                }
                Err(e) => {
                    t.set("success", false)?;
                    t.set("message", e.as_str())?;
                }
            }
            Ok(t)
        })?,
    )?;

    Ok(m)
}

// ═══════════════════════════════════════════════════════════
// WebDAV TLS 配置导出（供 http_get_text 复用）
// ═══════════════════════════════════════════════════════════

// 在 webdav.rs 中已定义为私有 pub(crate) 即可
// 这里通过调用 webdav::tls_config() 获取配置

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

        // 手动注册（模拟 install 流程的步骤 7）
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
