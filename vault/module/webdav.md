# webdav

> WebDAV 云同步客户端

## 文件

- `mod.rs` — 模块导出
- `client.rs` — WebDavClient
- `http.rs` — HTTP 请求构建
- `lua.rs` — Lua 绑定
- `propfind.rs` — PROPFIND 响应解析

## 核心结构

```rust
struct WebDavClient { base_url, username, password, client }
struct WebDavEntry { href, displayname, contenttype, contentlength, lastmodified, resourcetype }
```

## Lua API

```lua
ext.webdav.connect(url, user, pass)  → client
ext.webdav.list(path)                → [WebDavEntry]
ext.webdav.get(path)                 → content
ext.webdav.put(path, content)        → true
ext.webdav.delete(path)              → true
ext.webdav.mkdir(path)               → true
ext.webdav.move(src, dst)            → true
ext.webdav.copy(src, dst)            → true
```

## 关联

无外部模块依赖（self-contained，使用 reqwest）
