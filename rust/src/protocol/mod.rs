// protocol/mod.rs — IMAP/SMTP/POP3 protocol engine
// Registered as ext.mail.*
pub mod account;
pub mod auth;
pub mod imap;
pub mod pool;
pub mod pop3;
pub mod smtp;

use mlua::{Lua, Result as LuaResult, Table};
use std::sync::Arc;

pub fn register(lua: &Lua) -> LuaResult<()> {
    let pool = Arc::new(pool::SessionPool::new());

    let mail = lua.create_table_with_capacity(0, 7)?;

    let p = pool.clone();
    mail.set(
        "connect",
        lua.create_function(move |lua, config: Table| pool::connect(lua, &p, config))?,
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
                pool::fetch(lua, &p, &sid, &folder, opts)
            },
        )?,
    )?;

    let p = pool.clone();
    mail.set(
        "send",
        lua.create_function(move |lua, (sid, envelope): (String, Table)| {
            pool::send(lua, &p, &sid, envelope)
        })?,
    )?;

    let p = pool.clone();
    mail.set(
        "search",
        lua.create_function(move |lua, (sid, query): (String, String)| {
            pool::search(lua, &p, &sid, &query)
        })?,
    )?;

    let p = pool.clone();
    mail.set(
        "set_flags",
        lua.create_function(
            move |_, (sid, ids, flags): (String, Vec<String>, Vec<String>)| {
                pool::set_flags(&p, &sid, &ids, &flags)
            },
        )?,
    )?;

    let p = pool.clone();
    mail.set(
        "sync",
        lua.create_function(move |lua, (sid, folder): (String, String)| {
            pool::sync(lua, &p, &sid, &folder)
        })?,
    )?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("mail", mail)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
