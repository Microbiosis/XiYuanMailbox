# LocaleNotifier

> 语言切换状态管理 (替代 Lua XiYuanI18n:set_language)

> 最后核对：2026-12-12（依据：flutter/lib/services/locale_notifier.dart）

## 文件

`flutter/lib/services/locale_notifier.dart`

## 类型

`ChangeNotifier`

## 属性

| 属性 | 类型 | 说明 |
|------|------|------|
| locale | `Locale` | 当前语言 |

## 方法

| 方法 | 说明 |
|------|------|
| loadSaved() | 从 SharedPreferences 加载已保存语言 (静态) |
| setLocale(locale) | 切换语言 + 持久化 |
| followSystem() | 跟随系统语言 + 清除持久化 |

## 持久化

- SharedPreferences key: `xiyuan_locale`
- 格式: `zh_CN` / `en` 等

## 回退链

精确匹配 → 语言匹配 → en_US

## 关联

- [[AppLocalizations]] — 翻译字符串
- [[app]] — XiYuanApp 通过 `context.watch<LocaleNotifier>()` 响应变更
