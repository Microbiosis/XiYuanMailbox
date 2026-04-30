# XiYuan Mailbox v3.0 - 项目方案

> 汐源邮箱 - 潮汐之源，连接无限
>
> 海洋与月亮的意象，现代与优雅的融合

---

## 一、项目愿景

### 1.1 项目定位

**XiYuan Mailbox** (汐源邮箱) 是一款面向追求品质生活的用户设计的原生桌面邮件系统。

- **核心特性**：安全、优雅、高效、跨平台
- **目标用户**：注重隐私、追求简洁美感的专业用户
- **设计哲学**：汐 - 如潮汐般流畅的交互；源 - 如源头般纯净的安全

### 1.2 设计意象

```
     🌙
      \
       \  🌊 汐
        \     /
    ─────\───/─────
         月影
       海潮之源
```

| 意象 | 象征 | 实现 |
|------|------|------|
| 月亮 | 皎洁、安全、守护 | 界面采用月夜配色，银白与深蓝 |
| 潮汐 | 规律、连接、流动 | 动画如潮汐般自然，邮件如水般流动 |
| 海洋 | 广阔、包容、深邃 | 蓝色渐变主题，海浪纹理装饰 |
| 源头 | 纯净、可信、起源 | 数据加密保护，隐私至上 |

### 1.3 设计原则

```
┌─────────────────────────────────────────────────────────────┐
│                     XiYuan Design Pillars                    │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│   🎯 规范性    严格的命名规范和目录结构                      │
│   🏛️ 层次性    分层架构，职责清晰                           │
│   🔮 独特性    汐源特色，差异化设计                         │
│   🧩 扩展性    插件系统，模块化设计                         │
│   🌐 跨平台    一次编写，多平台运行                         │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## 二、技术架构

### 2.1 整体架构

```
┌─────────────────────────────────────────────────────────────────┐
│                        XiYuan Mailbox v3.0                      │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐           │
│  │   GUI Layer │  │  TUI Layer  │  │   CLI Tool  │           │
│  │ (原生桌面)   │  │  (终端界面)  │  │  (命令行)   │           │
│  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘           │
│         │                │                │                   │
│         └────────────────┼────────────────┘                   │
│                          ▼                                      │
│              ┌───────────────────────┐                         │
│              │     Lua Application    │                         │
│              │        Core API         │                         │
│              └───────────┬───────────┘                         │
│                          │                                      │
│         ┌────────────────┼────────────────┐                    │
│         │                │                │                    │
│         ▼                ▼                ▼                    │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐            │
│  │   Protocol  │  │   Storage   │  │   Crypto    │            │
│  │   Layer     │  │   Layer     │  │   Layer     │            │
│  │ IMAP/SMTP   │  │  SQLite     │  │   E2EE      │            │
│  └─────────────┘  └─────────────┘  └─────────────┘            │
│                          │                                      │
│                          ▼                                      │
│              ┌───────────────────────┐                         │
│              │     C/C++ Extension    │                         │
│              │   (Performance Core)    │                         │
│              └───────────────────────┘                         │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 2.2 分层架构

```
┌─────────────────────────────────────────────────────────────────┐
│                        Presentation Layer                       │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │ XiYuanGUI  │  │ XiYuanTUI  │  │ XiYuanCLI  │  │ Plugins │ │
│  │ (GTK/Qt)   │  │ (LPeg/CDK) │  │ (Lua CLI)  │  │ System  │ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                        Business Layer                           │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │  Accounts  │  │   Mail     │  │  Contacts  │  │  Sync   │ │
│  │  Manager   │  │  Manager   │  │  Manager   │  │ Engine  │ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                        Protocol Layer                           │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │   IMAP4    │  │   SMTP     │  │   POP3     │  │   Ws    │ │
│  │  Client    │  │  Client    │  │  Client    │  │ Webhook │ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                        Storage Layer                             │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │  SQLite    │  │   Maildir  │  │    Cache   │  │  Index  │ │
│  │  Database  │  │   Format   │  │   System   │  │ Engine  │ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                        Crypto Layer                             │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │   E2EE     │  │   TLS/SSL  │  │   OpenPGP  │  │  OAuth  │ │
│  │  Engine    │  │  Wrapper   │  │  Protocol  │  │   2.0   │ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                        Foundation Layer                          │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │   Utils    │  │   Config    │  │    Log     │  │  Event  │ │
│  │  Library   │  │   Loader   │  │   System   │  │  Bus    │ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                     C/C++ Extension Layer                        │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │   JSON     │  │   Socket   │  │   Crypto   │  │   DB    │ │
│  │  Parser    │  │  Network   │  │   Hash     │  │ Driver  │ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
└─────────────────────────────────────────────────────────────────┘
```

### 2.3 核心设计模式

