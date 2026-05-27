# NotificationService

> Flutter 系统通知服务

## 文件

`flutter/lib/services/notification_service.dart`

## 依赖

`flutter_local_notifications`

## 方法

| 方法 | 说明 |
|------|------|
| init() | 初始化通知插件 (Android + iOS) |
| show(title, body) | 显示系统通知 |

## 平台配置

| 平台 | 配置 |
|------|------|
| Android | channel: xiyan_mail, importance: high, priority: high |
| iOS | DarwinNotificationDetails (默认) |

## 通知 ID

使用 `DateTime.now().millisecondsSinceEpoch ~/ 1000` 作为唯一 ID。

## 关联

- [[MailService]] — 收到 MailReceived 事件时调用 show()
