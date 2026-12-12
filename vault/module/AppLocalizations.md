# AppLocalizations

> Flutter 国际化系统 (替代 Lua XiYuanI18n + XiYuanLocale)

> 最后核对：2026-12-12（依据：flutter/lib/i18n/app_localizations.dart）

## 文件

`flutter/lib/i18n/app_localizations.dart`

Dart 硬编码：11 套文案全部以 `_Strings` 常量写在本文件内，仓库内**没有** `.arb` 文件，也没有 `l10n.yaml`。

## 支持语言 (11 种)

| 代码 | 语言 |
|------|------|
| zh_CN | 简体中文 |
| zh_TW | 繁體中文 |
| en_US | English (US) |
| en_GB | English (UK) |
| ja_JP | 日本語 |
| ko_KR | 한국어 |
| de_DE | Deutsch |
| fr_FR | Français |
| es_ES | Español |
| ru_RU | Русский |
| pt_BR | Português (BR) |

## AppLocalizations

### 构造

`AppLocalizations(locale)` — 自动解析 locale → 对应翻译。

### 属性

| 分类 | 属性 |
|------|------|
| 通用 | appName, appDescription |
| 按钮 | buttonOk, buttonCancel, buttonSave, buttonDelete, buttonEdit, buttonSend, buttonReply, buttonForward, buttonCompose |
| 邮件夹 | folderInbox, folderSent, folderDrafts, folderTrash, folderSpam, folderArchive |
| 状态 | statusSending, statusSent, statusFailed, statusLoading, statusSaved, statusComposing |
| 错误 | errorNetwork, errorTimeout, errorAuth, errorServer, errorUnknown |
| 时间 | timeJustNow, timeMinutesAgo(n), timeHoursAgo(n), timeDaysAgo(n), timeMonthsAgo(n), timeYearsAgo(n) |
| 计数 | mailCount(n), unreadCount(n) |

### 工具方法

| 方法 | 说明 |
|------|------|
| formatRelativeTime(DateTime) | 格式化相对时间 |
| formatBytes(int) | 格式化字节大小 (静态) |
| of(BuildContext) | 从 context 获取实例 (静态) |

## 关联

- [[LocaleNotifier]] — 语言切换状态管理
- [[app]] — MaterialApp.localizationsDelegates