```
┌─────────────────────────────────────────────────────────────────┐
│                      Design Patterns Used                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  📦 Module Pattern         模块自包含，exports/require          │
│  🏭 Factory Pattern        Protocol Client 创建                 │
│  🔗 Chain of Responsibility  HTTP/SMTP 中间件                    │
│  👁️ Observer Pattern       Event Bus 事件订阅                   │
│  💉 Dependency Injection   Service 注入                          │
│  🎯 Strategy Pattern       存储后端切换                          │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## 三、目录结构

### 3.1 顶层结构

```
XiYuanMailbox/
├── src/                        # 源代码
│   ├── xiyan/                 # 核心引擎 (读作 "汐源")
│   ├── protocol/              # 协议层
│   ├── service/              # 业务服务
│   ├── storage/              # 存储层
│   ├── ui/                   # 用户界面
│   └── foundation/           # 基础库
│
├── ext/                       # C/C++ 扩展
│   ├── include/              # 头文件
│   ├── src/                  # C 源码
│   └── bindings/             # Lua 绑定
│
├── assets/                    # 静态资源
│   ├── icons/                # 图标
│   ├── themes/               # 主题
│   └── fonts/                # 字体
│
├── config/                    # 配置文件
│   ├── default.toml          # 默认配置
│   └── themes/               # 主题配置
│
├── docs/                      # 文档
│   ├── api/                  # API 文档
│   ├── protocol/             # 协议文档
│   └── guides/               # 用户指南
│
├── scripts/                   # 脚本
│   ├── build/                # 构建脚本
│   ├── test/                 # 测试脚本
│   └── tools/                # 工具脚本
│
├── tests/                     # 测试
│   ├── unit/                 # 单元测试
│   ├── integration/          # 集成测试
│   └── benchmark/            # 性能测试
│
├── tools/                     # 开发工具
│   └── xicli/                # CLI 工具
│
├── platform/                  # 平台特定代码
│   ├── unix/                 # Unix/Linux
│   ├── windows/              # Windows
│   └── macos/               # macOS
│
├── plugins/                   # 插件目录
│   └── builtin/              # 内置插件
│
├── locales/                   # 国际化
│   ├── en_US/
│   └── zh_CN/
│
├── XiYuan.toml               # 项目配置
├── README.md                  # 项目说明
├── LICENSE                    # 许可证
└── .gitignore               # Git 忽略
```

### 3.2 核心引擎详细结构

```
src/xiyan/                     # 核心引擎 (xiyan - 汐源)
│
├── XiYuanInit.lua            # 主入口
├── XiYuanApp.lua             # 应用类
│
├── core/                     # 核心模块
│   ├── XiYuanConfig.lua      # 配置管理
│   ├── XiYuanLog.lua         # 日志系统
│   ├── XiYuanError.lua       # 错误处理
│   ├── XiYuanEvent.lua       # 事件总线
│   └── XiYuanUtils.lua       # 工具函数
│
├── protocol/                 # 协议层
│   ├── XiYuanIMAP.lua        # IMAP4 客户端
│   ├── XiYuanSMTP.lua        # SMTP 客户端
│   ├── XiYuanPOP3.lua        # POP3 客户端
│   └── XiYuanOAuth2.lua      # OAuth2 认证
│
├── service/                  # 业务服务
│   ├── XiYuanAccount.lua     # 账户服务
│   ├── XiYuanMail.lua         # 邮件服务
│   ├── XiYuanContact.lua     # 联系人服务
│   ├── XiYuanSync.lua        # 同步服务
│   ├── XiYuanSearch.lua       # 搜索服务
│   └── XiYuanLabel.lua       # 标签服务
│
├── storage/                  # 存储层
│   ├── XiYuanDB.lua          # 数据库抽象
│   ├── XiYuanCache.lua       # 缓存管理
│   ├── XiYuanIndex.lua       # 索引引擎
│   └── XiYuanMaildir.lua     # Maildir 格式
│
├── crypto/                   # 加密层
│   ├── XiYuanE2EE.lua        # 端到端加密
│   ├── XiYuanPGP.lua         # OpenPGP
│   ├── XiYuanTLS.lua         # TLS 封装
│   └── XiYuanKey.lua         # 密钥管理
│
└── ui/                       # 界面层
    ├── XiYuanWindow.lua      # 窗口基类
    ├── XiYuanDialog.lua      # 对话框
    ├── XiYuanWidget.lua      # 组件库
    └── XiYuanTheme.lua       # 主题系统
```

### 3.3 UI 层详细结构

```
src/xiyan/ui/
│
├── gui/                      # 原生 GUI
│   ├── init.lua
│   ├── XiYuanGUIApp.lua      # GUI 应用
│   ├── XiYuanMainWindow.lua  # 主窗口
│   │
│   ├── widgets/              # GUI 组件
│   │   ├── XiYuanMailList.lua
│   │   ├── XiYuanMailView.lua
│   │   ├── XiYuanFolderTree.lua
│   │   ├── XiYuanCompose.lua
│   │   ├── XiYuanContactList.lua
│   │   └── XiYuanSettings.lua
│   │
│   └── themes/              # GUI 主题
│       ├── moonlight/       # 月光主题 (深色)
│       └── ocean/           # 海洋主题 (浅色)
│
├── tui/                      # 终端 UI
│   ├── init.lua
│   ├── XiYuanTUIApp.lua      # TUI 应用
│   │
│   ├── widgets/              # TUI 组件
│   │   ├── XiYuanTable.lua
│   │   ├── XiYuanInput.lua
│   │   ├── XiYuanList.lua
│   │   └── XiYuanPanel.lua
│   │
│   └── themes/              # TUI 主题
│       ├── moonlight/
│       └── ocean/
│
└── cli/                      # 命令行
    ├── init.lua
    └── XiYuanCLI.lua
