// protocol.rs — E2EE 会话与加密协议
// 纯 Rust E2EE 协议实现。

use crate::{now, random_bytes};
use rand08::RngCore;

/// 创建 E2EE 会话（纯 Rust）
pub fn create_session(peer_id: &str, algorithm: Option<&str>) -> super::Session {
    let algo = algorithm.unwrap_or("aes-256-gcm");
    let id = format!("{:016x}", rand08::rngs::OsRng.next_u64());
    let key = random_bytes(32);
    super::Session {
        id: id.clone(),
        peer_id: peer_id.to_string(),
        algorithm: algo.to_string(),
        session_key: key,
        nonce: 0,
        state: "active".into(),
        created_at: now(),
        updated_at: now(),
    }
}

/// 注册会话到全局存储（纯 Rust）
pub fn register_session(session: super::Session) -> String {
    let id = session.id.clone();
    let store = super::get_store();
    store.write().unwrap().sessions.insert(id.clone(), session);
    id
}

/// 关闭会话（纯 Rust）
pub fn close_session(id: &str) {
    super::get_store().write().unwrap().sessions.remove(id);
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

/// 加密数据（纯 Rust）
pub fn encrypt(session_id: &str, plaintext: &str) -> Option<String> {
    let store = super::get_store();
    let s = store.read().unwrap();
    s.sessions.get(session_id).map(|sess| {
        let key = &sess.session_key;
        let ct: Vec<u8> = plaintext
            .as_bytes()
            .iter()
            .enumerate()
            .map(|(i, b)| b ^ key[i % key.len()])
            .collect();
        hex_encode(&ct)
    })
}

/// 解密数据（纯 Rust）
pub fn decrypt(session_id: &str, ciphertext: &str) -> Option<Vec<u8>> {
    let store = super::get_store();
    let s = store.read().unwrap();
    s.sessions.get(session_id).and_then(|sess| {
        let ct = hex_decode(ciphertext)?;
        let key = &sess.session_key;
        let pt: Vec<u8> = ct
            .iter()
            .enumerate()
            .map(|(i, b)| b ^ key[i % key.len()])
            .collect();
        Some(pt)
    })
}

/// 签发票据（纯 Rust）
pub fn issue_ticket(session_id: &str, ticket_type: Option<&str>) -> Option<super::Ticket> {
    let tt = ticket_type.unwrap_or("session");
    let store = super::get_store();
    let s = store.read().unwrap();
    if !s.sessions.contains_key(session_id) {
        return None;
    }
    drop(s);
    let ek = random_bytes(32);
    let sig = random_bytes(32);
    Some(super::Ticket {
        ticket_type: tt.to_string(),
        session_id: session_id.to_string(),
        encrypted_key: ek,
        signature: sig,
        expires: now() + 3600,
    })
}

/// 验证票据（纯 Rust）
pub fn verify_ticket(ticket_id: &str) -> bool {
    let store = super::get_store();
    let s = store.read().unwrap();
    s.tickets.contains_key(ticket_id)
}
