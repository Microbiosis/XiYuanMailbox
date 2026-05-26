# XiYuan Mailbox V3.5.2 "Pearl"

> 汐源邮箱 - 珍珠之光，连接无限
> **平台**: Linux | macOS | Windows 10/11 | Android | **语言**: Rust + Lua 5.5

```
         ✨
          \
           \  🌟 星辰
            \     /
         ─────\───/─────
              星辉
            潮汐之源
```

## 状态

**开发中 - V3.5.2 "Pearl" 珍珠**

### 测试状态

- Rust 测试: 95 通过（含 6 个存储集成测试）
- Flutter 测试: 26 通过
- Lua 测试文件: 36
- CI: 9 个质量门禁 (lint / clippy / test / audit / cross-compile)
- cargo audit: 零安全警告

## 简介

XiYuan Mailbox (汐源邮箱) 是一款面向追求品质生活的用户设计的原生桌面邮件系统，以"潮汐之源，连接无限"为理念。

### 核心特性

- 🌟 **星辰设计** - 独特的星光与潮汐主题
- 🔒 **端到端加密** - OpenPGP + E2EE 保护隐私
- ⚡ **批量操作** - 高效的批量邮件处理
- 🔄 **多端同步** - 实时多设备同步
- 🌐 **跨平台** - Linux / Windows / macOS
- 📦 **模块化架构** - 易于扩展和维护
- 🔌 **插件市场** - 丰富的扩展生态
- 🌏 **国际化** - 多语言支持
- 💾 **离线支持** - 本地缓存与离线操作
- 📥 **导入导出** - 多格式数据迁移

## 技术栈

| 层级 | 技术 |
|------|------|
| 宿主机 | Rust 1.95 (异步运行时 Tokio) |
| 逻辑层 | Lua 5.5 (内嵌 mlua 0.11) |
| GUI | Flutter (flutter_rust_bridge 2.12) |
| TUI | Lua 终端界面 |
| CLI | clap 4 命令行框架 |
| 数据库 | SQLite (rusqlite 0.31, FTS5) + redb + tantivy |
| 加密 | rustls 0.23 + RustCrypto (TLS 1.2/1.3), SHA2, HMAC, AES-256-GCM, OpenPGP |
| 协议 | IMAP4rev1, SMTP, POP3, WebDAV |
| 构建 | Cargo, cargo-zigbuild (跨架构交叉编译)

## 目录结构

