# EventStream

> Rust EventBus → Dart Stream 适配器 (推模式)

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

| 方法 | 说明 |
|------|------|
| start() | 订阅 apiEventStream(), 解码 JSON → AppEvent |
| stop() | 取消订阅 |
| dispose() | 停止 + 关闭 StreamController |
| events | 公开的 `Stream<AppEvent>` (广播模式) |
| isActive | 是否正在监听 |

## 事件类型

10 种: MailReceived, MailDeleted, MailUpdated, MailSent, FolderSyncStarted, FolderSyncComplete, AccountStateChanged, FullResync, SystemShutdown, HealthPing

## 关联

- [[MailService]] — 消费者
- [[bridge-api]] — apiEventStream() FRB 绑定
