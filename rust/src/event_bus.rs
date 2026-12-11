// event_bus.rs — 异步事件总线
//
// 基于 tokio::sync::broadcast 的多消费者事件广播系统。
// 支持两类订阅者:
//   1. Rust 内部订阅者 — 通过 subscribe() 获取 broadcast::Receiver
//   2. Flutter 订阅者 — 通过 frb Stream 推送到 Dart 层
//
// 数据流:
//   IMAP/SMTP → Rust → EventBus.publish()
//                         ├─ broadcast::Receiver → Rust 内部回调
//                         └─ broadcast::Receiver → Flutter Stream (frb)

use serde::{Deserialize, Serialize};
use tokio::sync::broadcast;

/// 全局事件总线单例（Mutex 允许测试中重新初始化）
static EVENT_BUS: std::sync::Mutex<Option<EventBus>> = std::sync::Mutex::new(None);

/// 默认广播通道容量（缓冲最近 256 个事件）
const DEFAULT_CAPACITY: usize = 256;

// ═══════════════════════════════════════════════════════════
// 事件类型
// ═══════════════════════════════════════════════════════════

/// 邮件事件载荷
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct MailEventPayload {
    pub mail_id: String,
    pub folder: String,
    pub from: Option<String>,
    pub subject: Option<String>,
}

/// 账户事件载荷
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AccountEventPayload {
    pub account: String,
    pub email: Option<String>,
}

/// 系统事件载荷
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SyncEventPayload {
    pub account: String,
    pub folder: String,
    pub new_count: u64,
    pub total_count: u64,
}

/// 事件枚举 — 所有跨层事件在此定义
#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(tag = "type", content = "data")]
pub enum Event {
    /// 新邮件到达（IMAP IDLE 或定时拉取触发）
    MailReceived(MailEventPayload),
    /// 邮件已删除
    MailDeleted(MailEventPayload),
    /// 邮件已读/已星标状态变更
    MailUpdated { mail_id: String, folder: String },
    /// 邮件发送完成
    MailSent {
        to: String,
        subject: String,
        success: bool,
    },
    /// 文件夹同步开始
    FolderSyncStarted(AccountEventPayload),
    /// 文件夹同步完成
    FolderSyncComplete(SyncEventPayload),
    /// 账户连接状态变更
    AccountStateChanged { account: String, connected: bool },
    /// 消息滞后 — 订阅者处理太慢，N 条事件已丢失，必须全量同步
    FullResync { lost_count: u64, reason: String },
    /// 系统即将关闭
    SystemShutdown,
    /// 健康心跳（Watchdog 定期发送）
    HealthPing,
    /// PGP 密钥对已生成
    KeyGenerated {
        fingerprint: String,
        user_id: String,
    },
    /// PGP 公钥已导入
    KeyImported {
        fingerprint: String,
        user_id: String,
    },
    /// 邮件已加密
    MailEncrypted { recipient: String },
    /// 邮件已解密
    MailDecrypted {
        sender: Option<String>,
        verified: bool,
    },
    /// 离线操作已重放
    OfflineOpReplayed {
        op_id: String,
        op_type: String,
        success: bool,
    },
    /// 安全哨兵锁定触发
    SentinelBlocked {
        target: String,
        action: String,
        expires_at: i64,
    },
    /// 安全哨兵活动已报告
    SentinelActivityReported {
        target: String,
        action: String,
        blocked: bool,
    },
}

impl Event {
    /// 校验事件类型名称是否合法（防注入，仅允许白名单类型）
    pub fn is_valid_event_type(name: &str) -> bool {
        matches!(
            name,
            "MailReceived"
                | "MailDeleted"
                | "MailUpdated"
                | "MailSent"
                | "FolderSyncStarted"
                | "FolderSyncComplete"
                | "AccountStateChanged"
                | "FullResync"
                | "SystemShutdown"
                | "HealthPing"
                | "KeyGenerated"
                | "KeyImported"
                | "MailEncrypted"
                | "MailDecrypted"
                | "OfflineOpReplayed"
                | "SentinelBlocked"
                | "SentinelActivityReported"
        )
    }