```

### 3.4 C 扩展详细结构

```
ext/
│
├── include/                   # 头文件
│   ├── xiyuan_config.h
│   ├── xiyuan_json.h
│   ├── xiyuan_socket.h
│   ├── xiyuan_crypto.h
│   └── xiyuan_db.h
│
├── src/                      # C 源码
│   ├── xiyuan_json.c
│   ├── xiyuan_socket.c
│   ├── xiyuan_crypto.c
│   └── xiyuan_hash.c
│
├── bindings/                 # Lua 绑定
│   ├── json.lua
│   ├── socket.lua
│   └── crypto.lua
│
└── Makefile                 # 编译配置
```

### 3.5 配置文件结构

```
config/
│
├── default.toml              # 默认配置
├── accounts.toml.example     # 账户配置示例
│
└── themes/                  # 主题配置
    ├── moonlight.toml       # 月光主题
    └── ocean.toml           # 海洋主题
```

---

## 四、命名规范

### 4.1 文件命名

```
┌─────────────────────────────────────────────────────────────────┐
│                       File Naming Convention                     │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  Lua 模块:    XiYuan<Class>.lua         XiYuanConfig.lua        │
│  C 模块:     xiyuan_<module>.c         xiyuan_json.c           │
│  C 头文件:   xiyuan_<module>.h         xiyuan_json.h           │
│  Lua 绑定:   <module>.lua              json.lua                 │
│  测试文件:   Test_<Class>.lua          Test_XiYuanConfig.lua   │
│  配置文件:   <name>.toml               default.toml             │
│                                                                 │
│  ⚠️ 注意:                                                   │
│  - 所有文件名首字母大写 (XiYuan 风格)                          │
│  - C 扩展使用小写下划线 (xiyuan_ 风格)                         │
│  - 测试文件以 Test_ 前缀                                       │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 4.2 类/模块命名

```lua
-- 核心类 (PascalCase)
XiYuanApp
XiYuanConfig
XiYuanIMAP
XiYuanMail

-- 工具类 (XiYuan 前缀)
XiYuanUtils
XiYuanLogger
XiYuanEvent

-- UI 组件 (XiYuan + Widget 类型)
XiYuanMailList
XiYuanMailView
XiYuanFolderTree
XiYuanCompose

-- 服务类
XiYuanAccountService
XiYuanSyncService
```

### 4.3 方法命名

```lua
-- 普通方法 (snake_case)
function XiYuanConfig:load()
function XiYuanMail:get_subject()
function XiYuanIMAP:connect()

-- 私有方法 (_ 前缀)
function XiYuanConfig:_parse_file()
function XiYuanIMAP:_parse_response()

-- 常量方法 (全大写)
XiYuanConfig.DEFAULT_TIMEOUT
XiYuanIMAP.SOCKET_TIMEOUT
```

### 4.4 目录命名

```
# 所有目录名使用 snake_case (全小写)
src/xiyan/core/
src/xiyan/protocol/
src/xiyan/service/

# 特殊情况:
# - 平台特定代码使用小写
platform/unix/
platform/windows/

# - 资源目录使用小写
assets/icons/
assets/themes/
```

---

## 五、界面设计

### 5.1 Proton Mail 风格特点

