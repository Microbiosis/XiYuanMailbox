// api/offline.rs — 离线队列 API + 重放引擎 (Flutter → Rust)
//
// 提供队列管理接口和网络恢复后自动重放功能。

use serde::{Deserialize, Serialize};
use std::collections::HashMap;

/// 离线操作信息（FRB 传输对象）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct OfflineOpInfo {
    pub id: String,
    pub op_type: String,
    pub params: HashMap<String, String>,
    pub priority: u8,
    pub status: String,
    pub retries: u32,
    pub max_retries: u32,
    pub created_at: i64,
}

fn op_to_info(op: &crate::offline::OfflineOp) -> OfflineOpInfo {
    OfflineOpInfo {
        id: op.id.clone(),
        op_type: op.op_type.clone(),
        params: op.params.clone(),
        priority: op.priority,
        status: op.status.clone(),
        retries: op.retries,
        max_retries: op.max_retries,
        created_at: op.created_at,
    }
}

/// 入队离线操作
pub fn api_offline_enqueue(
    op_type: String,
    params: HashMap<String, String>,
    priority: Option<u8>,
) -> anyhow::Result<bool> {
    Ok(crate::offline::queue::enqueue(&op_type, params, priority))
}

/// 列出所有离线操作
pub fn api_offline_list() -> anyhow::Result<Vec<OfflineOpInfo>> {
    let store = crate::offline::get_store();
    let s = crate::read_or_recover(store, "OfflineQueue");
    Ok(s.ops.iter().map(op_to_info).collect())
}

/// 获取队列大小
pub fn api_offline_size() -> anyhow::Result<u32> {
    Ok(crate::offline::queue::size() as u32)
}

/// 清空队列
pub fn api_offline_clear() -> anyhow::Result<bool> {
    crate::offline::queue::clear();
    Ok(true)
}

/// 设置网络状态并触发重放
pub fn api_offline_set_network(status: String) -> anyhow::Result<bool> {
    crate::offline::queue::set_network(&status);
    if status == "online" {
        // 网络恢复，触发重放
        replay_pending_ops();
    }
    Ok(true)
}

/// 手动触发重放
pub fn api_offline_replay() -> anyhow::Result<u32> {
    Ok(replay_pending_ops())
}

/// 重放所有 pending 操作，返回成功数量
fn replay_pending_ops() -> u32 {
    let mut success_count = 0u32;

    loop {
        let op = match crate::offline::queue::dequeue() {
            Some(op) if op.status == "pending" || op.status == "retry" => op,
            _ => break,
        };

        let result = execute_op(&op);
        match result {
            Ok(()) => {
                success_count += 1;
                crate::event_bus::publish(crate::event_bus::Event::OfflineOpReplayed {
                    op_id: op.id.clone(),
                    op_type: op.op_type.clone(),
                    success: true,
                });
            }
            Err(e) => {
                tracing::warn!("离线操作重放失败: {} ({})", op.op_type, e);
                // 尝试重试
                let mut op = op;
                if op.retries < op.max_retries {
                    op.retries += 1;
                    op.status = "retry".into();
                    // 重新入队
                    let store = crate::offline::get_store();
                    let mut s = crate::write_or_recover(store, "OfflineQueue");
                    let idx = s
                        .ops
                        .binary_search_by(|o| op.priority.cmp(&o.priority))
                        .unwrap_or_else(|i| i);
                    s.ops.insert(idx, op.clone());
                    if let Ok(db) = super::storage::ensure_store() {
                        let _ = db.put_offline_op(&op);
                    }
                } else {
                    crate::event_bus::publish(crate::event_bus::Event::OfflineOpReplayed {
                        op_id: op.id.clone(),
                        op_type: op.op_type.clone(),
                        success: false,
                    });
                }
            }
        }
    }

    success_count
}

/// 执行单个离线操作
fn execute_op(op: &crate::offline::OfflineOp) -> Result<(), String> {
    match op.op_type.as_str() {
        "send_mail" => {
            let to = op.params.get("to").cloned().unwrap_or_default();
            let subject = op.params.get("subject").cloned().unwrap_or_default();
            let body = op.params.get("body").cloned().unwrap_or_default();
            let cc = op.params.get("cc").cloned();
            match super::api_send_mail(to, subject, body, cc, None) {
                Ok(r) if r.success => Ok(()),
                Ok(r) => Err(r.message.unwrap_or("发送失败".into())),
                Err(e) => Err(e.to_string()),
            }
        }
        "toggle_read" => {
            let id = op.params.get("mail_id").cloned().unwrap_or_default();
            super::storage::api_storage_toggle_read(id)
                .map(|_| ())
                .map_err(|e| e.to_string())
        }
        "toggle_star" => {
            let id = op.params.get("mail_id").cloned().unwrap_or_default();
            super::storage::api_storage_toggle_star(id)
                .map(|_| ())
                .map_err(|e| e.to_string())
        }
        "delete_mail" => {
            let id = op.params.get("mail_id").cloned().unwrap_or_default();
            super::storage::api_storage_delete(id)
                .map(|_| ())
                .map_err(|e| e.to_string())
        }
        other => Err(format!("未知操作类型: {other}")),
    }
}
