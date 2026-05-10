# XiYuan Mailbox 架构文档

**版本**: V3.4.0 "Coral"
**更新日期**: 2026-05-10
**编程语言**: Rust (宿主机) + Lua 5.5 (逻辑层)

---

## 1. 架构概览

### 1.1 项目结构

```
XiYuanMailbox/
├── rust/                   # Rust 宿主机运行时 (28 个 .rs 源文件)
│   ├── Cargo.toml          # Rust 项目配置
│   └── src/
│       ├── main.rs         # 主入口 (二进制)
│       ├── lib.rs          # 库入口 (cdylib + lib)
│       ├── lua_host.rs     # Lua VM 宿主
│       ├── database.rs     # SQLite 数据库层
│       ├── tls.rs          # TLS 安全层
│       ├── socket.rs       # 网络 socket
│       ├── event_bus.rs    # 事件总线
│       ├── vault.rs        # 加密保险库
│       ├── bayes.rs        # 贝叶斯过滤
│       └── ...             # 共 28 个模块
├── src/xiyan/              # Lua 逻辑层源码
│   ├── init.lua            # Lua 侧入口
│   ├── version.lua         # 版本信息
│   ├── cache/              # 缓存模块
│   ├── core/               # 核心模块
│   ├── crypto/             # 加密模块
│   ├── i18n/               # 国际化
│   ├── io/                 # 输入输出
│   ├── market/             # 市场模块
│   ├── offline/            # 离线模块
│   ├── optimize/           # 优化模块
│   ├── org/                # 组织模块
│   ├── platform/           # 平台模块
│   ├── plugin/             # 插件系统
│   ├── protocol/           # 协议模块
│   ├── qa/                 # 质量保证
│   ├── search/             # 搜索模块
│   ├── service/            # 服务模块
│   ├── spell/              # 拼写检查
│   ├── storage/            # 存储模块
│   ├── template/           # 模板模块
│   ├── test/               # 测试框架
│   ├── tools/              # 工具模块
│   └── ui/                 # 用户界面
│       ├── cli/            # CLI 界面
│       ├── gui/            # GUI 界面
│       ├── notify/         # 通知系统
│       └── theme/          # 主题系统
├── flutter/                # Flutter UI (Dart)
├── tests/                  # 测试目录
├── docs/                   # 文档目录
└── config/                 # 配置目录
```

### 1.2 模块统计（按7层架构，含辅助模块归属）

| 层级 | 目录 | 文件数 | 代码行 | 说明 |
|------|------|--------|--------|------|
| L1 Presentation | ui/, plugin/, market/ | 21+8+4=33 | 14,499 | 用户界面、插件系统、插件市场 |
| L2 Business | service/, org/, search/, offline/ | 12+7+4+2=25 | 17,036 | 业务逻辑、邮件组织、搜索、离线 |
| L3 Protocol | protocol/ | 11 | 5,961 | IMAP/SMTP/POP3/MIME 邮件协议 |
| L4 Storage | storage/, cache/ | 4+2=6 | 3,623 | SQLite 数据库、索引、缓存 |
| L5 Crypto | crypto/ | 7 | 5,572 | 加密、签名、认证 |
| L6 Foundation | core/, io/, tools/, template/, spell/, optimize/, i18n/ | 8+5+5+6+3+4+3=34 | 16,738 | 基础设施、模板、拼写、优化、国际化 |
| L7 Host | rust/src/ | 28 | ~8,000 | Rust 宿主机（Lua VM、SQLite、TLS、Socket、EventBus） |
| 平台适配 | platform/ | 6 | 3,383 | 跨平台抽象层（5平台） |
| 质量保证 | qa/, test/ | 3+2=5 | 2,431 | 测试框架、覆盖率 |
| **总计** | **21 目录 + Rust** | **140 Lua + 28 Rust** | **~62,000 Lua + ~8,000 Rust** | |

---

## 2. 核心模块 (core/)

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanConfig | 512 | 配置管理（TOML解析+环境变量） |
| XiYuanError | 336 | 统一错误处理 |
| XiYuanEventBus | 293 | 事件总线 |
| XiYuanLog | 381 | 日志系统 |
| XiYuanPaths | 1085 | 跨平台路径工具 |
| XiYuanStrings | 1244 | 字符串处理工具箱 |
| XiYuanUtils | 600 | 通用工具函数 |

**依赖关系**: 所有模块独立，无循环依赖

---

