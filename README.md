# 汐源邮箱 (XiYuan Mailbox)

**一个现代、简洁的 Lua 命令行邮件客户端**

[![Lua 5.5+](https://img.shields.io/badge/Lua-5.5-blue.svg)](https://www.lua.org/)
[![Version](https://img.shields.io/badge/Version-1.0.0-green.svg)]()
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## 项目概述

汐源邮箱是一个用 Lua 实现的命令行邮件客户端，支持 IMAP/POP3/SMTP 协议，提供账户管理、邮件收发、搜索、文件夹管理等功能。设计灵感来源于 ProtonMail 的简洁与现代风格。

---

## 功能特性

### 核心功能

| 功能 | 说明 |
|------|------|
| **协议支持** | IMAP / POP3 / SMTP 全协议支持 |
| **账户管理** | 多账户切换、配置加密存储 |
| **邮件操作** | 收发、阅读、回复、转发、删除 |
| **搜索功能** | 全文搜索、过滤器、标签 |
| **文件夹管理** | 自定义文件夹、邮件归档 |
| **加密支持** | 端到端加密邮件、敏感信息加密存储 |

### 跨平台方案

- **LuaFileSystem** - 文件系统操作
- **LuaLanes** - 多线程并发
- **协程** - 轻量级异步任务

### GUI 界面

- 深色/浅色主题切换
- 侧边栏导航（收件箱/草稿/已发送/星标/归档）
- 邮件列表 + 详情布局
- 加密邮件解锁视图

---

## 技术栈

| 组件 | 技术 |
|------|------|
| 语言 | Lua 5.5+ |
| 文件系统 | LuaFileSystem (lfs) |
| 多线程 | LuaLanes |
| 配置格式 | YAML |
| 加密 | AES-256-GCM |

---

## 目录结构

```
xiyuan/
├── bin/                        # CLI 入口
│   └── xiyuan.lua              # 主入口脚本
├── config/                     # 配置目录
│   ├── config.yaml             # 明文配置
│   ├── secrets.enc             # 加密配置
│   └── loader.lua              # 配置加载器
├── src/                        # 源码目录
│   ├── main.lua               # 主入口
│   └── xiyuan/                # 核心模块
│       ├── core/              # 核心功能
│       │   ├── imap/          # IMAP 协议
│       │   ├── smtp/          # SMTP 协议
│       │   ├── pop3/          # POP3 协议
│       │   ├── config/        # 配置模块
│       │   ├── mail_tracker/  # 邮件追踪
│       │   ├── large_attachment/ # 大附件
│       │   └── dashboard/     # 仪表盘
│       ├── gui/               # GUI 前端
│       │   ├── init.lua       # 模块入口
│       │   ├── app.lua        # 主应用窗口
│       │   ├── themes/        # 主题系统
│       │   └── widgets/       # UI 组件
│       ├── platform/          # 跨平台方案
│       │   └── _M/           # 统一跨平台 API
│       └── ...
├── lib/                        # 公共库
│   ├── commands/              # CLI 命令
│   └── utils/                 # 工具函数
├── scripts/                   # 脚本
│   └── encrypt_config.sh      # 配置加密工具
├── data/                      # 数据目录
│   ├── bounce/               # 退信
│   ├── delivery/              # 投递
│   ├── drafts/                # 草稿
│   └── ...
└── tests/                      # 测试
```

---

## 快速开始

### 环境要求

- Lua 5.3+ 或 LuaJIT
- LuaFileSystem (lfs)
- LuaSocket (可选，SMTP 支持)
- OpenSSL (加密支持)

### 安装依赖

```bash
# 使用内置命令安装依赖
lua bin/xiyuan.lua install

# 或手动安装
luarocks install luafilesystem
luarocks install lanes
luarocks install yaml
```

### 配置账户

```bash
# 交互式配置
lua bin/xiyuan.lua account add

# 编辑配置文件
vim config/config.yaml
```

### 基本使用

```bash
# 查看帮助
lua bin/xiyuan.lua help

# 列出邮件
lua bin/xiyuan.lua list

# 阅读邮件
lua bin/xiyuan.lua read <mail_id>

# 发送邮件
lua bin/xiyuan.lua send --to recipient@example.com --subject "Hello"

# 搜索邮件
lua bin/xiyuan.lua search "keyword"

# 诊断检查
lua bin/xiyuan.lua doctor

# 启动 GUI
lua bin/xiyuan.lua gui
```

---

## 命令列表

| 命令 | 说明 |
|------|------|
| `account` | 账户管理（添加/删除/切换） |
| `send` | 发送邮件 |
| `list` | 列出邮件 |
| `read` | 阅读邮件 |
| `search` | 搜索邮件 |
| `delete` | 删除邮件 |
| `folder` | 文件夹管理 |
| `config` | 配置管理 |
| `doctor` | 诊断检查 |
| `install` | 安装依赖 |
| `start` | 启动服务 |
| `gui` | 启动 GUI 界面 |

---

## GUI 使用

```lua
local gui = require("xiyuan.gui")

-- 加载演示数据
gui.load_demo_data()

-- 渲染 HTML
local html = gui.render()

-- 切换主题
gui.toggle_theme()

-- 获取当前主题
local theme = gui.get_theme()
```

---

## 配置说明

### 配置优先级

```
环境变量 > 加密配置 > 明文配置 > 默认值
```

### 敏感信息

密码、API 密钥等敏感信息建议使用加密配置：

```bash
# 加密配置
./scripts/encrypt_config.sh

# 解密配置
./scripts/encrypt_config.sh --decrypt
```

---

## 代码质量

项目使用 luacheck 进行静态代码检查：

```bash
# 安装 luacheck
luarocks install luacheck

# 检查代码
luacheck src/
```

**当前状态**: 0 warnings / 0 errors

---

## 开发指南

### 模块结构

- `src/xiyuan/` - 核心业务逻辑
- `lib/` - 公共库和工具
- `bin/` - CLI 入口

### 添加新命令

1. 在 `lib/commands/` 创建命令文件
2. 注册命令到 `bin/xiyuan.lua`
3. 添加帮助文档

### 代码规范

- 遵循 Lua 5.3+ 标准
- 使用 snake_case 命名
- 添加类型注解（注释）
- 通过 luacheck 检查

---

## 许可证

MIT License - 详见 [LICENSE](LICENSE) 文件

---

## 致谢

- [Lua](https://www.lua.org/) - 轻量高效的脚本语言
- [LuaFileSystem](https://github.com/lunarmodules/luafilesystem) - 文件系统扩展
- [LuaLanes](https://lualanes.github.io/lanes/) - 多线程支持
- [ProtonMail](https://proton.me/mail) - 界面设计灵感