```
┌─────────────────────────────────────────────────────────────────┐
│                    Proton Mail UI Characteristics                │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  🎨 设计语言                                                    │
│  ├── 简洁极致: 大量留白，内容优先                               │
│  ├── 卡片布局: 模块化卡片设计                                   │
│  ├── 圆角设计: 柔和的圆角 (8-12px)                              │
│  ├── 微妙阴影: 轻阴影增加层次感                                 │
│  └── 渐变点缀: 品牌色渐变                                       │
│                                                                 │
│  🗂️ 侧边栏                                                      │
│  ├── 收件箱/草稿/已发送/归档/垃圾邮件                           │
│  ├── 文件夹树形结构                                             │
│  └── 简洁图标 + 文字标签                                        │
│                                                                 │
│  📧 邮件列表                                                    │
│  ├── 紧凑但清晰的三行布局                                      │
│  │   第一行: 发件人 + 日期                                     │
│  │   第二行: 主题 (加粗)                                       │
│  │   第三行: 预览文本                                          │
│  ├── 未读邮件: 加粗 + 蓝色圆点指示                              │
│  └── 选中: 浅蓝背景色                                          │
│                                                                 │
│  📖 邮件阅读                                                    │
│  ├── 全宽内容区                                                 │
│  ├── 简洁的工具栏                                               │
│  └── Markdown 渲染支持                                         │
│                                                                 │
│  ✍️ 写信编辑器                                                  │
│  ├── 简洁的富文本编辑器                                         │
│  ├── 底部工具栏: 附件/加密/发送                                │
│  └── 自动保存草稿                                               │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 5.2 XiYuan 独特设计

```
┌─────────────────────────────────────────────────────────────────┐
│                      XiYuan Unique Design                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  🌙 月夜主题 (Moonlight)                                        │
│  ├── 主背景: #0a0e1a (深海蓝黑)                                 │
│  ├── 次背景: #141b2d (夜空蓝)                                   │
│  ├── 主文字: #e8eaed (月光白)                                   │
│  ├── 强调色: #64b5f6 (月光蓝)                                   │
│  └── 潮汐线: 微妙的海浪纹理装饰                                  │
│                                                                 │
│  🌊 海洋主题 (Ocean)                                            │
│  ├── 主背景: #ffffff (纯净白)                                   │
│  ├── 次背景: #f5f9fc (浅海蓝白)                                 │
│  ├── 主文字: #1a2a3a (深海墨)                                   │
│  ├── 强调色: #0077b6 (海洋蓝)                                   │
│  └── 潮汐线: 浅蓝色渐变分隔线                                    │
│                                                                 │
│  🎨 品牌色彩                                                    │
│  ├── Primary:    #0077b6 (Ocean Blue)                            │
│  ├── Secondary:  #64b5f6 (Moonlight Blue)                       │
│  ├── Accent:     #ffd166 (Lunar Gold)                           │
│  ├── Success:    #06d6a0 (Coral)                               │
│  ├── Warning:    #ef476f (Coral Pink)                           │
│  └── Error:      #ef476f (Coral Pink)                           │
│                                                                 │
│  📐 间距系统                                                    │
│  ├── 基础单位: 4px                                              │
│  ├── 小间距: 8px (2x)                                           │
│  ├── 中间距: 16px (4x)                                          │
│  ├── 大间距: 24px (6x)                                          │
│  └── 超大间距: 32px (8x)                                        │
│                                                                 │
│  📏 圆角系统                                                    │
│  ├── 小圆角: 4px (按钮、输入框)                                  │
│  ├── 中圆角: 8px (卡片、面板)                                    │
│  └── 大圆角: 12px (模态框)                                      │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 5.3 界面布局

```
┌─────────────────────────────────────────────────────────────────┐
│                     XiYuan Mailbox Layout                        │
├────────┬────────────────────────────────────────────────────────┤
│        │                                                        │
│        │  ┌──────────────────────────────────────────────────┐ │
│        │  │              Toolbar (工具栏)                      │ │
│  Side  │  │  [Compose] [Refresh] [Search...] [Settings]       │ │
│  bar   │  └──────────────────────────────────────────────────┘ │
│        │                                                        │
│ ┌────┐ │  ┌────────────────┬─────────────────────────────────┐ │
│ │ 📥 │ │  │                │                                 │ │
│ │收件│ │  │   Folder List   │         Mail List              │ │
│ │箱  │ │  │   (文件夹列表)   │         (邮件列表)              │ │
│ ├────┤ │  │                │                                 │ │
│ │ 📤 │ │  │  ┌───────────┐ │  ┌─────────────────────────────┐│ │
│ │发件│ │  │  │收件箱(128) │ │  │ ⬤ 张三                      ││ │
│ │箱  │ │  │  ├───────────┤ │  │   项目进度报告               ││ │
│ ├────┤ │  │  │草稿 (3)   │ │  │   汐源邮箱系统v3.0开发进展...││ │
│ │ 📁 │ │  │  ├───────────┤ │  ├─────────────────────────────┤│ │
│ │归档│ │  │  │已发送(56) │ │  │ ○ 李四                      ││ │
│ │    │ │  │  ├───────────┤ │  │   下周会议安排               ││ │
│ ├────┤ │  │  │星标邮件   │ │  │   明天下午三点会议室B...     ││ │
│ │ ⭐ │ │  │  └───────────┘ │  └─────────────────────────────┘│ │
│ │星标│ │  │                │                                 │ │
│ └────┘ │  └────────────────┴─────────────────────────────────┘ │
│        │                                                        │
│ ┌────┐ │  ┌──────────────────────────────────────────────────┐ │
│ │ ⚙️ │ │  │              Mail Preview (邮件预览)              │ │
│ │设置│ │  │                                                  │ │
│ └────┘ │  │  发件人: zhangsan@example.com                    │ │
│        │  │  主题: 项目进度报告                              │ │
│        │  │  时间: 2024-01-15 14:30                          │ │
│        │  │  ─────────────────────────────────────────────── │ │
│        │  │                                                  │ │
│        │  │  邮件正文内容...                                  │ │
│        │  │                                                  │ │
│        │  └──────────────────────────────────────────────────┘ │
└────────┴────────────────────────────────────────────────────────┘
```

### 5.4 界面动画

