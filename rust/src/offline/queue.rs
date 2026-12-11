// queue.rs — 离线操作队列 (redb 持久化)
//
// 入队/出队/清空/重试时同步写入 redb，进程重启后自动恢复。

use crate::now;
use rand::RngCore;
use std::collections::HashMap;

const LOCK_NAME: &str = "OfflineQueue";

/// 入队操作（内存 + redb 双写）
pub fn enqueue(op_type: &str, params: HashMap<String, String>, priority: Option<u8>) -> bool {
    let store = super::get_store();
    let mut s = crate::write_or_recover(store, LOCK_NAME);
    if s.ops.len() >= s.max_size {
        return false;
    }
    let op = super::OfflineOp {
        id: format!("{:016x}", rand::rngs::OsRng.next_u64()),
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
    // 按 priority 降序插入：越大越紧急，越靠前出队
    let idx = s
        .ops
        .binary_search_by(|o| op.priority.cmp(&o.priority))
        .unwrap_or_else(|i| i);
    s.ops.insert(idx, op);
    true
}

/// 出队操作（内存 + redb 双删）
pub fn dequeue() -> Option<super::OfflineOp> {
    let store = super::get_store();
    let mut s = crate::write_or_recover(store, LOCK_NAME);
    if s.ops.is_empty() {
        None
    } else {
        let op = s.ops.pop_front()?;
        if let Ok(db) = crate::api::storage::ensure_store() {
            let _ = db.delete_offline_op(&op.id);
        }
        Some(op)
    }
}

/// 查看队首
pub fn peek() -> Option<super::OfflineOp> {
    let store = super::get_store();
    let s = crate::read_or_recover(store, LOCK_NAME);
    s.ops.front().cloned()
}

/// 获取待同步操作
pub fn sync_ops() -> Vec<super::OfflineOp> {
    let store = super::get_store();
    let s = crate::read_or_recover(store, LOCK_NAME);
    s.ops
        .iter()
        .filter(|o| o.status == "pending")
        .cloned()
        .collect()
}

/// 重试操作
pub fn retry(op_id: &str) -> bool {
    let updated = {
        let store = super::get_store();
        let mut s = crate::write_or_recover(store, LOCK_NAME);
        match s.ops.iter_mut().find(|o| o.id == op_id) {
            Some(op) if op.retries < op.max_retries => {
                op.retries += 1;
                op.status = "retry".into();
                Some(op.clone())
            }
            _ => None,
        }
    };
    // 锁外持久化
    if let Some(op) = updated {
        if let Ok(db) = crate::api::storage::ensure_store() {
            let _ = db.put_offline_op(&op);
        }
        return true;
    }
    false
}

/// 队列大小
pub fn size() -> usize {
    crate::read_or_recover(super::get_store(), LOCK_NAME)
        .ops
        .len()
}

/// 清空队列（内存 + redb 双清）
pub fn clear() {
    {
        let store = super::get_store();
        let mut s = crate::write_or_recover(store, LOCK_NAME);
        s.ops.clear();
    }
    if let Ok(db) = crate::api::storage::ensure_store() {
        let _ = db.clear_offline_ops();
    }
}

/// 设置网络状态
pub fn set_network(status: &str) {
    crate::write_or_recover(super::get_store(), LOCK_NAME).network = status.to_string();
}

/// 获取当前网络状态
pub fn get_network() -> String {
    crate::read_or_recover(super::get_store(), LOCK_NAME)
        .network
        .clone()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_priority_order_high_first() {
        clear();
        enqueue("t", HashMap::new(), Some(1));
        enqueue("t", HashMap::new(), Some(9));
        enqueue("t", HashMap::new(), Some(5));

        let first = dequeue().unwrap();
        let second = dequeue().unwrap();
        let third = dequeue().unwrap();
        assert_eq!((first.priority, second.priority, third.priority), (9, 5, 1));
        assert!(dequeue().is_none());
    }
}
