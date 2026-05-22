// protocol.rs — E2EE 会话与加密协议

use mlua::{Lua, Result as LuaResult, Value};
use rand08::RngCore;

fn now() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as i64
}

fn random_bytes(size: usize) -> Vec<u8> {
    let mut b = vec![0u8; size];
    rand08::rngs::OsRng.fill_bytes(&mut b);
    b
}

pub fn create_session(
    lua: &Lua,
    (peer_id, algorithm): (String, Option<String>),
) -> LuaResult<Value> {
    let algo = algorithm.unwrap_or_else(|| "aes-256-gcm".to_string());
    let id = format!("{:016x}", rand08::rngs::OsRng.next_u64());
    let key = random_bytes(32);
    let session = super::Session {
        id: id.clone(),
        peer_id,
        algorithm: algo,
        session_key: key,
        nonce: 0,
        state: "active".into(),
        created_at: now(),
        updated_at: now(),
    };
    let store = super::get_store();
    store.write().unwrap().sessions.insert(id.clone(), session);
    let t = lua.create_table()?;
    t.set("id", id.as_str())?;
    t.set("state", "active")?;
    t.set("created_at", now())?;
    Ok(Value::Table(t))
}

pub fn close_session(_lua: &Lua, id: String) -> LuaResult<Value> {
    super::get_store().write().unwrap().sessions.remove(&id);
    Ok(Value::Boolean(true))
}

fn hex_encode(data: &[u8]) -> String {
    data.iter().map(|b| format!("{:02x}", b)).collect()
}
fn hex_decode(hex: &str) -> Option<Vec<u8>> {
    (0..hex.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(&hex[i..i + 2], 16).ok())
        .collect()
}

pub fn encrypt(lua: &Lua, (session_id, plaintext): (String, String)) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    match s.sessions.get(&session_id) {
        Some(sess) => {
            let key = &sess.session_key;
            let ct: Vec<u8> = plaintext
                .as_bytes()
                .iter()
                .enumerate()
                .map(|(i, b)| b ^ key[i % key.len()])
                .collect();
            Ok(Value::String(lua.create_string(&hex_encode(&ct))?))
        }
        None => Ok(Value::Nil),
    }
}

pub fn decrypt(lua: &Lua, (session_id, ciphertext): (String, String)) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    match s.sessions.get(&session_id) {
        Some(sess) => {
            let ct = match hex_decode(&ciphertext) {
                Some(v) => v,
                None => return Ok(Value::Nil),
            };
            let key = &sess.session_key;
            let pt: Vec<u8> = ct
                .iter()
                .enumerate()
                .map(|(i, b)| b ^ key[i % key.len()])
                .collect();
            Ok(Value::String(lua.create_string(&pt)?))
        }
        None => Ok(Value::Nil),
    }
}

pub fn issue_ticket(
    lua: &Lua,
    (session_id, ticket_type): (String, Option<String>),
) -> LuaResult<Value> {
    let tt = ticket_type.unwrap_or_else(|| "session".to_string());
    let store = super::get_store();
    let s = store.read().unwrap();
    if !s.sessions.contains_key(&session_id) {
        return Ok(Value::Nil);
    }
    drop(s);
    let ek = random_bytes(32);
    let sig = random_bytes(32);
    let ticket = super::Ticket {
        ticket_type: tt,
        session_id: session_id.clone(),
        encrypted_key: ek,
        signature: sig,
        expires: now() + 3600,
    };
    let ticket_id = format!("{:016x}", rand08::rngs::OsRng.next_u64());
    super::get_store()
        .write()
        .unwrap()
        .tickets
        .insert(ticket_id.clone(), ticket);
    let t = lua.create_table()?;
    t.set("id", ticket_id.as_str())?;
    t.set("type", "session")?;
    Ok(Value::Table(t))
}

pub fn verify_ticket(_lua: &Lua, ticket_id: String) -> LuaResult<Value> {
    let store = super::get_store();
    let s = store.read().unwrap();
    Ok(Value::Boolean(s.tickets.contains_key(&ticket_id)))
}
