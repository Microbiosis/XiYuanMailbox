# XiYuan Mailbox 详细架构文档

**版本**: V3.4.0 "Coral"
**更新日期**: 2026-05-10
**编程语言**: Rust (宿主机) + Lua 5.5 (逻辑层)

---

## 目录

1. [项目概述](#1-项目概述)
2. [架构原则 (v4)](#2-架构原则-v4)
3. [顶层目录结构](#3-顶层目录结构)
4. [Rust 宿主机层](#4-rust-宿主机层)
5. [Lua 逻辑层](#5-lua-逻辑层)
6. [Flutter UI 层](#6-flutter-ui-层)
7. [跨层数据流](#7-跨层数据流)
8. [构建系统](#8-构建系统)
9. [配置系统](#9-配置系统)
10. [主题系统](#10-主题系统)
11. [安全架构](#11-安全架构)
12. [插件系统](#12-插件系统)
13. [测试框架](#13-测试框架)
14. [数据库设计](#14-数据库设计)
15. [跨平台编译](#15-跨平台编译)

---

## 1. 项目概述

XiYuan Mailbox (汐源邮箱) 是一款跨平台原生桌面邮件系统，采用 **Rust 宿主机 + Lua 5.5 逻辑层** 双层架构。

| 属性 | 值 |
|------|-----|
| 版本 | V3.4.0 "Coral" (珊瑚) |
| 许可 | AGPL-3.0 |
| 宿主机 | Rust (28 个 .rs 模块) |
| 逻辑层 | Lua 5.5 (140 个 .lua 模块) |
| GUI 框架 | Flutter (flutter_rust_bridge V2) |
| Lua 嵌入 | mlua 0.11.6 (vendored, 静态链接) |
| 异步运行时 | Tokio (full features) |
| 数据库 | SQLite 3 (rusqlite bundled + WAL) |
| TLS | rustls 0.23 (ring 加密后端) |
| 工具链 | Rust 1.85 (rust-toolchain.toml 锁定) |

---

## 2. 架构原则 (v4)

V3.4.0 "Coral" 确立的五条核心架构原则（无向后兼容包袱）：

1. **瞬态 Lua VM** — 每次会话创建全新 VM，用完即弃，零状态泄漏。创建开销 < 3ms（模块全部编译期嵌入二进制，无文件 I/O）。

2. **Write Actor SQLite** — 单写线程 + 读连接池，WAL 并发。写操作通过 bounded(1000) channel 排队，天然背压。读操作利用 WAL 多读者特性，零写阻塞。

3. **所有 I/O 带超时** — TCP connect 30s, send/recv 60s。任何跨 FFI 的网络和数据库操作强制 Timeout。

4. **Panic 自动清理 + 指数退避热重启** — 最多重启 3 次，退避基值 1s 指数递增（BackOffBase * 2^restarts）。

5. **双轨制插件** — 核心插件嵌入二进制（include_dir! 编译期打包），第三方插件文件系统动态加载，沙箱隔离。

---

## 3. 顶层目录结构

```
XiYuanMailbox/
├── rust/                       # Rust 宿主机运行时
│   ├── Cargo.toml              # Rust 项目配置 (xiyuan-core 3.4.0)
│   ├── rust-toolchain.toml     # 工具链锁定 1.85
│   ├── build.rs                # 构建脚本
│   ├── .cargo/config.toml      # 交叉编译链接器配置
│   └── src/
│       ├── main.rs             # 独立二进制入口
│       ├── lib.rs              # 库入口 + 模块注册
│       ├── lua_host.rs         # Lua VM 全局单例
│       ├── database.rs         # SQLite Write Actor
│       ├── event_bus.rs        # 异步事件总线
│       ├── event_lua.rs        # EventBus → Lua 桥接
│       ├── socket.rs           # 异步 TCP (带超时)
│       ├── tls.rs              # TLS 安全层
│       ├── hash.rs             # 哈希/HMAC 模块
│       ├── json.rs             # JSON 解析/序列化
│       ├── vault.rs            # 加密保险库 (BYOK)
│       ├── bayes.rs            # 贝叶斯垃圾过滤
│       ├── watchdog.rs         # Lua VM 心跳监控
│       ├── vm_pool.rs          # 预热 VM 池
│       ├── bridge.rs           # C ABI FFI 桥接
│       ├── api.rs              # flutter_rust_bridge API
│       ├── ai.rs               # AI/LLM 客户端
│       ├── feed.rs             # 插件订阅/安装源
│       ├── webdav.rs           # WebDAV 同步
│       ├── canvas.rs           # 双缓冲像素画布
│       ├── canvas_lua.rs       # Canvas Lua 绑定
│       ├── manifest.rs         # 插件清单解析
│       ├── plugin_loader.rs    # 双轨制插件加载
│       ├── lru_cache.rs        # 邮件解析结果缓存
│       ├── buffer.rs           # 动态缓冲区
│       ├── string.rs           # 字符串工具
│       ├── error.rs            # 错误类型系统
│       ├── ext_mail.lua        # Lua 邮件适配层
│       └── frb_generated.rs    # FRB 自动生成代码
│
├── src/xiyan/                   # Lua 逻辑层源码 (140 个 .lua 文件)
│   ├── init.lua                # Lua 侧入口 (XiYuanApp)
│   ├── version.lua             # 版本信息
│   ├── ext/bindings.lua        # C 扩展绑定
│   ├── cache/                  # 缓存管理
│   ├── core/                   # 核心基础设施 (8 模块)
│   ├── crypto/                 # 加密层 (7 模块)
│   ├── i18n/                   # 国际化 (2 模块)
│   ├── io/                     # 导入导出 (5 模块)
│   ├── market/                 # 插件市场 (4 模块)
│   ├── offline/                # 离线支持
│   ├── optimize/               # 性能优化 (4 模块)
│   ├── org/                    # 组织管理 (7 模块)
│   ├── platform/               # 跨平台薄封装 (委托 Rust ext.platform)
│   ├── plugin/                 # 插件系统 (4 模块 + api/)
│   ├── protocol/               # 邮件协议 (11 模块)
│   ├── qa/                     # 质量保证 (3 模块)
│   ├── search/                 # 搜索引擎 (4 模块)
│   ├── service/                # 业务服务 (12 模块)
│   ├── spell/                  # 拼写检查 (3 模块)
│   ├── storage/                # 存储层 (4 模块)
│   ├── template/               # 模板引擎 (6 模块)
│   ├── test/                   # 测试框架核心
│   ├── tools/                  # 工具模块 (5 模块)
│   └── ui/                     # 界面层 (GUI/TUI/CLI/Theme/Notify)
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
│   ├── run.lua                # Lua 测试运行器
│   └── unit/                  # 单元测试 (16 子目录, 37 文件)
│
├── themes/                     # 主题系统 (7 套)
│   ├── moonlight/ ocean/ stellar/ tide/
│   ├── deep-ocean/ starry-purple-night/
│   └── shared/gradients.lua   # 共享渐变
│
├── config/                     # 配置文件
│   ├── default.toml           # 默认配置
│   └── themes/                # 旧版主题配置 (10 个 toml)
│
├── docs/                       # 文档 (30+ .md 文件)
├── scripts/                    # 开发脚本 (17 个 .lua)
├── benchmarks/                 # 性能基准
├── assets/                     # 静态资源
├── locale/                     # 语言文件 (zh_CN, en_US)
├── plugins/                    # 第三方插件目录
├── XiYuan.toml                 # 项目级配置
├── Makefile                    # 构建自动化
└── VERSION                     # 版本文件
```

---

## 4. Rust 宿主机层

### 4.1 入口：`main.rs`

Rust 是项目的**绝对入口**，Lua 作为内嵌脚本引擎运行。

启动流程：

```
main()
 ├─ parse CLI args (clap)
 ├─ init_logging (tracing + EnvFilter)
 ├─ print_banner
 ├─ preflight() — 环境预检（Rust/Lua 版本、目录、权限）
 ├─ Database::open("data/xiyuan.db")
 │   ├─ init_schema() — 建表 + pragma 优化
 │   └─ 启动 Write Actor 线程
 ├─ EventBus::init() — 创建 broadcast channel (256 缓冲)
 ├─ Watchdog::new(5s) + start_monitoring() — 后台心跳监控
 ├─ 崩溃恢复循环 (最多 3 次, 指数退避)
 │   └─ session() → new_vm() → 执行 Lua 入口
 └─ 正常退出 → Watchdog stop → Database close
```

**崩溃恢复**：`catch_unwind` 包裹 session()，panic 后自动清理（Watchdog trigger_restart → 回收 VM → backoff sleep → 重建 VM）。

### 4.2 模块注册：`lib.rs`

`register_modules()` 将所有 Rust 原生模块注入 Lua VM 的 `ext` 全局表：

| ext 表键 | Rust 模块 | Lua require 路径 | 功能 |
|-----------|----------|------------------|------|
| `ext.socket` | `socket.rs` | `ext.bindings.socket` | 异步 TCP (30s/60s 超时) |
| `ext.hash` | `hash.rs` | `ext.bindings.hash` | SHA256/SHA1/MD5/HMAC |
| `ext.json` | `json.rs` | `ext.bindings.json` | JSON parse/stringify |
| `ext.tls` | `tls.rs` | `ext.bindings.tls` | TLS 1.2/1.3 (rustls/ring) |
| `ext.bayes` | `bayes.rs` | `ext.bindings.bayes` | 贝叶斯垃圾过滤 |
| `ext.vault` | `vault.rs` | `ext.bindings.vault` | 加密保险库 |
| `ext.webdav` | `webdav.rs` | `ext.bindings.webdav` | WebDAV 同步 |
| `ext.feed` | `feed.rs` | `ext.bindings.feed` | 插件订阅安装 |
| `ext.ai` | `ai.rs` | `ext.bindings.ai` | AI/LLM 客户端 |
| `ext.event` | `event_lua.rs` | `ext.bindings.event` | 事件订阅/发布 |
| `ext.platform` | `platform/` | `ext.bindings.platform` | 跨平台抽象 (V3.5.0+) |

**`ext.platform` 子模块** (V3.5.0+, 替代旧 `ext.sys`):

| 子表 | 文件 | 功能 |
|------|------|------|
| `ext.platform.fs` | `platform/fs.rs` | 文件系统操作 (exists/mkdir/remove/list_dir/file_size/file_mtime/cwd) |
| `ext.platform.path` | `platform/path.rs` | 路径工具 (normalize/join/dirname/basename/extension/sep/eol) |
| `ext.platform.dirs` | `platform/dirs.rs` | 系统目录 (home/data/config/cache/temp/log) |
| `ext.platform.system` | `platform/system.rs` | 系统信息 (os_name/arch/cpu_count/hostname/username/pid) |
| `ext.platform.desktop` | `platform/desktop.rs` | 桌面交互 (open_url/open_file_manager/open_terminal) |
| `ext.platform.env` | `platform/env.rs` | 环境变量 (get/set) |

注入方式：Rust 创建 `ext` 全局表 → 注册到 `package.preloaded` 和 `package.loaded` → Lua 侧 `require("ext.bindings.xxx")` 直接获取。

### 4.3 Lua VM 管理：`lua_host.rs`

- **单例模式**：`OnceLock<Lua>` 全局唯一 Lua 实例
- **瞬态 VM**：每次请求创建全新 VM，用完即弃，无需状态清理
- `LuaHost::global()` — 获取全局单例
- `LuaHost::exec(code)` — 执行 Lua 代码块，返回 JSON 字符串
- `value_to_string_pub()` / `mlua_value_to_json()` — 值序列化

### 4.4 数据库 Write Actor：`database.rs`

解决多 VM 并发写 SQLite 的 WAL 锁冲突。

```
架构:

  Lua VM-1 ──┐
  Lua VM-2 ──┤   cmd_tx (bounded=1000)   ┌──────────────────────┐
  Lua VM-3 ──┼────────blocking_send─────►│  Write Actor Thread   │
  Flutter  ──┘          ↑ 满时阻塞调用者   │  (独占写连接)         │
                         │ 天然背压        │  busy_timeout=30s    │
  Lua VM-1 ──┐                            └──────────────────────┘
  Lua VM-2 ──┤   read pool [0..3]
  Lua VM-3 ──┼── round-robin ──► WAL 并发读 (不阻塞写)
  Flutter  ──┘
```

**命令类型**：`Exec` (SQL+参数)、`Batch` (批量语句)、`Checkpoint` (WAL 检查点)、`Close`

**保证**：
- 写操作永远串行化 → SQLITE_BUSY 不可能发生
- 读操作利用 WAL 多读者特性 → 零写阻塞
- bounded(1000) channel → 内存上限 ≈ 100KB → 不会 OOM

### 4.5 事件总线：`event_bus.rs`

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

**三类订阅者**：
1. **Lua 订阅者** — `ext.bindings.event.on()` 注册回调，独立线程推送到 `VecDeque<Event>`
2. **Flutter 订阅者** — `api_event_poll()` 拉模式 / frb Stream 推模式
3. **内部订阅者** — Database 自动持久化 + Watchdog 心跳

### 4.6 Watchdog：`watchdog.rs`

独立的 `std::thread` 后台任务（不依赖 tokio 运行时），每 500ms 检查 Lua 心跳。

```
  main.rs                         watchdog thread
    │                                  │
    │── watchdog.start() ────────────► │ 启动定时器 (500ms 间隔)
    │                                  │
    │── watchdog.heartbeat() ────────► │ 更新最后心跳 Instant
    │   (每次 Lua 命令执行时调用)         │
    │                                  │
    │                          [检查循环]
    │                               │
    │                          超时? ──► restart_signal = true
    │◄──────────────────────────────── │ timeout_count++
    │                                  │
    │ restart_needed() == true?        │
    │ 是 → 回收 VM, 指数退避, 重建       │
```

- 默认超时 5 秒
- `heartbeat()` 自动处理 Mutex 毒化（`poisoned.into_inner()`）
- Drop 时自动停止监控线程

### 4.7 VM 池：`vm_pool.rs`

- 基于 crossbeam channel 的无锁通道
- 预热 5 个 VM 实例（模块全部在二进制内，创建开销 < 3ms）
- `acquire()` → 返回 `VmGuard`（Deref 到 `&Lua`）
- `VmGuard` drop 时自动归还 VM 到池中
- 池耗尽时 `acquire()` 临时创建新 VM

### 4.8 网络层

#### socket.rs — 异步 TCP

- `XiYuanSocket` UserData 类型注册到 Lua
- `block()` 超时包装器：connect 30s, send/recv 60s
- `create_module()` 向 Lua 暴露 8 个函数：`socket_connect`, `socket_send`, `socket_recv`, `socket_close`, `socket_settimeout`, `socket_fileno`, `socket_peek`, `socket_is_connected`
- 基于 tokio TcpStream

#### tls.rs — TLS 安全层

- `XiYuanTls` + `TlsConfigHolder`（OnceLock 缓存配置）
- 基于 tokio-rustls + rustls (ring, 无 aws-lc-rs 编译依赖)
- `create_module()` 暴露：`tls_wrap_socket`, `tls_connect`, `tls_send`, `tls_recv`, `tls_close`
- 支持 TLS 1.2 / 1.3

### 4.9 安全模块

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
- `global_classifier()` — 模型持久化到 SQLite settings 表

### 4.10 Canvas 系统

#### canvas.rs — 双缓冲像素画布

- `PixelBuffer` — RGBA 像素缓冲区管理
- `CanvasManager` — 全局画布注册表，支持创建/销毁
- 对外暴露 C FFI 函数（`extern "C"`），用于 Flutter TextureRegistry 零拷贝共享

#### canvas_lua.rs — Lua 绑定

- `register(lua)` — 注入 `xiyuan.canvas` 模块
- 画布创建后暴露 painter 方法：`create`, `set_pixel`, `draw_line`, `fill_rect`, `clear`, `flush`, `flush_all`
- 零拷贝：Flutter Texture widget 直接读取 Rust 像素缓冲区指针

### 4.11 AI 模块：`ai.rs`

- `AiBackend` 枚举：Ollama (本地) / OpenAI (云端)
- `AiClient` — HTTP 客户端，流式/非流式对话
- `AiConfig` — 模型、温度、最大 token 数配置
- `create_module()` 向 Lua 暴露：`ai_chat`, `ai_summarize`, `ai_classify`

### 4.12 WebDAV：`webdav.rs`

- `WebDavClient` — HTTP/WebDAV 客户端
- PROPFIND 解析器（XML 资源属性）
- `sync_dir_push(src, dst)` / `sync_dir_pull(src, dst)` — 双向目录同步
- 用于跨设备邮件数据同步

---

## 5. Lua 逻辑层

### 5.1 入口：`init.lua`

`XiYuanApp` 是 Lua 侧的主类：

```lua
local app = XiYuanApp.new({ mode = "gui" })
app:init(options)   -- 按序加载 core → protocol → service → UI
app:run()           -- 分发到 GUI / TUI / CLI 模式
```

初始化顺序：
1. `XiYuanLog` — 日志系统（6 级：TRACE/DEBUG/INFO/WARN/ERROR/FATAL）
2. `XiYuanConfig` — 配置管理（TOML 解析 + 合并策略）
3. `XiYuanEventBus` — Lua 侧事件总线
4. `XiYuanUtils` + `XiYuanError` + `XiYuanPaths` + `XiYuanStrings`
5. 协议模块（`XiYuanIMAP`, `XiYuanSMTP`）
6. 服务模块（`XiYuanAccount`, `XiYuanMail`）
7. 设置 `_G._XIYUAN_ACTIVE_ACCOUNT`

**运行模式**：
- `gui` → `xiyan.ui.XiYuanGUIApp`
- `tui` → `xiyan.ui.XiYuanTUIApp`
- `cli` → `xiyan.ui.cli.XiYuanCLI`

### 5.2 核心模块 (core/)

| 模块 | 文件 | 行数 | 职责 |
|------|------|------|------|
| XiYuanConfig | `XiYuanConfig.lua` | ~512 | TOML 配置解析，环境变量注入，DEFAULTS 合并 |
| XiYuanError | `XiYuanError.lua` | ~336 | 统一错误码系统，格式化，上下文链 |
| XiYuanEventBus | `XiYuanEventBus.lua` | ~293 | Lua 侧发布/订阅，队列，上下文版本 |
| XiYuanLog | `XiYuanLog.lua` | ~381 | 6 级日志，文件+控制台双输出 |
| XiYuanPaths | `XiYuanPaths.lua` | ~1085 | 跨平台路径解析，Windows/Unix/Mac 分支 |
| XiYuanStrings | `XiYuanStrings.lua` | ~1244 | 字符串工具集（截断、格式化、编码） |
| XiYuanUtils | `XiYuanUtils.lua` | ~600 | 通用工具函数 |
| XiYuanGC | `XiYuanGC.lua` | — | Lua 5.5 增量 GC 调优 |

### 5.3 协议层 (protocol/) — 11 模块

| 模块 | 职责 |
|------|------|
| `XiYuanProtocol` | 协议抽象基类，接入 `ext.bindings` TCP/SSL |
| `XiYuanIMAP` | IMAP4rev1 完整客户端（4 状态：DISCONNECTED/CONNECTED/AUTHENTICATED/SELECTED） |
| `XiYuanIMAPCommand` | IMAP 命令构建器（LOGIN/SELECT/FETCH/SEARCH/STORE/IDLE 等） |
| `XiYuanIMAPResponse` | IMAP 响应解析器（带标签匹配 + 字面量处理） |
| `XiYuanIMAPUtils` | IMAP 工具函数（日期解析、信封解码、FLAGS 处理） |
| `XiYuanSMTP` | SMTP 客户端（PLAIN/LOGIN/XOAUTH2 认证） |
| `XiYuanPOP3` | POP3 协议客户端 |
| `XiYuanMIME` | MIME 邮件解析（multipart, base64, quoted-printable） |
| `XiYuanMIMEBuilder` | MIME 邮件构建（附件、内嵌图片、HTML/文本双体） |
| `XiYuanOAuth2` | OAuth 2.0 授权码流程（Google/MS/自建） |

**网络接入**：所有协议模块通过 `XiYuanProtocol._do_connect` → `XiYuanNetClient` → `ext.bindings.socket/tls` 实现真实网络通信。不再使用假 socket。

### 5.4 服务层 (service/) — 12 模块

| 模块 | 职责 |
|------|------|
| `XiYuanAccount` | 账户 CRUD，IMAP/POP3/Gmail/Outlook 类型，8 种连接状态 |
| `XiYuanMail` | 邮件解析、MIME 解码、附件处理、Base64 集成 |
| `XiYuanSync` | IMAP/SMTP 增量同步引擎（UID 比较、FLAGS 同步） |
| `XiYuanFilter` | 邮件过滤规则引擎 |
| `XiYuanSearch` | 邮件搜索服务（代理到 search/ 子系统） |
| `XiYuanThread` | 会话线程视图（References/In-Reply-To 头解析） |
| `XiYuanBatchOp` | 批量操作引擎（并发控制、自动重试、进度回调） |
| `XiYuanContact` | 联系人管理（vCard 解析） |
| `XiYuanNetClient` | 网络客户端抽象（TCP + SSL/TLS + STARTTLS） |
| `XiYuanQueue` | 优先级队列（FIFO/LIFO/优先级三种模式） |
| `XiYuanScheduler` | 定时任务调度器（cron 表达式 + 延迟执行） |

### 5.5 存储层 (storage/) — 4 模块

| 模块 | 职责 |
|------|------|
| `XiYuanDB` | SQLite 抽象（连接、事务、查询、迁移） |
| `XiYuanIndex` | FTS5 全文搜索索引 |
| `XiYuanMaildir` | Maildir/Maildir++ 格式后端 |

### 5.6 加密层 (crypto/) — 7 模块

| 模块 | 职责 |
|------|------|
| `XiYuanBase64` | Base64/Base32/Base16 编解码 |
| `XiYuanE2EE` | 端到端加密（PGP/密码/KEK/混合 4 种模式） |
| `XiYuanPGP` | OpenPGP 实现（加密/解密/签名/验证） |
| `XiYuanKeyManager` | 密钥生命周期管理（生成/导入/导出/轮换） |
| `XiYuanKeyGenerator` | 密钥生成（RSA/ECC/Curve25519） |
| `XiYuanOAuth` | OAuth 令牌持久化 |
| `XiYuanTLS` | TLS 配置绑定 |

### 5.7 界面层 (ui/) — 完整 UI 子系统

```
ui/
├── XiYuanGUIApp.lua      # GUI 模式入口（后端自动检测：lgi(GTK) → lqt(Qt) → cocoa → TUI 回退）
├── XiYuanTUIApp.lua      # TUI 模式入口（终端检测 + 键盘事件循环）
├── XiYuanTUI.lua         # TUI 框架基类（48 个方法：渲染、输入、布局、颜色）
├── XiYuanEditor.lua      # 邮件编辑器
├── tokens.lua            # UI 设计令牌（颜色、间距、字体、圆角）
├── icons.lua             # 图标集（Material Icons 映射）
├── gui/
│   ├── XiYuanGUI.lua     # 原生 GUI 框架
│   ├── XiYuanLayout.lua  # 布局管理器
│   ├── XiYuanWidget.lua  # 基础组件
│   ├── XiYuanDialog.lua  # 对话框
│   └── XiYuanEvent.lua   # GUI 事件处理
├── cli/
│   ├── XiYuanCLI.lua     # CLI 命令调度
│   ├── XiYuanCLICommands.lua  # 命令实现
│   └── XiYuanCLIOutput.lua    # 输出格式化（JSON/Table/CSV）
├── notify/
│   ├── XiYuanNotify.lua       # 通知管理器（工厂模式）
│   ├── XiYuanNotifyDesktop.lua # 桌面通知后端（7 种后端自动检测）
│   ├── XiYuanNotifyTemplates.lua # 通知模板
│   └── XiYuanNotifyTypes.lua  # 类型定义（12 种类型 + 4 优先级 + 5 免打扰预设）
└── theme/
    ├── XiYuanTheme.lua       # 主题数据模型
    └── XiYuanThemeEditor.lua # 可视化主题编辑器
```

### 5.8 其他子系统

| 目录 | 模块数 | 职责 |
|------|--------|------|
| `cache/` | 2 | XiYuanCache (LRU/LFU/FIFO/TTL 淘汰策略) |
| `i18n/` | 3 | XiYuanI18n (翻译管理、复数、回退) + XiYuanLocale (地区格式化) |
| `io/` | 5 | XiYuanEMLParser, XiYuanMboxParser, XiYuanImporter, XiYuanExporter |
| `market/` | 4 | XiYuanPluginMarket, XiYuanPluginRegistry, XiYuanPluginStore |
| `offline/` | 2 | XiYuanOffline (网络监控、离线队列、自动重试) |
| `optimize/` | 4 | XiYuanBatchOptimizer, XiYuanCacheOptimizer, XiYuanConnectionPool |
| `org/` | 7 | XiYuanRule/Engine/Manager, XiYuanSmartFolder, XiYuanTag/Manager |
| `platform/` | 2 | 薄封装 (index.lua 常量 + XiYuanEnv.lua 诊断)，实现委托 Rust ext.platform |
| `plugin/` | 4 + api/ | XiYuanPlugin, XiYuanPluginManager, XiYuanPluginSandbox + API 层 |
| `qa/` | 3 | XiYuanTestRunner (发现/并行/TAP输出), XiYuanCoverage |
| `search/` | 4 | XiYuanSearchEngine, XiYuanSearchIndex, XiYuanSearchParser (AND/OR/NOT) |
| `spell/` | 3 | XiYuanDictionary, XiYuanSpellChecker (NORMAL/STRICT/RELAXED) |
| `template/` | 6 | XiYuanTemplateEngine (+ Renderer/Helpers/Utils) |
| `tools/` | 5 | XiYuanAnalyzer, XiYuanQuota, XiYuanCleanupWizard, XiYuanCryptoUtils |
| `test/` | 2 | XiYuanTest (断言框架、Mock 支持) |

### 5.9 ext_mail.lua 适配层

**文件**：`rust/src/ext_mail.lua`（内嵌在 Rust 二进制中）

Rust 侧 `api.rs` 调用 `ext.mail_*()` 全局函数时，由此适配层桥接到 Lua 服务层：

```
ext.mail_list()    → require("xiyan.service.XiYuanMail").list()
ext.mail_get()     → require("xiyan.service.XiYuanMail").get()
ext.mail_send()    → require("xiyan.service.XiYuanMail").send()
ext.mail_delete()  → require("xiyan.service.XiYuanMail").delete()
ext.mail_search()  → require("xiyan.search.XiYuanSearchEngine").search()
ext.account_info() → require("xiyan.service.XiYuanAccount").info()
```

所有函数返回 JSON 编码字符串（通过 `ext.bindings.json`），供 Rust 侧反序列化为 Rust 结构体。

---

## 6. Flutter UI 层

### 6.1 目录结构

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

### 6.2 数据流

```
Flutter UI (Dart)
  │
  ├─ MailService.loadInbox()
  │   └─ api_fetch_inbox(account, folder)   // FRB 类型安全调用
  │       └─ Rust api.rs::api_fetch_inbox()
  │           └─ lua_host.exec("return ext.mail_list(...)")
  │               └─ Lua: ext_mail.lua → XiYuanMail.list()
  │                   └─ IMAP 连接 → 获取邮件列表 → JSON 返回
  │
  └─ MailService.startEventListening()  // 2s 定时器
      └─ api_event_poll()
          └─ Rust EventBus → VecDeque<Event> 出队 → JSON 序列化返回
              FullResync → 全量刷新收件箱
              其他事件 → 增量更新 UI
```

### 6.3 响应式布局

- **PC 端**（宽度 > 900px）：三栏经典视图（侧边栏 + 邮件列表 + 详情/预览）
- **平板端**（600-900px）：两栏 + 底部导航
- **手机端**（< 600px）：单栏 + 抽屉导航 + FAB

### 6.4 前后台生命周期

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

## 7. 跨层数据流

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
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌────────▼─────────┐ │
│  │ database │  │ watchdog │  │ vm_pool  │  │ event_bus         │ │
│  │ (Write   │  │ (5s      │  │ (5 warm  │  │ pub/sub/unsub     │ │
│  │  Actor)  │  │  heartbeat)│ │  VMs)    │  │ 10 event types    │ │
│  └────┬─────┘  └────┬─────┘  └────┬─────┘  └──────────────────┘ │
│       │             │             │                               │
│  ┌────┴─────┐  ┌────┴─────┐  ┌───┴────────────────────────────┐ │
│  │ socket   │  │ tls      │  │ vault  │ bayes  │ webdav       │ │
│  │ (TCP+⏱) │  │ (rustls) │  │ (BYOK) │ (spam) │ (sync)       │ │
│  └──────────┘  └──────────┘  └────────────────────────────────┘ │
│                                                                    │
│            │ mlua 0.11.6 (Lua 5.5, vendored, 静态链接)            │
│            │ 模块全部 include_dir! 编译期嵌入二进制                 │
│            ▼                                                       │
├──────────────────────────────────────────────────────────────────┤
│  Lua Logic Layer (src/xiyan/)                                     │
│                                                                    │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────────────┐ │
│  │ core/    │  │ protocol/│  │ service/ │  │ storage/         │ │
│  │ Config   │  │ IMAP     │  │ Account  │  │ DB (SQLite)      │ │
│  │ Log      │  │ SMTP     │  │ Mail     │  │ Index (FTS5)     │ │
│  │ EventBus │  │ POP3     │  │ Sync     │  │ Maildir          │ │
│  │ Paths    │  │ MIME     │  │ Filter   │  │                  │ │
│  │ Strings  │  │ OAuth2   │  │ Thread   │  │                  │ │
│  └──────────┘  └──────────┘  └──────────┘  └──────────────────┘ │
│                                                                    │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────────────┐ │
│  │ crypto/  │  │ plugin/  │  │ ui/      │  │ tools/           │ │
│  │ E2EE     │  │ Manager  │  │ GUIApp   │  │ Analyzer         │ │
│  │ PGP      │  │ Sandbox  │  │ TUIApp   │  │ CleanupWizard    │ │
│  │ Base64   │  │ API      │  │ CLI      │  │ Quota            │ │
│  │          │  │          │  │ Theme    │  │ CryptoUtils      │ │
│  │          │  │          │  │ Notify   │  │                  │ │
│  └──────────┘  └──────────┘  └──────────┘  └──────────────────┘ │
│                                                                    │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────────────┐ │
│  │ search/  │  │ optimize/│  │ org/     │  │ template/        │ │
│  │ Engine   │  │ Batch    │  │ Rule     │  │ Engine           │ │
│  │ Index    │  │ Cache    │  │ SmartFld │  │ Renderer         │ │
│  │ Parser   │  │ Pool     │  │ Tag      │  │ Helpers          │ │
│  └──────────┘  └──────────┘  └──────────┘  └──────────────────┘ │
│                                                                    │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────────────┐ │
│  │ offline/ │  │ i18n/    │  │ io/      │  │ spell/           │ │
│  │ queue    │  │ translate│  │ EML/Mbox │  │ Dictionary       │ │
│  │          │  │ locale   │  │ Import   │  │ Checker          │ │
│  │          │  │          │  │ Export   │  │                  │ │
│  └──────────┘  └──────────┘  └──────────┘  └──────────────────┘ │
└──────────────────────────────────────────────────────────────────┘
```

---

## 8. 构建系统

### 8.1 Makefile

核心目标：

| 目标 | 命令 | 说明 |
|------|------|------|
| `test` | `lua tests/unit/*/test_*.lua` | 运行所有单元测试 |
| `check` | 5 步合规检查 | 模块大小 + 重复 + 文档 + 跨平台 + 注释覆盖 |
| `lint` | `luacheck` + `check` | 代码风格 + 合规 |
| `coverage` | `xiyan.qa.XiYuanTestRunner` | 覆盖率报告 → `coverage/coverage.json` |
| `benchmark` | `lua benchmarks/run.lua` | 性能基准测试 |
| `docs` | `ldoc` | 生成 API 文档 |

Rust 构建：

| 目标 | 命令 | 说明 |
|------|------|------|
| `rust-build` | `cargo build --release` | Windows MSVC 编译 |
| `rust-linux-x86_64` | `cargo-zigbuild` | Linux x86_64 交叉编译 |
| `rust-linux-arm64` | `cargo-zigbuild` | Linux ARM64 交叉编译 |
| `rust-riscv64` | `cargo-zigbuild` | RISC-V Linux 交叉编译 |
| `rust-macos-arm64` | `cargo-zigbuild` | macOS ARM64 交叉编译 |

Flutter：

| 目标 | 命令 | 说明 |
|------|------|------|
| `flutter-dll` | `cargo build` | 生成 Flutter 桥接 DLL |
| `flutter-run` | `flutter run` | 启动 Flutter 桌面应用 |

### 8.2 Rust 编译配置

```toml
# rust/Cargo.toml [profile.release]
opt-level = 3      # 最高优化
lto = true         # 链接时优化
codegen-units = 1  # 单代码生成单元
strip = true       # 去除调试符号
```

**Features**：
- `bundled`（默认）：`mlua/vendored` — Lua 5.5 静态编译进二进制
- `module`：编译为 Lua 可加载的 .so/.dll 动态库
- `flutter`：启用 flutter_rust_bridge 代码生成

### 8.3 编译期资源嵌入

`include_dir!` 宏在编译时将 `src/` 下 140 个 .lua 文件嵌入 Rust 二进制 `LUA_SOURCES` 静态变量。运行时 `embed_core()` 函数将嵌入的 Lua 源码写入 Lua 的 `package.path`，实现零文件 I/O 的模块加载。

---

## 9. 配置系统

### 9.1 项目配置：`XiYuan.toml`

```toml
[project]
name = "XiYuan Mailbox"
version = "3.4.0"
codename = "Coral"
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

### 9.2 默认运行时配置：`config/default.toml`

```toml
[app]
name = "XiYuan"
version = "3.4.0"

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

## 10. 主题系统

### 10.1 目录结构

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
    └── gradients.lua          # 共享渐变逻辑
```

### 10.2 主题类型

| 类型 | 说明 | 代表主题 |
|------|------|----------|
| `dark` | 深色背景 + 亮色文字 | moonlight, ocean, stellar |
| `light` | 亮色背景 + 深色文字 | tide |
| `mixed` | 暗色侧边栏 + 亮色内容区 | deep-ocean, starry-purple-night |

### 10.3 主题文件结构

每个 `theme.toml` 包含：

```toml
[theme]
id = "moonlight"
name = "Moonlight"
version = "3.4.0"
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

## 11. 安全架构

### 11.1 插件安全沙箱管线

7 步安全验证管道（`plugin_loader.rs` + `manifest.rs` + `feed.rs`）：

```
用户粘贴插件 URL
  │
  ▼
[1] 下载源码 ───────── http get 插件 .lua 文件
  │
  ▼
[2] Manifest 解析 ──── 提取头部注释: --@name, --@version, --@permission
  │                   parse() → Manifest { name, version, permissions[], ... }
  │
  ▼
[3] 域名验证 ───────── 反转域名 ID (com.github.user.plugin) 必须匹配下载域名
  │                   verify_domain_id()
  │
  ▼
[4] 风险评估 ───────── 0-10 分 (权限数量 + 域名匹配度)
  │                   risk_assessment() → RiskLevel
  │
  ▼
[5] 静态语法扫描 ──── 临时 VM: load(clean_code) 不执行
  │                   语法错误 → 拒绝安装
  │
  ▼
[6] UI 拦截授权 ───── Rust 暂停 → Flutter 弹窗显示权限列表
  │                   用户确认 / 拒绝
  │
  ▼
[7] 沙箱封存 ──────── 写入本地文件 + 注册到 memory
                      create_restricted_vm(permissions[])
                      → _ENV = { 仅授权的 API }
```

### 11.2 权限类型 (11 种)

| 权限 | 说明 | 风险 |
|------|------|------|
| `Network` | 网络访问 | 中 |
| `VaultRead` / `VaultWrite` | 加密保险库读写 | 高 |
| `MailRead` / `MailWrite` / `MailSend` | 邮件数据访问 | 高 |
| `FileRead` / `FileWrite` | 文件系统访问 | 高 |
| `Notification` | 桌面通知 | 低 |
| `BayesClassify` / `BayesTrain` | 垃圾过滤 | 低 |

### 11.3 保险库加密 (BYOK)

- 用户提供密码 → PBKDF2-like 10 万轮派生 → 256-bit 密钥
- 加密格式：`salt(16B) || nonce(16B) || cipher(N) || tag(32B)`
- HMAC-SHA256 流密码
- 密钥材料从不落盘，仅在内存中
- `global_vault()` OnceLock 单例

### 11.4 TLS 安全

- **rustls 0.23** + **ring** 加密后端（纯 Rust，无 C 编译依赖）
- 不使用 aws-lc-rs（避免 C++ 编译链问题）
- TLS 1.2 / 1.3 双协议支持
- 证书验证默认开启

---

## 12. 插件系统

### 12.1 双轨制

| 轨道 | 加载方式 | 存储位置 |
|------|----------|----------|
| **核心插件** | `include_dir!` 编译期嵌入二进制 | 二进制数据段 |
| **第三方插件** | 文件系统动态加载 → 受限 _ENV | `plugins/` 目录 |

### 12.2 插件清单格式

```lua
--@name: MyPlugin
--@version: 1.0.0
--@author: username
--@description: 邮件自动分类插件
--@permission: MailRead
--@permission: MailWrite
--@permission: Network

local MyPlugin = {}
function MyPlugin.init() ... end
function MyPlugin.onNewMail(mail) ... end
return MyPlugin
```

### 12.3 Lua 侧插件管理

| 模块 | 职责 |
|------|------|
| `XiYuanPlugin` | 插件基类（生命周期：init/enable/disable/destroy） |
| `XiYuanPluginManager` | 注册/发现/依赖解析/热插拔 |
| `XiYuanPluginSandbox` | API 白名单 + 资源限制（CPU/内存/网络） |

### 12.4 插件 API 层

`plugin/api/` 目录定义了插件可用的 API 接口：

| API 模块 | 提供的能力 |
|----------|-----------|
| `mail.lua` | 邮件读写、标记、移动 |
| `account.lua` | 账户信息查询 |
| `folder.lua` | 文件夹操作 |
| `ai.lua` | AI 分类/摘要 |
| `permissions.lua` | 权限声明和检查 |

---

## 13. 测试框架

### 13.1 测试结构

```
tests/
├── run.lua                    # 主测试运行器
├── compat.lua                 # 兼容性测试
└── unit/
    ├── core/                  # test_config, test_paths, test_strings, test_utils
    ├── crypto/                # test_base64, test_oauth, test_tls
    ├── i18n/                  # test_i18n
    ├── io/                    # test_eml_parser, test_io, test_mbox_parser
    ├── market/                # test_market
    ├── optimize/              # test_optimize
    ├── org/                   # test_rule, test_smartfolder, test_tag
    ├── platform/              # test_platform
    ├── plugin/                # test_plugin
    ├── protocol/              # test_protocol
    ├── qa/                    # test_qa
    ├── search/                # test_search
    ├── security/              # test_security
    ├── service/               # test_account, test_batch, test_netclient
    ├── spell/                 # test_spell
    ├── storage/               # test_db, test_index, test_maildir
    ├── template/              # test_template
    ├── theme/                 # test_theme
    ├── tools/                 # test_cleanup
    └── ui/                    # test_ui, test_xiyuan_notify
```

### 13.2 Lua 侧测试

- 框架：`xiyan.test.XiYuanTest` — Lua 5.5 原生测试框架
- 断言方法：`assert_eq`, `assert_nil`, `assert_type`, `assert_true`, `assert_gt`, `assert_lt` 等
- Mock 支持：patch/restore 模式
- 运行：`make test` 或 `lua tests/run.lua` → 1274 用例（100% 通过）

### 13.3 Rust 侧测试

每个 `.rs` 文件内含 `#[cfg(test)] mod tests` 块。关键测试：

| 测试 | 验证目标 |
|------|----------|
| `fresh_vm_no_state_leak` | 新建 VM 不携带之前的状态 |
| `require_bindings` | Lua require 能正确加载 ext.bindings.* |
| `concurrent_writes_no_conflict` | 3 线程 × 90 插入 → 0 次 SQLITE_BUSY |
| `test_spam_detection` | 贝叶斯分类器准确率 |
| `test_vault_export_import` | 保险库加密/解密往返 |
| `test_sandbox_blocks_escape_attacks` | 沙箱阻止 _ENV 逃逸 |
| `test_load_plugins_from_dir` | 批量加载插件 |

---

## 14. 数据库设计

### 14.1 Schema

```sql
-- 账户表
CREATE TABLE accounts (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    email       TEXT UNIQUE NOT NULL,
    name        TEXT,
    provider    TEXT DEFAULT 'imap',
    imap_host   TEXT,
    imap_port   INTEGER DEFAULT 993,
    smtp_host   TEXT,
    smtp_port   INTEGER DEFAULT 587,
    encrypted   INTEGER DEFAULT 0,
    created_at  TEXT DEFAULT (datetime('now')),
    updated_at  TEXT DEFAULT (datetime('now'))
);

-- 邮件元数据
CREATE TABLE mail_meta (
    id              TEXT PRIMARY KEY,
    account_id      INTEGER NOT NULL REFERENCES accounts(id),
    message_id      TEXT,
    folder          TEXT DEFAULT 'INBOX',
    subject         TEXT,
    from_addr       TEXT,
    to_addr         TEXT,
    cc_addr         TEXT,
    date            TEXT,
    size            INTEGER DEFAULT 0,
    is_read         INTEGER DEFAULT 0,
    is_starred      INTEGER DEFAULT 0,
    has_attachments INTEGER DEFAULT 0,
    hash            TEXT,
    created_at      TEXT DEFAULT (datetime('now'))
);

-- 索引
CREATE INDEX idx_mail_account ON mail_meta(account_id);
CREATE INDEX idx_mail_folder ON mail_meta(account_id, folder);
CREATE INDEX idx_mail_date ON mail_meta(date);
CREATE INDEX idx_mail_unread ON mail_meta(account_id, is_read);

-- 设置表（键值存储，用于持久化状态）
CREATE TABLE settings (
    key        TEXT PRIMARY KEY,
    value      TEXT,
    updated_at TEXT DEFAULT (datetime('now'))
);
```

### 14.2 SQLite Pragma 优化

```sql
PRAGMA journal_mode = WAL;           -- 写前日志（高并发读写）
PRAGMA synchronous = NORMAL;         -- 平衡安全与性能
PRAGMA cache_size = -65536;          -- 64MB 页面缓存
PRAGMA foreign_keys = ON;            -- 外键约束
PRAGMA mmap_size = 268435456;        -- 256MB 内存映射
PRAGMA wal_autocheckpoint = 1000;    -- WAL 自动检查点间隔
```

---

## 15. 跨平台编译

### 15.1 目标架构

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

### 15.2 交叉编译方案

**推荐 `cargo-zigbuild`** — Zig 自带跨平台 C 编译器，解决 mlua vendored Lua C 源码的跨平台编译问题。

```bash
# Linux x86_64
cargo zigbuild --release --target x86_64-unknown-linux-gnu

# macOS ARM64
cargo zigbuild --release --target aarch64-apple-darwin

# RISC-V
cargo zigbuild --release --target riscv64gc-unknown-linux-gnu
```

### 15.3 Rust 工具链锁定

```toml
# rust/rust-toolchain.toml
[toolchain]
channel = "1.85"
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
         session() ← new_vm()
              │
              ▼
         lib::register_modules()
              │
    ┌─────────┼─────────┬─────────┬─────────┬─────────┐
    ▼         ▼         ▼         ▼         ▼         ▼
  socket    hash      json      tls      bayes    vault
    │         │         │         │         │         │
    └─────────┴─────────┴─────────┴─────────┴─────────┘
                        │
                    ext 全局表
                        │
              ┌─────────┴─────────┐
              ▼                   ▼
      ext_mail.lua        event_lua.rs
      (Lua 适配层)         (Lua ↔ EventBus)
              │                   │
              ▼                   ▼
      xiyan.service.*     ext.bindings.event
      xiyan.protocol.*    (Lua 侧事件回调)
              │
              ▼
      网络 I/O (IMAP/SMTP)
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

*XiYuan Mailbox V3.4.0 "Coral" — 珊瑚之韧，连接无限*
