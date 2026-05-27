# main

> Flutter 应用入口

## 文件

`flutter/lib/main.dart`

## 启动流程

```
1. WidgetsFlutterBinding.ensureInitialized()
2. RustLib.init() — 初始化 FRB FFI
3. 路径适配 — 移动端沙箱 vs 桌面端本地目录
4. apiInitWithRoot(rootPath) — 初始化 Rust 后端
5. NotificationService.init() — 通知服务
6. MailService() + startEventListening() — 邮件服务 + 事件流
7. ThemeNotifier() — 主题状态
8. LocaleNotifier.loadSaved() — 语言状态
9. _AppLifecycleObserver — 生命周期监听
10. runApp(MultiProvider + XiYuanApp)
```

## 路径适配

| 平台 | 路径 |
|------|------|
| Android/iOS | getApplicationDocumentsDirectory() |
| 桌面端 | getApplicationSupportDirectory() |
| 降级 | '.' |

## _AppLifecycleObserver

App 前后台切换时控制事件流。

| 状态 | 行为 |
|------|------|
| paused / inactive | stopEventListening() |
| resumed | startEventListening() + loadInbox() |
| detached | stopEventListening() |

## Provider 注册

| Provider | 类型 |
|----------|------|
| MailService | ChangeNotifier |
| ThemeNotifier | ChangeNotifier |
| LocaleNotifier | ChangeNotifier |

## 关联

- [[app]] — XiYuanApp 根组件
- [[MailService]] — 邮件状态
- [[ThemeNotifier]] — 主题状态
- [[LocaleNotifier]] — 语言状态
- [[NotificationService]] — 通知服务
