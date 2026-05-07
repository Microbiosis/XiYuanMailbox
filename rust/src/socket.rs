// socket.rs — 异步 Socket 模块
// tokio 异步 I/O，create_module 模式，recv 缓冲区复用。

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

impl UserData for XiYuanSocket {
    fn add_methods<M: UserDataMethods<Self>>(methods: &mut M) {
        methods.add_async_method("connect", |_lua, this, (host, port): (String, u16)| async move {
            let stream = TcpStream::connect(format!("{}:{}", host, port)).await
                .map_err(mlua::Error::external)?;
            *this.inner.lock().await = SocketInner::Tcp(Some(stream));
            Ok(true)
        });

        methods.add_async_method("bind", |_lua, this, (host, port): (String, u16)| async move {
            let listener = TcpListener::bind(format!("{}:{}", host, port)).await
                .map_err(mlua::Error::external)?;
            *this.inner.lock().await = SocketInner::TcpListener(Some(listener));
            Ok(true)
        });

        methods.add_async_method("accept", |lua, this, (): ()| async move {
            let mut inner = this.inner.lock().await;
            if let SocketInner::TcpListener(Some(ref mut l)) = *inner {
                let (stream, _) = l.accept().await.map_err(mlua::Error::external)?;
                let new_sock = lua.create_userdata(XiYuanSocket {
                    inner: Mutex::new(SocketInner::Tcp(Some(stream))),
                })?;
                Ok(Value::UserData(new_sock))
            } else {
                Err(mlua::Error::external("not a listener"))
            }
        });

        methods.add_async_method("send", |_lua, this, data: mlua::String| async move {
            let mut inner = this.inner.lock().await;
            if let SocketInner::Tcp(Some(ref mut s)) = *inner {
                let bytes = data.as_bytes();
                s.write_all(bytes).await.map_err(mlua::Error::external)?;
                Ok(bytes.len() as i64)
            } else {
                Err(mlua::Error::external("not connected"))
            }
        });

        methods.add_async_method("recv", |_lua, this, size: Option<usize>| async move {
            let len = size.unwrap_or(4096);
            let mut buf = get_recv_buf(len);  // 线程局部缓冲池

            let mut inner = this.inner.lock().await;
            if let SocketInner::Tcp(Some(ref mut s)) = *inner {
                match s.read(&mut buf).await {
                    Ok(0) => Ok(Value::Nil),
                    Ok(n) => {
                        buf.truncate(n);
                        Ok(Value::String(mlua::String::from(buf)))
                    }
                    Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => {
                        Ok(Value::Nil)
                    }
                    Err(e) => Err(mlua::Error::external(e)),
                }
            } else {
                Err(mlua::Error::external("not connected"))
            }
        });

        methods.add_async_method("close", |_lua, this, (): ()| async move {
            *this.inner.lock().await = SocketInner::Closed;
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

    m.set("connect", lua.create_async_function(|lua, (host, port): (String, u16)| async move {
        let stream = TcpStream::connect(format!("{}:{}", host, port)).await
            .map_err(mlua::Error::external)?;
        lua.create_userdata(XiYuanSocket {
            inner: Mutex::new(SocketInner::Tcp(Some(stream))),
        })
    })?)?;

    Ok(m)
}
