// offline/mod.rs — 离线队列
// 纯 Rust 数据结构和子模块。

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
    STORE.get_or_init(|| {
        RwLock::new(OfflineQueue {
            ops: Vec::with_capacity(1000),
            network: "online".into(),
            max_size: 1000,
        })
    })
}