## 3. 服务模块 (service/)

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanAccount | 1183 | 账户管理 |
| XiYuanBatchOp | 858 | 批量操作 |
| XiYuanContact | 1088 | 联系人管理 |
| XiYuanFilter | 1013 | 邮件过滤 |
| XiYuanMail | 839 | 邮件处理 |
| XiYuanNetClient | 444 | 网络客户端（TCP/SSL via ext.bindings） |
| XiYuanQueue | 828 | 任务队列 |
| XiYuanScheduler | 821 | 定时调度器 |
| XiYuanSearch | 832 | 搜索接口 |
| XiYuanSync | 763 | 多端同步服务 |
| XiYuanThread | 812 | 多线程/协程管理 |

---

## 4. 协议模块 (protocol/)

```
protocol/
├── XiYuanProtocol.lua       # 协议基类
├── XiYuanIMAP.lua           # IMAP 协议
├── XiYuanIMAPCommand.lua    # IMAP 命令
├── XiYuanIMAPResponse.lua   # IMAP 响应
├── XiYuanIMAPUtils.lua      # IMAP 工具
├── XiYuanSMTP.lua           # SMTP 协议
├── XiYuanPOP3.lua           # POP3 协议
├── XiYuanMIME.lua           # MIME 编码
├── XiYuanMIMEBuilder.lua    # MIME 构建
└── XiYuanOAuth2.lua         # OAuth2 认证
```

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanSMTP | 922 | SMTP 协议 (RFC 5321) |
| XiYuanMIME | 904 | MIME 编解码 |
| XiYuanPOP3 | 852 | POP3 协议 (RFC 1939) |
| XiYuanOAuth2 | 780 | OAuth2 认证 |
| XiYuanIMAPCommand | 657 | IMAP 命令封装 |
| XiYuanProtocol | 643 | 协议基类 (状态机+网络) |
| XiYuanIMAP | 483 | IMAP 协议 (RFC 3501) |
| XiYuanMIMEBuilder | 265 | MIME 构建器 |
| XiYuanIMAPResponse | 222 | IMAP 响应解析 |
| XiYuanIMAPUtils | 156 | IMAP 工具函数 |
| index.lua | 195 | 协议层统一导出 |

---

## 5. 加密模块 (crypto/)

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanKeyManager | 1136 | 密钥生命周期管理 |
| XiYuanE2EE | 1101 | 端到端加密 (AES-GCM/ChaCha20) |
| XiYuanPGP | 890 | PGP 加密 |
| XiYuanTLS | 813 | TLS 传输加密 |
| XiYuanBase64 | 647 | Base64/Base32/Base16 编解码 |
| XiYuanKeyGenerator | 279 | 密钥生成器 (对称/非对称/派生) |
| XiYuanOAuth | 140 | OAuth 兼容包装 (→OAuth2) |
| index.lua | 151 | 加密层统一导出 |

---

## 6. 用户界面 (ui/)

```
ui/
├── XiYuanTUI.lua           # 终端界面框架
├── XiYuanTUIApp.lua        # TUI 应用入口
├── XiYuanGUIApp.lua        # GUI 应用入口（多后端+TUI回退）
├── XiYuanEditor.lua        # 文本编辑器
├── cli/
│   ├── index.lua
│   ├── XiYuanCLI.lua       # CLI 主程序
│   ├── XiYuanCLICommands.lua # CLI 命令管理
│   └── XiYuanCLIOutput.lua # CLI 输出格式化
├── gui/
│   ├── index.lua
│   ├── XiYuanGUI.lua        # GUI 组件库
│   ├── XiYuanEvent.lua      # GUI 事件
│   ├── XiYuanLayout.lua     # 布局管理
│   ├── XiYuanDialog.lua     # 对话框
│   └── XiYuanWidget.lua     # 组件库
├── notify/
│   ├── index.lua
│   ├── XiYuanNotify.lua        # 通知系统（核心+聚合）
│   ├── XiYuanNotifyDesktop.lua # 桌面通知后端
│   ├── XiYuanNotifyTemplates.lua # 通知模板
│   └── XiYuanNotifyTypes.lua   # 通知类型定义
└── theme/
    ├── index.lua
    ├── XiYuanTheme.lua         # 主题管理
    └── XiYuanThemeEditor.lua   # 主题编辑器
```

---

## 7. 存储模块 (storage/)

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanDB | 1081 | SQLite 数据库 |
| XiYuanMaildir | 865 | Maildir 存储 |
| XiYuanIndex | 744 | 全文索引 |

---

## 8. 平台模块 (platform/)

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanPlatform | 1088 | 平台抽象 (5OS × 6ARCH) |
| XiYuanPlatformLinux | ~650 | Linux 平台实现 |
| XiYuanPlatformMacOS | ~620 | macOS 平台实现 |
| XiYuanPlatformWindows | ~619 | Windows 平台实现 |
| XiYuanPlatformAndroid | 348 | Android 平台实现 (Termux) |
| index.lua | 51 | 平台层统一导出 |