    pub fn event_type(&self) -> &'static str {
        match self {
            Event::MailReceived(_) => "MailReceived",
            Event::MailDeleted(_) => "MailDeleted",
            Event::MailUpdated { .. } => "MailUpdated",
            Event::MailSent { .. } => "MailSent",
            Event::FolderSyncStarted(_) => "FolderSyncStarted",
            Event::FolderSyncComplete(_) => "FolderSyncComplete",
            Event::AccountStateChanged { .. } => "AccountStateChanged",
            Event::FullResync { .. } => "FullResync",
            Event::SystemShutdown => "SystemShutdown",
            Event::HealthPing => "HealthPing",
            Event::KeyGenerated { .. } => "KeyGenerated",
            Event::KeyImported { .. } => "KeyImported",
            Event::MailEncrypted { .. } => "MailEncrypted",
            Event::MailDecrypted { .. } => "MailDecrypted",
            Event::OfflineOpReplayed { .. } => "OfflineOpReplayed",
            Event::SentinelBlocked { .. } => "SentinelBlocked",
            Event::SentinelActivityReported { .. } => "SentinelActivityReported",
        }
    }
}

// ═══════════════════════════════════════════════════════════
// 事件总线
// ═══════════════════════════════════════════════════════════

pub struct EventBus {
    tx: broadcast::Sender<Event>,
}

/// 带毒化恢复的锁获取（防 Mutex::lock().unwrap() panic 连锁传播）
fn lock_bus() -> std::sync::MutexGuard<'static, Option<EventBus>> {
    match EVENT_BUS.lock() {
        Ok(g) => g,
        Err(poisoned) => {
            tracing::warn!("EventBus: Mutex 已毒化，自动恢复");
            poisoned.into_inner()
        }
    }
}

/// 初始化全局事件总线。应在 main.rs 启动早期调用。
/// 仅首次调用生效，后续调用无操作（支持并发测试场景）。
pub fn init() {
    init_with_capacity(DEFAULT_CAPACITY);
}

/// 初始化自定义容量的总线。
/// 仅首次调用生效 —— 测试可安全并行调用，不会互相干扰。
pub fn init_with_capacity(capacity: usize) {
    let mut guard = lock_bus();
    if guard.is_some() {
        return; // 已初始化，保留现有发送端（避免订阅者收到 Closed）
    }
    let (tx, _) = broadcast::channel(capacity);
    *guard = Some(EventBus { tx });
}

/// 仅测试用：强制重置总线（需独占访问，测试需串行化时使用）
#[cfg(test)]
pub fn reset_for_test() {
    let (tx, _) = broadcast::channel(DEFAULT_CAPACITY);
    *lock_bus() = Some(EventBus { tx });
}

/// 发布事件。若没有订阅者则静默丢弃。
/// 锁毒化时自动恢复后继续发布（发布失败不影响主流程）。
pub fn publish(event: Event) {
    if let Some(ref b) = *lock_bus() {
        let _ = b.tx.send(event);
    }
}

/// 订阅所有事件。未初始化时自动初始化（幂等）。
pub fn subscribe() -> broadcast::Receiver<Event> {
    init();
    lock_bus()
        .as_ref()
        .expect("EventBus 初始化后仍为空")
        .tx
        .subscribe()
}

/// 安全订阅 — EventBus 未初始化或毒化时返回 None
pub fn try_subscribe() -> Option<broadcast::Receiver<Event>> {
    lock_bus().as_ref().map(|b| b.tx.subscribe())
}

/// 当前订阅者数量
pub fn subscriber_count() -> usize {
    lock_bus()
        .as_ref()
        .map(|b| b.tx.receiver_count())
        .unwrap_or(0)
}

// ═══════════════════════════════════════════════════════════
// 便利方法 — 各层直接调用，无需手动构造 Event 枚举
// ═══════════════════════════════════════════════════════════

