# XiYuan Mailbox 详细架构文档

> **已归档**（2026-12-12）：记录 2026-06-02 的详细架构文档，其目录结构与模块清单已被当前源码取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[ARCHITECTURE.md](../ARCHITECTURE.md)

**版本**: V3.5.3 "Pearl"
**更新日期**: 2026-06-02
**编程语言**: Rust (宿主机) + Dart (Flutter UI)

---

## 目录

1. [项目概述](#1-项目概述)
2. [架构原则 (v5)](#2-架构原则-v5)
3. [顶层目录结构](#3-顶层目录结构)
4. [Rust 宿主机层](#4-rust-宿主机层)
5. [Flutter UI 层](#5-flutter-ui-层)
6. [跨层数据流](#6-跨层数据流)
7. [构建系统](#7-构建系统)
8. [配置系统](#8-配置系统)
9. [主题系统](#9-主题系统)
10. [安全架构](#10-安全架构)
11. [插件系统](#11-插件系统)
12. [测试框架](#12-测试框架)
13. [数据库设计](#13-数据库设计)
14. [跨平台编译](#14-跨平台编译)

---

## 1. 项目概述

XiYuan Mailbox (汐源邮箱) 是一款跨平台原生桌面邮件系统，采用 **Rust 宿主机 + Flutter UI** 双层架构。所有业务逻辑、协议处理、安全加密均由 Rust 实现，通过 flutter_rust_bridge 与 Flutter 前端通信。

| 属性 | 值 |
|------|-----|
| 版本 | V3.5.3 "Pearl" (珍珠) |
| 许可 | AGPL-3.0 |
| 宿主机 | Rust (94 个 .rs 模块) |
| GUI 框架 | Flutter (39 个 .dart 文件, flutter_rust_bridge V2) |
| 插件运行时 | WASM (wasmtime) |
| 异步运行时 | Tokio (full features) |
| 数据库 | redb (MVCC) + Tantivy (全文检索) |
| TLS | rustls 0.23 + RustCrypto 加密后端 |
| 工具链 | Rust 1.100.1 (rust-toolchain.toml 锁定) |

---

## 2. 架构原则 (v5)

V3.5.3 "Pearl" 确立的核心架构原则：

1. **纯 Rust 运行时** — 所有业务逻辑、协议处理、安全加密均由 Rust 原生实现，无脚本语言中间层。通过 flutter_rust_bridge 直接与 Flutter UI 通信。

2. **Write Actor** — 单写线程 + 读连接池，WAL 并发。写操作通过 bounded(1000) channel 排队，天然背压。读操作利用 WAL 多读者特性，零写阻塞。

3. **所有 I/O 带超时** — TCP connect 30s, send/recv 60s。任何跨 FFI 的网络和数据库操作强制 Timeout。

4. **Panic 自动清理 + 指数退避热重启** — 最多重启 3 次，退避基值 1s 指数递增（BackOffBase * 2^restarts）。

5. **双轨制插件** — 核心插件嵌入二进制（include_dir! 编译期打包），第三方插件 WASM 沙箱隔离动态加载。

---

## 3. 顶层目录结构

```
XiYuanMailbox/
├── rust/                       # Rust 宿主机运行时
│   ├── Cargo.toml              # Rust 项目配置 (xiyuan-core 3.5.2)
│   ├── rust-toolchain.toml     # 工具链锁定 1.100.1
│   ├── build.rs                # 构建脚本
│   ├── .cargo/config.toml      # 交叉编译链接器配置
│   └── src/
│       ├── main.rs             # 独立二进制入口
│       ├── lib.rs              # 库入口 + 模块注册
│       ├── database.rs         # Write Actor
│       ├── event_bus.rs        # 异步事件总线
│       ├── socket.rs           # 异步 TCP (带超时)
│       ├── tls.rs              # TLS 安全层
│       ├── hash.rs             # 哈希/HMAC 模块
│       ├── json.rs             # JSON 解析/序列化
│       ├── vault.rs            # 加密保险库 (BYOK)
│       ├── bayes.rs            # 贝叶斯垃圾过滤
│       ├── watchdog.rs         # 进程心跳监控
│       ├── bridge.rs           # C ABI FFI 桥接
│       ├── api.rs              # flutter_rust_bridge API
│       ├── ai.rs               # AI/LLM 客户端
│       ├── feed.rs             # 插件订阅/安装源
│       ├── webdav.rs           # WebDAV 同步
│       ├── canvas.rs           # 双缓冲像素画布
│       ├── manifest.rs         # 插件清单解析
│       ├── plugin_loader.rs    # 双轨制插件加载 (WASM 沙箱)
│       ├── wasm/               # WASM 插件运行时 (wasmtime)
│       ├── lru_cache.rs        # 邮件解析结果缓存
│       ├── buffer.rs           # 动态缓冲区
│       ├── string.rs           # 字符串工具
│       ├── error.rs            # 错误类型系统
│       ├── protocol/           # 邮件协议 (IMAP/SMTP/POP3)
│       ├── storage/            # 存储引擎 (redb + Tantivy)
│       ├── crypto/             # 加密模块
│       ├── e2ee/               # 端到端加密协议
│       ├── mime/               # MIME 编解码
│       ├── rule/               # 规则引擎
│       ├── spell/              # 拼写检查
│       ├── maildir/            # Maildir++ 存储
│       ├── mbox/               # MBOX 格式解析
│       ├── config/             # TOML 配置管理
│       ├── log/                # 日志系统
│       ├── platform/           # 跨平台系统调用抽象
│       ├── offline/            # 离线操作队列
│       ├── cleanup/            # 存储清理向导
│       ├── event_bus/          # broadcast 多消费者事件总线
│       └── frb_generated.rs    # FRB 自动生成代码
│
├── flutter/                    # Flutter UI (Dart)
│   ├── lib/
│   │   ├── main.dart          # 应用入口
│   │   ├── app.dart           # 路由根组件
│   │   ├── bridge/            # FRB 生成代码
│   │   ├── models/            # 数据模型
│   │   ├── pages/             # 页面 (收件箱/写邮件/详情/设置/插件)
│   │   ├── services/          # 状态管理 (MailService, ThemeNotifier)
│   │   ├── utils/             # 工具 (断点响应式)
│   │   └── widgets/           # 组件 (邮件列表/像素画布)
│   └── android/               # Android 平台代码
│
├── tests/                      # 测试套件
│   └── unit/                  # 单元测试 (16 子目录, 37 文件)
│
├── themes/                     # 主题系统 (7 套)
│   ├── moonlight/ ocean/ stellar/ tide/
│   ├── deep-ocean/ starry-purple-night/
│   └── shared/
│
├── config/                     # 配置文件
│   ├── default.toml           # 默认配置
│   └── themes/                # 旧版主题配置 (10 个 toml)
│
├── docs/                       # 文档 (30+ .md 文件)
├── scripts/                    # 开发脚本
├── benchmarks/                 # 性能基准
├── assets/                     # 静态资源
├── locale/                     # 语言文件 (zh_CN, en_US)
├── plugins/                    # 第三方插件目录 (WASM)
├── XiYuan.toml                 # 项目级配置
├── Makefile                    # 构建自动化
└── VERSION                     # 版本文件
```

---

## 4. Rust 宿主机层

### 4.1 入口：`main.rs`

Rust 是项目的**绝对入口**，承载全部业务逻辑。

启动流程：

```
main()
 ├─ parse CLI args (clap)
 ├─ init_logging (tracing + EnvFilter)
 ├─ print_banner
 ├─ preflight() — 环境预检（Rust 版本、目录、权限）
 ├─ Database::open("data/xiyuan.db")
 │   ├─ init_schema() — 建表 + pragma 优化
 │   └─ 启动 Write Actor 线程
 ├─ EventBus::init() — 创建 broadcast channel (256 缓冲)
 ├─ Watchdog::new(5s) + start_monitoring() — 后台心跳监控
 ├─ 崩溃恢复循环 (最多 3 次, 指数退避)
 │   └─ session() → 执行主逻辑
 └─ 正常退出 → Watchdog stop → Database close
```

**崩溃恢复**：`catch_unwind` 包裹 session()，panic 后自动清理（Watchdog trigger_restart → 指数退避 sleep → 重建会话）。

### 4.2 模块注册：`lib.rs`

`register_modules()` 注册所有 Rust 原生模块，通过 flutter_rust_bridge 暴露给 Flutter UI：

| 模块 | Rust 文件 | 功能 |
|------|----------|------|
| `socket` | `socket.rs` | 异步 TCP (30s/60s 超时) |
| `hash` | `hash.rs` | SHA256/SHA1/MD5/HMAC |
| `json` | `json.rs` | JSON parse/stringify |
| `tls` | `tls.rs` | TLS 1.2/1.3 (rustls + RustCrypto) |
| `bayes` | `bayes.rs` | 贝叶斯垃圾过滤 |
| `vault` | `vault.rs` | 加密保险库 |
| `webdav` | `webdav.rs` | WebDAV 同步 |
| `feed` | `feed.rs` | 插件订阅安装 |
| `ai` | `ai.rs` | AI/LLM 客户端 |
| `event` | `event_bus.rs` | 事件订阅/发布 |
| `platform` | `platform/` | 跨平台抽象 (V3.5.0+) |

**`platform` 子模块** (V3.5.0+):

| 子模块 | 文件 | 功能 |
|--------|------|------|
| `platform.fs` | `platform/fs.rs` | 文件系统操作 (exists/mkdir/remove/list_dir/file_size/file_mtime/cwd) |
| `platform.path` | `platform/path.rs` | 路径工具 (normalize/join/dirname/basename/extension/sep/eol) |
| `platform.dirs` | `platform/dirs.rs` | 系统目录 (home/data/config/cache/temp/log) |
| `platform.system` | `platform/system.rs` | 系统信息 (os_name/arch/cpu_count/hostname/username/pid) |
| `platform.desktop` | `platform/desktop.rs` | 桌面交互 (open_url/open_file_manager/open_terminal) |
| `platform.env` | `platform/env.rs` | 环境变量 (get/set) |

### 4.3 数据库 Write Actor：`database.rs`

解决并发写 redb 的锁冲突。

```
架构:

  Rust 线程-1 ──┐
  Rust 线程-2 ──┤   cmd_tx (bounded=1000)   ┌──────────────────────┐
  Rust 线程-3 ──┼────────blocking_send─────►│  Write Actor Thread   │
  Flutter    ──┘          ↑ 满时阻塞调用者   │  (独占写连接)         │
                          │ 天然背压        │  busy_timeout=30s    │
  Rust 线程-1 ──┐                            └──────────────────────┘
  Rust 线程-2 ──┤   read pool [0..3]
  Rust 线程-3 ──┼── round-robin ──► WAL 并发读 (不阻塞写)
  Flutter    ──┘
```

**命令类型**：`Exec` (SQL+参数)、`Batch` (批量语句)、`Checkpoint` (WAL 检查点)、`Close`

**保证**：
- 写操作永远串行化 → SQLITE_BUSY 不可能发生
- 读操作利用 WAL 多读者特性 → 零写阻塞
- bounded(1000) channel → 内存上限 ≈ 100KB → 不会 OOM

### 4.4 事件总线：`event_bus.rs`

基于 `tokio::sync::broadcast` 的多消费者事件广播系统。

**10 种事件类型**：

| 事件 | 载荷 | 触发场景 |
|------|------|----------|
| `MailReceived` | mail_id, folder, from, subject | IMAP 新邮件到达 |
| `MailDeleted` | mail_id, folder | 邮件删除 |
| `MailUpdated` | mail_id, folder, is_read, is_starred | 标记已读/星标 |
| `MailSent` | mail_id, to_addr, subject | SMTP 发送成功 |
| `FolderSyncStarted` | account, folder | 文件夹同步开始 |
| `FolderSyncComplete` | account, folder, new_count, total | 文件夹同步完成 |
| `AccountStateChanged` | account, email, state | 账户连接状态变更 |
| `FullResync` | account | 滞后通知全量刷新 |
| `SystemShutdown` | — | 系统即将关闭 |
| `HealthPing` | — | 健康检查心跳 |

**两类订阅者**：
1. **Flutter 订阅者** — `api_event_poll()` 拉模式 / frb Stream 推模式
2. **Rust 内部订阅者** — Database 自动持久化 + Watchdog 心跳

### 4.5 Watchdog：`watchdog.rs`

独立的 `std::thread` 后台任务（不依赖 tokio 运行时），每 500ms 检查进程心跳。

```
  main.rs                         watchdog thread
    │                                  │
    │── watchdog.start() ────────────► │ 启动定时器 (500ms 间隔)
    │                                  │
    │── watchdog.heartbeat() ────────► │ 更新最后心跳 Instant
    │   (每次关键操作执行时调用)          │
    │                                  │
    │                          [检查循环]
    │                               │
    │                          超时? ──► restart_signal = true
    │◄──────────────────────────────── │ timeout_count++
    │                                  │
    │ restart_needed() == true?        │
    │ 是 → 指数退避, 重建会话            │
```

- 默认超时 5 秒
- `heartbeat()` 自动处理 Mutex 毒化（`poisoned.into_inner()`）
- Drop 时自动停止监控线程

### 4.6 网络层

#### socket.rs — 异步 TCP

- `XiYuanSocket` 结构体，通过 FRB 暴露给 Flutter
- `block()` 超时包装器：connect 30s, send/recv 60s
- 暴露 8 个函数：`socket_connect`, `socket_send`, `socket_recv`, `socket_close`, `socket_settimeout`, `socket_fileno`, `socket_peek`, `socket_is_connected`
- 基于 tokio TcpStream

#### tls.rs — TLS 安全层

- `XiYuanTls` + `TlsConfigHolder`（OnceLock 缓存配置）
- 基于 tokio-rustls + rustls + RustCrypto (纯 Rust 加密后端)
- 暴露：`tls_wrap_socket`, `tls_connect`, `tls_send`, `tls_recv`, `tls_close`
- 支持 TLS 1.2 / 1.3

### 4.7 安全模块

#### vault.rs — 加密保险库

- BYOK (Bring Your Own Key) 模式 — 用户密钥派生存储密钥
- HMAC-SHA256 流密码，PBKDF2-like 密钥派生（10 万轮）
- 加密格式：`salt(16B) || nonce(16B) || cipher(N) || tag(32B)`
- `global_vault()` — OnceLock 全局单例
- 方法：`derive_key(password, salt)`, `encrypt(key, plaintext)`, `decrypt(key, ciphertext)`

#### bayes.rs — 贝叶斯垃圾过滤

- 朴素贝叶斯分类器（Naive Bayes）
- `tokenize(text)` — 中文 bigram + 拉丁词 tokenizer
- `train(tokens, is_spam)` — 增量训练
- `classify(tokens)` — 返回 `ClassifyResult { spam_probability, is_spam, confidence }`
- `global_classifier()` — 模型持久化到 settings 表

### 4.8 Canvas 系统：`canvas.rs`

- `PixelBuffer` — RGBA 像素缓冲区管理
- `CanvasManager` — 全局画布注册表，支持创建/销毁
- 对外暴露 C FFI 函数（`extern "C"`），用于 Flutter TextureRegistry 零拷贝共享
- 通过 flutter_rust_bridge 暴露画布操作：`create`, `set_pixel`, `draw_line`, `fill_rect`, `clear`, `flush`, `flush_all`
- 零拷贝：Flutter Texture widget 直接读取 Rust 像素缓冲区指针

### 4.9 AI 模块：`ai.rs`

- `AiBackend` 枚举：Ollama (本地) / OpenAI (云端)
- `AiClient` — HTTP 客户端，流式/非流式对话
- `AiConfig` — 模型、温度、最大 token 数配置
- 暴露：`ai_chat`, `ai_summarize`, `ai_classify`

### 4.10 WebDAV：`webdav.rs`

- `WebDavClient` — HTTP/WebDAV 客户端
- PROPFIND 解析器（XML 资源属性）
- `sync_dir_push(src, dst)` / `sync_dir_pull(src, dst)` — 双向目录同步
- 用于跨设备邮件数据同步

---

## 5. Flutter UI 层

### 5.1 目录结构

```
flutter/lib/
├── main.dart              # 应用入口
│   ├── RustLib.init()     # 初始化 FRB FFI
│   ├── path_provider      # 获取沙箱路径 → 注入 Rust
│   ├── Provider setup     # MailService + ThemeNotifier
│   └── AppLifecycleObserver # 前后台状态 → Rust 休眠/唤醒
│
├── app.dart               # MaterialApp 根路由
│   Routes: / → InboxPage, /compose, /mail/:id, /plugins, /settings
│
├── bridge/
│   ├── api.dart           # FRB 自动生成的 Dart 类型绑定
│   └── frb_generated.*    # FRB 底层 FFI 基础设施
│
├── models/
│   └── mail.dart          # Mail 数据模型（id, subject, from, date, body, attachments...）
│
├── pages/
│   ├── inbox.dart         # 收件箱页（响应式三栏/单栏 + 抽屉）
│   ├── compose.dart       # 邮件撰写页
│   ├── mail_detail.dart   # 邮件详情页
│   ├── plugin_manager.dart # 插件管理（安装/卸载/权限查看）
│   └── settings.dart      # 设置页（主题/账户/安全/关于）
│
├── services/
│   ├── mail_service.dart  # ChangeNotifier 状态管理
│   │   ├── loadInbox()    # → api_fetch_inbox()
│   │   ├── sendMail()     # → api_send_mail()
│   │   └── 2s event polling timer → api_event_poll()
│   └── theme_notifier.dart # ThemeMode (light/dark/system)
│
├── utils/
│   └── breakpoints.dart   # 响应式布局断点定义
│
└── widgets/
    ├── mail_list.dart     # 邮件列表组件（Material Design）
    └── pixel_canvas.dart  # 像素画布组件（Texture widget 连 Rust PixelBuffer）
```

### 5.2 数据流

```
Flutter UI (Dart)
  │
  ├─ MailService.loadInbox()
  │   └─ api_fetch_inbox(account, folder)   // FRB 类型安全调用
  │       └─ Rust api.rs::api_fetch_inbox()
  │           └─ IMAP 连接 → 获取邮件列表 → 返回结构化数据
  │
  └─ MailService.startEventListening()  // 2s 定时器
      └─ api_event_poll()
          └─ Rust EventBus → VecDeque<Event> 出队 → JSON 序列化返回
              FullResync → 全量刷新收件箱
              其他事件 → 增量更新 UI
```

### 5.3 响应式布局

- **PC 端**（宽度 > 900px）：三栏经典视图（侧边栏 + 邮件列表 + 详情/预览）
- **平板端**（600-900px）：两栏 + 底部导航
- **手机端**（< 600px）：单栏 + 抽屉导航 + FAB

### 5.4 前后台生命周期

```
Flutter AppLifecycleState
  │
  ├─ paused / detached
  │   └─ EventBus::publish(SystemShutdown)
  │       └─ Rust: 挂起 IMAP 轮询、关闭空闲连接
  │
  └─ resumed
      └─ EventBus::publish(HealthPing)
          └─ Rust: 重连 IMAP、恢复同步
```

---

## 6. 跨层数据流

```
┌──────────────────────────────────────────────────────────────────┐
│  Flutter UI (Dart)                                                │
│                                                                    │
│  ┌─────────────┐   flutter_rust_bridge    ┌──────────────────┐  │
│  │ MailService │ ◄──────────────────────► │ api.rs (typed)    │  │
│  │ (ChangeNotif)│     Dart ↔ Rust           │ api_fetch_inbox  │  │
│  │             │     零拷贝传输              │ api_send_mail    │  │
│  │ ThemeNotif. │                            │ api_event_poll   │  │
│  └─────────────┘                            │ api_canvas_*     │  │
│        │                                     │ api_plugin_*     │  │
│        │ 2s polling                          └────────┬─────────┘  │
│        ▼                                              │            │
│  ┌──────────┐    Stream<Event>               ┌───────▼──────────┐ │
│  │ UI 自动  │ ◄────────────────────────────── │ EventBus         │ │
│  │ 刷新     │    (frb 推模式，规划中)           │ broadcast(256)   │ │
│  └──────────┘                                 └───────┬──────────┘ │
│                                                       │            │
├───────────────────────────────────────────────────────┼────────────┤
│  Rust Host (xiyuan-core)                              │            │
│                                                       │            │
│  ┌──────────┐  ┌──────────┐  ┌──────────────────────────────────┐ │
│  │ database │  │ watchdog │  │ event_bus                         │ │
│  │ (Write   │  │ (5s      │  │ pub/sub/unsub                    │ │
│  │  Actor)  │  │  heartbeat)│ │ 10 event types                   │ │
│  └────┬─────┘  └────┬─────┘  └──────────────────────────────────┘ │
│       │             │                                               │
│  ┌────┴─────┐  ┌────┴─────┐  ┌────────────────────────────────┐ │
│  │ socket   │  │ tls      │  │ vault  │ bayes  │ webdav       │ │
│  │ (TCP+⏱) │  │ (rustls) │  │ (BYOK) │ (spam) │ (sync)       │ │
│  └──────────┘  └──────────┘  └────────────────────────────────┘ │
│                                                                    │
│  ┌──────────────────────────────────────────────────────────────┐ │
│  │ WASM 插件沙箱 (wasmtime)                                      │ │
│  │ 第三方插件在隔离的 WASM 运行时中执行                             │ │
│  │ 系统调用受限，资源使用受控                                       │ │
│  └──────────────────────────────────────────────────────────────┘ │
└──────────────────────────────────────────────────────────────────┘
```

---

## 7. 构建系统

### 7.1 Makefile

核心目标：

| 目标 | 命令 | 说明 |
|------|------|------|
| `check` | 5 步合规检查 | 模块大小 + 重复 + 文档 + 跨平台 + 注释覆盖 |
| `lint` | `cargo clippy` + `check` | 代码风格 + 合规 |
| `benchmark` | `cargo bench` | 性能基准测试 |
| `docs` | `cargo doc` | 生成 API 文档 |

Rust 构建：

| 目标 | 命令 | 说明 |
|------|------|------|
| `rust-build` | `cargo build --release` | Windows MSVC 编译 |
| `rust-test` | `cargo test` | 运行 214 个 Rust 测试 |
| `rust-linux-x86_64` | `cargo-zigbuild` | Linux x86_64 交叉编译 |
| `rust-linux-arm64` | `cargo-zigbuild` | Linux ARM64 交叉编译 |
| `rust-riscv64` | `cargo-zigbuild` | RISC-V Linux 交叉编译 |
| `rust-macos-arm64` | `cargo-zigbuild` | macOS ARM64 交叉编译 |

Flutter：

| 目标 | 命令 | 说明 |
|------|------|------|
| `flutter-dll` | `cargo build` | 生成 Flutter 桥接 DLL |
| `flutter-run` | `flutter run` | 启动 Flutter 桌面应用 |

### 7.2 Rust 编译配置

```toml
# rust/Cargo.toml [profile.release]
opt-level = 3      # 最高优化
lto = true         # 链接时优化
codegen-units = 1  # 单代码生成单元
strip = true       # 去除调试符号
```

**Features**：
- `flutter`：启用 flutter_rust_bridge 代码生成
- `wasm`：启用 wasmtime WASM 插件运行时

---

## 8. 配置系统

### 8.1 项目配置：`XiYuan.toml`

```toml
[project]
name = "XiYuan Mailbox"
version = "3.5.2"
codename = "Pearl"
runtime = "Rust"

[features]      # 功能开关
imap = true; smtp = true; pop3 = false
sqlite = true; maildir = true; cache = true; index = true
tls = true; pgp = true; e2ee = true; oauth2 = true
gui = true; tui = true; cli = true
plugins = true

[ui]
default_theme = "moonlight"
default_locale = "zh_CN"
style = "proton"     # Proton Mail 设计风格

[security]
encrypt_passwords = true
e2ee_by_default = false
verify_certificates = true

[performance]
connection_pool_size = 5
cache_size = 100       # MB
sync_interval = 300    # 秒

[platform]      # 各平台路径
linux_config_dir = "~/.config/xiyuan"
windows_config_dir = "%APPDATA%/XiYuan"
macos_config_dir = "~/Library/Application Support/XiYuan"
```

### 8.2 默认运行时配置：`config/default.toml`

```toml
[app]
name = "XiYuan"
version = "3.5.2"

[server.imap]      # 默认 IMAP 服务器配置
host = "imap.example.com"
port = 993; ssl = true

[server.smtp]      # 默认 SMTP 服务器配置
host = "smtp.example.com"
port = 587; starttls = true

[ui]
theme = "moonlight"
locale = "zh_CN"
font = "JetBrains Mono"
font_size = 13

[security]
encrypt_passwords = true

[performance]
cache_size_mb = 100
max_connections = 5
sync_interval_sec = 300
```

---

## 9. 主题系统

### 9.1 目录结构

```
themes/
├── moonlight/                 # 月光（暗色，默认主题）
│   ├── theme.toml            # 完整主题定义
│   └── README.md
├── ocean/                     # 海洋（暗色）
│   ├── theme.toml
│   └── README.md
├── stellar/                   # 星辰（暗色）
│   ├── theme.toml
│   └── README.md
├── tide/                      # 潮汐（亮色）
│   ├── theme.toml
│   └── README.md
├── deep-ocean/                # 深海（混合：暗色侧边栏 + 亮色内容）
│   ├── theme.toml
│   ├── gradients.toml         # 渐变定义
│   ├── effects.toml           # 特效定义
│   └── README.md
├── starry-purple-night/       # 星紫夜（混合型）
│   ├── theme.toml
│   ├── gradients.toml
│   ├── effects.toml
│   └── README.md
└── shared/
    └── gradients.toml         # 共享渐变定义
```

### 9.2 主题类型

| 类型 | 说明 | 代表主题 |
|------|------|----------|
| `dark` | 深色背景 + 亮色文字 | moonlight, ocean, stellar |
| `light` | 亮色背景 + 深色文字 | tide |
| `mixed` | 暗色侧边栏 + 亮色内容区 | deep-ocean, starry-purple-night |

### 9.3 主题文件结构

每个 `theme.toml` 包含：

```toml
[theme]
id = "moonlight"
name = "Moonlight"
version = "3.5.2"
type = "dark"

[colors]         # 30+ 颜色令牌
primary = "#4A90D9"
background = "#1E1E2E"
surface = "#2D2D44"
foreground = "#E0E0F0"
text_primary = "#E0E0F0"
text_secondary = "#A0A0C0"
accent = "#6C5CE7"
success = "#00B894"; warning = "#FDCB6E"; error = "#E17055"
border = "#3D3D5C"
selection = "#4A90D940"
scrollbar = "#FFFFFF20"

[fonts]
ui = "Inter"; mono = "JetBrains Mono"
heading = "Inter"; body = "Inter"

[effects]
animations = true; blur = true
transition_duration = 200  # ms

[sizes]           # 间距和尺寸刻度
spacing_scale = 4
font_size_base = 13
border_radius = 8

[borders]
width = 1; style = "solid"
focus_ring_width = 2
```

---

## 10. 安全架构

### 10.1 插件安全沙箱管线

**安装阶段**（`plugin_loader.rs` + `manifest.rs`）：

```
用户粘贴 plugin.toml
  │
  ▼
[1] Manifest 解析 ──── parse_manifest() → PluginManifest { plugin, entry, permissions[], actions[] }
  │
  ▼
[2] ID 校验 ────────── validate_plugin_id() → 反转域名 ≥3 段
  │
  ▼
[3] 风险评估 ────────── risk_assessment() → 0-10 分（ID 异常 +3~5，权限危险等级累加，上限 10）
  │
  ▼
[4] WASM 模块编译 ──── Module::from_binary() 验证合法性
  │
  ▼
[5] UI 拦截授权 ────── Flutter 弹窗显示权限列表 + 风险等级 → 用户确认/拒绝
  │
  ▼
[6] 实例化 ──────────── 创建 Store<PluginState>，注入 granted_permissions，注册主机函数
  │                     调用 _initialize()（如果导出）
  ▼
[7] 功能键注册 ──────── 解析 [[actions]]，Flutter 在对应 location 渲染按钮
```

**运行时阶段**（`imports.rs`）：

```
插件调用主机函数
  │
  ▼
[1] 权限校验 ────── check_permission(caller, "mail.read")
  │                  缺少权限 → 返回 0 + 警告日志
  ▼
[2] 内部键过滤 ──── is_internal_key("__action_context__") → 拒绝读写
  │
  ▼
[3] 超时保护 ────── timed_host_op() → 累计 host_call_elapsed_ms ≥ 2000ms → 拒绝执行
  │
  ▼
[4] 容量检查 ────── write_bytes_safe(out_ptr, out_capacity, data)
  │                  数据 > out_capacity → 返回负数（所需容量），不写入
  ▼
[5] Fuel 计量 ───── 每次调用设 100M fuel，防止纯 WASM 指令无限循环
  │
  ▼
[6] Epoch 中断 ──── set_epoch_deadline()，超时后强制终止回到 WASM 代码
```

### 10.2 权限类型 (11 种)

| 权限 | 说明 | 危险等级 |
|------|------|----------|
| `network` | 网络访问 | 3 |
| `mail.read` | 邮件读取 | 2 |
| `mail.write` | 邮件写入 | 2 |
| `mail.send` | 邮件发送 | 3 |
| `vault.read` | 保险库读取 | 3 |
| `vault.write` | 保险库写入 | 4 |
| `file.read` | 文件读取 | 2 |
| `file.write` | 文件写入 | 2 |
| `notification` | 桌面通知 | 1 |
| `bayes.classify` | 垃圾分类 | 1 |
| `bayes.train` | 垃圾训练 | 1 |

### 10.3 WASM 沙箱隔离

第三方插件在 wasmtime 提供的 WASM 沙箱中运行，具备以下安全特性：

- **内存隔离**：每个插件拥有独立的线性内存空间，`write_bytes_safe()` 双层校验（线性内存 + out_capacity）
- **主机函数权限**：`check_permission()` 运行时强制校验，缺少权限的函数返回 0
- **内部键过滤**：`is_internal_key()` 阻止插件读写 `__*__` 宿主内部配置键
- **Fuel 计量**：每次调用 100M fuel 上限，防止纯 WASM 指令无限循环
- **Epoch 中断**：`set_epoch_deadline()` 超时强制终止
- **累计超时**：`host_call_elapsed_ms` ≥ 2000ms 后拒绝新的主机操作
- **Per-instance 状态**：每个插件独立 `Store<PluginState>`，含 `granted_permissions` + `config` + `fuel_limit`

### 10.4 保险库加密 (BYOK)

- 用户提供密码 → PBKDF2-like 10 万轮派生 → 256-bit 密钥
- 加密格式：`salt(16B) || nonce(16B) || cipher(N) || tag(32B)`
- HMAC-SHA256 流密码
- 密钥材料从不落盘，仅在内存中
- `global_vault()` OnceLock 单例

### 10.5 TLS 安全

- **rustls 0.23** + **RustCrypto** 加密后端（纯 Rust，无 C/C++ 编译依赖）
- 不使用 ring / aws-lc-rs（ring 仅作为 rustls-webpki 的不可控传递依赖保留）
- TLS 1.2 / 1.3 双协议支持
- 证书验证默认开启

---

## 11. 插件系统

### 11.1 双轨制

| 轨道 | 加载方式 | 存储位置 |
|------|----------|----------|
| **核心插件** | `include_dir!` 编译期嵌入二进制 | 二进制数据段 |
| **第三方插件** | WASM 模块动态加载 → wasmtime 沙箱隔离 | `plugins/` 目录 |

### 11.2 插件清单格式

```toml
[plugin]
id = "com.github.user.my_plugin"     # 反向域名，≥3 段
name = "AI 邮件翻译"
version = "1.0.0"
description = "一键翻译邮件正文"       # 可选
author = "开发者名"                    # 可选
url = "https://example.com"          # 可选

[entry]
wasm = "plugin.wasm"                 # WASM 入口文件（默认 plugin.wasm）

[[permissions]]
name = "mail.read"                   # 权限声明（11 种之一）

[[permissions]]
name = "network"

[[dependencies]]                     # 可选
id = "com.github.other.lib"
version = ">=1.0.0"

[[actions]]                          # 可选：UI 功能键
id = "translate"                     # 功能键 ID
label = "AI 翻译"                    # 按钮文字
icon = "languages"                   # Lucide 图标名
location = "mail_detail"             # 出现位置（mail_detail/compose/toolbar）
func = "on_translate"                # WASM 导出函数名
confirm = false                      # 是否需用户确认
shortcut = "Ctrl+Shift+T"            # 快捷键（可选）
```

### 11.3 插件管理

| 模块 | 职责 |
|------|------|
| `plugin_loader.rs` | 插件目录扫描、审查、默认路径 |
| `manifest.rs` | 清单解析（TOML）、ID 校验、风险评估、`ActionDecl`、`PluginPermission` |
| `wasm/runtime.rs` | wasmtime 引擎、`PluginState`（含 `granted_permissions`）、加载/卸载/调用 |
| `wasm/imports.rs` | 5 组 10 个主机函数（logging/config/events/mail/utils），权限校验 + 超时 + 容量检查 |

### 11.4 插件 API 层（5 组 10 个主机函数）

Rust 宿主通过 wasmtime 的 `Linker::func_wrap` 向插件暴露 `env` 命名空间函数：

| 命名空间 | 函数 | 签名 | 权限 |
|----------|------|------|------|
| `env` | `plugin_log` | `(msg_ptr, msg_len)` | 无 |
| `env` | `config_get` | `(key_ptr, key_len, out_ptr, out_capacity) → i32` | 无（`__*__` 被过滤） |
| `env` | `config_set` | `(key_ptr, key_len, val_ptr, val_len)` | 无（`__*__` 被过滤） |
| `env` | `event_emit` | `(type_ptr, type_len, payload_ptr, payload_len)` | `notification` |
| `env` | `mail_list` | `(folder_ptr, folder_len, limit, offset, out_ptr, out_capacity) → i32` | `mail.read` |
| `env` | `mail_get` | `(id_ptr, id_len, out_ptr, out_capacity) → i32` | `mail.read` |
| `env` | `mail_search` | `(query_ptr, query_len, out_ptr, out_capacity) → i32` | `mail.read` |
| `env` | `util_hash_sha256` | `(data_ptr, data_len, out_ptr)` | 无 |
| `env` | `util_now_ms` | `() → i64` | 无 |
| `env` | `util_log` | `(level, msg_ptr, msg_len)` | 无 |

---

## 12. 测试框架

### 12.1 测试结构

```
rust/src/
├── 各模块内的 #[cfg(test)] mod tests 块  # 214 个测试
tests/
└── unit/                      # 单元测试 (16 子目录, 37 文件)
```

### 12.2 Rust 侧测试 (214 个)

每个 `.rs` 文件内含 `#[cfg(test)] mod tests` 块。运行：`cd rust && cargo test`

| 测试类别 | 验证目标 |
|----------|----------|
| 协议测试 | IMAP/SMTP/POP3 客户端正确性 |
| 存储测试 | redb KV 读写、Tantivy 全文检索 |
| 加密测试 | vault 加密/解密往返、E2EE 协议 |
| 网络测试 | TCP 超时、TLS 握手 |
| 插件测试 | WASM 模块加载、沙箱隔离 |
| 事件测试 | EventBus 订阅/发布/取消 |
| 并发测试 | Write Actor 串行化、多线程安全 |

---

## 13. 数据库设计

### 13.1 存储引擎

V3.5.2 使用 **redb** (MVCC KV 存储) + **Tantivy** (全文检索)。

| 引擎 | 用途 | Rust 路径 |
|------|------|-----------|
| redb | 邮件元数据、账户配置、KV 存储 | `rust/src/storage/` |
| tantivy | 全文搜索索引 | `rust/src/storage/` |
| Maildir | 邮件原始存储 | `rust/src/maildir/` |

### 13.2 Write Actor 模式

```
Rust 线程-1 ──┐
Rust 线程-2 ──┤   cmd_tx (bounded=1000)   ┌──────────────────────┐
Rust 线程-3 ──┼────────blocking_send─────►│  Write Actor Thread   │
Flutter    ──┘          ↑ 满时阻塞调用者   │  (独占写连接)         │
                       │ 天然背压        └──────────────────────┘
```

---

## 14. 跨平台编译

### 14.1 目标架构

| 目标 | 工具链 | 状态 |
|------|--------|------|
| Windows x86_64 | MSVC | ✅ |
| Linux x86_64 | cargo-zigbuild (GNU) | ⬜ |
| Linux ARM64 | cargo-zigbuild | ⬜ |
| macOS x86_64 | cargo-zigbuild (Apple Clang) | ⬜ |
| macOS ARM64 | cargo-zigbuild | ⬜ |
| Windows ARM64 | MSVC | ⬜ |
| RISC-V Linux | cargo-zigbuild (Zig >= 0.14) | ⬜ |
| Android ARM64 | NDK + Flutter | ⬜ |

### 14.2 交叉编译方案

**推荐 `cargo-zigbuild`** — Zig 自带跨平台 C 编译器，解决 Rust 依赖中 C 源码的跨平台编译问题。

```bash
# Linux x86_64
cargo zigbuild --release --target x86_64-unknown-linux-gnu

# macOS ARM64
cargo zigbuild --release --target aarch64-apple-darwin

# RISC-V
cargo zigbuild --release --target riscv64gc-unknown-linux-gnu
```

### 14.3 Rust 工具链锁定

```toml
# rust/rust-toolchain.toml
[toolchain]
channel = "1.100.1"
components = ["rustfmt", "clippy"]
```

---

## 附录 A: 模块依赖关系（简化）

```
                          main.rs (入口)
                              │
              ┌───────────────┼───────────────┐
              ▼               ▼               ▼
         Database         EventBus        Watchdog
         (WriteActor)     (broadcast)     (5s heartbeat)
              │               │
              ▼               ▼
         session()  ←→  lib::register_modules()
              │
    ┌─────────┼─────────┬─────────┬─────────┬─────────┐
    ▼         ▼         ▼         ▼         ▼         ▼
  socket    hash      json      tls      bayes    vault
    │         │         │         │         │         │
    └─────────┴─────────┴─────────┴─────────┴─────────┘
                        │
                    api.rs (FRB)
                        │
              ┌─────────┴─────────┐
              ▼                   ▼
      protocol/*            event_bus.rs
      (IMAP/SMTP/POP3)      (事件广播)
              │                   │
              ▼                   ▼
      网络 I/O              Flutter UI (Dart)
```

---

## 附录 B: 版本代号表

| 版本 | 代号 | 含义 | 主题 |
|------|------|------|------|
| V3.0 | Ocean | 海洋 | 基础奠定 — 7 层架构 + 全协议 |
| V3.1 | Moonlight | 月光 | 功能完善 — 插件/主题/搜索 |
| V3.2 | Stellar | 星辰 | 全面优化 — 批处理/离线/通知 |
| V3.3 | Tide | 潮汐 | 架构优化 — 跨平台 + 真实网络 |
| V3.4 | Coral | 珊瑚 | Rust 宿主 — Rust 替代 C + Flutter |

---

*XiYuan Mailbox V3.5.2 "Pearl" — 珍珠之光，连接无限*
