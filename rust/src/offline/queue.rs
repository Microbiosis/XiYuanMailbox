// queue.rs — 离线操作队列 (redb 持久化)
//
// 入队/出队/清空/重试时同步写入 redb，进程重启后自动恢复。

use crate::now;
use rand08::RngCore;
use std::collections::HashMap;

/// 入队操作（内存 + redb 双写）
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
    // 持久化到 redb
    if let Ok(db) = crate::api::storage::ensure_store() {
        let _ = db.put_offline_op(&op);
    }
    let idx = s
        .ops
        .binary_search_by_key(&op.priority, |o| o.priority)
        .unwrap_or_else(|i| i);
    s.ops.insert(idx, op);
    true
}

/// 出队操作（内存 + redb 双删）
pub fn dequeue() -> Option<super::OfflineOp> {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if s.ops.is_empty() {
        None
    } else {
        let op = s.ops.remove(0);
        if let Ok(db) = crate::api::storage::ensure_store() {
            let _ = db.delete_offline_op(&op.id);
        }
        Some(op)
    }
}

/// 查看队首
pub fn peek() -> Option<super::OfflineOp> {
    let store = super::get_store();
    let s = store.read().unwrap();
    s.ops.first().cloned()
}

/// 获取待同步操作
pub fn sync_ops() -> Vec<super::OfflineOp> {
    let store = super::get_store();
    let s = store.read().unwrap();
    s.ops
        .iter()
        .filter(|o| o.status == "pending")
        .cloned()
        .collect()
}

/// 重试操作
pub fn retry(op_id: &str) -> bool {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    if let Some(op) = s.ops.iter_mut().find(|o| o.id == op_id) {
        if op.retries < op.max_retries {
            op.retries += 1;
            op.status = "retry".into();
            // 持久化更新
            if let Ok(db) = crate::api::storage::ensure_store() {
                let _ = db.put_offline_op(op);
            }
            return true;
        }
    }
    false
}

/// 队列大小
pub fn size() -> usize {
    super::get_store().read().unwrap().ops.len()
}

/// 清空队列（内存 + redb 双清）
pub fn clear() {
    let store = super::get_store();
    let mut s = store.write().unwrap();
    s.ops.clear();
    if let Ok(db) = crate::api::storage::ensure_store() {
        let _ = db.clear_offline_ops();
    }
}

/// 设置网络状态
pub fn set_network(status: &str) {
    super::get_store().write().unwrap().network = status.to_string();
}

/// 获取当前网络状态
pub fn get_network() -> String {
    super::get_store().read().unwrap().network.clone()
}
