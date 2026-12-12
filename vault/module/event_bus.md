# event_bus

> 最后核对：2026-12-12（依据：`rust/src/event_bus.rs`、`rust/src/api/events.rs`）

> 异步事件总线（tokio::sync::broadcast 多消费者广播）

## 文件

`rust/src/event_bus.rs` (364 行)

## 核心结构

```rust
pub struct EventBus { tx: broadcast::Sender<Event> }

#[serde(tag = "type", content = "data")]
pub enum Event {
    MailReceived(MailEventPayload),
    MailDeleted(MailEventPayload),
    MailUpdated { mail_id, folder },
    MailSent { to, subject, success },
    FolderSyncStarted(AccountEventPayload),
    FolderSyncComplete(SyncEventPayload),
    AccountStateChanged { account, connected },
    FullResync { lost_count, reason },
    SystemShutdown,
    HealthPing,
    KeyGenerated { fingerprint, user_id },
    KeyImported { fingerprint, user_id },
    MailEncrypted { recipient },
    MailDecrypted { sender, verified },
    OfflineOpReplayed { op_id, op_type, success },
    SentinelBlocked { target, action, expires_at },
    SentinelActivityReported { target, action, blocked },
}
```

共 17 种事件；载荷结构为 `MailEventPayload`（mail_id / folder / from / subject）、`AccountEventPayload`（account / email）、`SyncEventPayload`（account / folder / new_count / total_count）。

## 数据流

```
IMAP/SMTP → Rust → EventBus.publish()
                      └─ broadcast::Receiver → Flutter Stream (frb)
```

## API

| 函数 | 功能 |
|------|------|
| init() | 初始化全局总线（容量 256） |
| init_with_capacity(capacity) | 指定容量初始化 |
| publish(event) | 发布事件，无订阅者则丢弃 |
| subscribe() | 订阅所有事件（未初始化时 panic） |
| try_subscribe() | 安全订阅（返回 Option） |
| subscriber_count() | 当前订阅者数量 |
| reset_for_test() | 重置全局总线（测试用） |

`Event::is_valid_event_type(name)` 为事件类型白名单（17 种，与枚举一致），`Event::event_type()` 返回事件类型字符串。

## 便利方法

```rust
mail_received(mail_id, folder, from, subject)
mail_deleted(mail_id, folder)
mail_sent(to, subject, success)
folder_sync_complete(account, folder, new, total)
system_shutdown()
```

## 全局状态

`Mutex<Option<EventBus>>` — 允许测试中重新初始化（毒化自动恢复）

## 关联

- [[EventStream]] — Flutter 侧 Stream 推送
- [[watchdog]] — 健康监控看门狗
