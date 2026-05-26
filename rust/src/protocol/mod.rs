// protocol/mod.rs — IMAP/SMTP/POP3 protocol engine
// Registered as ext.mail.*
//
// 阻塞协议 I/O 通过 spawn_blocking 隔离到 Tokio 阻塞线程池，
// Lua 回调仅做 rt().block_on(async_pool_fn)，不直接执行网络 I/O。
pub mod account;
pub mod auth;
pub mod imap;
pub mod pool;
pub mod pop3;
pub mod smtp;

use mlua::{Lua, Result as LuaResult, Table};
use std::sync::Arc;

/// 获取 Tokio runtime handle（优先当前上下文，兜底全局单例）
fn rt() -> tokio::runtime::Handle {
    tokio::runtime::Handle::try_current().unwrap_or_else(|_| {
        static RT: std::sync::OnceLock<tokio::runtime::Runtime> = std::sync::OnceLock::new();
        RT.get_or_init(|| tokio::runtime::Runtime::new().expect("tokio runtime"))
            .handle()
            .clone()
    })
}

pub fn register(lua: &Lua) -> LuaResult<()> {
    let pool = Arc::new(pool::SessionPool::new());

    let mail = lua.create_table_with_capacity(0, 7)?;

    let p = pool.clone();
    mail.set(
        "connect",
        lua.create_function(move |lua, config: Table| {
            rt().block_on(pool::connect(lua, &p, config))
        })?,
    )?;

    let p = pool.clone();
    mail.set(
        "disconnect",
        lua.create_function(move |_, sid: String| pool::disconnect(&p, &sid))?,
    )?;

    let p = pool.clone();
    mail.set(
        "fetch",
        lua.create_function(
            move |lua, (sid, folder, opts): (String, String, Option<Table>)| {
                rt().block_on(pool::fetch(lua, &p, &sid, &folder, opts))
            },
        )?,
    )?;

    let p = pool.clone();
    mail.set(
        "send",
        lua.create_function(move |lua, (sid, envelope): (String, Table)| {
            rt().block_on(pool::send(lua, &p, &sid, envelope))
        })?,
    )?;

    let p = pool.clone();
    mail.set(
        "search",
        lua.create_function(move |lua, (sid, query): (String, String)| {
            rt().block_on(pool::search(lua, &p, &sid, &query))
        })?,
    )?;

    let p = pool.clone();
    mail.set(
        "set_flags",
        lua.create_function(
            move |_, (sid, ids, flags): (String, Vec<String>, Vec<String>)| {
                rt().block_on(pool::set_flags(&p, &sid, &ids, &flags))
            },
        )?,
    )?;

    let p = pool.clone();
    mail.set(
        "sync",
        lua.create_function(move |lua, (sid, folder): (String, String)| {
            rt().block_on(pool::sync(lua, &p, &sid, &folder))
        })?,
    )?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("mail", mail)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
