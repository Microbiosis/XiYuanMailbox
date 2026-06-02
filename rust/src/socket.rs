// socket.rs — 异步 TCP Socket + 定时强制超时
//
// 超时策略：
//   connect → 30s
//   send    → 60s
//   recv    → 60s
//   accept  → 60s
//   bind    → 10s

use std::sync::Arc;
use std::time::Duration;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::Mutex;

const TIMEOUT_CONNECT: Duration = Duration::from_secs(30);
const TIMEOUT_BIND: Duration = Duration::from_secs(10);
const TIMEOUT_IO: Duration = Duration::from_secs(60);

pub struct XiYuanSocket {
    pub inner: Arc<Mutex<SocketInner>>,
}

pub enum SocketInner {
    Tcp(Option<TcpStream>),
    Listener(Option<TcpListener>),
    Closed,
}

fn rt() -> tokio::runtime::Handle {
    tokio::runtime::Handle::try_current().unwrap_or_else(|_| {
        static RT: std::sync::OnceLock<tokio::runtime::Runtime> = std::sync::OnceLock::new();
        RT.get_or_init(|| tokio::runtime::Runtime::new().expect("tokio runtime"))
            .handle()
            .clone()
    })
}

impl XiYuanSocket {
    pub fn new() -> Self {
        Self {
            inner: Arc::new(Mutex::new(SocketInner::Tcp(None))),
        }
    }

    pub fn connect(&self, host: &str, port: u16) -> Result<bool, String> {
        let addr = format!("{host}:{port}");
        let stream = rt()
            .block_on(tokio::time::timeout(
                TIMEOUT_CONNECT,
                TcpStream::connect(&addr),
            ))
            .map_err(|_| format!("connect {addr}: timeout"))?
            .map_err(|e| format!("connect {addr}: {e}"))?;
        let inner = Arc::clone(&self.inner);
        rt().block_on(async move { *inner.lock().await = SocketInner::Tcp(Some(stream)) });
        Ok(true)
    }

    pub fn bind(&self, host: &str, port: u16) -> Result<bool, String> {
        let addr = format!("{host}:{port}");
        let listener = rt()
            .block_on(tokio::time::timeout(TIMEOUT_BIND, TcpListener::bind(&addr)))
            .map_err(|_| format!("bind {addr}: timeout"))?
            .map_err(|e| format!("bind {addr}: {e}"))?;
        let inner = Arc::clone(&self.inner);
        rt().block_on(async move { *inner.lock().await = SocketInner::Listener(Some(listener)) });
        Ok(true)
    }

    pub fn send(&self, data: &[u8]) -> Result<i64, String> {
        let bytes = data.to_vec();
        let n = bytes.len();
        let inner = Arc::clone(&self.inner);
        rt().block_on(tokio::time::timeout(TIMEOUT_IO, async move {
            let mut guard = inner.lock().await;
            match *guard {
                SocketInner::Tcp(Some(ref mut s)) => s
                    .write_all(&bytes)
                    .await
                    .map(|_| n as i64)
                    .map_err(|e| format!("send: {e}")),
                _ => Err("not connected".into()),
            }
        }))
        .map_err(|_| "send: timeout".to_string())?
    }

    pub fn recv(&self, size: Option<usize>) -> Result<Option<Vec<u8>>, String> {
        let cap = size.unwrap_or(4096);
        let inner = Arc::clone(&self.inner);
        let result: Result<Vec<u8>, String> = rt()
            .block_on(tokio::time::timeout(TIMEOUT_IO, async move {
                let mut buf = vec![0u8; cap];
                let mut guard = inner.lock().await;
                match *guard {
                    SocketInner::Tcp(Some(ref mut s)) => match s.read(&mut buf).await {
                        Ok(0) => Ok(Vec::new()),
                        Ok(n) => {
                            buf.truncate(n);
                            Ok(buf)
                        }
                        Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => Ok(Vec::new()),
                        Err(e) => Err(format!("recv: {e}")),
                    },
                    _ => Err("not connected".into()),
                }
            }))
            .map_err(|_| "recv: timeout".to_string())?;

        match result {
            Ok(data) if data.is_empty() => Ok(None),
            Ok(data) => Ok(Some(data)),
            Err(e) => Err(e),
        }
    }

    pub fn close(&self) {
        let inner = Arc::clone(&self.inner);
        rt().block_on(async move { *inner.lock().await = SocketInner::Closed });
    }
}

impl Default for XiYuanSocket {
    fn default() -> Self {
        Self::new()
    }
}
