// offline/mod.rs — 离线队列

pub mod queue;

use std::collections::HashMap;
use std::sync::{OnceLock, RwLock};

#[derive(Clone)]
pub struct OfflineOp {
    pub id: String,
    pub op_type: String,
    pub params: HashMap<String, String>,
    pub priority: u8,
    pub status: String,
    pub retries: u32,
    pub max_retries: u32,
    pub created_at: i64,
}

pub struct OfflineQueue {
    pub ops: Vec<OfflineOp>,
    pub network: String,
    pub max_size: usize,
}

static STORE: OnceLock<RwLock<OfflineQueue>> = OnceLock::new();

pub(crate) fn get_store() -> &'static RwLock<OfflineQueue> {
    STORE.get_or_init(|| RwLock::new(OfflineQueue {
        ops: Vec::with_capacity(1000),
        network: "online".into(),
        max_size: 1000,
    }))
}

use mlua::{Lua, Result as LuaResult, Table};

pub fn register(lua: &Lua) -> LuaResult<()> {
    let o = lua.create_table()?;
    o.set("enqueue",      lua.create_function(queue::enqueue)?)?;
    o.set("dequeue",      lua.create_function(queue::dequeue)?)?;
    o.set("peek",         lua.create_function(queue::peek)?)?;
    o.set("sync",         lua.create_function(queue::sync_ops)?)?;
    o.set("retry",        lua.create_function(queue::retry)?)?;
    o.set("size",         lua.create_function(queue::size)?)?;
    o.set("clear",        lua.create_function(queue::clear)?)?;
    o.set("set_network",  lua.create_function(queue::set_network)?)?;
    let ext: Table = lua.globals().get("ext")?;
    ext.set("offline", o)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