```
┌─────────────────────────────────────────────────────────────────┐
│                       Animation Principles                      │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  🌊 潮汐动画 (Tidal Animation)                                   │
│  ├── 邮件加载: 波纹扩散效果                                      │
│  ├── 滑动删除: 波浪退去效果                                     │
│  └── 刷新动画: 潮汐涌动                                         │
│                                                                 │
│  ⏱️ 过渡时间                                                     │
│  ├── 微交互: 150ms                                              │
│  ├── 面板切换: 250ms                                            │
│  ├── 页面跳转: 350ms                                            │
│  └── 模态弹窗: 200ms                                             │
│                                                                 │
│  📐 缓动函数                                                     │
│  └── 默认: cubic-bezier(0.4, 0, 0.2, 1)                         │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## 六、模块设计

### 6.1 核心模块

```lua
--[[
XiYuanApp - 应用入口
职责: 初始化、管理应用生命周期、协调各模块
]]

local XiYuanApp = {}
XiYuanApp.__index = XiYuanApp

function XiYuanApp.new()
    local self = setmetatable({}, XiYuanApp)
    self._running = false
    self._modules = {}
    return self
end

function XiYuanApp:init(config)
    -- 初始化配置
    self._config = config
    -- 初始化日志
    -- 初始化数据库
    -- 初始化协议栈
    -- 初始化 UI
    return self
end

function XiYuanApp:run()
    self._running = true
    -- 启动主循环
end

function XiYuanApp:stop()
    self._running = false
    -- 清理资源
end

return XiYuanApp
```

### 6.2 协议层模块

```lua
--[[
XiYuanIMAP - IMAP4 协议客户端
支持: 同步、搜索、文件夹管理、标志管理
]]

local XiYuanIMAP = {}
XiYuanIMAP.__index = XiYuanIMAP

-- 状态常量
XiYuanIMAP.STATE = {
    DISCONNECTED = 0,
    CONNECTED    = 1,
    AUTHENTICATED = 2,
    SELECTED      = 3,
}

function XiYuanIMAP.new(config)
    local self = setmetatable({}, XiYuanIMAP)
    self._config = config
    self._state = XiYuanIMAP.STATE.DISCONNECTED
    self._socket = nil
    return self
end

function XiYuanIMAP:connect(host, port, use_tls)
    -- 连接服务器
end

function XiYuanIMAP:login(username, password)
    -- 登录认证
end

function XiYuanIMAP:select_mailbox(mailbox)
    -- 选择邮箱
end

function XiYuanIMAP:fetch_messages(range, fields)
    -- 获取邮件
end

function XiYuanIMAP:sync_changes(last_uid)
    -- 同步增量
end

return XiYuanIMAP
```

### 6.3 存储层模块

```lua
--[[
XiYuanDB - 数据库抽象层
支持: SQLite、本地文件、Mixed 模式
]]

local XiYuanDB = {}
XiYuanDB.__index = XiYuanDB

function XiYuanDB.new(path)
    local self = setmetatable({}, XiYuanDB)
    self._path = path
    self._conn = nil
    return self
end

function XiYuanDB:open()
    -- 打开数据库连接
end

function XiYuanDB:execute(sql, ...)
    -- 执行 SQL
end

function XiYuanDB:transaction(fn)
    -- 事务处理
end

function XiYuanDB:close()
    -- 关闭连接
end

return XiYuanDB
```

### 6.4 加密层模块

```lua
--[[
XiYuanE2EE - 端到端加密引擎
支持: OpenPGP、SMIME、密钥管理
]]

local XiYuanE2EE = {}
XiYuanE2EE.__index = XiYuanE2EE

function XiYuanE2EE.new()
    local self = setmetatable({}, XiYuanE2EE)
    self._keys = {}
    self._keyring = nil
    return self
end

function XiYuanE2EE:generate_key(algo, bits)
    -- 生成密钥
end

function XiYuanE2EE:encrypt(plaintext, recipients)
    -- 加密
end

function XiYuanE2EE:decrypt(ciphertext)
    -- 解密
end

function XiYuanE2EE:sign(message)
    -- 签名
end

function XiYuanE2EE:verify(signature, message)
    -- 验证签名
end

return XiYuanE2EE
```

### 6.5 服务层模块

```lua
--[[
XiYuanAccountService - 账户服务
职责: 账户 CRUD、认证、多账户管理
]]

local XiYuanAccountService = {}
XiYuanAccountService.__index = XiYuanAccountService

function XiYuanAccountService.new(db, event_bus)
    local self = setmetatable({}, XiYuanAccountService)
    self._db = db
    self._event_bus = event_bus
    self._accounts = {}
    return self
end

function XiYuanAccountService:add_account(config)
    -- 添加账户
end

function XiYuanAccountService:remove_account(account_id)
    -- 删除账户
end

function XiYuanAccountService:authenticate(account_id, password)
    -- 认证
end

function XiYuanAccountService:get_default_account()
    -- 获取默认账户
end

