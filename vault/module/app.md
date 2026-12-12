# app

> Flutter MaterialApp 根组件 + 响应式导航壳

> 最后核对：2026-12-12（依据：flutter/lib/app.dart）

## 文件

`flutter/lib/app.dart`

## XiYuanApp (StatelessWidget)

根组件，构建 MaterialApp。

### 主题构建

```
_buildColorScheme(Brightness) → ColorScheme (从 SemanticTokens 派生)
_buildTheme(Brightness) → ThemeData (从 ComponentTokens 驱动所有组件主题)
```

### 路由

| 路径 | 页面 |
|------|------|
| / | _AppShell (响应式导航壳，即 `MaterialApp.home`) |
| /compose | ComposePage |
| /detail | MailDetailPage |
| /account | AccountConfigPage |
| /e2ee | E2EEKeysPage |
| /plugins | PluginManagerPage |

### 本地化

- AppLocalizationsDelegate + GlobalMaterialLocalizations
- 支持 11 种语言

## _AppShell (StatefulWidget)

响应式导航壳，根据屏幕宽度切换布局。

### 导航目的地

| 索引 | 图标 | 页面 |
|------|------|------|
| 0 | inbox | InboxPage |
| 1 | users | ContactsPage |
| 2 | puzzle | PluginManagerPage |
| 3 | settings | SettingsPage |

页面区顶部统一挂 `SentinelBanner`（安全哨兵锁定横幅）。

### 响应式布局

| 屏幕 | 导航方式 |
|------|----------|
| 移动端 (<600px) | BottomNavigationBar + FAB |
| 桌面端 (≥600px) | NavigationRail 侧边栏 + mini FAB |

## 关联

- [[design-tokens]] — 三层令牌驱动主题
- [[Breakpoints]] — 响应式断点
- [[MailService]] / [[ThemeNotifier]] / [[LocaleNotifier]] — Provider 状态
