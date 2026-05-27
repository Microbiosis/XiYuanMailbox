// tls.rs — 异步 TLS 模块
// tokio-rustls，create_module 模式。

use anyhow;
use mlua::{Lua, Result as LuaResult, Table, UserData, UserDataMethods, Value};
use std::sync::{Arc, Mutex};
use std::time::Duration;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpStream;
use tokio_rustls::{
    rustls::{self, ClientConfig, RootCertStore},
    TlsConnector,
};

const CONNECT_TIMEOUT: Duration = Duration::from_secs(30);
const IO_TIMEOUT: Duration = Duration::from_secs(60);

/// 确保 RustCrypto 全局 crypto provider 已安装（幂等）
pub(crate) fn ensure_crypto_provider() {
    static ONCE: std::sync::Once = std::sync::Once::new();
    ONCE.call_once(|| {
        let _ = rustls::crypto::CryptoProvider::install_default(
            rustls_rustcrypto::provider(),
        );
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

fn block<T: Send + 'static>(
    dur: Duration,
    fut: impl std::future::Future<Output = Result<T, std::io::Error>> + Send + 'static,
    label: &str,
) -> LuaResult<T> {
    match rt().block_on(tokio::time::timeout(dur, fut)) {
        Ok(inner) => inner.map_err(mlua::Error::external),
        Err(_) => Err(mlua::Error::external(format!("{label} 超时 ({dur:.0?})"))),
    }
}

pub struct XiYuanTls {
    stream: Mutex<Option<tokio_rustls::client::TlsStream<TcpStream>>>,
    connected: Mutex<bool>,
}

/// mlua 0.11: 外类型不能直接 UserData，需要包装
#[allow(dead_code)]
struct TlsConfigHolder(Arc<ClientConfig>);
impl UserData for TlsConfigHolder {}

impl UserData for XiYuanTls {
    fn add_methods<M: UserDataMethods<Self>>(methods: &mut M) {
        methods.add_method(
            "connect",
            |_lua, this, (_fd, hostname): (i64, Option<String>)| {
                ensure_crypto_provider();
                let host = hostname.unwrap_or_default();
                let mut root_store = RootCertStore::empty();
                for cert in rustls_native_certs::load_native_certs().certs {
                    root_store.add(cert).ok();
                }

                let config = ClientConfig::builder()
                    .with_root_certificates(root_store)
                    .with_no_client_auth();

                let connector = TlsConnector::from(Arc::new(config));
                let domain = rustls::pki_types::ServerName::try_from(host.as_str())
                    .map_err(|e| mlua::Error::external(anyhow::anyhow!("{}", e)))?
                    .to_owned();

                let tcp = block(
                    CONNECT_TIMEOUT,
                    TcpStream::connect(format!("{}:443", host)),
                    "TLS TCP 连接",
                )?;

                let tls_stream = rt()
                    .block_on(tokio::time::timeout(CONNECT_TIMEOUT, connector.connect(domain, tcp)))
                    .map_err(|_| mlua::Error::external(format!("TLS 握手超时 ({CONNECT_TIMEOUT:.0?})")))?
                    .map_err(mlua::Error::external)?;

                *this.stream.lock().unwrap() = Some(tls_stream);
                *this.connected.lock().unwrap() = true;
                Ok(true)
            },
        );

        methods.add_method("send", |_lua, this, data: mlua::String| {
            let mut guard = this.stream.lock().unwrap();
            if let Some(ref mut s) = *guard {
                let bytes = data.as_bytes().to_vec();
                rt()
                    .block_on(tokio::time::timeout(IO_TIMEOUT, s.write_all(&bytes)))
                    .map_err(|_| mlua::Error::external(format!("TLS 发送超时 ({IO_TIMEOUT:.0?})")))?
                    .map_err(mlua::Error::external)?;
                Ok(bytes.len() as i64)
            } else {
                Err(mlua::Error::external("not connected"))
            }
        });

        methods.add_method("recv", |lua, this, size: Option<usize>| {
            let len = size.unwrap_or(4096);
            let mut buf = vec![0u8; len];

            let mut guard = this.stream.lock().unwrap();
            if let Some(ref mut s) = *guard {
                match rt().block_on(tokio::time::timeout(IO_TIMEOUT, s.read(&mut buf))) {
                    Ok(Ok(0)) => Ok(Value::Nil),
                    Ok(Ok(n)) => {
                        buf.truncate(n);
                        Ok(Value::String(lua.create_string(&buf)?))
                    }
                    Ok(Err(e)) => Err(mlua::Error::external(e)),
                    Err(_) => Err(mlua::Error::external(format!("TLS 接收超时 ({IO_TIMEOUT:.0?})"))),
                }
            } else {
                Err(mlua::Error::external("not connected"))
            }
        });

        methods.add_method("close", |_lua, this, (): ()| {
            *this.stream.lock().unwrap() = None;
            *this.connected.lock().unwrap() = false;
            Ok(true)
        });

        methods.add_method("__tostring", |_, this, (): ()| {
            let role = "client";
            let status = if *this.connected.lock().unwrap() {
                "connected"
            } else {
                "disconnected"
            };
            Ok(format!("tls: {} ({})", role, status))
        });
    }
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 2)?;

    m.set(
        "new_context",
        lua.create_function(|lua, _server: Option<bool>| {
            let root_store = RootCertStore::empty();
            let config = ClientConfig::builder()
                .with_root_certificates(root_store)
                .with_no_client_auth();
            lua.create_userdata(TlsConfigHolder(Arc::new(config)))
        })?,
    )?;

    m.set(
        "connect",
        lua.create_function(|lua, (_fd, _host): (i64, Option<String>)| {
            lua.create_userdata(XiYuanTls {
                stream: Mutex::new(None),
                connected: Mutex::new(false),
            })
        })?,
    )?;

    Ok(m)
}
