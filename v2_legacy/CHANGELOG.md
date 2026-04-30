# Changelog

所有重要的项目变更都将记录在此文件中。

格式基于 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.0.0/)，
本项目遵循 [Semantic Versioning](https://semver.org/lang/zh-CN/)。

## [2.0.1-alpha] - 2024-XX-XX

> **Alpha 版本** - C 扩展编译成功，测试框架完成

### 新增

- 完整的 C 扩展实现（socket/tls/json/regex/thread/dns/fs）
- 单元测试框架和测试用例
- 集成测试框架和测试用例
- C 扩展编译脚本和 Makefile

### 修复

- C 扩展编译问题修复（Windows API 兼容、平台检测）
- 目录结构重组完成

### 测试

- 核心模块单元测试（14 个测试用例）
- C 扩展单元测试（11 个测试用例）
- 集成测试（8 个测试用例）

### 构建

- 7 个 C 扩展模块成功编译
  - xiyuan_socket.so - 网络 Socket
  - xiyuan_tls.so - TLS/SSL 加密
  - xiyuan_json.so - JSON 编解码
  - xiyuan_regex.so - 正则表达式
  - xiyuan_thread.so - 多线程
  - xiyuan_dns.so - DNS 解析
  - xiyuan_fs.so - 文件系统

---

## [2.0.1-beta] - 2024-XX-XX

> **测试版** - 目录结构重组，核心模块初版完成

### 新增

- 目录结构重组，严格遵循 v2_plan.md 规范
- TUI 模块入口 (`src/tui/init.lua`)
- TUI 核心模块 (`src/tui/xiyuan_tui/`)
- Desktop 桌面模块 (`src/tui/desktop/`)
- TUI 主题系统 (`src/tui/themes/`)
- UI 组件库 (`src/ui/xiyuan_widget/`)
- Markdown 解析器 (`src/ui/xiyuan_markdown/`)

### 修复

- 目录结构位置问题（`src/ui/tui/` → `src/tui/xiyuan_tui/`）
- Desktop 路径修正（`src/desktop/` → `src/tui/desktop/`）

---

## [2.0.0] - 开发中

### 新增

#### 核心引擎
- `xiyuan_config` - 配置管理系统
- `xiyuan_log` - 日志系统
- `xiyuan_error` - 错误处理
- `xiyuan_event` - 事件总线
- `xiyuan_crypto` - 密码学模块
  - AES 加密
  - RSA 加密
  - HMAC 消息认证
  - 哈希函数 (MD5, SHA1, SHA256)
  - 安全随机数生成
  - Base64 编解码

#### 协议实现
- IMAP4rev1 客户端
  - 文件夹管理
  - 消息操作
  - 搜索功能
  - IDLE 推送
- SMTP 客户端
  - 邮件发送
  - 认证机制 (PLAIN, LOGIN, CRAM, XOAUTH2)
- POP3 客户端
- OAuth 2.0 认证
  - Google OAuth
  - Microsoft OAuth

#### 服务层
- `xiyuan_sync` - 同步服务
  - IMAP 增量同步
  - SMTP 草稿同步
  - 冲突解决
- `xiyuan_search` - 搜索引擎
  - 全文搜索
  - 查询构建器
  - 索引管理
- `xiyuan_contact` - 联系人服务
- `xiyuan_account` - 账户管理
- `xiyuan_attachment` - 附件处理
- `xiyuan_mailbox` - 邮箱服务
- `xiyuan_signature` - 签名管理
- `xiyuan_security` - 安全策略

#### 用户界面
- Desktop GUI
  - Application 应用框架
  - Window 窗口管理
  - Layout 布局系统
  - Menu 菜单系统
  - Toolbar 工具栏
  - Shortcut 快捷键
  - Theme 主题系统
  - Storage 存储管理
  - EventBus 事件总线
- TUI (Terminal UI)
  - Screen 屏幕管理
  - Widget 组件系统
  - Layout 布局管理
  - Input 输入处理
  - Draw 绘图函数
  - Color 颜色管理
  - Box 布局盒子
  - Window 窗口系统
  - Hook 钩子系统
  - Style 样式系统
  - TextBox 文本框
  - Theme 主题
- Widget 组件库
  - Button 按钮
  - Label 标签
  - Input 输入框
  - List 列表
  - Tree 树形控件
  - Dialog 对话框
  - Menu 菜单
  - MenuBar 菜单栏
  - CheckBox 复选框
  - ComboBox 下拉框
  - Panel 面板
  - TabControl 选项卡
  - Splitter 分割器
  - ProgressBar 进度条
  - ToolTip 工具提示
  - ScrollView 滚动视图
  - BoxLayout 盒子布局
  - GridLayout 网格布局

#### 数据存储
- `xiyuan_maildir` - Maildir 格式存储
- `xiyuan_cache` - 缓存管理
- `xiyuan_index` - 搜索索引
- `xiyuan_db` - 数据库存储

#### C 扩展
- `xiyuan_socket` - Socket 网络
- `xiyuan_tls` - TLS/SSL
- `xiyuan_thread` - 多线程
- `xiyuan_dns` - DNS 解析
- `xiyuan_json` - JSON 编解码
- `xiyuan_regex` - 正则表达式

#### 构建系统
- CMake 构建配置
- Makefile 自动构建
- Python 打包工具
- Shell 脚本工具

#### 配置文件
- `xiyuan.toml` - 主配置
- `account.example.toml` - 账户配置示例
- `theme.toml` - 主题配置
- `shortcuts.lua` - 快捷键配置
- Proton/Dark/Light 主题配置

### 已知问题

- 部分 C 扩展待实现
- TLS/SSL 支持待测试
- 完整测试套件待编写
