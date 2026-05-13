# XiYuan Mailbox V3.4.0 "Coral"

> 汐源邮箱 - 珊瑚之韧，连接无限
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

**正式发布 - V3.4.0 "Coral" 珊瑚**

### 测试状态

- Rust 测试: 64 通过
- Flutter 测试: 26 通过
- Lua 测试: 37 文件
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
| 宿主机 | Rust (异步运行时 Tokio) |
| 逻辑层 | Lua 5.5 (内嵌 mlua) |
| GUI | Flutter (flutter_rust_bridge) |
| TUI | Lua 终端界面 |
| CLI | Lua 命令行界面 |
| 数据库 | SQLite (rusqlite, FTS5) |
| 加密 | rustls/ring (TLS 1.2/1.3), SHA2, HMAC |
| 协议 | IMAP4rev1, SMTP, POP3 |

## 目录结构

```
XiYuanMailbox/
├── rust/                  # Rust 宿主机运行时 (28 个 .rs 文件)
│   ├── Cargo.toml         # Rust 项目配置
│   ├── rust-toolchain.toml # 工具链锁定 1.85
│   └── src/
│       ├── main.rs        # 主入口 (二进制)
│       ├── lib.rs         # 库入口 (cdylib + lib)
│       ├── lua_host.rs    # Lua VM 宿主管理
│       ├── database.rs    # SQLite 数据库层
│       ├── tls.rs         # TLS 安全传输
│       ├── socket.rs      # 网络 socket
│       ├── event_bus.rs   # 事件总线
│       ├── vault.rs       # 加密保险库
│       ├── bayes.rs       # 贝叶斯垃圾过滤
│       ├── watchdog.rs    # 健康监控
│       └── ...            # 共 28 个模块
├── src/xiyan/             # Lua 逻辑层 (140 个文件, ~62,000 行)
│   ├── cache/             # 缓存管理
│   ├── core/              # 基础模块 (Config, Log, EventBus, Utils)
│   ├── crypto/            # 加密层 (PGP, TLS, OAuth, E2EE)
│   ├── i18n/              # 国际化
│   ├── io/                # 导入导出 (Mbox, EML)
│   ├── market/            # 插件市场
│   ├── offline/           # 离线队列
│   ├── optimize/          # 性能优化
│   ├── org/               # 组织管理 (规则、标签、智能文件夹)
│   ├── platform/          # 跨平台支持 (Windows/macOS/Linux/Android)
│   ├── plugin/            # 插件系统 + API
│   ├── protocol/          # 协议层 (IMAP, SMTP, POP3, MIME)
│   ├── qa/                # 测试框架 + 覆盖率
│   ├── search/            # 搜索引擎 (FTS5)
│   ├── service/           # 业务服务 (Account, Mail, Sync, etc.)
│   ├── spell/             # 拼写检查
│   ├── storage/           # 存储层 (DB, Index, Maildir)
│   ├── template/          # 模板引擎
│   ├── test/              # 测试框架核心
│   ├── tools/             # 开发工具
│   └── ui/                # 界面层 (GUI, TUI, CLI, Theme, Notify)
├── flutter/               # Flutter UI (Dart, Android/iOS/Desktop)
├── tests/                 # 测试 (37 个文件, 1274 测试用例)
├── themes/                # 界面主题 (7 套)
├── config/                # 配置文件
├── scripts/               # 开发脚本
├── docs/                  # 文档
├── assets/                # 静态资源
├── benchmarks/            # 性能基准
├── locale/                # 语言文件 (zh_CN, en_US)
└── plugins/               # 插件目录
```

## 快速开始

### 依赖

