# ThemeNotifier

> 主题状态管理 — 深色/浅色模式切换

> 最后核对：2026-12-12（依据：flutter/lib/services/theme_notifier.dart、flutter/lib/app.dart）

## 文件

`flutter/lib/services/theme_notifier.dart`

## 类型

`ChangeNotifier`

## 属性

| 属性 | 类型 | 说明 |
|------|------|------|
| mode | `ThemeMode` | 当前主题模式 (system/light/dark) |
| isDark | `bool` | 是否深色模式 |

## 方法

| 方法 | 说明 |
|------|------|
| toggle() | 切换深色/浅色 |
| setMode(mode) | 设置主题模式 |

## 关联

- [[app]] — XiYuanApp 通过 `context.watch<ThemeNotifier>()` 响应变更
- [[design-tokens]] — 主题由三层令牌驱动

> 注：仓库内的 `themes/` 与 `config/themes/` 两个主题目录**不被任何代码加载**；Flutter 主题由 `flutter/lib/app.dart` 的 `_buildTheme` 硬编码生成，本类只提供 light / dark / system 三态。
