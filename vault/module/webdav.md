# webdav

> 最后核对：2026-12-12（依据：`rust/src/webdav/` 全部源文件）

> WebDAV 云同步客户端

## 文件

- `rust/src/webdav/mod.rs` — 模块导出 (35 行)
- `rust/src/webdav/client.rs` — WebDavClient (286 行)
- `rust/src/webdav/http.rs` — HTTP/1.1 请求构建与响应解析 (115 行)
- `rust/src/webdav/propfind.rs` — PROPFIND 响应解析 (93 行)

> 需复核：原笔记列出的 `rust/src/webdav/bridge.rs` 在仓库中不存在；桥接层也没有 `api_webdav_*` 函数。

## 核心结构

```rust
struct WebDavClient { server_url, host, port, use_tls, auth_header, root_path }
struct WebDavEntry { name, is_directory, size, modified }
```

## 全局状态

无全局单例（`WebDavClient` 由调用方持有）

> 需复核：原笔记写有 `OnceLock<tokio::sync::Mutex<Option<WebDavClient>>>`；当前 `rust/src/webdav/` 内没有 `OnceLock` 全局状态。

## Rust API

纯 Rust 模块，无 Lua 绑定，未通过 flutter_rust_bridge 暴露（仓库内没有 `api_webdav_*` 桥接函数）。

```
WebDavClient::new(server_url, username, password) → Result<Self, String>
put(remote_path, data)              → Result<(), String>
get(remote_path)                    → Result<Vec<u8>, String>
list(remote_path)                   → Result<Vec<WebDavEntry>, String>
mkdir(remote_path)                  → Result<(), String>
delete(remote_path)                 → Result<(), String>
sync_file(local_path, remote_path)  → Result<(), String>
sync_dir_push(local_dir, remote_dir) → Result<usize, String>
sync_dir_pull(remote_dir, local_dir) → Result<usize, String>
```

## 超时保护

- TCP connect: 30s
- TLS handshake: 30s

（均为同一常量 `HTTP_TIMEOUT = 30s`，见 `rust/src/webdav/client.rs`）

> 需复核：原笔记写有「单文件操作 60s / 目录同步 300s」；当前实现只有 `HTTP_TIMEOUT = 30s` 一处超时常量。

## 关联

- [[I-O 隔离策略]] — 超时保护方案