```
XiYuanMailbox/
├── rust/                  # Rust 宿主机运行时 (85 个 .rs 文件)
│   ├── Cargo.toml         # Rust 项目配置 (xiyuan-core 3.5.2)
│   ├── rust-toolchain.toml # 工具链锁定 1.95
│   └── src/
│       ├── main.rs        # 主入口 (二进制)
│       ├── lib.rs         # 库入口 (cdylib + lib)
│       ├── lua_host.rs    # Lua VM 宿主管理
│       ├── database.rs    # SQLite 数据库层
│       ├── event_bus.rs   # 事件总线 (发布/订阅)
│       ├── event_lua.rs   # EventBus Lua 绑定
│       ├── tls.rs         # TLS 安全传输 (rustls)
│       ├── socket.rs      # 网络 socket
│       ├── hash.rs        # 哈希工具 (SHA2/MD5/HMAC)
│       ├── json.rs        # JSON 序列化
│       ├── vault.rs       # 加密保险库 (HMAC 流密码)
│       ├── bayes.rs       # 贝叶斯垃圾过滤
│       ├── watchdog.rs    # 健康监控
│       ├── vm_pool.rs     # Lua VM 池
│       ├── plugin_loader.rs # 插件加载器
│       ├── plugin_sandbox.rs # 插件安全沙箱
│       ├── ai.rs          # AI 集成 (Ollama/OpenAI)
│       ├── feed.rs        # 插件市场订阅源
│       ├── manifest.rs    # 插件清单解析
│       ├── canvas.rs      # Pixel Canvas 引擎
│       ├── canvas_lua.rs  # Canvas Lua 绑定
│       ├── lru_cache.rs   # LRU 缓存
│       ├── buffer.rs      # 字节缓冲区
│       ├── string.rs      # 字符串工具
│       ├── error.rs       # 错误类型
│       ├── api/           # flutter_rust_bridge API 定义
│       ├── crypto/        # E2EE 密钥管理 (keygen + keystore)
│       ├── e2ee/          # E2EE 协议层
│       ├── mime/          # MIME 编解码 (Base64/QP/Parse/Build)
│       ├── config/        # TOML 配置管理
│       ├── log/           # 日志系统 (tracing + 文件轮转)
│       ├── mbox/          # MBOX 解析器
│       ├── maildir/       # Maildir 存储
│       ├── spell/         # 拼写检查 (字典/纠错/建议)
│       ├── rule/          # 规则引擎 (匹配器 + 引擎)
│       ├── offline/       # 离线队列
│       ├── cleanup/       # 清理向导
│       ├── webdav/        # WebDAV 同步客户端
│       ├── storage/       # 存储层 (redb + tantivy FTS)
│       └── platform/      # 跨平台抽象 (FS/路径/桌面/环境)
├── src/xiyan/             # Lua 逻辑层 (36 个 .lua 文件)
│   ├── cache/             # 缓存管理 (LRU/LFU/FIFO/TTL)
│   ├── core/              # 基础模块
│   ├── crypto/            # 加密层 (PGP, TLS, OAuth)
│   ├── i18n/              # 国际化 (zh_CN/en_US)
│   ├── io/                # 导入导出 (Mbox, EML)
│   ├── market/            # 插件市场
│   ├── optimize/          # 性能优化
│   ├── org/               # 组织管理 (规则、标签、智能文件夹)
│   ├── platform/          # 跨平台支持
│   ├── plugin/            # 插件系统 + API
│   ├── protocol/          # 协议层 (IMAP, SMTP, POP3, MIME)
│   ├── qa/                # 测试框架 + 覆盖率
│   ├── search/            # 搜索引擎 (FTS5, 全文搜索)
│   ├── service/           # 业务服务 (Account, Mail, Sync 等)
│   ├── storage/           # 存储层 (DB, Index, Maildir)
│   ├── template/          # 模板引擎
│   ├── test/              # 测试框架核心
│   ├── tools/             # 开发工具
│   └── ui/                # 界面层 (GUI, TUI, CLI, Theme, Notify)
├── flutter/               # Flutter UI (Dart, Android/Desktop)
├── tests/                 # 测试 (36 个 Lua 测试文件)
├── themes/                # 界面主题 (7 套)
├── config/                # 运行时配置 + 10 套 TOML 主题
├── scripts/               # 开发脚本 (17 个)
├── docs/                  # 文档 (30+ 文档 + 2 个 ADR)
├── assets/                # 静态资源
├── benchmarks/            # 性能基准
├── locale/                # 语言文件 (zh_CN, en_US)
└── plugins/               # 插件目录
```

## 快速开始

### 依赖

