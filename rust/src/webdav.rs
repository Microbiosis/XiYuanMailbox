// webdav.rs — WebDAV 同步客户端
//
// 多端配置同步的物理基础。
// 不依赖私有云——用户填入任意 WebDAV 服务商（坚果云、NextCloud、自建 NAS）。
//
// 协议：HTTP/1.1 over TLS (rustls) + Basic Auth
// 方法：PUT/GET/PROPFIND/MKCOL/DELETE
//
// 同步策略：
//   1. 启动时从远程拉取 settings.db + plugins/ → 本地
//   2. 运行时监控本地变更 → 自动推送到远程
//   3. 冲突时以最后修改时间戳为准（乐观锁）

use std::collections::HashMap;
use std::path::Path;
use std::sync::Arc;
use std::time::Duration;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpStream;
use tracing::{debug, info, warn};

// ═══════════════════════════════════════════════════════════
// HTTP/1.1 微型实现（仅覆盖 WebDAV 所需的 5 个方法）
// ═══════════════════════════════════════════════════════════

const HTTP_TIMEOUT: Duration = Duration::from_secs(30);

/// HTTP 响应
#[derive(Debug)]
#[allow(dead_code)]
struct HttpResponse {
    status: u16,
    headers: HashMap<String, String>,
    body: Vec<u8>,
}

/// 解析 HTTP 响应
fn parse_response(raw: &[u8]) -> Result<HttpResponse, String> {
    // 找 \r\n\r\n 分隔头部和正文
    let header_end = raw
        .windows(4)
        .position(|w| w == b"\r\n\r\n")
        .ok_or("未找到 HTTP 头部结束标记")?;

    let header_bytes = &raw[..header_end];
    let body = raw[header_end + 4..].to_vec();

    let header_str = String::from_utf8_lossy(header_bytes);
    let mut lines = header_str.lines();

    // 状态行: HTTP/1.1 200 OK
    let status_line = lines.next().ok_or("空响应")?;
    let parts: Vec<&str> = status_line.splitn(3, ' ').collect();
    if parts.len() < 2 {
        return Err(format!("无效状态行: {status_line}"));
    }
    let status: u16 = parts[1]
        .parse()
        .map_err(|_| format!("无效状态码: {}", parts[1]))?;

    let mut headers = HashMap::new();
    for line in lines {
        if let Some((k, v)) = line.split_once(": ") {
            headers.insert(k.to_lowercase(), v.to_string());
        }
    }

    Ok(HttpResponse {
        status,
        headers,
        body,
    })
}

/// 构建 HTTP/1.1 请求
fn build_request(
    method: &str,
    path: &str,
    host: &str,
    auth: Option<&str>,
    content_type: Option<&str>,
    body: Option<&[u8]>,
    depth: Option<&str>,
) -> Vec<u8> {
    let mut req = format!("{method} {path} HTTP/1.1\r\nHost: {host}\r\n");
    if let Some(a) = auth {
        req.push_str(&format!("Authorization: Basic {a}\r\n"));
    }
    if let Some(ct) = content_type {
        req.push_str(&format!("Content-Type: {ct}\r\n"));
    }
    if let Some(d) = depth {
        req.push_str(&format!("Depth: {d}\r\n"));
    }
    if let Some(b) = body {
        req.push_str(&format!("Content-Length: {}\r\n", b.len()));
    }
    req.push_str("Connection: close\r\n\r\n");

    let mut req_bytes = req.into_bytes();
    if let Some(b) = body {
        req_bytes.extend_from_slice(b);
    }
    req_bytes
}

// ═══════════════════════════════════════════════════════════
// WebDAV 客户端
// ═══════════════════════════════════════════════════════════

