# MailService

> Flutter 邮件状态管理 (ChangeNotifier)

## 文件

`flutter/lib/services/mail_service.dart`

## 调用链路

```
Dart → FRB apiStorage* → api/mod.rs → api/storage.rs → storage/store.rs (redb)
仅发送走 Lua 轨: apiSendMail → VmPool → ext.mail_send (SMTP)
```

## 属性

| 属性 | 类型 | 说明 |
|------|------|------|
| inbox | `List<MailInfo>` | 收件箱列表 |
| loading | `bool` | 加载状态 |
| error | `String?` | 错误信息 |

## 方法

| 方法 | 参数 | 说明 |
|------|------|------|
| startEventListening() | — | 启动 EventStream 监听, 自动刷新收件箱 |
| stopEventListening() | — | 停止事件流 |
| loadInbox() | — | 从 redb 加载收件箱 (直通轨) |
| send(to, subject, body, cc?) | 必填: to/subject/body | 发送邮件 (Lua 轨) |
| delete(mailId) | 必填: mailId | 删除邮件 (直通轨) |
| toggleStar(mailId) | 必填: mailId | 切换星标 (直通轨) |
| toggleRead(mailId) | 必填: mailId | 切换已读 (直通轨) |
| search(query) | 必填: query | 搜索邮件 (直通轨) |

## 事件响应

| 事件 | 行为 |
|------|------|
| FullResync / MailDeleted / MailUpdated / MailSent / FolderSyncComplete | 自动刷新收件箱 |
| MailReceived | 刷新 + 系统通知 |
| 其他事件 | 忽略 |

## 关联

- [[EventStream]] — 事件流适配器
- [[NotificationService]] — 新邮件通知
- [[bridge-api]] — FRB API 层