return XiYuanAccountService
```

---

## 七、扩展性设计

### 7.1 插件系统

```
┌─────────────────────────────────────────────────────────────────┐
│                         Plugin Architecture                      │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│   ┌─────────────┐      ┌─────────────┐      ┌─────────────┐   │
│   │   Plugin A   │      │   Plugin B   │      │   Plugin C   │   │
│   │  (邮件过滤)  │      │  (日程同步)  │      │  (高级搜索)  │   │
│   └──────┬──────┘      └──────┬──────┘      └──────┬──────┘   │
│          │                    │                    │           │
│          └────────────────────┼────────────────────┘           │
│                               ▼                                  │
│                    ┌───────────────────┐                        │
│                    │    Plugin Core     │                        │
│                    │  (插件运行时)       │                        │
│                    └─────────┬─────────┘                        │
│                              │                                   │
│                              ▼                                   │
│                    ┌───────────────────┐                        │
│                    │     Hook System    │                        │
│                    │  (生命周期钩子)    │                        │
│                    └───────────────────┘                        │
│                                                                 │
│   Hooks 可用:                                                    │
│   ├── on_account_added                                         │
│   ├── on_mail_received                                         │
│   ├── on_mail_sent                                             │
│   ├── on_ui_ready                                              │
│   └── on_before_send                                           │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 7.2 主题系统

```lua
--[[
XiYuanTheme - 主题系统
支持: 运行时切换、内置主题、自定义主题
]]

local XiYuanTheme = {}
XiYuanTheme.__index = XiYuanTheme

-- 内置主题
XiYuanTheme.PRESETS = {
    moonlight = {
        name = "月光主题",
        colors = {
            background = "#0a0e1a",
            foreground = "#e8eaed",
            primary = "#64b5f6",
            secondary = "#1a2a3a",
            accent = "#ffd166",
            success = "#06d6a0",
            warning = "#ffd166",
            error = "#ef476f",
        },
        fonts = {
            mono = "JetBrains Mono",
            sans = "Inter",
        },
    },
    ocean = {
        name = "海洋主题",
        colors = {
            background = "#ffffff",
            foreground = "#1a2a3a",
            primary = "#0077b6",
            secondary = "#f5f9fc",
            accent = "#00b4d8",
            success = "#06d6a0",
            warning = "#ffd166",
            error = "#ef476f",
        },
    },
}
```

### 7.3 存储后端策略

```lua
--[[
存储策略模式 - 根据邮件大小选择存储方式
]]

XiYuanStorageStrategy = {
    -- 小于 64KB: SQLite
    SMALL_MESSAGE = 64 * 1024,

    -- 中等邮件: Maildir
    MEDIUM_MESSAGE = 1024 * 1024,

    -- 大邮件: 文件系统 + 索引
    LARGE_MESSAGE = 10 * 1024 * 1024,
}
```

---

## 八、跨平台策略

### 8.1 平台抽象层

```
┌─────────────────────────────────────────────────────────────────┐
│                      Platform Abstraction                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│   ┌─────────────────────────────────────────────────────────────┐ │
│   │                    XiYuan Platform Layer                    │ │
│   ├───────────────┬───────────────┬───────────────┬───────────┤ │
│   │     Unix      │    Windows    │     macOS     │   iOS     │ │
│   ├───────────────┼───────────────┼───────────────┼───────────┤ │
│   │               │               │               │           │ │
│   │   paths/      │   paths/     │   paths/     │  paths/   │ │
│   │   sockets/    │   sockets/   │   sockets/   │  sockets/ │ │
│   │   threads/    │   threads/   │   threads/   │  threads/ │ │
│   │   fs/         │   fs/        │   fs/        │  fs/      │ │
│   │               │               │               │           │ │
│   └───────────────┴───────────────┴───────────────┴───────────┘ │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 8.2 平台特定配置

| 功能 | Unix | Windows | macOS |
|------|------|---------|-------|
| 配置目录 | ~/.config/xiyuan/ | %APPDATA%/XiYuan/ | ~/Library/Application Support/XiYuan/ |
| 数据目录 | ~/.local/share/xiyuan/ | %LOCALAPPDATA%/XiYuan/ | ~/Library/Application Support/XiYuan/ |
| 缓存目录 | ~/.cache/xiyuan/ | %TEMP%/XiYuan/ | ~/Library/Caches/XiYuan/ |
| 日志文件 | ~/.local/share/xiyuan/logs/ | 同上 | ~/Library/Logs/XiYuan/ |

### 8.3 GUI 框架选择

```
┌─────────────────────────────────────────────────────────────────┐
│                        GUI Framework Options                     │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  Linux:                                                          │
│  ├── GTK3 + LGI (推荐)                                          │
│  └── Qt5/Qt6 + LQt (备选)                                        │
│                                                                 │
│  Windows:                                                        │
│  ├── Qt5/Qt6 (推荐)                                             │
│  └── GTK3 (备选)                                                │
│                                                                 │
│  macOS:                                                          │
│  ├── Cocoa + LORS (推荐)                                        │
│  └── Qt5/Qt6 (备选)                                             │
│                                                                 │
│  说明:                                                           │
│  - 使用 Lua FFI 调用原生 GUI 库                                  │
│  - 核心 UI 逻辑纯 Lua，减少平台差异                              │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## 九、依赖管理

