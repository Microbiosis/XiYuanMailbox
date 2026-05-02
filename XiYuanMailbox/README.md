# XiYuan Mailbox v3.3.0 "Tide"

> 汐源邮箱 - 潮汐之源，连接无限
> **平台**: Linux | macOS | Windows 10/11 | **语言**: Lua 5.5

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

**正式发布 - v3.3.0 "Tide" 潮汐**

### 测试状态

- 单元测试: 1469 通过 (100%)
- 集成测试: ✅ 完成
- 兼容性测试: ✅ 完成 (Lua 5.1 - 5.4)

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
| 核心语言 | Lua 5.5 |
| 扩展语言 | C/C++ |
| GUI | 原生控件 (GTK/Qt/Cocoa) |
| TUI | LPeg + CDK |
| 数据库 | SQLite |
| 加密 | OpenSSL, Sodium |
| 协议 | IMAP4, SMTP, POP3 |

## 目录结构

```
XiYuanMailbox/
├── src/xiyan/           # 核心代码 (127 个文件, 69,734 行)
│   ├── cache/           # 缓存管理
│   ├── core/            # 基础模块 (Config, Log, Event, Utils)
│   ├── crypto/          # 加密层 (PGP, TLS, OAuth, E2EE)
│   ├── i18n/            # 国际化
│   ├── io/              # 导入导出 (Mbox, EML)
│   ├── market/          # 插件市场
│   ├── offline/         # 离线队列
│   ├── optimize/        # 性能优化
│   ├── org/             # 组织管理 (规则、联系人)
│   ├── platform/       # 跨平台支持
│   ├── plugin/          # 插件系统
│   ├── protocol/        # 协议层 (IMAP, SMTP, POP3)
│   ├── qa/              # 测试框架
│   ├── search/          # 搜索引擎
│   ├── service/         # 业务服务 (Sync, Queue, Mail)
│   ├── spell/           # 拼写检查
│   ├── storage/         # 存储层 (DB, Index, Maildir)
│   ├── template/        # 模板引擎
│   ├── test/            # 测试框架
│   ├── theme/           # 主题管理
│   ├── tools/           # 开发工具
│   └── ui/              # 界面层 (GUI, TUI, CLI, Editor)
├── assets/              # 静态资源
├── config/              # 配置文件
├── docs/                # 文档
├── tests/               # 测试 (30 个文件, 1469 测试用例)
├── tools/               # 开发工具
├── plugins/             # 插件
└── locales/             # 语言文件
```

## 快速开始

### 依赖

- Lua 5.4+ (推荐 5.5)
- OpenSSL (用于 TLS 和加密)
- SQLite3 (用于数据存储)

### 安装

```bash
# 使用 luarocks 安装
luarocks install xiyuan-mailbox

# 或手动安装
git clone <repository>
cd xiyuan-mailbox
make install
```

### Windows 安装

详见 [Windows 使用指南](docs/WINDOWS.md)

快速启动：
```batch
# 设置路径
set LUA_PATH=src\?.lua;src\?\init.lua;;

# 启动 TUI
lua src\xiyan\init.lua --ui=tui
```

---

### 构建

```bash
# 克隆项目
git clone <repository>
cd xiyuan-mailbox

# 初始化子模块
git submodule update --init

# 构建 C 扩展
make -C ext

# 运行测试
make test
```

### 运行

```bash
# GUI 模式
lua src/xiyan/init.lua --gui

# TUI 模式
lua src/xiyan/init.lua --tui

# CLI 模式
xicli list mailboxes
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
| 核心 | `xiyan.core.*` | Config, Log, Event, Utils, Strings, Paths |
| 协议 | `xiyan.protocol.*` | IMAP, SMTP, POP3, MIME, OAuth2 |
| 存储 | `xiyan.storage.*` | DB, Cache, Index, Maildir |
| 加密 | `xiyan.crypto.*` | TLS, Base64, PGP, E2EE, Key |
| 服务 | `xiyan.service.*` | Account, Mail, Sync, Search, Filter, Thread, Contact |
| UI | `xiyan.ui.*` | GUI, TUI, CLI, Theme, Editor, Notify |
| 批处理 | `xiyan.batch.*` | BatchOp, Scheduler, Queue (Phase 3) |
| 分析 | `xiyan.analyze.*` | Analyzer, Quota, CleanupWizard (Phase 4) |
| 缓存 | `xiyan.cache.*` | XiYuanCache, XiYuanSync, XiYuanOffline (Phase 5) |
| 插件 | `xiyan.plugin.*` | PluginManager, Store (Phase 6) |
| 导入导出 | `xiyan.io.*` | Importer, Exporter (Phase 7) |
| 优化 | `xiyan.optimize.*` | CacheOptimizer, ConnectionPool, BatchOptimizer (Phase 8) |
| 测试 | `xiyan.qa.*` | TestRunner, Coverage (Phase 9) |
| 国际化 | `xiyan.i18n.*` | I18n, Locale (Phase 11) |
| 跨平台 | `xiyan.platform.*` | Platform, Compat (Phase 12) |

## 相关文档

| 文档 | 说明 |
|------|------|
| [CHANGELOG.md](./CHANGELOG.md) | 完整变更日志 |
| [RELEASE_NOTES.md](./RELEASE_NOTES.md) | 发布说明 |
| [docs/API.md](./docs/API.md) | API 接口文档 |
| [docs/PROTOCOL_DESIGN.md](./docs/PROTOCOL_DESIGN.md) | 协议设计文档 |
| [docs/DEVELOPMENT_HISTORY.md](./docs/DEVELOPMENT_HISTORY.md) | 开发历史 |

## 命名规范

| 类型 | 规范 | 示例 |
|------|------|------|
| Lua 模块 | XiYuan 前缀 | `XiYuanConfig.lua` |
| C 模块 | xiyuan_ 前缀 | `xiyuan_json.c` |
| 方法 | snake_case | `load_config()` |
| 常量 | 全大写 | `MAX_RETRY` |
| 测试 | test_ 前缀 | `test_xiyan_config.lua` |

## 开发

### 运行测试

```bash
# 运行所有测试
make test

# 运行单元测试
make test-unit

# 运行集成测试
make test-integration

# 生成覆盖率报告
make coverage
```

### 代码规范

```bash
# 检查代码规范
make lint

# 格式化代码
make format
```

### 构建发布

```bash
# 创建发布包
make release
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

**汐源邮箱 v3.3.0 "Tide"**

*潮汐之源，连接无限*