---

## 9. 辅助模块（已归入 L1-L6 各层）

### 9.1 组织模块 (org/) → L2 Business

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanRuleEngine | ~960 | 规则引擎 |
| XiYuanRuleManager | ~941 | 规则管理 |
| XiYuanSmartFolder | ~750 | 智能文件夹 |
| XiYuanTagManager | ~500 | 标签管理 |
| XiYuanRule | ~400 | 规则定义 |
| XiYuanTag | ~258 | 标签定义 |

### 9.2 搜索模块 (search/) → L2 Business

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanSearchEngine | ~800 | 搜索引擎 |
| XiYuanSearchParser | ~600 | 搜索解析 |
| XiYuanSearchIndex | ~411 | 搜索索引 |

### 9.3 插件系统 (plugin/) → L1 Presentation

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanPluginManager | 808 | 插件管理 |
| XiYuanPluginSandbox | 554 | 插件沙箱 |
| XiYuanPlugin | 525 | 插件基类 |

**API 接口** (plugin/api/): account.lua / folder.lua / mail.lua

### 9.4 模板模块 (template/) → L6 Foundation

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanTemplate | ~500 | 模板数据 |
| XiYuanTemplateEngine | ~450 | 模板引擎 |
| XiYuanTemplateRenderer | ~400 | 模板渲染 |
| XiYuanTemplateHelpers | ~300 | 模板助手 |
| XiYuanTemplateUtils | ~263 | 模板工具 |

### 9.5 工具模块 (tools/) → L6 Foundation

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanCleanupWizard | ~2687 | 清理向导 |
| XiYuanAnalyzer | ~2125 | 邮箱分析 |
| XiYuanQuota | ~1469 | 配额管理 |
| XiYuanCryptoUtils | ~554 | 加密工具 |

---

## 10. 应用入口

### 10.1 启动流程

```
src/xiyan.lua (入口脚本)
    │
    ├── 解析命令行参数
    │   ├── --gui  --tui  --cli  (运行模式)
    │   └── --debug  --verbose  --config=<file>  --version  --help
    │
    └── require("xiyan.init") → XiYuanApp.new()
            │
            ├── app:init({mode, debug, verbose, config_file})
            │   ├── 加载 L6: XiYuanLog → XiYuanConfig → XiYuanEventBus → XiYuanUtils → XiYuanError
            │   ├── 加载 L3: XiYuanIMAP, XiYuanSMTP
            │   └── 加载 L2: XiYuanAccount, XiYuanMail
            │
            └── app:run()
                ├── MODE.GUI → XiYuanGUIApp.new() → init({app}) → run()
                │   └── 后端检测: lgi(GTK) → lqt(Qt) → cocoa → TUI回退
                ├── MODE.TUI → XiYuanTUIApp.new() → init({app}) → run()
                │   └── 加载 XiYuanTUI → 终端主循环
                └── MODE.CLI → XiYuanCLI.new({include_builtins=true}) → init()
                    └── 命令代理: XiYuanCLICommands + XiYuanCLIOutput
```

### 10.2 运行模式

| 模式 | 入口模块 | 说明 |
|------|----------|------|
| GUI | ui/gui/XiYuanGUIApp | 原生图形界面 |
| TUI | ui/XiYuanTUIApp | 终端用户界面 |
| CLI | ui/cli/XiYuanCLI | 命令行交互 |

---

## 11. 数据流

### 11.1 邮件接收流程

```
IMAP Server (port 993/143)
    │
    ▼
ext.bindings.socket (C TCP) → ext.bindings.tls (C OpenSSL)
    │
    ▼
XiYuanNetClient (TCP/SSL 连接管理)
    │
    ▼
XiYuanIMAPCommand → XiYuanIMAPResponse (IMAP 协议解析)
    │
    ▼
XiYuanAccount → XiYuanMail (邮件对象)
    │
    ├──► XiYuanFilter (过滤规则)
    ├──► XiYuanSearchIndex (全文索引)
    └──► XiYuanDB (元数据) + XiYuanMaildir (邮件体)
```

### 11.2 邮件发送流程

```
XiYuanEditor / XiYuanComposer (编辑器)
    │
    ▼
XiYuanMIMEBuilder → XiYuanMIME (MIME 构建/编码)
    │
    ▼
XiYuanSMTP (SMTP EHLO/MAIL/RCPT/DATA 协议封装)
    │
    ▼
XiYuanNetClient (TCP → STARTTLS via ext.bindings)
    │
    ▼
SMTP Server (port 587/465)
```

### 11.3 安全数据流

