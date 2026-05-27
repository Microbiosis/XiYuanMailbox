# feed

> 去中心化插件订阅源引擎 + URL 安装

## 文件

`feed.rs` (481 行, 单文件模块)

## 全局状态

`OnceLock<PluginRegistry>` (内部用 RwLock)

## 核心结构

```rust
struct FeedEntry { id, name, version, description, download_url, checksum, permissions }
struct SubscriptionFeed { name, version, plugins: Vec<FeedEntry> }
struct PluginRegistry { installed: RwLock<HashMap>, subscriptions: RwLock<HashMap>, plugin_dir: PathBuf }
struct InstallResult { success, plugin_id, message, risk_level, permissions }
```

## 订阅源 JSON 格式

```json
{
  "name": "汐源官方插件源",
  "version": 1,
  "plugins": [
    {
      "id": "com.github.user.plugin",
      "name": "插件名",
      "version": "1.0.0",
      "description": "描述",
      "download_url": "https://.../plugin.lua",
      "checksum": "sha256:abc123..."
    }
  ]
}
```

## Lua API

```lua
ext.feed.install(url)                      → {success, plugin_id, message, risk_level, permissions}
ext.feed.subscribe(feed_url)               → true
ext.feed.list_installed()                  → [{id, name, version, description}]
ext.feed.list_feeds()                      → [url]
ext.feed.list_available(feed_url)          → [{id, name, version, description, download_url}]
ext.feed.install_from_feed(feed_url, plugin_id) → {success, plugin_id, message, risk_level}
```

## 超时保护

HTTP 下载包裹 60s 超时：`tokio::time::timeout(Duration::from_secs(60), ...)`

## 设计模式

[[全局状态模式]]

## 关联

- [[manifest]] — 插件清单解析
- [[tls]] — HTTPS 请求
- [[I/O 隔离策略]] — 超时保护方案