- **Rust** 1.85+ (安装: [rustup.rs](https://rustup.rs))
- **Flutter** 3.x+ (GUI 模式, 可选)
- Lua 5.5 由 mlua 静态内嵌，无需单独安装

### 构建

```bash
# 克隆项目
git clone https://github.com/Microbiosis/XiYuanMailbox.git
cd XiYuanMailbox

# 构建 Rust 宿主机 (内嵌 Lua 5.5 + 全部 Lua 源码)
cargo build --release
# 或: cd rust && cargo build --release

# 运行测试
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
# 需要 Rust 1.85+ (MSVC 工具链) 和 Flutter SDK
cargo build --release
```

## 使用示例

### 基础使用

```lua
-- 加载 xiyan 库
local xiyan = require("xiyan")

-- 创建主应用
local app = xiyan.create_app("gui")

-- 配置账户
local Account = xiyan.service.Account.new({
    email = "user@example.com",
    imap_host = "imap.example.com",
    smtp_host = "smtp.example.com",
})

-- 连接服务器
Account:connect()

-- 获取邮件
local messages = Account:list_messages("INBOX")
for _, msg in ipairs(messages) do
    print(msg.subject)
end
```

### 批量操作

```lua
local BatchOp = xiyan.batch.BatchOp.new({
    max_concurrent = 10,
})

-- 批量标记为已读
local mail_ids = {"mail1", "mail2", "mail3"}
BatchOp:add_batch("mark_read", mail_ids, function(id)
    return Mail:set_read(id)
end)

-- 执行
BatchOp:execute()
```

### 离线操作

```lua
local Offline = xiyan.offline.OfflineQueue.new({
    auto_sync = true,
})

-- 离线添加操作
Offline:add_operation({
    type = "send",
    data = email,
})

-- 网络恢复后自动同步
```

### 数据导入导出

```lua
local Importer = xiyan.io.Importer.new()
local Exporter = xiyan.io.Exporter.new()

-- 导入 EML 文件
local result = Importer:import("path/to/mail.eml")

-- 导出为 JSON
local exported = Exporter:export(mails, "json")
```

### 端到端加密

```lua
local E2EE = xiyan.crypto.E2EE.new()
local PGP = xiyan.crypto.PGP.new()

-- 生成密钥
local key = PGP:generate_key({
    name = "User Name",
    email = "user@example.com",
    passphrase = "secret",
})

-- 加密邮件
local encrypted = E2EE:encrypt(message, {
    recipients = { "recipient@example.com" },
})
```

## API 文档

| 模块 | 路径 | 说明 |
|------|------|------|
| 核心 | `xiyan.core.*` | Config, Log, EventBus, Utils, Strings, Paths, Error, GC |
| 协议 | `xiyan.protocol.*` | IMAP, SMTP, POP3, MIME, OAuth2 |
| 存储 | `xiyan.storage.*` | DB, Index, Maildir |
| 加密 | `xiyan.crypto.*` | TLS, Base64, PGP, E2EE, KeyManager |
| 服务 | `xiyan.service.*` | Account, Mail, Sync, Search, Filter, Thread, Contact, Batch, Scheduler |
| UI | `xiyan.ui.*` | GUI, TUI, CLI, Theme, Editor, Notify |
| 搜索 | `xiyan.search.*` | SearchEngine, SearchIndex, SearchParser |
| 缓存 | `xiyan.cache.*` | XiYuanCache |
| 插件 | `xiyan.plugin.*` | PluginManager, PluginSandbox, Plugin API |
| 市场 | `xiyan.market.*` | PluginMarket, PluginRegistry, PluginStore |
| 导入导出 | `xiyan.io.*` | Importer, Exporter, EMLParser, MboxParser |
| 优化 | `xiyan.optimize.*` | CacheOptimizer, ConnectionPool, BatchOptimizer |
| 组织 | `xiyan.org.*` | Rule, RuleEngine, SmartFolder, Tag |
| 模板 | `xiyan.template.*` | TemplateEngine, TemplateRenderer, Helpers |
| 拼写 | `xiyan.spell.*` | SpellChecker, Dictionary |
| 工具 | `xiyan.tools.*` | Analyzer, Quota, CleanupWizard, CryptoUtils |
| 离线 | `xiyan.offline.*` | XiYuanOffline |
| 测试 | `xiyan.qa.*` | TestRunner, Coverage |
| 国际化 | `xiyan.i18n.*` | I18n, Locale |
| 跨平台 | `xiyan.platform.*` | Platform, Windows, macOS, Linux, Android |

## 相关文档

| 文档 | 说明 |
|------|------|
| [CONTEXT.md](./CONTEXT.md) | 领域术语表 |
| [docs/adr/](./docs/adr/) | 架构决策记录 |
| [CHANGELOG.md](./CHANGELOG.md) | 完整变更日志 |
| [RELEASE_NOTES.md](./RELEASE_NOTES.md) | 发布说明 |
| [docs/API.md](./docs/API.md) | API 接口文档 |
| [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) | 系统架构 |
| [docs/PROTOCOL_DESIGN.md](./docs/PROTOCOL_DESIGN.md) | 协议设计文档 |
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

## 许可证

本项目采用 AGPLv3 许可证开源。

## 贡献

欢迎提交 Issue 和 Pull Request！

---

**汐源邮箱 V3.4.0 "Coral"**

*珊瑚之韧，连接无限*
