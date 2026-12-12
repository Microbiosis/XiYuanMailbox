# feed

> 最后核对：2026-12-12（依据：`rust/src/feed.rs`、`rust/src/net/http.rs`、`rust/src/manifest.rs`）

> 去中心化插件订阅源引擎 + URL 安装

## 文件

`rust/src/feed.rs` (325 行, 单文件模块)

## 全局状态

`LazyLock<PluginRegistry>` (内部用 RwLock)

## 核心结构

```rust
struct FeedEntry { id, name, version, description, download_url, checksum, permissions }
struct SubscriptionFeed { name, version: u32, plugins: Vec<FeedEntry> }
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
      "download_url": "https://.../plugin.wasm",
      "checksum": "sha256:abc123..."
    }
  ]
}
```

## Rust API (纯 Rust)

纯 Rust 模块，未通过 flutter_rust_bridge 暴露（Dart 侧无对应绑定）。Lua API (`ext.feed.*`) 已移除。

## 超时保护

HTTP 下载走统一封装 `crate::net::http::get_text_with(url, HTTP_TIMEOUT, "XiYuanMailbox/3.5")`，超时 60s（`HTTP_TIMEOUT = Duration::from_secs(60)`）。

## 设计模式

[[全局状态模式]]

## 关联

- [[manifest]] — 插件清单解析
- `rust/src/net/http.rs` — 统一 HTTP 封装（reqwest blocking）
- [[I-O 隔离策略]] — 超时保护方案
