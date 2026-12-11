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
    /// 按优先级降序排列：索引 0 为最高优先级，出队顺序即 priority 从大到小
    pub ops: std::collections::VecDeque<OfflineOp>,
    pub network: String,
    pub max_size: usize,
}

static STORE: OnceLock<RwLock<OfflineQueue>> = OnceLock::new();

pub(crate) fn get_store() -> &'static RwLock<OfflineQueue> {
    STORE.get_or_init(|| {
        let mut ops = std::collections::VecDeque::with_capacity(1000);
        // 启动时从 redb 恢复队列（按 priority 降序重排）
        if let Ok(store) = crate::api::storage::ensure_store() {
            if let Ok(saved) = store.get_offline_ops() {
                let mut saved = saved;
                saved.sort_by_key(|o| std::cmp::Reverse(o.priority));
                ops.extend(saved);
            }
        }
        RwLock::new(OfflineQueue {
            ops,
            network: "online".into(),
            max_size: 1000,
        })
    })
}