#[derive(Clone)]
#[allow(dead_code)]
pub struct WebDavClient {
    /// 服务器基础 URL: https://dav.example.com/remote.php/webdav
    server_url: String,
    /// 解析后的主机名
    host: String,
    /// 端口: 443 (https) / 80 (http)
    port: u16,
    /// 是否 TLS
    use_tls: bool,
    /// Basic auth: base64(user:pass)
    auth_header: String,
    /// 远程根路径前缀
    root_path: String,
}

impl WebDavClient {
    pub fn new(server_url: &str, username: &str, password: &str) -> Result<Self, String> {
        // 解析 URL
        let (use_tls, rest) = if let Some(r) = server_url.strip_prefix("https://") {
            (true, r)
        } else if let Some(r) = server_url.strip_prefix("http://") {
            (false, r)
        } else {
            return Err("URL 必须以 http:// 或 https:// 开头".into());
        };

        // 分离 host[:port]/path
        let (host_port, root_path) = rest
            .split_once('/')
            .map(|(h, p)| (h, format!("/{p}")))
            .unwrap_or((rest, "/".into()));

        let (host, port) = if let Some((h, p)) = host_port.split_once(':') {
            (h.to_string(), p.parse().map_err(|_| "无效端口号")?)
        } else {
            (host_port.to_string(), if use_tls { 443 } else { 80 })
        };

        // Basic auth

        let auth = base64_encode(format!("{username}:{password}").as_bytes());

        info!("WebDAV 客户端已配置: {host}:{port}{root_path}");

        Ok(Self {
            server_url: server_url.to_string(),
            host,
            port,
            use_tls,
            auth_header: auth,
            root_path,
        })
    }

    /// 发起 HTTP 请求
    async fn request(
        &self,
        method: &str,
        remote_path: &str,
        body: Option<&[u8]>,
        depth: Option<&str>,
    ) -> Result<HttpResponse, String> {
        let full_path = format!("{}{}", self.root_path, remote_path);
        let raw = build_request(
            method,
            &full_path,
            &self.host,
            Some(&self.auth_header),
            body.map(|_| "application/octet-stream"),
            body,
            depth,
        );

        // TCP 连接
        let addr = format!("{}:{}", self.host, self.port);
        let mut stream = tokio::time::timeout(HTTP_TIMEOUT, TcpStream::connect(&addr))
            .await
            .map_err(|_| format!("连接 {addr} 超时"))?
            .map_err(|e| format!("连接 {addr} 失败: {e}"))?;

        // TLS 握手（如果是 https）
        if self.use_tls {
            let connector = tokio_rustls::TlsConnector::from(Arc::new(tls_config()));
            let host_owned = self.host.clone();
            let domain = rustls_pki_types::ServerName::try_from(host_owned.as_str())
                .map(|s| s.to_owned())
                .map_err(|e| format!("域名解析失败: {e}"))?;
            let mut stream = tokio::time::timeout(HTTP_TIMEOUT, connector.connect(domain, stream))
                .await
                .map_err(|_| "TLS 握手超时".to_string())?
                .map_err(|e| format!("TLS 握手失败: {e}"))?;

            stream
                .write_all(&raw)
                .await
                .map_err(|e| format!("发送失败: {e}"))?;
            let mut buf = Vec::new();
            stream
                .read_to_end(&mut buf)
                .await
                .map_err(|e| format!("接收失败: {e}"))?;
            parse_response(&buf)
        } else {
            stream
                .write_all(&raw)
                .await
                .map_err(|e| format!("发送失败: {e}"))?;
            let mut buf = Vec::new();
            stream
                .read_to_end(&mut buf)
                .await
                .map_err(|e| format!("接收失败: {e}"))?;
            parse_response(&buf)
        }
    }

    // ── WebDAV 操作 ──

