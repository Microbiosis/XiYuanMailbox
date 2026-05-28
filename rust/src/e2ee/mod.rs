// e2ee/mod.rs — E2EE 协议层
// 纯 Rust 数据结构和子模块。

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
