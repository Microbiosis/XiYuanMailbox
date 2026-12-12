# NotificationService

> Flutter 系统通知服务

> 最后核对：2026-12-12（依据：flutter/lib/services/notification_service.dart）

## 文件

`flutter/lib/services/notification_service.dart`

## 依赖

`flutter_local_notifications`

## 方法

| 方法 | 说明 |
|------|------|
| init() | 静态 — 初始化通知插件（Android / iOS / macOS / Linux / Windows） |
| show(title, body) | 静态 — 显示系统通知 |
| debugPlugin | 静态 — `@visibleForTesting` 测试缝，返回底层插件实例 |

## 平台配置

| 平台 | 配置 |
|------|------|
| Android | channel: `xiyuan_mail`（显示名「汐源邮箱」），importance: high, priority: high；初始化图标 `@mipmap/ic_launcher` |
| iOS / macOS | DarwinNotificationDetails |
| Linux | LinuxNotificationDetails |
| Windows | WindowsNotificationDetails（appName「汐源邮箱」，appUserModelId `com.xiyuan.mailbox`） |

## 通知 ID

使用 `DateTime.now().millisecondsSinceEpoch ~/ 1000` 作为唯一 ID。

## 关联

- [[MailService]] — 收到 MailReceived 事件时调用 show()