    /// 上传文件
    pub async fn put(&self, remote_path: &str, data: &[u8]) -> Result<(), String> {
        let resp = self.request("PUT", remote_path, Some(data), None).await?;
        match resp.status {
            200 | 201 | 204 => {
                debug!(
                    "WebDAV PUT: {remote_path} ({:.1}KB)",
                    data.len() as f64 / 1024.0
                );
                Ok(())
            }
            401 => Err("认证失败：用户名或密码错误".into()),
            403 => Err("无写入权限".into()),
            s => Err(format!("PUT {remote_path}: HTTP {s}"))?,
        }
    }

    /// 下载文件
    pub async fn get(&self, remote_path: &str) -> Result<Vec<u8>, String> {
        let resp = self.request("GET", remote_path, None, None).await?;
        match resp.status {
            200 => {
                debug!(
                    "WebDAV GET: {remote_path} ({:.1}KB)",
                    resp.body.len() as f64 / 1024.0
                );
                Ok(resp.body)
            }
            404 => Err(format!("文件不存在: {remote_path}")),
            401 => Err("认证失败".into()),
            s => Err(format!("GET {remote_path}: HTTP {s}")),
        }
    }

    /// 列出目录内容（PROPFIND depth=1）
    pub async fn list(&self, remote_path: &str) -> Result<Vec<WebDavEntry>, String> {
        let body = r#"<?xml version="1.0" encoding="utf-8"?>
            <d:propfind xmlns:d="DAV:">
                <d:prop>
                    <d:getlastmodified/>
                    <d:getcontentlength/>
                    <d:resourcetype/>
                </d:prop>
            </d:propfind>"#;
        let resp = self
            .request("PROPFIND", remote_path, Some(body.as_bytes()), Some("1"))
            .await?;

        if resp.status == 207 {
            parse_propfind(&resp.body)
        } else if resp.status == 404 {
            Ok(Vec::new()) // 目录不存在 = 空
        } else if resp.status == 401 {
            Err("认证失败".into())
        } else {
            Err(format!("PROPFIND {remote_path}: HTTP {}", resp.status))
        }
    }

    /// 创建目录
    pub async fn mkdir(&self, remote_path: &str) -> Result<(), String> {
        let resp = self.request("MKCOL", remote_path, None, None).await?;
        match resp.status {
            201 | 405 => Ok(()), // 405 = 目录已存在
            401 => Err("认证失败".into()),
            s => Err(format!("MKCOL {remote_path}: HTTP {s}")),
        }
    }

    /// 删除文件
    pub async fn delete(&self, remote_path: &str) -> Result<(), String> {
        let resp = self.request("DELETE", remote_path, None, None).await?;
        match resp.status {
            200 | 204 | 404 => Ok(()),
            401 => Err("认证失败".into()),
            s => Err(format!("DELETE {remote_path}: HTTP {s}")),
        }
    }

    // ── 同步 ──

    /// 同步单个文件（本地 → 远程，以本地为准）
    pub async fn sync_file(&self, local_path: &Path, remote_path: &str) -> Result<(), String> {
        let data = tokio::fs::read(local_path)
            .await
            .map_err(|e| format!("读取本地文件 {}: {e}", local_path.display()))?;
        self.put(remote_path, &data).await
    }

    /// 同步目录（递归，本地 → 远程）
    pub async fn sync_dir_push(&self, local_dir: &Path, remote_dir: &str) -> Result<usize, String> {
        let remote_dir = remote_dir.trim_end_matches('/');
        self.mkdir(remote_dir).await.ok();

        let mut synced = 0usize;
        let mut entries = tokio::fs::read_dir(local_dir)
            .await
            .map_err(|e| format!("读取目录 {}: {e}", local_dir.display()))?;

        while let Some(entry) = entries
            .next_entry()
            .await
            .map_err(|e| format!("遍历: {e}"))?
        {
            let path = entry.path();
            let name = path.file_name().unwrap().to_string_lossy();

            if path.is_dir() {
                synced +=
                    Box::pin(self.sync_dir_push(&path, &format!("{remote_dir}/{name}"))).await?;
            } else {
                self.sync_file(&path, &format!("{remote_dir}/{name}"))
                    .await?;
                synced += 1;
            }
        }

        info!("同步完成: {local_dir:?} → {remote_dir} ({synced} 文件)");
        Ok(synced)
    }

