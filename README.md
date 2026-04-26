<p align="center">
  <a href="https://www.lua.org/" target="_blank">
    <img src="xiyuan-mailbox/docs/images/lua-logo.gif" alt="Lua Logo" width="120">
  </a>
</p>

<h1 align="center">汐源邮箱 / XiYuan Mailbox</h1>

<p align="center">
  <strong>Lua 5.5 实现的跨平台邮件客户端</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Lua-5.5-blue.svg" alt="Lua">
  <img src="https://img.shields.io/badge/License-MIT-green.svg" alt="License">
  <img src="https://img.shields.io/badge/Version-1.0-brightgreen.svg" alt="Version">
</p>

---

## 简介 / Introduction

汐源邮箱是一个生产就绪的邮件客户端，采用 **Lua 5.5** 实现，支持 SMTP/IMAP/POP3 协议，提供完整的邮件收发、安全认证、存储管理功能。

XiYuan Mailbox is a production-ready email client implemented in **Lua 5.5**, supporting SMTP/IMAP/POP3 protocols with complete email sending/receiving, security authentication, and storage management.

## 特性 / Features

| 类别 | 功能 |
|------|------|
| **协议支持** | SMTP / IMAP / POP3 |
| **安全认证** | DKIM / SPF / DMARC / OAuth 2.0 |
| **加密存储** | AES-256 加密 / 密钥轮换 / Maildir 格式 |
| **协议扩展** | MIME 解析 / 附件处理 / HTML 渲染 |
| **UI 系统** | TUI 控制台 / Web 平台 |
| **插件系统** | 自动回复 / 日历管理 / 通讯录 |

## 项目结构 / Project Structure

```
汐源邮箱/
├── src/xiyuan/
│   ├── core/           # 核心协议模块（95个Lua文件）
│   ├── lib/            # 库模块
│   │   ├── auth/       # 认证：DKIM/SPF/DMARC/OAuth2
│   │   ├── protocol/   # 协议：MIME/附件/HTML
│   │   ├── storage/    # 存储：Maildir/连接池/多租户
│   │   ├── security/   # 安全：加密/密码
│   │   └── utils/      # 工具：日志/i18n/跨平台
│   ├── ui/             # 用户界面
│   └── plugins/        # 插件系统
├── tests/              # 测试套件
├── bin/                # CLI 入口
│   └── xiyuan.lua      # 命令行工具
├── lib/commands/       # 子命令模块
├── docs/               # 项目文档
├── LICENSE             # MIT 许可证
├── README.md
├── VERSION
└── CHANGELOG.md
```

## 安装 / Installation

### 1. 安装 Lua 5.5

**Windows:**
```bash
# 使用 Scoop
scoop install lua

# 或下载二进制包
# https://luabinaries.sourceforge.net/
```

**macOS:**
```bash
brew install lua
```

**Linux:**
```bash
# Ubuntu/Debian
sudo apt install lua5.5

# 或从源码编译
# 下载: https://www.lua.org/download.html
wget https://www.lua.org/ftp/lua-5.5.0.tar.gz
tar -xzf lua-5.5.0.tar.gz
cd lua-5.5.0
make linux test
sudo make install
```

**验证版本:**
```bash
lua -v
# Lua 5.5.0
```

### 2. 安装依赖库

**Windows (LuaRocks):**
```bash
luarocks install luasocket
luarocks install luasec
luarocks install luafilesystem
```

**macOS/Linux:**
```bash
luarocks install luasocket
luarocks install luasec
luarocks install luafilesystem
```

### 3. 快速启动

**CLI 命令行工具**

```bash
cd 汐源邮箱

# 启动 TUI 界面
lua bin/xiyuan.lua

# 或使用子命令
lua bin/xiyuan.lua --help
lua bin/xiyuan.lua install    # 安装依赖
lua bin/xiyuan.lua config     # 配置向导
lua bin/xiyuan.lua doctor     # 环境诊断
```

**完整命令列表**

```bash
# 账户管理
xiyuan account list          # 列出账户
xiyuan account add           # 添加账户
xiyuan account test          # 测试连接

# 邮件操作
xiyuan send --to user@mail.com --subject "Hello"   # 发送邮件
xiyuan list                  # 列出邮件
xiyuan read <id>             # 读取邮件
xiyuan search <keyword>      # 搜索邮件
xiyuan delete <id>           # 删除邮件

# 文件夹
xiyuan folder list           # 列出文件夹

# 系统
xiyuan install               # 安装依赖
xiyuan config                # 配置
xiyuan doctor                # 诊断
xiyuan version               # 版本

# Web 界面
xiyuan web --port 8080       # 启动 Web 界面
```

**首次使用**

直接运行 `lua bin/xiyuan.lua`，会自动引导初始化

## 快速开始 / Quick Start

```lua
local imap = require("xiyuan.core.imap")
local smtp = require("xiyuan.core.smtp")

-- 连接 IMAP 服务器
local client, err = imap.new({
    host = "imap.qq.com",
    port = 993,
    user = "your@qq.com",
    password = "your_password",
    ssl = true
})

if not client then
    print("连接失败:", err)
    return
end

-- 获取收件箱邮件列表
local mails = client:list("INBOX", "1:10")
for i, mail in ipairs(mails) do
    print(i, mail.subject, mail.from)
end
```

## 外部依赖 / Dependencies

### 必需依赖 / Required

| 库名称 | 许可证 | 用途 | 安装 |
|--------|--------|------|------|
| LuaSocket | MIT | 网络连接 (SMTP/IMAP/POP3) | `luarocks install luasocket` |
| LuaSec | MIT | SSL/TLS 加密连接 | `luarocks install luasec` |
| LuaFileSystem | MIT | 文件系统操作 | `luarocks install luafilesystem` |
| lua-openssl | MIT | AES加密/解密 | `luarocks install lua-openssl` |

### 可选依赖 / Optional

| 库名称 | 许可证 | 用途 | 安装 |
|--------|--------|------|------|
| lua-cjson | MIT | JSON编解码（推荐） | `luarocks install lua-cjson` |
| dkjson | MIT | JSON编解码（纯Lua备选） | `luarocks install dkjson` |
| iconv | MIT | 字符编码转换 | `luarocks install luajit-iconv` |

### 许可证兼容性

本项目采用 MIT 许可证，与所有依赖库完全兼容：
- ✅ 允许商业使用
- ✅ 允许修改和分发
- ✅ 无传染性要求

## 作者 / Author

Microbiosis
