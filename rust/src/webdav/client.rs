// WebDAV 客户端

use std::path::Path;
use std::sync::Arc;
use std::time::Duration;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpStream;
use tracing::{debug, info, warn};

use super::http::{build_request, parse_response, HttpResponse};
use super::propfind::{parse_propfind, WebDavEntry};
use super::base64_encode;
use crate::tls::client_config;

const HTTP_TIMEOUT: Duration = Duration::from_secs(30);

#[derive(Clone)]
#[allow(dead_code)]
pub struct WebDavClient {
    /// 服务器基础 URL: https://dav.example.com/remote.php/webdav
    pub(crate) server_url: String,
    /// 解析后的主机名
    pub(crate) host: String,
    /// 端口: 443 (https) / 80 (http)
    pub(crate) port: u16,
    /// 是否 TLS
    pub(crate) use_tls: bool,
    /// Basic auth: base64(user:pass)
    pub(crate) auth_header: String,
    /// 远程根路径前缀
    pub(crate) root_path: String,
}

impl WebDavClient {
    pub fn new(server_url: &str, username: &str, password: &str) -> Result<Self, String> {
        let (use_tls, rest) = if let Some(r) = server_url.strip_prefix("https://") {
            (true, r)
        } else if let Some(r) = server_url.strip_prefix("http://") {
            (false, r)
        } else {
            return Err("URL 必须以 http:// 或 https:// 开头".into());
        };

        let (host_port, root_path) = rest
            .split_once('/')
            .map(|(h, p)| (h, format!("/{p}")))
            .unwrap_or((rest, "/".into()));

        let (host, port) = if let Some((h, p)) = host_port.split_once(':') {
            (h.to_string(), p.parse().map_err(|_| "无效端口号")?)
        } else {
            (host_port.to_string(), if use_tls { 443 } else { 80 })
        };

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

        let addr = format!("{}:{}", self.host, self.port);
        let mut stream = tokio::time::timeout(HTTP_TIMEOUT, TcpStream::connect(&addr))
            .await
            .map_err(|_| format!("连接 {addr} 超时"))?
            .map_err(|e| format!("连接 {addr} 失败: {e}"))?;

        if self.use_tls {
            let host_owned = self.host.clone();
            let domain = rustls_pki_types::ServerName::try_from(host_owned.as_str())
                .map(|s| s.to_owned())
                .map_err(|e| format!("域名解析失败: {e}"))?;
            let connector = tokio_rustls::TlsConnector::from(Arc::new(client_config()));
            let mut stream =
                tokio::time::timeout(HTTP_TIMEOUT, connector.connect(domain, stream))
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
            Ok(Vec::new())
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
            201 | 405 => Ok(()),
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
            let name = path
                .file_name()
                .expect("目录条目缺少文件名")
                .to_string_lossy();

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
