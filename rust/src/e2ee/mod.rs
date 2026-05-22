// e2ee/mod.rs — E2EE 协议层

pub mod protocol;

use std::collections::HashMap;
use std::sync::{OnceLock, RwLock};

#[derive(Clone)]
pub struct Session {
    pub id: String,
    pub peer_id: String,
    pub algorithm: String,
    pub session_key: Vec<u8>,
    pub nonce: u64,
    pub state: String,
    pub created_at: i64,
    pub updated_at: i64,
}

#[derive(Clone)]
pub struct Ticket {
    pub ticket_type: String,
    pub session_id: String,
    pub encrypted_key: Vec<u8>,
    pub signature: Vec<u8>,
    pub expires: i64,
}

pub struct E2EEState {
    pub sessions: HashMap<String, Session>,
    pub tickets: HashMap<String, Ticket>,
}

static STORE: OnceLock<RwLock<E2EEState>> = OnceLock::new();

pub(crate) fn get_store() -> &'static RwLock<E2EEState> {
    STORE.get_or_init(|| {
        RwLock::new(E2EEState {
            sessions: HashMap::new(),
            tickets: HashMap::new(),
        })
    })
}

use mlua::{Lua, Result as LuaResult, Table};

pub fn register(lua: &Lua) -> LuaResult<()> {
    let e = lua.create_table()?;
    e.set(
        "create_session",
        lua.create_function(protocol::create_session)?,
    )?;
    e.set(
        "close_session",
        lua.create_function(protocol::close_session)?,
    )?;
    e.set("encrypt", lua.create_function(protocol::encrypt)?)?;
    e.set("decrypt", lua.create_function(protocol::decrypt)?)?;
    e.set("issue_ticket", lua.create_function(protocol::issue_ticket)?)?;
    e.set(
        "verify_ticket",
        lua.create_function(protocol::verify_ticket)?,
    )?;
    let ext: Table = lua.globals().get("ext")?;
    ext.set("e2ee", e)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
