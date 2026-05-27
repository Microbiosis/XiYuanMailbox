# webdav

> WebDAV 云同步客户端

## 文件

- `mod.rs` — 模块导出
- `client.rs` — WebDavClient (254 行)
- `http.rs` — HTTP 请求构建 (101 行)
- `lua.rs` — Lua 绑定 (149 行)
- `propfind.rs` — PROPFIND 响应解析 (81 行)

## 核心结构

```rust
struct WebDavClient { base_url, username, password, client }
struct WebDavEntry { name, is_directory, size }
```

## 全局状态

`OnceLock<tokio::sync::Mutex<Option<WebDavClient>>>`

## Lua API

```lua
ext.webdav.connect(url, user, pass)               → true
ext.webdav.put(remote_path, content)               → true
ext.webdav.get(remote_path)                        → content (string)
ext.webdav.list(remote_dir)                        → [{name, is_dir, size}]
ext.webdav.sync_push(local_dir, remote_dir)        → synced_count
ext.webdav.sync_pull(remote_dir, local_dir)         → synced_count
```

## 超时保护

所有 `rt.block_on()` 调用均包裹 `tokio::time::timeout`：
- 单文件操作 (connect/put/get/list): 60s
- 目录同步 (sync_push/sync_pull): 300s

## 关联

- [[I/O 隔离策略]] — 超时保护方案
