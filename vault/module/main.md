# main

> 最后核对：2026-12-12（依据：`rust/src/main.rs`、`rust/src/lib.rs`、`flutter/lib/main.dart`）

> Rust 宿主二进制入口（`xiyuan`）+ Flutter 应用入口

## 文件

- `rust/src/main.rs` (280 行) — Rust 二进制入口（库 `xiyuan_core`）
- `flutter/lib/main.dart` — Flutter 侧入口（Dart）

## Rust 入口流程

```
1. clap 解析 Args（mode / gui / tui / cli / debug / verbose / config / data_root）
2. resolve_mode() → gui | cli | tui
3. init_logging() — tracing_subscriber + EnvFilter
4. paths::set_data_root(&args.data_root)
5. preflight() — 日志/数据/配置目录可写性检查
6. 旧 v3.4.0 SQLite 库重命名为 .bak
7. storage::Store::open + storage::Searcher::open → api_storage_set_engine
8. sentinel::init_sentinel(store.redb())
9. event_bus::init()
10. watchdog 启动（60s）
11. 崩溃恢复循环（session）
12. 退出前持久化 bayes_model 与 vault_encrypted
```

## CLI 参数

| 参数 | 说明 |
|------|------|
| `--mode <mode>` | 模式，默认 `tui` |
| `--gui` / `--tui` / `--cli` | 显式模式（优先级高于 `--mode`） |
| `-d, --debug` | 日志级别 `debug` |
| `-v, --verbose` | 日志级别 `info,xiyuan=debug` |
| `--config <path>` | 配置文件路径 |
| `--data-root <path>` | 数据根目录，默认 `.` |

## 崩溃恢复

`catch_unwind` 捕获 panic → `panic_cleanup()`（watchdog 心跳 + 发布 `HealthPing`）→ 指数退避后重启。

```rust
const MAX_RESTARTS: u32 = 3;
const BACKOFF_BASE_SECS: u64 = 1;   // 退避 1s → 2s → 4s
```

## 会话状态恢复

从 settings 表恢复持久化状态：`bayes_model`（贝叶斯分类器）与 `vault_encrypted`（密钥库密文，待用户输入主密码解密）。

## Flutter 入口流程

```
1. WidgetsFlutterBinding.ensureInitialized()
2. RustLib.init() — 初始化 FRB FFI
3. 路径适配 — 环境变量 XiYuanDataRoot 优先
4. apiInitWithRoot(rootPath) — 初始化 Rust 后端
5. NotificationService.init() — 通知服务
6. MailService() + startEventListening()；SentinelService() + startListening()
7. ThemeNotifier() — 主题状态
8. LocaleNotifier.loadSaved() — 语言状态
9. _AppLifecycleObserver — 生命周期监听
10. runApp(MultiProvider + XiYuanApp)
```

### 路径适配

| 平台 | 路径 |
|------|------|
| 环境变量 `XiYuanDataRoot` | 优先使用 |
| Android/iOS | getApplicationDocumentsDirectory() |
| 桌面端 | getApplicationSupportDirectory() |
| 降级 | '.' |

### _AppLifecycleObserver

App 前后台切换时控制事件流。

| 状态 | 行为 |
|------|------|
| paused / inactive | stopEventListening() + stopListening() |
| resumed | startEventListening() + loadInbox() + startListening() |
| detached | stopEventListening() + stopListening() |
| hidden | 忽略（Android 多窗口） |

### Provider 注册

| Provider | 类型 |
|----------|------|
| MailService | ChangeNotifier |
| SentinelService | ChangeNotifier |
| ThemeNotifier | ChangeNotifier |
| LocaleNotifier | ChangeNotifier |

## 关联

- [[app]] — XiYuanApp 根组件
- [[MailService]] — 邮件状态
- [[ThemeNotifier]] — 主题状态
- [[LocaleNotifier]] — 语言状态
- [[NotificationService]] — 通知服务
- [[event_bus]] / [[watchdog]] / [[storage]] — Rust 侧对应模块
