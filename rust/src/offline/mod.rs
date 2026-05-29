// offline/mod.rs — 离线队列
//
// 离线操作缓存 + redb 持久化 + 网络恢复后自动重放。

pub mod queue;

use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::sync::{OnceLock, RwLock};

/// 离线操作
#[derive(Clone, Debug, Serialize, Deserialize)]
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
        let mut ops = Vec::with_capacity(1000);
        // 启动时从 redb 恢复队列
        if let Ok(store) = crate::api::storage::ensure_store() {
            if let Ok(saved) = store.get_offline_ops() {
                ops = saved;
            }
        }
        RwLock::new(OfflineQueue {
            ops,
            network: "online".into(),
            max_size: 1000,
        })
    })
}
