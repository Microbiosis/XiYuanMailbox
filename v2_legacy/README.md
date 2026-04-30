# XiYuan Mailbox

<p align="center">
  <img src="assets/icons/logo.svg" width="128" height="128" alt="XiYuan Logo">
</p>

<p align="center">
  <strong>汐源邮箱 - 安全、现代、美观的邮件客户端</strong>
</p>

<p align="center">
  <a href="https://github.com/xiyuan/xiyuan-mailbox/blob/master/LICENSE">
    <img src="https://img.shields.io/badge/license-Apache--2.0-blue.svg" alt="License">
  </a>
  <a href="https://lua.org">
    <img src="https://img.shields.io/badge/lua-5.5-blue.svg" alt="Lua">
  </a>
  <a href="https://github.com/xiyuan/xiyuan-mailbox/releases">
    <img src="https://img.shields.io/github/v/release/xiyuan/xiyuan-mailbox" alt="Release">
  </a>
</p>

---

## 特性

- **跨平台**: Linux, macOS, Windows 原生支持
- **双界面**: 原生 GUI + 终端 TUI
- **安全**: 端到端加密，支持 PGP
- **协议**: IMAP, SMTP, POP3 完整支持
- **认证**: OAuth 2.0, 2FA 认证
- **隐私**: 本地数据存储，无云端依赖

## 截图

### 桌面界面

```
┌─────────────────────────────────────────────────────────┐
│  ≡  汐源邮箱                              🔍 搜索  ⚙️   │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  📥 收件箱 (128)     │  发件人            主题    时间  │
│  📤 已发送           ├────────────────────────────────── │
│  📝 草稿箱           │  ⭐ 发件人1  重要邮件标题...  10:30│
│  🗑️ 垃圾邮件        │  发件人2  另一封邮件...      昨天  │
│  📂 归档            │  ⭐ 发件人3  会议邀请...      周一  │
│                      │                                 │
│  ─────────────────   │                                 │
│  📁 工作             │                                 │
│  📁 个人             │                                 │
│  📁 订阅             │                                 │
│                                                         │
├─────────────────────────────────────────────────────────┤
│  ✓ 已选择 1/128    │  同步完成    │  2024-01-15 14:30  │
└─────────────────────────────────────────────────────────┘
```

### 终端界面

```
╔═══════════════════════════════════════════════════════╗
║  XiYuan Mailbox v2.0.1-alpha  Terminal Interface             ║
╠═══════════════════════════════════════════════════════╣
║  [INBOX: 128]  [SENT: 45]  [DRAFTS: 3]                 ║
╠═══════════════════════════════════════════════════════╣
║  > ★ 发件人: 重要邮件主题                    10:30    ║
║  □ 发件人2: 另一封邮件                      昨天     ║
║  > ★ 发件人3: 会议邀请                      周一     ║
╠═══════════════════════════════════════════════════════╣
║  [N]新建  [R]回复  [A]回复全部  [F]转发  [D]删除      ║
╚═══════════════════════════════════════════════════════╝
```

## 安装

### Linux

```bash
# 使用安装脚本
curl -fsSL https://raw.githubusercontent.com/xiyuan/xiyuan-mailbox/main/scripts/setup.sh | bash

# 或手动安装
git clone https://github.com/xiyuan/xiyuan-mailbox.git
cd xiyuan-mailbox
./scripts/setup.sh
```

### macOS

```bash
brew install xiyuan-mailbox
```

### Windows

```powershell
# 使用 winget
winget install XiYuan.Mailbox
```

## 使用

### 命令行启动

```bash
# 启动 GUI 界面
xiyuan

# 启动 TUI 界面
xiyuan --tui

# 指定配置文件
xiyuan --config ~/.config/xiyuan/config.toml
```

### 配置账户

```bash
# 添加账户
xiyuan account add

# 列出账户
xiyuan account list

# 删除账户
xiyuan account remove <account_id>
```

## 开发

### 环境要求

- Lua 5.5+
- OpenSSL
- CMake (用于编译 C 扩展)

### 构建

```bash
# 克隆仓库
git clone https://github.com/xiyuan/xiyuan-mailbox.git
cd xiyuan-mailbox

# 安装依赖
./scripts/setup.sh

# 编译 C 扩展
./scripts/build_ext.sh

# 运行测试
./scripts/test.sh

# 启动开发版本
lua src/init.lua
```

### 项目结构

```
xiyuan-mailbox/
├── src/                    # 源代码
│   ├── xiyuan/           # 核心引擎
│   ├── protocol/         # 协议实现 (IMAP/SMTP/POP3)
│   ├── service/          # 业务服务
│   ├── ui/               # 用户界面
│   │   ├── tui/         # 终端界面
│   │   └── widget/       # UI 组件
│   └── desktop/          # 桌面应用
├── ext/                   # C 扩展
├── config/               # 配置文件
├── scripts/              # 构建脚本
├── tests/                # 测试
└── docs/                 # 文档
```

## 配置

配置文件位于 `~/.xiyuan/config.toml` 或通过 `--config` 指定。

```toml
[app]
name = "XiYuan Mailbox"
version = "2.0.1-alpha"

[ui]
theme = "proton"  # proton, light, dark
font = "Inter"
font_size = 14

[account]
default = "gmail"

[account.gmail]
type = "imap"
imap_host = "imap.gmail.com"
imap_port = 993
smtp_host = "smtp.gmail.com"
smtp_port = 465
oauth2 = true
```

## 贡献

欢迎提交 Issue 和 Pull Request！

1. Fork 本仓库
2. 创建特性分支 (`git checkout -b feature/amazing-feature`)
3. 提交更改 (`git commit -m 'Add amazing feature'`)
4. 推送到分支 (`git push origin feature/amazing-feature`)
5. 创建 Pull Request

## 许可证

本项目基于 [Apache-2.0](./LICENSE) 许可证开源。

## 致谢

- [Lua](https://lua.org) - 编程语言
- [LuaSec](https://github.com/brunoos/luasec) - SSL/TLS 支持
- [LuaSocket](https://github.com/lunarmodules/luasocket) - 网络支持
- [Proton Mail](https://protonmail.com) - 设计灵感

---

<p align="center">
  Made with ❤️ by XiYuan Team
</p>