### 9.1 核心依赖 (Lua 5.5)

```
# 无外部依赖的核心库
- Lua 5.5 标准库
- LuaSocket (网络)
- LuaSec (TLS/SSL)
- LuaSQL (数据库)

# 可选
- LuaCrypto (加密)
- LPeg (解析)
- CDK (终端UI)
```

### 9.2 C 扩展依赖

```
# 必需
- OpenSSL (TLS, Crypto)

# 可选
- SQLite3 (数据库)
- Sodium (现代加密)
```

### 9.3 构建依赖

```
- CMake / Make
- GCC / Clang / MSVC
- Lua 5.5 开发库
```

---

## 十、开发计划

### 10.1 阶段划分

```
┌─────────────────────────────────────────────────────────────────┐
│                      Development Phases                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  Phase 1: 基础框架 (4 周)                                         │
│  ├── 项目结构搭建                                               │
│  ├── 核心模块: Config, Log, Event, Utils                        │
│  ├── 目录结构与命名规范确立                                     │
│  └── C 扩展框架: JSON, Socket 基础                               │
│                                                                 │
│  Phase 2: 协议层 (4 周)                                          │
│  ├── IMAP4rev1 完整实现                                         │
│  ├── SMTP 客户端                                                │
│  ├── POP3 客户端 (可选)                                         │
│  └── OAuth2 认证                                                │
│                                                                 │
│  Phase 3: 存储层 (3 周)                                          │
│  ├── SQLite 数据库设计                                          │
│  ├── 邮件索引系统                                               │
│  ├── 缓存策略                                                   │
│  └── Maildir 兼容                                               │
│                                                                 │
│  Phase 4: 加密层 (3 周)                                         │
│  ├── TLS/SSL 封装                                               │
│  ├── OpenPGP 实现                                              │
│  ├── 密钥管理                                                   │
│  └── E2EE 端到端加密                                            │
│                                                                 │
│  Phase 5: UI 框架 (4 周)                                        │
│  ├── TUI 终端界面                                              │
│  ├── GUI 原生界面                                              │
│  ├── 主题系统                                                   │
│  └── 插件系统框架                                               │
│                                                                 │
│  Phase 6: 集成测试 (2 周)                                       │
│  ├── 单元测试                                                   │
│  ├── 集成测试                                                   │
│  └── 性能测试                                                   │
│                                                                 │
│  Phase 7: 发布准备 (2 周)                                        │
│  ├── 文档完善                                                   │
│  ├── 跨平台构建                                                │
│  └── 发布打包                                                   │
│                                                                 │
│  总计: 约 22 周                                                  │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 10.2 关键里程碑

| 里程碑 | 目标 | 时间 |
|--------|------|------|
| M1: 可运行核心 | 配置加载、日志、事件系统 | 第 4 周 |
| M2: IMAP 同步 | 能从 Gmail/QQ 邮箱同步邮件 | 第 8 周 |
| M3: 本地存储 | SQLite 存储、搜索、缓存 | 第 11 周 |
| M4: 加密通讯 | TLS 连接、PGP 加密 | 第 14 周 |
| M5: TUI 可用 | 终端界面基本功能 | 第 18 周 |
| M6: GUI 可用 | 原生界面基本功能 | 第 22 周 |
| M7: 正式发布 | 首个正式版本 | 第 24 周 |

---

## 十一、规范约束

### 11.1 绝对禁止

```
┌─────────────────────────────────────────────────────────────────┐
│                         Hard Constraints                         │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  🚫 禁止引用 v1/v2 任何文件                                      │
│  🚫 禁止循环依赖                                                │
│  🚫 禁止全局变量 (除非在 foundation)                             │
│  🚫 禁止使用 deprecated API                                     │
│  🚫 禁止硬编码路径                                               │
│  🚫 禁止 magic number (使用常量)                                │
│  🚫 禁止混合命名风格 (全项目统一)                                 │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 11.2 必需遵循

```
┌─────────────────────────────────────────────────────────────────┐
│                          Hard Rules                             │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ✅ 所有模块必须有文档注释                                       │
│  ✅ 所有公开 API 必须有接口文档                                   │
│  ✅ 所有文件必须通过规范检查                                     │
│  ✅ 所有新增代码必须包含测试                                     │
│  ✅ 所有配置必须通过 schema 验证                                 │
│  ✅ 所有错误必须正确传播                                         │
│  ✅ 所有资源必须正确释放                                         │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 11.3 代码审查检查点

```
- [ ] 命名规范符合 XiYuan 风格
- [ ] 无循环依赖
- [ ] 错误处理完整
- [ ] 资源正确释放
- [ ] 配置正确加载
- [ ] 日志适当记录
- [ ] 测试覆盖
- [ ] 文档完整
```

---

## 十二、附录

### 12.1 术语表

| 术语 | 说明 |
|------|------|
| XiYuan | 汐源的拼音，项目的核心标识 |
| xiyan | XiYuan 的简称，用于模块前缀 |
| Tidal | 潮汐，界面动画风格 |
| Moonlight | 月光，深色主题名 |
| Ocean | 海洋，浅色主题名 |

### 12.2 版本号规范

```
主版本.次版本.修订版本

