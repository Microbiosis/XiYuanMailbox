# MailList

> 邮件列表 Widget

> 最后核对：2026-12-12（依据：flutter/lib/widgets/mail_list.dart）

## 文件

`flutter/lib/widgets/mail_list.dart`

## MailList (StatelessWidget)

| 属性 | 类型 | 说明 |
|------|------|------|
| mails | `List<MailInfo>` | 邮件列表 |
| onRefresh | `VoidCallback` | 下拉刷新回调 |

### 行为

- 空列表: 显示 "收件箱为空" + RefreshIndicator
- 非空: ListView.builder + _MailTile

## _MailTile (StatelessWidget)

单封邮件行组件。

### 布局

| 区域 | 内容 |
|------|------|
| leading | CircleAvatar (首字母, 已读/未读颜色区分) |
| title | 主题 (未读加粗) |
| subtitle | 发件人 |
| trailing | 星标 + 附件图标 + 日期 |

### 日期格式化

- 当天: 显示 HH:mm
- 其他: 显示 M/d

### 交互

- 点击: Navigator.pushNamed('/detail', arguments: mail)

## 关联

- [[bridge-api]] — MailInfo 数据类型
- [[MailService]] — 数据来源
