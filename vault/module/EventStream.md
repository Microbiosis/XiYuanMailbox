# EventStream

> Rust EventBus → Dart Stream 适配器 (推模式)

> 最后核对：2026-12-12（依据：flutter/lib/services/event_stream.dart、rust/src/event_bus.rs、rust/src/api/events.rs）

## 文件

`flutter/lib/services/event_stream.dart`

## 架构

V3.4.1 从拉模式 (Timer + apiEventPoll) 切换为推模式 (StreamSink + apiEventStream)，零轮询延迟。

```
Rust EventBus → apiEventStream() → Stream<Uint8List> → JSON 解码 → AppEvent → StreamController.broadcast
```

## 类型

### AppEvent

| 字段 | 类型 | 说明 |
|------|------|------|
| type | `String` | 事件类型 (MailReceived, FullResync 等) |
| data | `Map<String, dynamic>` | 事件载荷 |

## EventStream 方法

| 成员 | 说明 |
|------|------|
| start() | 订阅 apiEventStream(), 解码 JSON → AppEvent |
| stop() | 取消订阅 |
| dispose() | 停止 + 关闭 StreamController |
| events | 公开的 `Stream<AppEvent>` (广播模式) |
| isActive | 是否正在监听 |
| shared() | 静态 — 取共享单例（引用计数 +1，多个服务共用一条底层推送流） |
| release() | 实例 — 释放共享引用，归零时 stop() |

## 事件类型

17 种（`rust/src/event_bus.rs` 的 `Event` 枚举，与 `is_valid_event_type` 白名单一致）：

MailReceived, MailDeleted, MailUpdated, MailSent, FolderSyncStarted, FolderSyncComplete, AccountStateChanged, FullResync, SystemShutdown, HealthPing, KeyGenerated, KeyImported, MailEncrypted, MailDecrypted, OfflineOpReplayed, SentinelBlocked, SentinelActivityReported

## 关联

- [[MailService]] — 消费者
- [[bridge-api]] — apiEventStream() FRB 绑定
