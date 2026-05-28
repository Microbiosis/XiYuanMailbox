// queue.rs — 离线操作队列
// 纯 Rust 离线队列。

use crate::now;
use rand08::RngCore;
use std::collections::HashMap;

/// 入队操作（纯 Rust）
pub fn enqueue(op_type: &str, params: HashMap<String, String>, priority: Option<u8>) -> bool {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if s.ops.len() >= s.max_size {
        return false;
    }
    let op = super::OfflineOp {
        id: format!("{:016x}", rand08::rngs::OsRng.next_u64()),
        op_type: op_type.to_string(),
        params,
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
    true
}

/// 出队操作（纯 Rust）
pub fn dequeue() -> Option<super::OfflineOp> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if s.ops.is_empty() {
        None
    } else {
        Some(s.ops.remove(0))
    }
}

/// 查看队首（纯 Rust）
pub fn peek() -> Option<super::OfflineOp> {
    let store = super::get_store();
    let s = store.read().unwrap();
    s.ops.first().cloned()
}

/// 获取待同步操作（纯 Rust）
pub fn sync_ops() -> Vec<super::OfflineOp> {
    let store = super::get_store();
    let s = store.read().unwrap();
    s.ops.iter().filter(|o| o.status == "pending").cloned().collect()
}

/// 重试操作（纯 Rust）
pub fn retry(op_id: &str) -> bool {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if let Some(op) = s.ops.iter_mut().find(|o| o.id == op_id) {
        if op.retries < op.max_retries {
            op.retries += 1;
            op.status = "retry".into();
            return true;
        }
    }
    false
}

/// 队列大小（纯 Rust）
pub fn size() -> usize {
    super::get_store().read().unwrap().ops.len()
}

/// 清空队列（纯 Rust）
pub fn clear() {
    super::get_store().write().unwrap().ops.clear();
}

/// 设置网络状态（纯 Rust）
pub fn set_network(status: &str) {
    super::get_store().write().unwrap().network = status.to_string();
}