    /// 从远程拉取整个目录到本地
    pub async fn sync_dir_pull(&self, remote_dir: &str, local_dir: &Path) -> Result<usize, String> {
        tokio::fs::create_dir_all(local_dir)
            .await
            .map_err(|e| format!("创建目录 {}: {e}", local_dir.display()))?;

        let entries = self.list(remote_dir).await?;
        let mut synced = 0usize;

        for entry in entries {
            let name = entry.name.trim_start_matches('/');
            let remote_path = format!("{}/{}", remote_dir.trim_end_matches('/'), name);
            let local_path = local_dir.join(name);

            if entry.is_directory {
                synced += Box::pin(self.sync_dir_pull(&remote_path, &local_path)).await?;
            } else {
                match self.get(&remote_path).await {
                    Ok(data) => {
                        tokio::fs::write(&local_path, &data)
                            .await
                            .map_err(|e| format!("写入 {}: {e}", local_path.display()))?;
                        synced += 1;
                    }
                    Err(e) => warn!("跳过 {remote_path}: {e}"),
                }
            }
        }

        info!("同步完成: {remote_dir} → {local_dir:?} ({synced} 文件)");
        Ok(synced)
    }
}

// ═══════════════════════════════════════════════════════════
// PROPFIND 响应解析
// ═══════════════════════════════════════════════════════════

#[derive(Debug, Clone)]
pub struct WebDavEntry {
    pub name: String,
    pub is_directory: bool,
    pub size: u64,
    pub modified: Option<String>,
}

fn parse_propfind(xml: &[u8]) -> Result<Vec<WebDavEntry>, String> {
    let text = String::from_utf8_lossy(xml);
    let mut entries = Vec::new();

    // 简易 XML 解析（避免引入完整 XML 库）
    let mut pos = 0usize;
    while let Some(start) = text[pos..].find("<d:response>") {
        let s = pos + start;
        let e = text[s..]
            .find("</d:response>")
            .map(|i| s + i + "</d:response>".len())
            .unwrap_or(text.len());

        let fragment = &text[s..e];
        let name = extract_xml(fragment, "d:href").unwrap_or_default();
        let is_dir = fragment.contains("<d:collection/>") || fragment.contains("<d:collection />");
        let size: u64 = extract_xml(fragment, "d:getcontentlength")
            .and_then(|s| s.parse().ok())
            .unwrap_or(0);
        let modified = extract_xml(fragment, "d:getlastmodified");

        // 跳过空路径
        if !name.is_empty() {
            entries.push(WebDavEntry {
                name: name.trim_matches('/').to_string(),
                is_directory: is_dir,
                size,
                modified,
            });
        }

        pos = e;
    }

    Ok(entries)
}

fn extract_xml(xml: &str, tag: &str) -> Option<String> {
    let open = format!("<{tag}>");
    let close = format!("</{tag}>");
    let start = xml.find(&open)? + open.len();
    let end = xml[start..].find(&close)? + start;
    Some(xml[start..end].to_string())
}

// ═══════════════════════════════════════════════════════════
// TLS 配置
// ═══════════════════════════════════════════════════════════

pub(crate) fn tls_config() -> rustls::ClientConfig {
    let mut roots = rustls::RootCertStore::empty();
    // 加载系统根证书
    let certs_result = rustls_native_certs::load_native_certs();
    for cert in certs_result.certs {
        roots.add(cert).ok();
    }
    rustls::ClientConfig::builder()
        .with_root_certificates(roots)
        .with_no_client_auth()
}

// ═══════════════════════════════════════════════════════════
// Base64 编码
// ═══════════════════════════════════════════════════════════

