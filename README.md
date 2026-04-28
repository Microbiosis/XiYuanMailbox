# 汐源邮箱 (XiYuan Mailbox)

**一个现代、简洁的 Lua 命令行邮件客户端**

[![Lua 5.5+](https://img.shields.io/badge/Lua-5.5-blue.svg)](https://www.lua.org/)
[![Version](https://img.shields.io/badge/Version-1.0-green.svg)]()
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## 项目概述

汐源邮箱是一个用 Lua 实现的命令行邮件客户端，支持 IMAP/POP3/SMTP 协议，提供账户管理、邮件收发、搜索、文件夹管理等功能。设计灵感来源于 ProtonMail 的简洁与现代风格。

---

## 功能清单

### 一、界面与交互
- [x] 深浅主题切换
- [x] 全量键盘快捷键
- [x] 新邮件系统通知
- [x] CLI终端快捷命令
- [x] TUI终端界面
- [x] ProtonMail风格GUI网页端
- [x] CLI/TUI/GUI三端统一适配层

### 二、邮件操作
- [x] TLS/STARTTLS加密发信
- [x] HTML/纯文本邮件阅览切换
- [x] 附件上传下载
- [x] 多维度邮件检索
- [x] 邮件回复/转发
- [x] 自动+手动草稿保存
- [x] 邮件星标收藏
- [x] 已读未读状态切换
- [x] 主题会话分组
- [x] 合规批量发信
- [x] 邮件稍后定时提醒
- [x] 邮件批量移动/删除/标记

### 三、文件夹&分类体系
- [x] 全套邮箱目录管理
- [x] 自定义邮件过滤规则
- [x] SPF/DKIM/DMARC反垃圾
- [x] 联系人管理+发信自动补全
- [x] 自定义标签归类
- [x] VIP优先联系人
- [x] 邮件智能五分类：重要/社交/促销/新闻/论坛

### 四、账户管理
- [x] 多账号聚合管理
- [x] 统一收件箱聚合
- [x] 单账户快速切换
- [x] 独立账户参数配置
- [x] IMAP/POP3/Exchange自动适配
- [x] 自定义服务器手动配置

### 五、高级办公功能
- [x] 跨账户多条件高级搜索
- [x] 多场景自动回复
- [x] 自定义邮件签名
- [x] 超大附件中转站
- [x] 邮件联动日历同步
- [x] 全量联系人集成
- [x] 快递/账单/订单智能解析
- [x] 跨设备通知同步

### 六、数据安全&撤回
- [x] 一键手动+定时备份恢复
- [x] 全量/增量/差量备份
- [x] 备份压缩加密
- [x] 单封/批量邮件撤回
- [x] 撤回并替换重发
- [x] 附件断点续传
- [x] 兼容S3/OSS/OBS/COS自定义云存储

### 七、存储文件管控
- [x] 文件有效期自定义
- [x] 过期文件自动清理
- [x] 星标文件永久保留
- [x] 存储空间用量统计

### 八、登录风控
- [x] 密码错误防爆锁定
- [x] 递增式封禁机制
- [x] 异地登录告警
- [x] 新设备新环境检测
- [x] 敏感操作二次验证
- [x] 会话自动超时下线

### 九、病毒威胁防护
- [x] 邮件病毒全盘扫描
- [x] 附件安全检测
- [x] 恶意链接拦截识别
- [x] 启发式安全扫描
- [x] 威胁文件隔离区

### 十、底层加密安全
- [x] 五级密码强度校验
- [x] PBKDF2 100k迭代哈希
- [x] 敏感数据加密存储
- [x] AES-256-GCM配置加密
- [x] 安全随机密码生成
- [x] TOTP双重认证
- [x] 拦截追踪像素、隐匿IP隐私

### 十一、跨平台
- [x] Linux/macOS/Windows/BSD全适配

---

### 云存储配置（用户自定义后端）

支持用户自定义云存储后端，提供统一的云存储接口：

| 提供商 | 说明 |
|--------|------|
| AWS S3 | AWS S3、MinIO、Backblaze B2 等兼容 S3 的对象存储 |
| 阿里云 OSS | 阿里云对象存储服务 |
| 华为云 OBS | 华为云对象存储服务 |
| 腾讯云 COS | 腾讯云对象存储服务 |
| 自定义 API | 使用自定义 HTTP API 作为存储后端 |

**配置示例：**

```lua
local transfer = require("xiyuan.lib.transfer")
local backup = require("xiyuan.lib.backup")

-- 配置 AWS S3
transfer.configure_cloud({
    provider = "s3",
    enabled = true,
    region = "us-west-2",
    bucket = "my-bucket",
    access_key = "AKIA...",
    secret_key = "..."
})

-- 配置阿里云 OSS
transfer.configure_cloud({
    provider = "oss",
    enabled = true,
    endpoint = "https://oss-cn-hangzhou.aliyuncs.com",
    bucket = "my-bucket",
    access_key = "...",
    secret_key = "..."
})

-- 配置自定义 API
transfer.configure_cloud({
    provider = "custom",
    enabled = true,
    base_url = "https://api.example.com/storage",
    headers = {Authorization = "Bearer ..."}
})
```

**获取支持的提供商列表：**

```lua
local transfer = require("xiyuan.lib.transfer")
local providers = transfer.get_cloud_providers()

for _, p in ipairs(providers) do
    print(p.id, p.name, p.description)
end
```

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

## 安全功能 / Security Features

### 密码安全

```lua
local password = require("xiyuan.lib.security.password")

-- 检查密码强度
local strength, name, tips = password.check_strength("MyP@ssw0rd!")
print(name)  -- "Strong / 强"

-- 生成安全密码
local pw = password.generate(16, {special = true})
-- 输出: xK9$mP2#qL7@nR4%

-- 生成助记词密码
local phrase = password.generate_passphrase(4)
-- 输出: swift-dragon42kind-thunder78

-- 安全哈希 (PBKDF2)
local hash = password.hash("my_password")
local ok = password.verify("my_password", hash)
```

### 加密存储

```lua
local secure = require("xiyuan.lib.security.config")

-- 安全加载配置
local config = secure.load("config.yaml", master_key)

-- 安全保存配置
secure.save(config, "config.yaml", master_key)

-- 环境变量支持
-- XIYUAN_EMAIL=user@example.com
-- XIYUAN_MASTER_KEY=secret_key
```

---

## 目录结构

```
xiyuan/
├── bin/                        # CLI 入口
│   └── xiyuan.lua              # 主入口脚本
├── config/                     # 配置目录
│   ├── config.yaml             # 配置文件
│   └── loader.lua              # 配置加载器
├── src/                        # 源码目录
│   ├── main.lua               # 主入口
│   └── xiyuan/                # 核心模块
│       ├── core/              # 核心功能
│       │   ├── pop3/         # POP3 协议
│       │   ├── config/        # 配置模块
│       │   ├── error/         # 错误处理
│       │   └── logger/        # 日志模块
│       ├── gui/               # GUI 前端
│       │   ├── init.lua       # 模块入口
│       │   ├── app.lua        # 主应用窗口
│       │   ├── themes/        # 主题系统
│       │   └── widgets/       # UI 组件
│       ├── cli/               # 命令行工具
│       │   ├── init.lua       # CLI 核心
│       │   ├── commands.lua    # 快捷命令
│       │   ├── shortcuts.lua   # 键盘快捷键
│       │   ├── notify.lua      # 通知系统
│       │   └── tui.lua        # TUI 组件
│       ├── lib/               # 公共库
│       │   ├── net/          # 网络协议 (IMAP/SMTP)
│       │   ├── crypto/        # 加密模块
│       │   ├── security/      # 安全模块
│       │   ├── auth/          # 认证模块
│       │   ├── storage/       # 存储模块
│       │   └── utils/        # 工具函数
│       ├── platform/          # 跨平台方案
│       │   ├── _M/           # 统一跨平台 API
│       │   ├── runtime/       # 运行时封装
│       │   └── utils/        # 平台工具
│       ├── web/              # Web 界面
│       ├── api.lua           # 简洁 API
│       ├── platform.lua      # 跨平台兼容层
│       └── version.lua       # 版本信息
├── lib/                       # CLI 命令库
│   └── commands/             # CLI 命令
├── data/                     # 数据目录
│   ├── bounce/              # 退信
│   ├── delivery/            # 投递
│   └── drafts/              # 草稿
└── tests/                   # 测试
```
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

### 完整命令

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

### 快捷命令

| 命令 | 说明 |
|------|------|
| `ls [folder] [n]` | 列出 n 封邮件（默认 INBOX, 10封） |
| `cat <id>` | 查看邮件内容 |
| `search <keyword>` | 搜索邮件 |
| `folders` | 显示所有文件夹 |
| `who` | 显示当前账户 |
| `status` | 系统状态 |
| `shell` | 交互式命令行 |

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

### 交互模式

```bash
# 启动交互模式
lua bin/xiyuan.lua shell

# 在交互模式中
xiyuan> ls                    # 列出邮件
xiyuan> cat 1                 # 读取第1封邮件
xiyuan> search meeting         # 搜索会议邮件
xiyuan> folders               # 查看文件夹
xiyuan> status                # 系统状态
xiyuan> help                  # 帮助
xiyuan> exit                  # 退出
```

---

## CLI 工具

```lua
local cli = require("xiyuan.cli")

-- 输出函数
cli.success("操作成功")
cli.error("错误信息")
cli.warning("警告")
cli.info("提示")
cli.step("步骤")

-- 表格输出
local data = {{"INBOX", "15"}, {"Sent", "42"}}
cli.table(data, {"Folder", "Count"})

-- 柱状图
local stats = {{label = "邮件", value = 42}, {label = "附件", value = 15}}
cli.bar(stats, 20)

-- 键值对
cli.kv({Name = "XiYuan", Version = "1.0"})

-- 交互式输入
local name = cli.input("名称", "默认")
local pass = cli.password("密码")
local ok = cli.confirm("确认?")
local idx, item = cli.select("选择", {"A", "B", "C"})
```

---

## 简洁 API

使用统一的简洁 API，一行代码完成邮件操作：

```lua
local xi = require("xiyuan.api")

-- 初始化
xi.init({host = "imap.example.com", user = "me@example.com", pass = "***"})

-- 邮件操作
xi.list()                    -- 列出邮件
xi.read(1)                   -- 读取第1封
xi.search("meeting")         -- 搜索
xi.send_to("friend@ex.com", "Hi", "Hello!")  -- 发送

-- 文件夹操作
xi.folders()                 -- 所有文件夹
xi.create_folder("Work")     -- 创建文件夹

-- 账户
xi.whoami()                  -- 当前账户
xi.accounts()                -- 所有账户

-- 工具
xi.version()                 -- 版本
xi.ok()                      -- 健康检查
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
