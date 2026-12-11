// tls.rs — 异步 TLS 模块
// tokio-rustls，纯 Rust。

use anyhow;
use std::sync::{Arc, Mutex};
use std::time::Duration;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpStream;
use tokio_rustls::{
    TlsConnector,
    rustls::{self, ClientConfig, RootCertStore},
};

const CONNECT_TIMEOUT: Duration = Duration::from_secs(30);
const IO_TIMEOUT: Duration = Duration::from_secs(60);

/// 确保 RustCrypto 全局 crypto provider 已安装（幂等）
pub(crate) fn ensure_crypto_provider() {
    static ONCE: std::sync::Once = std::sync::Once::new();
    ONCE.call_once(|| {
        let _ = rustls::crypto::CryptoProvider::install_default(rustls_rustcrypto::provider());
    });
}

/// 创建系统根证书的 TLS 客户端配置（供 webdav、ai、feed 等模块共享）
pub(crate) fn client_config() -> ClientConfig {
    ensure_crypto_provider();
    let mut roots = RootCertStore::empty();
    let certs_result = rustls_native_certs::load_native_certs();
    for cert in certs_result.certs {
        roots.add(cert).ok();
    }
    ClientConfig::builder()
        .with_root_certificates(roots)
        .with_no_client_auth()
}

fn rt() -> tokio::runtime::Handle {
    tokio::runtime::Handle::current()
}

pub struct XiYuanTls {
    stream: Mutex<Option<tokio_rustls::client::TlsStream<TcpStream>>>,
    connected: Mutex<bool>,
}

impl XiYuanTls {
    pub fn new() -> Self {
        Self {
            stream: Mutex::new(None),
            connected: Mutex::new(false),
        }
    }

    pub fn connect(&self, hostname: &str) -> Result<bool, String> {
        ensure_crypto_provider();
        let host = hostname.to_string();
        let mut root_store = RootCertStore::empty();
        for cert in rustls_native_certs::load_native_certs().certs {
            root_store.add(cert).ok();
        }

        let config = ClientConfig::builder()
            .with_root_certificates(root_store)
            .with_no_client_auth();

        let connector = TlsConnector::from(Arc::new(config));
        let domain = rustls::pki_types::ServerName::try_from(host.as_str())
            .map_err(|e| anyhow::anyhow!("{}", e).to_string())?
            .to_owned();

        let tcp = rt()
            .block_on(tokio::time::timeout(
                CONNECT_TIMEOUT,
                TcpStream::connect(format!("{host}:443")),
            ))
            .map_err(|_| format!("TLS TCP 连接 超时 ({CONNECT_TIMEOUT:.0?})"))?
            .map_err(|e| format!("TCP: {e}"))?;

        let tls_stream = rt()
            .block_on(tokio::time::timeout(
                CONNECT_TIMEOUT,
                connector.connect(domain, tcp),
            ))
            .map_err(|_| format!("TLS 握手超时 ({CONNECT_TIMEOUT:.0?})"))?
            .map_err(|e| format!("TLS: {e}"))?;

        *crate::lock_or_recover(&self.stream, "Tls.stream") = Some(tls_stream);
        *crate::lock_or_recover(&self.connected, "Tls.connected") = true;
        Ok(true)
    }

    pub fn send(&self, data: &[u8]) -> Result<i64, String> {
        let mut guard = crate::lock_or_recover(&self.stream, "Tls.stream");
        if let Some(ref mut s) = *guard {
            let bytes = data.to_vec();
            rt().block_on(tokio::time::timeout(IO_TIMEOUT, s.write_all(&bytes)))
                .map_err(|_| format!("TLS 发送超时 ({IO_TIMEOUT:.0?})"))?
                .map_err(|e| format!("send: {e}"))?;
            Ok(bytes.len() as i64)
        } else {
            Err("not connected".into())
        }
    }

    pub fn recv(&self, size: Option<usize>) -> Result<Option<Vec<u8>>, String> {
        let len = size.unwrap_or(4096);
        let mut buf = vec![0u8; len];

        let mut guard = crate::lock_or_recover(&self.stream, "Tls.stream");
        if let Some(ref mut s) = *guard {
            match rt().block_on(tokio::time::timeout(IO_TIMEOUT, s.read(&mut buf))) {
                Ok(Ok(0)) => Ok(None),
                Ok(Ok(n)) => {
                    buf.truncate(n);
                    Ok(Some(buf))
                }
                Ok(Err(e)) => Err(format!("recv: {e}")),
                Err(_) => Err(format!("TLS 接收超时 ({IO_TIMEOUT:.0?})")),
            }
        } else {
            Err("not connected".into())
        }
    }

    pub fn close(&self) {
        *crate::lock_or_recover(&self.stream, "Tls.stream") = None;
        *crate::lock_or_recover(&self.connected, "Tls.connected") = false;
    }
}

impl Default for XiYuanTls {
    fn default() -> Self {
        Self::new()
    }
}