- 主版本: 重大架构变更
- 次版本: 功能新增
- 修订版本: Bug 修复

示例: v3.0.0-alpha.1
```

### 12.3 许可证

采用 AGPLv3 或商业许可证

---

> **汐源邮箱 v3.0 方案文档**
>
> 潮汐之源，连接无限
>
> 最后更新: 2024年

---

## 十三、V2 已实现功能继承

> 详细对比见 `docs/V2_V3_FEATURE_COMPARISON.md`

### 13.1 直接复用模块

| 模块 | V2 路径 | V3 目标 | 质量 |
|------|---------|---------|------|
| IMAP 客户端 | `protocol/xiyuan_imap/` | `protocol/XiYuanIMAP.lua` | ⭐⭐⭐⭐ |
| SMTP 客户端 | `protocol/xiyuan_smtp/` | `protocol/XiYuanSMTP.lua` | ⭐⭐⭐⭐ |
| OAuth 2.0 | `protocol/xiyuan_oauth/` | `protocol/XiYuanOAuth2.lua` | ⭐⭐⭐⭐ |
| E2EE 加密 | `xiyuan_e2ee/` | `crypto/XiYuanE2EE.lua` | ⭐⭐⭐⭐⭐ |
| ASCII Armor | `xiyuan_e2ee/.../armor.lua` | `crypto/XiYuanArmor.lua` | ⭐⭐⭐⭐⭐ |
| Base64 | `xiyuan_crypto/base64.lua` | `crypto/XiYuanBase64.lua` | ⭐⭐⭐⭐ |
| TLS 封装 | `xiyuan_net/tls.lua` | `crypto/XiYuanTLS.lua` | ⭐⭐⭐⭐ |
| 数据库 | `storage/xiyuan_db/` | `storage/XiYuanDB.lua` | ⭐⭐⭐⭐ |
| 搜索 | `service/xiyuan_search/` | `service/XiYuanSearch.lua` | ⭐⭐⭐ |
| 同步 | `service/xiyuan_sync/` | `service/XiYuanSync.lua` | ⭐⭐⭐ |

### 13.2 新增功能清单

| 优先级 | 功能 | 说明 |
|--------|------|------|
| **P0** | 线程视图 | 按会话分组邮件，类似 Gmail |
| **P0** | 离线缓存 | 无网络时可用 |
| **P0** | 冲突处理 | 多设备同步冲突解决 |
| **P0** | 多窗口 | 独立邮件阅读窗口 |
| **P0** | 通知系统 | 系统通知推送 |
| **P0** | 富文本编辑 | Rich Text 编辑器 |
| **P0** | Markdown 支持 | Markdown 编辑与预览 |
| **P0** | TLS 1.3 | 最新传输加密标准 |
| **P0** | 数据库迁移 | Schema 版本管理 |
| **P0** | 高级搜索 | 复杂条件搜索 |
| **P1** | Gmail 标签 | Gmail 特殊支持 |
| **P1** | 批量操作 | 批量标记/移动/删除 |
| **P1** | 过滤器规则 | 自动处理邮件 |
| **P1** | 附件预览 | 图片/PDF 在线预览 |
| **P1** | 签名管理 | 多个签名支持 |
| **P2** | 搜索历史 | 快速重复搜索 |
| **P2** | 自动标签 | 根据规则自动标签 |
| **P2** | 联系人头像 | Gravatar 集成 |
| **P2** | 拼写检查 | 多语言拼写检查 |
| **P3** | S/MIME | 商业证书支持 |
| **P3** | 邮件模板 | 预设模板 |
| **P3** | 自定义主题 | 主题导入导出 |

### 13.3 V2 问题修复

| V2 问题 | V3 解决方案 |
|---------|-------------|
| 路径冗余 `a/a/` | 最多 3 层，无冗余 |
| 文件名冗余 | XiYuan 前缀，独立命名 |
| 嵌套过深 (5层) | 最多 3 层 |
| 模块重复 | 功能唯一路径 |
| 层级不一致 | 统一 xiyan 前缀 |
| 循环依赖 | 禁止，A→B→A 不可 |

---

## 十四、性能目标

| 指标 | V2 现状 | V3 目标 |
|------|---------|---------|
| 启动时间 | >2s | <1s |
| 内存占用 | >100MB | <50MB |
| JSON 解析 | Lua 实现 | C 扩展 |
| 邮件搜索 | 全表扫描 | 索引优化 |
| 附件加载 | 全量内存 | 流式处理 |

---

## 十五、成功标准

- [ ] 所有 P0 功能实现
- [ ] 单元测试覆盖 >80%
- [ ] 集成测试覆盖 >60%
- [ ] 启动时间 <1s
- [ ] 内存占用 <50MB
- [ ] Linux/macOS/Windows 均能运行
- [ ] 月光主题和海洋主题完整实现
- [ ] IMAP/SMTP/Gmail 账号可正常同步
- [ ] E2EE 加密邮件可正常收发
