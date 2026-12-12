# Breakpoints

> Flutter 响应式断点工具

> 最后核对：2026-12-12（依据：flutter/lib/utils/breakpoints.dart、flutter/lib/app.dart）

## 文件

`flutter/lib/utils/breakpoints.dart`

## ScreenSize 枚举

| 值 | 宽度范围 |
|----|----------|
| mobile | < 600px |
| tablet | 600-900px |
| desktop | ≥ 900px |

## 方法

| 方法 | 说明 |
|------|------|
| of(context) | 获取当前 ScreenSize |
| isMobile(context) | 是否移动端 |
| isDesktop(context) | 是否桌面端 |
| horizontalPadding(context) | 自适应水平内边距 (8/24/48) |

## 关联

- [[app]] — _AppShell 使用 isMobile() 切换导航方式
