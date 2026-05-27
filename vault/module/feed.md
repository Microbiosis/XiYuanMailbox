# feed

> 插件订阅源管理

## 文件

`feed.rs`（单文件模块）

## 全局状态

`OnceLock<RwLock<PluginRegistry>>`

## 核心结构

```rust
struct FeedEntry { id, title, summary, content, author, published, link, categories }
struct SubscriptionFeed { id, title, url, entries, last_fetched, etag }
struct PluginRegistry { plugins, feed_url, last_updated }
```

## Lua API

```lua
ext.feed.install(plugin_id)          → InstallResult
ext.feed.subscribe(url)              → SubscriptionFeed
ext.feed.list_installed()            → [PluginInfo]
ext.feed.list_feeds()                → [SubscriptionFeed]
ext.feed.list_available()            → [FeedEntry]
ext.feed.install_from_feed(url)      → InstallResult
```

## 设计模式

[[全局状态模式]]

## 关联

- [[manifest]] — 插件清单解析
- [[tls]] — HTTPS 请求