```
XiYuanE2EE / XiYuanPGP (端到端加密)
    │
    ▼  (尝试顺序: openssl.cipher → ext.bindings.HMAC → 纯Lua回退)
    │
应用层加密 → XiYuanMIME (封装) → 协议层 → TLS传输加密 → 网络
```

---

## 12. 扩展机制

### 12.1 插件系统

```
XiYuanPluginManager
    │
    ├── 扫描 plugins/ 目录
    ├── 加载插件 manifest (plugin.json)
    ├── 创建沙箱环境 (XiYuanPluginSandbox)
    └── 暴露 API (plugin/api/)
            │
            ├── account API
            ├── folder API
            └── mail API
```

### 12.2 主题系统

```
XiYuanTheme
    │
    ├── 加载 themes/ 目录
    ├── 解析 theme.json 配置
    └── 应用 CSS 样式
```

### 12.3 模板系统

```
XiYuanTemplateEngine
    │
    ├── 注册助手 (XiYuanTemplateHelpers)
    ├── 编译模板 (XiYuanTemplateRenderer)
    └── 渲染变量替换
```

---

## 13. 架构特点

### 13.1 分层设计（7层架构）

按照 XiYuanPlan_v3.0.md 定义的7层架构：

```
┌─────────────────────────────────────────────────────────────────┐
│                        Presentation Layer                        │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │ XiYuanGUI  │  │ XiYuanTUI  │  │ XiYuanCLI  │  │ Plugins │ │
│  │   (ui/)    │  │   (ui/)    │  │   (ui/)    │  │ (plugin/)│ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                        Business Layer                            │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │  Accounts  │  │   Mail     │  │  Contacts  │  │  Sync   │ │
│  │  (service) │  │  (service) │  │  (service) │  │(service)│ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                        Protocol Layer                            │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │   IMAP4    │  │   SMTP     │  │   POP3     │  │  MIME   │ │
│  │  (protocol)│  │ (protocol) │  │ (protocol) │  │(protocol)│ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                        Storage Layer                             │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │  SQLite    │  │   Cache    │  │    Index   │  │ Maildir │ │
│  │  (storage) │  │   (cache)  │  │  (storage) │  │(storage)│ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                        Crypto Layer                              │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │   E2EE     │  │   TLS/SSL  │  │   OpenPGP  │  │  OAuth  │ │
│  │  (crypto)  │  │  (crypto)  │  │  (crypto)  │  │ (crypto)│ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                        Foundation Layer                          │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │   Utils    │  │   Config   │  │    Log     │  │  Event  │ │
│  │   (core)   │  │   (core)   │  │   (core)   │  │ (core)  │ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
├─────────────────────────────────────────────────────────────────┤
│                     Rust Host Layer                              │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐  ┌─────────┐ │
│  │  Lua VM    │  │   Socket   │  │   Crypto   │  │   DB    │ │
│  │   Host     │  │   TLS      │  │   Hash     │  │ Driver  │ │
│  └────────────┘  └────────────┘  └────────────┘  └─────────┘ │
└─────────────────────────────────────────────────────────────────┘
```

### 13.2 7层架构说明

| 层级 | 名称 | 目录 | 职责 |
|------|------|------|------|
| L1 | Presentation Layer | ui/, plugin/ | 用户界面和插件系统 |
| L2 | Business Layer | service/ | 账户、邮件、联系人、同步等业务逻辑 |
| L3 | Protocol Layer | protocol/ | IMAP、SMTP、POP3、MIME 等邮件协议 |
| L4 | Storage Layer | storage/, cache/ | 数据持久化和缓存 |
| L5 | Crypto Layer | crypto/ | 加密、签名、认证等安全功能 |
| L6 | Foundation Layer | core/ | 工具、配置、日志、事件等基础设施 |
| L7 | Host Layer | rust/ | Rust 宿主机（Lua VM、Socket、TLS、Crypto、DB） |

### 13.3 设计原则

1. **模块独立性**: 各模块无循环依赖
2. **接口抽象**: 使用模块化设计，便于替换
3. **平台适配**: platform/ 目录隔离平台差异
4. **扩展性**: 插件系统和主题系统支持扩展

---

## 14. 版本信息

| 属性 | 值 |
|------|-----|
| 版本号 | 3.3.0 |
| 代号 | Tide (潮汐) |
| 架构层级 | 7 层 |
| 主模块目录 | 21 个 |
| 代码文件 | 128 个 |
| 总代码行 | ~69,000 行 |
| 支持平台 | Linux, macOS, Windows, Android |
| 支持架构 | x86_64, x86, ARM64, ARM32, RISC-V64, RISC-V32 |

---

**文档版本**: 1.1
**最后更新**: 2026-05-04
