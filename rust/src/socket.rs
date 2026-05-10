// socket.rs — 异步 TCP Socket + 定时强制超时
//
// 每条暴露给 Lua 的网络操作都包裹在 tokio::time::timeout 中。
// 即使 Lua VM 被阻塞（debug.sethook 心跳暂停），Rust 侧也不会无限等待。
//
// 超时策略：
//   connect → 30s
//   send    → 60s
//   recv    → 60s
//   accept  → 60s
//   bind    → 10s
//
// V3.4.0: inner 使用 Arc<Mutex<...>> 以支持 mlua 0.11 的 'static 闭包要求

use mlua::{Lua, Result as LuaResult, Table, UserData, UserDataMethods, Value};
use std::sync::Arc;
use std::time::Duration;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::Mutex;

const TIMEOUT_CONNECT: Duration = Duration::from_secs(30);
const TIMEOUT_BIND: Duration = Duration::from_secs(10);
const TIMEOUT_IO: Duration = Duration::from_secs(60);

pub struct XiYuanSocket {
    inner: Arc<Mutex<SocketInner>>,
}

enum SocketInner {
    Tcp(Option<TcpStream>),
    Listener(Option<TcpListener>),
    Closed,
}

thread_local! {
    static BUF: std::cell::RefCell<Vec<u8>> = std::cell::RefCell::new(vec![0u8; 65536]);
}

fn rt() -> tokio::runtime::Handle {
    tokio::runtime::Handle::try_current().unwrap_or_else(|_| {
        static RT: std::sync::OnceLock<tokio::runtime::Runtime> = std::sync::OnceLock::new();
        RT.get_or_init(|| tokio::runtime::Runtime::new().expect("tokio runtime"))
            .handle()
            .clone()
    })
}

/// block_on + timeout → 一次调用完成异步超时包装
fn block<T: Send + 'static>(
    dur: Duration,
    fut: impl std::future::Future<Output = Result<T, mlua::Error>> + Send + 'static,
    label: &str,
) -> Result<T, mlua::Error> {
    match rt().block_on(tokio::time::timeout(dur, fut)) {
        Ok(inner) => inner,
        Err(_) => Err(mlua::Error::external(format!("{label} 超时 ({dur:.0?})"))),
    }
}

impl UserData for XiYuanSocket {
    fn add_methods<M: UserDataMethods<Self>>(methods: &mut M) {
        methods.add_method("connect", |_, this, (host, port): (String, u16)| {
            let addr = format!("{host}:{port}");
            let stream = block(
                TIMEOUT_CONNECT,
                async move {
                    TcpStream::connect(&addr)
                        .await
                        .map_err(|e| mlua::Error::external(format!("connect {addr}: {e}")))
                },
                "connect",
            )?;
            let inner = Arc::clone(&this.inner);
            rt().block_on(async move { *inner.lock().await = SocketInner::Tcp(Some(stream)) });
            Ok(true)
        });

        methods.add_method("bind", |_, this, (host, port): (String, u16)| {
            let addr = format!("{host}:{port}");
            let listener = block(
                TIMEOUT_BIND,
                async move {
                    TcpListener::bind(&addr)
                        .await
                        .map_err(|e| mlua::Error::external(format!("bind {addr}: {e}")))
                },
                "bind",
            )?;
            let inner = Arc::clone(&this.inner);
            rt().block_on(
                async move { *inner.lock().await = SocketInner::Listener(Some(listener)) },
            );
            Ok(true)
        });

        methods.add_method("accept", |lua, this, (): ()| {
            let inner = Arc::clone(&this.inner);
            let stream = block(
                TIMEOUT_IO,
                async move {
                    let mut guard = inner.lock().await;
                    match *guard {
                        SocketInner::Listener(Some(ref mut l)) => l
                            .accept()
                            .await
                            .map(|(s, _)| s)
                            .map_err(|e| mlua::Error::external(format!("accept: {e}"))),
                        _ => Err(mlua::Error::external("not a listener")),
                    }
                },
                "accept",
            )?;
            let sock = lua.create_userdata(XiYuanSocket {
                inner: Arc::new(Mutex::new(SocketInner::Tcp(Some(stream)))),
            })?;
            Ok(Value::UserData(sock))
        });

        methods.add_method("send", |_, this, data: mlua::String| {
            let bytes = data.as_bytes().to_vec();
            let n = bytes.len();
            let inner = Arc::clone(&this.inner);
            block(
                TIMEOUT_IO,
                async move {
                    let mut guard = inner.lock().await;
                    match *guard {
                        SocketInner::Tcp(Some(ref mut s)) => s
                            .write_all(&bytes)
                            .await
                            .map(|_| n as i64)
                            .map_err(|e| mlua::Error::external(format!("send: {e}"))),
                        _ => Err(mlua::Error::external("not connected")),
                    }
                },
                "send",
            )
        });

        methods.add_method("recv", |lua, this, size: Option<usize>| {
            let cap = size.unwrap_or(4096);
            let inner = Arc::clone(&this.inner);

            // I/O 在 async block 内完成，数据通过 Vec<u8> 传出
            let result: Result<Vec<u8>, mlua::Error> = block(
                TIMEOUT_IO,
                async move {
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
                            Err(e) => Err(mlua::Error::external(format!("recv: {e}"))),
                        },
                        _ => Err(mlua::Error::external("not connected")),
                    }
                },
                "recv",
            );

            match result {
                Ok(data) if data.is_empty() => Ok(Value::Nil),
                Ok(data) => Ok(Value::String(lua.create_string(&data)?)),
                Err(e) => Err(e),
            }
        });

        methods.add_method("close", |_, this, (): ()| {
            let inner = Arc::clone(&this.inner);
            rt().block_on(async move { *inner.lock().await = SocketInner::Closed });
            Ok(true)
        });

        methods.add_method("setopt", |_, _this, (_opt, _val): (String, Value)| Ok(true));
        methods.add_method("fileno", |_, _this, (): ()| Ok(-1i64));
    }
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 2)?;

    m.set(
        "create",
        lua.create_function(|lua, (_d, _t): (Option<String>, Option<String>)| {
            lua.create_userdata(XiYuanSocket {
                inner: Arc::new(Mutex::new(SocketInner::Tcp(None))),
            })
        })?,
    )?;

    let h = rt();
    m.set(
        "connect",
        lua.create_function(move |lua, (host, port): (String, u16)| {
            let addr = format!("{host}:{port}");
            let stream = match h.block_on(tokio::time::timeout(
                TIMEOUT_CONNECT,
                TcpStream::connect(&addr),
            )) {
                Ok(Ok(s)) => s,
                Ok(Err(e)) => return Err(mlua::Error::external(format!("connect {addr}: {e}"))),
                Err(_) => return Err(mlua::Error::external(format!("connect {addr}: 超时"))),
            };
            lua.create_userdata(XiYuanSocket {
                inner: Arc::new(Mutex::new(SocketInner::Tcp(Some(stream)))),
            })
        })?,
    )?;

    Ok(m)
}
