# XiYuan Mailbox v3.1.0 "Ocean"

> 汐源邮箱 - 潮汐之源，连接无限

```
     🌙
      \
       \  🌊 汐
        \     /
    ─────\───/─────
         月影
       海潮之源
```

## 状态

**✅ 正式发布 - v3.1.0 "Ocean" "Moonlight"

### 测试状态

- 单元测试: 421+ 通过 (100%))
- 集成测试: 开发中
- 兼容性测试: 开发中

## 简介

XiYuan Mailbox (汐源邮箱) 是一款面向追求品质生活的用户设计的原生桌面邮件系统。

### 核心特性

- 🌙 **月夜设计** - 独特的月光与海洋主题
- 🔒 **端到端加密** - OpenPGP + E2EE 保护隐私
- 🌊 **潮汐动画** - 流畅自然的交互体验
- 🌐 **跨平台** - Linux / Windows / macOS
- 📦 **模块化架构** - 易于扩展和维护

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
├── src/xiyan/       # 核心代码
│   ├── core/        # 基础模块 (Config, Log, Event, Utils)
│   ├── protocol/    # 协议层 (IMAP, SMTP, POP3)
│   ├── service/     # 业务服务
│   ├── storage/     # 存储层
│   ├── crypto/      # 加密层
│   └── ui/          # 界面层
├── ext/             # C/C++ 扩展
├── assets/          # 静态资源
├── config/          # 配置文件
├── docs/            # 文档
├── tests/           # 测试
├── tools/           # 开发工具
└── plugins/         # 插件
```

## 快速开始

### 依赖

- Lua 5.4+ (推荐 5.5)
- OpenSSL (用于 TLS 和加密)
- SQLite3 (用于数据存储)

### 构建

```bash
# 克隆项目
git clone https://github.com/xiyuan/xiyuan-mailbox.git
cd xiyuan-mailbox

# 初始化子模块
git submodule update --init

# 构建 C 扩展
make -C ext

# 运行测试
lua tests/unit/run.lua
```

### 安装

```bash
# 系统安装
sudo make install

# 或者仅安装 Lua 部分
make install-lua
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

### 发送邮件

```lua
local Mail = xiyan.service.Mail.new()
local Editor = xiyan.ui.Editor.new()

-- 创建邮件
local email = Editor:create({
    to = "recipient@example.com",
    subject = "测试邮件",
    body = "这是一封测试邮件",
})

-- 发送
Account:send_message(email)
```

### 邮件过滤

```lua
local Filter = xiyan.service.Filter.new()

-- 创建规则
local rule = Filter:create_rule({
    name = "商务邮件",
    conditions = {
        { field = "from", op = "contains", value = "@company.com" },
    },
    actions = {
        { type = "move", folder = "Work" },
        { type = "mark_starred" },
    },
})

-- 应用过滤
Filter:process(message)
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

## 命名规范

| 类型 | 规范 | 示例 |
|------|------|------|
| Lua 模块 | XiYuan 前缀 | `XiYuanConfig.lua` |
| C 模块 | xiyuan_ 前缀 | `xiyuan_json.c` |
| 方法 | snake_case | `load_config()` |
| 常量 | 全大写 | `MAX_RETRY` |
| 测试 | Test_ 前缀 | `Test_XiYuanConfig.lua` |

## 设计理念

> 汐 - 如潮汐般流畅的交互
> 源 - 如源头般纯净的安全

## 许可证

本项目采用 AGPLv3 许可证开源。

## 贡献

欢迎提交 Issue 和 Pull Request！

---

**汐源邮箱 v3.0**

*潮汐之源，连接无限*
