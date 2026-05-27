# ThemeNotifier

> 主题状态管理 — 深色/浅色模式切换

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
