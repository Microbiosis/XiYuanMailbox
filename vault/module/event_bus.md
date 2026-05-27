# event_bus

> 异步事件总线（tokio::sync::broadcast 多消费者广播）

## 文件

`event_bus.rs` (320 行)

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
}
```

## 数据流

```
IMAP/SMTP → Rust → EventBus.publish()
                      ├─ broadcast::Receiver → Lua 回调线程 (event_lua)
                      └─ broadcast::Receiver → Flutter Stream (frb)
```

## API

| 函数 | 功能 |
|------|------|
| init() | 初始化全局总线（容量 256） |
| publish(event) | 发布事件，无订阅者则丢弃 |
| subscribe() | 订阅所有事件（未初始化时 panic） |
| try_subscribe() | 安全订阅（返回 Option） |
| subscriber_count() | 当前订阅者数量 |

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

- [[event_lua]] — Lua 侧事件桥接
- [[EventStream]] — Flutter 侧 Stream 推送
- [[watchdog]] — HealthPing 发送者
