// socket.rs — 异步 Socket 模块
// tokio 异步 I/O，create_module 模式，recv 缓冲区复用。
// mlua 0.11: add_async_method → add_method + block_on

use mlua::{Lua, Result as LuaResult, Table, UserData, UserDataMethods, Value};
use std::sync::Arc;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::Mutex;

pub struct XiYuanSocket {
    inner: Mutex<SocketInner>,
}

enum SocketInner {
    Tcp(Option<TcpStream>),
    TcpListener(Option<TcpListener>),
    Closed,
}

// ── recv 缓冲区池（线程局部，避免每次分配 4KB） ──

thread_local! {
    static RECV_BUF: std::cell::RefCell<Vec<u8>> = std::cell::RefCell::new(vec![0u8; 65536]);
}

fn get_recv_buf(size: usize) -> Vec<u8> {
    RECV_BUF.with(|buf| {
        let mut buf = buf.borrow_mut();
        if buf.len() < size { buf.resize(size, 0); }
        let mut v = Vec::with_capacity(size);
        v.extend_from_slice(&buf[..size]);
        v
    })
}

fn rt() -> tokio::runtime::Handle {
    tokio::runtime::Handle::current()
}

impl UserData for XiYuanSocket {
    fn add_methods<M: UserDataMethods<Self>>(methods: &mut M) {
        methods.add_method("connect", |_lua, this, (host, port): (String, u16)| {
            let stream = rt().block_on(TcpStream::connect(format!("{}:{}", host, port)))
                .map_err(mlua::Error::external)?;
            rt().block_on(async { *this.inner.lock().await = SocketInner::Tcp(Some(stream)) });
            Ok(true)
        });

        methods.add_method("bind", |_lua, this, (host, port): (String, u16)| {
            let listener = rt().block_on(TcpListener::bind(format!("{}:{}", host, port)))
                .map_err(mlua::Error::external)?;
            rt().block_on(async { *this.inner.lock().await = SocketInner::TcpListener(Some(listener)) });
            Ok(true)
        });

        methods.add_method("accept", |lua, this, (): ()| {
            let stream = rt().block_on(async {
                let mut inner = this.inner.lock().await;
                if let SocketInner::TcpListener(Some(ref mut l)) = *inner {
                    let (stream, _) = l.accept().await.map_err(mlua::Error::external)?;
                    Ok::<_, mlua::Error>(stream)
                } else {
                    Err(mlua::Error::external("not a listener"))
                }
            })?;
            let new_sock = lua.create_userdata(XiYuanSocket {
                inner: Mutex::new(SocketInner::Tcp(Some(stream))),
            })?;
            Ok(Value::UserData(new_sock))
        });

        methods.add_method("send", |_lua, this, data: mlua::String| {
            let bytes = data.as_bytes().to_vec();
            let n = rt().block_on(async {
                let mut inner = this.inner.lock().await;
                if let SocketInner::Tcp(Some(ref mut s)) = *inner {
                    s.write_all(&bytes).await.map_err(mlua::Error::external)?;
                    Ok(bytes.len() as i64)
                } else {
                    Err(mlua::Error::external("not connected"))
                }
            })?;
            Ok(n)
        });

        methods.add_method("recv", |lua, this, size: Option<usize>| {
            let len = size.unwrap_or(4096);
            let mut buf = get_recv_buf(len);

            let result = rt().block_on(async {
                let mut inner = this.inner.lock().await;
                if let SocketInner::Tcp(Some(ref mut s)) = *inner {
                    match s.read(&mut buf).await {
                        Ok(0) => Ok(Value::Nil),
                        Ok(n) => {
                            buf.truncate(n);
                            Ok(Value::String(lua.create_string(&buf)?))
                        }
                        Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => {
                            Ok(Value::Nil)
                        }
                        Err(e) => Err(mlua::Error::external(e)),
                    }
                } else {
                    Err(mlua::Error::external("not connected"))
                }
            })?;
            Ok(result)
        });

        methods.add_method("close", |_lua, this, (): ()| {
            rt().block_on(async { *this.inner.lock().await = SocketInner::Closed });
            Ok(true)
        });

        methods.add_method("setopt", |_, _this, (_opt, _val): (String, Value)| {
            Ok(true)
        });

        methods.add_method("fileno", |_, _this, (): ()| Ok(-1i64));
    }
}

/// 创建并返回 socket 模块表
pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 2)?;

    m.set("create", lua.create_function(|lua, (_domain, _sock_type): (Option<String>, Option<String>)| {
        lua.create_userdata(XiYuanSocket {
            inner: Mutex::new(SocketInner::Tcp(None)),
        })
    })?)?;

    let h = rt();
    m.set("connect", lua.create_function(move |lua, (host, port): (String, u16)| {
        let stream = h.block_on(TcpStream::connect(format!("{}:{}", host, port)))
            .map_err(mlua::Error::external)?;
        lua.create_userdata(XiYuanSocket {
            inner: Mutex::new(SocketInner::Tcp(Some(stream))),
        })
    })?)?;

    Ok(m)
}
