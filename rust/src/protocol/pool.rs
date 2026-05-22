// protocol/pool.rs
use crate::protocol::account::AccountConfig;
use crate::protocol::imap::ImapSession;
use crate::protocol::smtp::SmtpSession;
use mlua::{Lua, Result as LuaResult, Table, Value};
use std::collections::HashMap;
use std::sync::Mutex;

pub struct SessionPool {
    pub imap_sessions: Mutex<HashMap<String, ImapSession>>,
    pub smtp_sessions: Mutex<HashMap<String, SmtpSession>>,
    pub configs: Mutex<HashMap<String, AccountConfig>>,
}

impl SessionPool {
    pub fn new() -> Self {
        Self {
            imap_sessions: Mutex::new(HashMap::new()),
            smtp_sessions: Mutex::new(HashMap::new()),
            configs: Mutex::new(HashMap::new()),
        }
    }
}

pub fn connect(lua: &Lua, _pool: &SessionPool, _config: Table) -> LuaResult<Value> {
    // TODO: deserialize config, create IMAP+SMTP sessions, return session_id
    Ok(Value::String(lua.create_string("placeholder-sid")?))
}

pub fn disconnect(_pool: &SessionPool, _sid: &str) -> LuaResult<Value> {
    Ok(Value::Boolean(true))
}

pub fn fetch(
    lua: &Lua,
    _pool: &SessionPool,
    _sid: &str,
    _folder: &str,
    _opts: Option<Table>,
) -> LuaResult<Value> {
    Ok(Value::Table(lua.create_table()?))
}

pub fn send(_lua: &Lua, _pool: &SessionPool, _sid: &str, _envelope: Table) -> LuaResult<Value> {
    Ok(Value::Boolean(true))
}

pub fn search(lua: &Lua, _pool: &SessionPool, _sid: &str, _query: &str) -> LuaResult<Value> {
    Ok(Value::Table(lua.create_table()?))
}

pub fn set_flags(
    _pool: &SessionPool,
    _sid: &str,
    _ids: &[String],
    _flags: &[String],
) -> LuaResult<Value> {
    Ok(Value::Boolean(true))
}

pub fn sync(lua: &Lua, _pool: &SessionPool, _sid: &str, _folder: &str) -> LuaResult<Value> {
    Ok(Value::Table(lua.create_table()?))
}