fn base64_encode(data: &[u8]) -> String {
    const CHARS: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(data.len() * 4 / 3 + 4);
    for chunk in data.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = *chunk.get(1).unwrap_or(&0) as u32;
        let b2 = *chunk.get(2).unwrap_or(&0) as u32;
        let n = (b0 << 16) | (b1 << 8) | b2;
        out.push(CHARS[((n >> 18) & 0x3F) as usize] as char);
        out.push(CHARS[((n >> 12) & 0x3F) as usize] as char);
        out.push(if chunk.len() > 1 {
            CHARS[((n >> 6) & 0x3F) as usize] as char
        } else {
            '='
        });
        out.push(if chunk.len() > 2 {
            CHARS[(n & 0x3F) as usize] as char
        } else {
            '='
        });
    }
    out
}

// ═══════════════════════════════════════════════════════════
// Lua 绑定：ext.webdav.*
// ═══════════════════════════════════════════════════════════

use mlua::{Lua, Result as LuaResult, Table};
use std::sync::OnceLock;

static WEBDAV_CLIENT: OnceLock<tokio::sync::Mutex<Option<WebDavClient>>> = OnceLock::new();

fn get_client() -> Option<&'static tokio::sync::Mutex<Option<WebDavClient>>> {
    WEBDAV_CLIENT.get()
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 6)?;

    // webdav.connect(url, username, password) → true/false
    m.set(
        "connect",
        lua.create_function(move |_, (url, user, pass): (String, String, String)| {
            let client = WebDavClient::new(&url, &user, &pass).map_err(mlua::Error::external)?;

            let cell = WEBDAV_CLIENT.get_or_init(|| tokio::sync::Mutex::new(None));
            let rt = tokio::runtime::Handle::current();
            rt.block_on(async { *cell.lock().await = Some(client) });

            info!("WebDAV 已连接: {url}");
            Ok(true)
        })?,
    )?;

    // webdav.put(remote_path, content) → true
    m.set(
        "put",
        lua.create_function(move |_, (path, data): (String, mlua::String)| {
            let cell = get_client().ok_or(mlua::Error::external("未连接"))?;
            let rt = tokio::runtime::Handle::current();
            let bytes = data.as_bytes().to_vec();
            rt.block_on(async {
                let guard = cell.lock().await;
                match guard.as_ref() {
                    Some(c) => c.put(&path, &bytes).await,
                    None => Err("未连接".into()),
                }
            })
            .map_err(mlua::Error::external)?;
            Ok(true)
        })?,
    )?;

    // webdav.get(remote_path) → content
    m.set(
        "get",
        lua.create_function(move |lua, path: String| {
            let cell = get_client().ok_or(mlua::Error::external("未连接"))?;
            let rt = tokio::runtime::Handle::current();
            let data = rt
                .block_on(async {
                    let guard = cell.lock().await;
                    match guard.as_ref() {
                        Some(c) => c.get(&path).await,
                        None => Err("未连接".into()),
                    }
                })
                .map_err(mlua::Error::external)?;
            lua.create_string(&data).map(mlua::Value::String)
        })?,
    )?;

    // webdav.list(remote_dir) → { {name, is_dir, size}, ... }
    m.set(
        "list",
        lua.create_function(move |lua, path: String| {
            let cell = get_client().ok_or(mlua::Error::external("未连接"))?;
            let rt = tokio::runtime::Handle::current();
            let entries = rt
                .block_on(async {
                    let guard = cell.lock().await;
                    match guard.as_ref() {
                        Some(c) => c.list(&path).await,
                        None => Err("未连接".into()),
                    }
                })
                .map_err(mlua::Error::external)?;

            let t = lua.create_table_with_capacity(entries.len(), 0)?;
            for (i, e) in entries.iter().enumerate() {
                let row = lua.create_table()?;
                row.set("name", e.name.as_str())?;
                row.set("is_dir", e.is_directory)?;
                row.set("size", e.size)?;
                t.set(i as i32 + 1, row)?;
            }
            Ok(t)
        })?,
    )?;

    // webdav.sync_push(local_dir, remote_dir) → synced_count
    m.set(
        "sync_push",
        lua.create_function(move |_, (local, remote): (String, String)| {
            let cell = get_client().ok_or(mlua::Error::external("未连接"))?;
            let rt = tokio::runtime::Handle::current();
            let n = rt
                .block_on(async {
                    let guard = cell.lock().await;
                    match guard.as_ref() {
                        Some(c) => c.sync_dir_push(Path::new(&local), &remote).await,
                        None => Err("未连接".into()),
                    }
                })
                .map_err(mlua::Error::external)?;
            Ok(n as i64)
        })?,
    )?;

    // webdav.sync_pull(remote_dir, local_dir) → synced_count
    m.set(
        "sync_pull",
        lua.create_function(move |_, (remote, local): (String, String)| {
            let cell = get_client().ok_or(mlua::Error::external("未连接"))?;
            let rt = tokio::runtime::Handle::current();
            let n = rt
                .block_on(async {
                    let guard = cell.lock().await;
                    match guard.as_ref() {
                        Some(c) => c.sync_dir_pull(&remote, Path::new(&local)).await,
                        None => Err("未连接".into()),
                    }
                })
                .map_err(mlua::Error::external)?;
            Ok(n as i64)
        })?,
    )?;

    Ok(m)
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_response_200() {
        let raw = b"HTTP/1.1 200 OK\r\nContent-Length: 13\r\n\r\nHello, World!";
        let resp = parse_response(raw).unwrap();
        assert_eq!(resp.status, 200);
        assert_eq!(resp.headers.get("content-length").unwrap(), "13");
        assert_eq!(resp.body, b"Hello, World!");
    }

    #[test]
    fn test_build_request() {
        let req = build_request(
            "GET",
            "/remote.php/webdav/",
            "example.com",
            Some("dXNlcjpwYXNz"),
            None,
            None,
            None,
        );
        let s = String::from_utf8_lossy(&req);
        assert!(s.contains("GET /remote.php/webdav/ HTTP/1.1"));
        assert!(s.contains("Host: example.com"));
        assert!(s.contains("Authorization: Basic dXNlcjpwYXNz"));
    }

    #[test]
    fn test_webdav_config_parse() {
        let c =
            WebDavClient::new("https://dav.example.com/remote.php/webdav", "user", "pass").unwrap();
        assert_eq!(c.host, "dav.example.com");
        assert_eq!(c.port, 443);
        assert!(c.use_tls);
        assert_eq!(c.root_path, "/remote.php/webdav");
    }

    #[test]
    fn test_parse_propfind() {
        let xml = br#"<?xml version="1.0"?>
<d:multistatus xmlns:d="DAV:">
  <d:response>
    <d:href>/remote.php/webdav/plugins/</d:href>
    <d:propstat>
      <d:prop>
        <d:resourcetype><d:collection/></d:resourcetype>
      </d:prop>
    </d:propstat>
  </d:response>
  <d:response>
    <d:href>/remote.php/webdav/plugins/test.lua</d:href>
    <d:propstat>
      <d:prop>
        <d:getcontentlength>1024</d:getcontentlength>
        <d:getlastmodified>Mon, 09 May 2026 12:00:00 GMT</d:getlastmodified>
      </d:prop>
    </d:propstat>
  </d:response>
</d:multistatus>"#;

        let entries = parse_propfind(xml).unwrap();
        assert_eq!(entries.len(), 2);
        assert_eq!(entries[0].name, "remote.php/webdav/plugins");
        assert!(entries[0].is_directory);
        assert_eq!(entries[1].name, "remote.php/webdav/plugins/test.lua");
        assert!(!entries[1].is_directory);
        assert_eq!(entries[1].size, 1024);
    }
}