- **Rust** 1.95 (安装: [rustup.rs](https://rustup.rs))
- **Flutter** 3.41+ (GUI 模式, 可选)
- Lua 5.5 由 mlua 静态内嵌，无需单独安装

### 构建

```bash
# 克隆项目
git clone https://github.com/Microbiosis/XiYuanMailbox.git
cd XiYuanMailbox

# 构建 Rust 宿主机 (内嵌 Lua 5.5 + 全部 Lua 源码)
cd rust && cargo build --release

# 运行所有测试
cargo test
make test   # Lua 侧测试
```

### 运行

```bash
# GUI 模式 (Flutter)
cd flutter && flutter run

# TUI 模式 (终端)
cargo run -- --tui

# CLI 模式
cargo run -- --cli -- list mailboxes

# 查看帮助
cargo run -- --help
```

### Windows 构建

详见 [Windows 指南](docs/WINDOWS.md)

```powershell
# 需要 Rust 1.95 (MSVC 工具链) 和 Flutter SDK
cd rust && cargo build --release
```

### 跨架构交叉编译

```bash
# 使用 cargo-zigbuild 进行跨平台构建
cargo-zigbuild build --release --target x86_64-unknown-linux-gnu
cargo-zigbuild build --release --target aarch64-unknown-linux-gnu
cargo-zigbuild build --release --target riscv64gc-unknown-linux-gnu
```

## 使用示例

### 基础使用

```lua
-- 加载核心模块
local Account = require("xiyan.service.XiYuanAccount")
local Mail = require("xiyan.service.XiYuanMail")

-- 配置账户
local account = Account.new({
    email = "user@example.com",
    imap_host = "imap.example.com",
    smtp_host = "smtp.example.com",
})

-- 连接服务器
account:connect()

-- 获取收件箱邮件
local messages = Mail.list("INBOX")
for _, msg in ipairs(messages) do
    print(msg.subject)
end
```

### 批量操作

```lua
local BatchOp = require("xiyan.service.XiYuanBatchOp")

local batch = BatchOp.new({ max_concurrent = 10 })

-- 批量标记为已读
batch:add_batch("mark_read", {"mail1", "mail2", "mail3"}, function(id)
    return Mail.set_read(id)
end)

-- 执行
batch:execute()
```

### 离线操作

```lua
local Offline = require("xiyan.offline.XiYuanOffline")

local offline = Offline.new({ auto_sync = true })

-- 离线添加发送操作
offline:add_operation({ type = "send", data = email })

-- 网络恢复后自动同步
offline:sync()
```

### 数据导入导出

```lua
local Importer = require("xiyan.io.XiYuanImporter")
local Exporter = require("xiyan.io.XiYuanExporter")

-- 导入 EML 文件
local importer = Importer.new()
local result = importer:import("path/to/mail.eml", "EML")

-- 导出为 JSON
local exporter = Exporter.new()
local exported = exporter:export(mails, "JSON")
```

### 端到端加密

```lua
local E2EE = require("xiyan.crypto.XiYuanE2EE")
local PGP = require("xiyan.crypto.XiYuanPGP")

-- 生成 PGP 密钥
local key = PGP:generate_key({
    name = "User Name",
    email = "user@example.com",
    passphrase = "secret",
})

-- E2EE 加密
local e2ee = E2EE.new()
local encrypted = e2ee:encrypt(message, {
    recipients = { "recipient@example.com" },
})
```

### Rust API (flutter_rust_bridge)

```rust
// rust/src/api/storage.rs — 邮件数据 CRUD
api_fetch_inbox(account_id: String) -> Vec<MailMetadata>
api_fetch_mail(mail_id: String) -> Option<MailEnvelope>
api_send_mail(account_id: String, mail: MailInput) -> Result<String>
api_search_mails(account_id: String, query: String) -> Vec<MailMetadata>
api_account_info(account_id: String) -> Option<AccountInfo>
api_event_poll(since: u64) -> Vec<Event>
api_event_publish(event_type: String, payload: Vec<u8>)
```

## API 文档

| 模块 | 路径 | 说明 |
|------|------|------|
| 核心 | `xiyan.core.*` | Config, Log, EventBus, Utils, Strings, Paths, Error, GC |
| 协议 | `xiyan.protocol.*` | IMAP, SMTP, POP3, MIME, OAuth2 |
| 存储 | `xiyan.storage.*` | DB, Index, Maildir |
| 加密 | `xiyan.crypto.*` | TLS, Base64, PGP, E2EE, KeyManager |
| 服务 | `xiyan.service.*` | Account, Mail, Sync, Search, Filter, Thread, Contact, Batch, Scheduler, Queue |
| UI | `xiyan.ui.*` | GUI, TUI, CLI, Theme, Editor, Notify |
| 搜索 | `xiyan.search.*` | SearchEngine, SearchIndex, SearchParser |
| 缓存 | `xiyan.cache.*` | XiYuanCache |
| 插件 | `xiyan.plugin.*` | PluginManager, PluginSandbox, Plugin API |
| 市场 | `xiyan.market.*` | PluginMarket, PluginRegistry, PluginStore |
| 导入导出 | `xiyan.io.*` | Importer, Exporter, EMLParser, MboxParser |
| 优化 | `xiyan.optimize.*` | CacheOptimizer, ConnectionPool, BatchOptimizer |
| 组织 | `xiyan.org.*` | SmartFolder, Tag |
| 模板 | `xiyan.template.*` | TemplateEngine, TemplateRenderer, Helpers |
| 工具 | `xiyan.tools.*` | Analyzer, Quota, CryptoUtils |
| 国际化 | `xiyan.i18n.*` | I18n, Locale |
| 跨平台 | `xiyan.platform.*` | Platform, Windows, macOS, Linux, Android |
| Rust 宿主 | `rust/src/` | 66 个 .rs 模块, 详见下文 |

### Rust 模块速览

| 模块 | 路径 | 说明 |
|------|------|------|
| 事件总线 | `event_bus.rs` + `event_lua.rs` | 发布/订阅事件，桥接 Lua 与 Rust |
| 加密保险库 | `vault.rs` | HMAC 流密码，PBKDF2 密钥派生 |
| 垃圾过滤 | `bayes.rs` | 贝叶斯中文垃圾邮件分类 |
| 健康监控 | `watchdog.rs` | 心跳检测 + 自动恢复 |
| VM 池 | `vm_pool.rs` | Lua VM 池化管理 |
| 插件系统 | `plugin_loader.rs` + `plugin_sandbox.rs` + `manifest.rs` | 加载/沙箱/清单 |
| AI 集成 | `ai.rs` | Ollama + OpenAI 后端 |
| 插件市场 | `feed.rs` | 订阅源解析 |
| Canvas | `canvas.rs` + `canvas_lua.rs` | Pixel Canvas 渲染引擎 |
| MIME | `mime/` | Base64/QP 编解码、MIME 解析与组装 |
| 拼写检查 | `spell/` | 字典管理、拼写纠错、建议生成 |
| 加密密钥 | `crypto/` | E2EE 密钥生成与存储 (AES-256-GCM) |
| E2EE 协议 | `e2ee/` | 端到端加密会话管理 |
| 规则引擎 | `rule/` | 规则匹配器 + 执行引擎 |
| 离线队列 | `offline/` | 离线操作队列 |
| 清理向导 | `cleanup/` | 数据清理与空间回收 |
| WebDAV | `webdav/` | WebDAV 同步客户端 (HTTP/PROPFIND) |
| 存储 | `storage/` | redb KV 存储 + tantivy 全文搜索 |
| 平台抽象 | `platform/` | 文件系统/路径/桌面/环境变量跨平台封装 |
| Flutter 桥 | `api/` | flutter_rust_bridge API 定义 |
| 网络 | `socket.rs` + `tls.rs` | TCP/TLS 传输层 |
| 工具 | `hash.rs` + `json.rs` + `buffer.rs` + `string.rs` + `lru_cache.rs` | 基础设施 |

## 相关文档

| 文档 | 说明 |
|------|------|
| [CONTEXT.md](./CONTEXT.md) | 领域术语表 |
| [AGENTS.md](./AGENTS.md) | AI 代理开发规范 |
| [PLAN.md](./PLAN.md) | V3.5.0 实施规划 |
| [docs/adr/](./docs/adr/) | 架构决策记录 (2 个) |
| [CHANGELOG.md](./CHANGELOG.md) | 完整变更日志 |
| [RELEASE_NOTES.md](./RELEASE_NOTES.md) | 发布说明 |
| [docs/API.md](./docs/API.md) | API 接口文档 (Lua + Rust) |
| [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) | 系统架构 (7层) |
| [docs/PROTOCOL_DESIGN.md](./docs/PROTOCOL_DESIGN.md) | 协议设计文档 |
| [docs/CROSS_PLATFORM_PLAN.md](./docs/CROSS_PLATFORM_PLAN.md) | 跨平台编译方案 |
| [docs/DEVELOPMENT_HISTORY.md](./docs/DEVELOPMENT_HISTORY.md) | 开发历史 |

## 命名规范

| 类型 | 规范 | 示例 |
|------|------|------|
| Lua 模块 | XiYuan 前缀 | `XiYuanConfig.lua` |
| Rust 模块 | snake_case | `lua_host.rs` |
| 方法 | snake_case | `load_config()` |
| 常量 | 全大写 | `MAX_RETRY` |
| 测试 | test_ 前缀 | `test_config.lua` |

## 开发

### 运行测试

```bash
# Rust 侧测试
cargo test

# Lua 侧单元测试
make test

# 覆盖率报告
make coverage
```

### 代码检查

```bash
# Rust 代码检查
cargo clippy
cargo fmt --check

# Lua 语法检查
lua -p src/xiyan/init.lua
```

### 构建发布

```bash
# 优化构建 (LTO + strip)
cargo build --release
```

## 设计理念

> 汐 - 如潮汐般流畅的交互
> 源 - 如源头般纯净的安全
> 星辰 - 连接无限的可能
> 珍珠 - 层层打磨，终成瑰宝

## 架构原则

1. **Flutter 永远不直连 Lua** — 必经 Rust 和 flutter_rust_bridge
2. **Lua VM 不跨线程共享** — 每线程一个 VM，通过 VmPool 管理
3. **耗时不阻塞 UI** — Rust 侧异步操作在 tokio spawn_blocking 中执行
4. **无中心化后端** — 所有数据在用户设备，IMAP/SMTP 由用户提供
5. **入口是 Rust main.rs** — Rust 负责环境预检、崩溃恢复、Watchdog

## 许可证

本项目采用 AGPLv3 许可证开源。

## 贡献

欢迎提交 Issue 和 Pull Request！

---

**汐源邮箱 V3.5.2 "Pearl"**

*珍珠之光，连接无限*
