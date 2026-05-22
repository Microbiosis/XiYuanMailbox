// queue.rs — 离线操作队列

use mlua::{Lua, Result as LuaResult, Table, Value};
use rand08::RngCore;
use std::collections::HashMap;
use std::time::{SystemTime, UNIX_EPOCH};

fn now() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as i64
}

fn encode_op(lua: &Lua, op: &super::OfflineOp) -> LuaResult<Table> {
    let t = lua.create_table()?;
    t.set("id", op.id.as_str())?;
    t.set("type", op.op_type.as_str())?;
    t.set("priority", op.priority)?;
    t.set("status", op.status.as_str())?;
    t.set("retries", op.retries)?;
    t.set("created_at", op.created_at)?;
    Ok(t)
}

fn parse_params(tbl: &Table) -> HashMap<String, String> {
    let mut m = HashMap::new();
    for pair in tbl.pairs::<String, String>() {
        if let Ok((k, v)) = pair {
            m.insert(k, v);
        }
    }
    m
}

pub fn enqueue(
    _lua: &Lua,
    (op_type, params, priority): (String, Option<Table>, Option<u8>),
) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if s.ops.len() >= s.max_size {
        return Ok(Value::Boolean(false));
    }
    let op = super::OfflineOp {
        id: format!("{:016x}", rand08::rngs::OsRng.next_u64()),
        op_type,
        params: params.map(|t| parse_params(&t)).unwrap_or_default(),
        priority: priority.unwrap_or(5),
        status: "pending".into(),
        retries: 0,
        max_retries: 3,
        created_at: now(),
    };
    let idx = s
        .ops
        .binary_search_by_key(&op.priority, |o| o.priority)
        .unwrap_or_else(|i| i);
    s.ops.insert(idx, op);
    Ok(Value::Boolean(true))
}

pub fn dequeue(lua: &Lua, _: ()) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if s.ops.is_empty() {
        return Ok(Value::Nil);
    }
    let op = s.ops.remove(0);
    Ok(Value::Table(encode_op(lua, &op)?))
}

pub fn peek(lua: &Lua, _: ()) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    match s.ops.first() {
        Some(op) => Ok(Value::Table(encode_op(lua, op)?)),
        None => Ok(Value::Nil),
    }
}

pub fn sync_ops(lua: &Lua, _: ()) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    let pending: Vec<super::OfflineOp> = s
        .ops
        .iter()
        .filter(|o| o.status == "pending")
        .cloned()
        .collect();
    drop(s);
    let tbl = lua.create_table()?;
    for (i, op) in pending.iter().enumerate() {
        tbl.set(i + 1, encode_op(lua, op)?)?;
    }
    Ok(Value::Table(tbl))
}

pub fn retry(_lua: &Lua, op_id: String) -> LuaResult<Value> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if let Some(op) = s.ops.iter_mut().find(|o| o.id == op_id) {
        if op.retries < op.max_retries {
            op.retries += 1;
            op.status = "retry".into();
            return Ok(Value::Boolean(true));
        }
    }
    Ok(Value::Boolean(false))
}

pub fn size(_lua: &Lua, _: ()) -> LuaResult<Value> {
    Ok(Value::Integer(
        super::get_store().read().unwrap().ops.len() as i64
    ))
}

pub fn clear(_lua: &Lua, _: ()) -> LuaResult<Value> {
    super::get_store().write().unwrap().ops.clear();
    Ok(Value::Boolean(true))
}

pub fn set_network(_lua: &Lua, status: String) -> LuaResult<Value> {
    super::get_store().write().unwrap().network = status;
    Ok(Value::Boolean(true))
}