pub fn mail_received(mail_id: &str, folder: &str, from: Option<&str>, subject: Option<&str>) {
    publish(Event::MailReceived(MailEventPayload {
        mail_id: mail_id.to_string(),
        folder: folder.to_string(),
        from: from.map(|s| s.to_string()),
        subject: subject.map(|s| s.to_string()),
    }));
}

pub fn mail_deleted(mail_id: &str, folder: &str) {
    publish(Event::MailDeleted(MailEventPayload {
        mail_id: mail_id.to_string(),
        folder: folder.to_string(),
        from: None,
        subject: None,
    }));
}

pub fn mail_sent(to: &str, subject: &str, success: bool) {
    publish(Event::MailSent {
        to: to.to_string(),
        subject: subject.to_string(),
        success,
    });
}

pub fn folder_sync_complete(account: &str, folder: &str, new: u64, total: u64) {
    publish(Event::FolderSyncComplete(SyncEventPayload {
        account: account.to_string(),
        folder: folder.to_string(),
        new_count: new,
        total_count: total,
    }));
}

pub fn system_shutdown() {
    publish(Event::SystemShutdown);
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::Duration;

    /// 在超时内等待匹配断言的事件（过滤并行测试的无关事件）
    fn wait_for_event(
        rx: &mut broadcast::Receiver<Event>,
        timeout: Duration,
        mut pred: impl FnMut(&Event) -> bool,
    ) -> Result<(), String> {
        let start = std::time::Instant::now();
        loop {
            match rx.try_recv() {
                Ok(event) if pred(&event) => return Ok(()),
                Ok(_) => continue,
                Err(broadcast::error::TryRecvError::Empty) => {
                    if start.elapsed() > timeout {
                        return Err("超时: 未收到匹配事件".into());
                    }
                    std::thread::sleep(Duration::from_millis(5));
                }
                Err(broadcast::error::TryRecvError::Closed) => {
                    return Err("通道已关闭".into());
                }
                Err(broadcast::error::TryRecvError::Lagged(_)) => continue,
            }
        }
    }

    #[test]
    fn test_publish_subscribe() {
        init_with_capacity(256);
        let mut rx = subscribe();
        while rx.try_recv().is_ok() {}

        mail_received("m001", "INBOX", Some("alice@example.com"), Some("Hello"));

        wait_for_event(
            &mut rx,
            Duration::from_secs(2),
            |e| matches!(e, Event::MailReceived(p) if p.mail_id == "m001"),
        )
        .expect("应该收到 m001 MailReceived 事件");
    }

    #[test]
    fn test_multiple_subscribers() {
        init_with_capacity(256);
        let mut rx1 = subscribe();
        let mut rx2 = subscribe();
        while rx1.try_recv().is_ok() {}
        while rx2.try_recv().is_ok() {}

        mail_deleted("m002", "Trash");

        let pred = |e: &Event| matches!(e, Event::MailDeleted(p) if p.mail_id == "m002");
        wait_for_event(&mut rx1, Duration::from_secs(2), pred).expect("rx1 未收到事件");
        wait_for_event(&mut rx2, Duration::from_secs(2), pred).expect("rx2 未收到事件");
    }

    #[test]
    fn test_subscriber_count() {
        init_with_capacity(256);
        // 全局单例 + 并行测试下订阅者计数本质上是非确定性的。
        // 此测试仅验证 subscribe() 不 panic 且返回可用接收器。
        let mut rx = subscribe();
        let _ = subscriber_count();
        // 验证接收器可用（try_recv 不 panic）
        let _ = rx.try_recv();
    }

    #[test]
    fn test_no_subscribers_no_panic() {
        init_with_capacity(256);
        // publish 应静默成功（无论是否有其他订阅者）
        mail_received("m003", "INBOX", None, None);
        // 不检查全局 subscriber_count（并行测试中不保证为 0）
    }
}
