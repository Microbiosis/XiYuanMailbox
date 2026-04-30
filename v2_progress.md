# 汐源邮箱 XiYuan Mailbox v2.0 开发进度

> *「汐之渊深，源之流长」—— 记录汐源邮箱的每一步成长*

---

## 📊 累计测试统计

| 版本/阶段 | 测试用例数 | 状态 |
|-----------|------------|------|
| V2.0.2 - Phase 33 (TUI) | 29 | ✅ 通过 |
| V2.0.2 - Phase 32 (数据库) | 19 | ✅ 通过 |
| V2.0.2 - Phase 31 (协议) | 24 | ✅ 通过 |
| V2.0.2 - Phase 30 (GUI/E2EE) | 73 | ✅ 通过 |
| V2.0.1-alpha | 33 | ✅ 通过 |
| **总计** | **178** | ✅ **全部通过** |

---

## 🌊 Phase 33：TUI 界面适配

**完成时间**：2024 年

**新增模块**：

### 1. TUI 邮件列表组件

- （1）`src/tui/xiyuan_tui/component/maillist.lua` - 终端邮件列表
- （2）支持邮件状态图标（未读、星标、已读）
- （3）支持发件人、主题、预览、时间显示
- （4）支持邮件排序（按日期/发件人/主题）
- （5）支持文本截断和时间格式化

### 2. TUI 邮件阅读器组件

- （1）`src/tui/xiyuan_tui/component/mailview.lua` - 终端邮件阅读器
- （2）支持邮件头部显示（发件人、收件人、时间、主题）
- （3）支持正文文本包装
- （4）支持附件指示器
- （5）支持滚动操作

### 3. TUI 文件夹列表组件

- （1）`src/tui/xiyuan_tui/component/folderlist.lua` - 终端文件夹列表
- （2）支持特殊文件夹图标（收件箱/草稿/已发送等）
- （3）支持中文文件夹名称
- （4）支持文件夹树结构
- （5）支持展开/折叠和计数显示

### 4. TUI 主题系统

- （1）`src/tui/xiyuan_tui/theme/init.lua` - 主题管理器
- （2）支持深色/浅色主题
- （3）支持高对比度主题
- （4）支持 Solarized 和 Nord 主题
- （5）支持 ANSI 转义序列生成

### 5. TUI 模块更新

- （1）更新 `src/tui/xiyuan_tui/init.lua` - 导出新组件
- （2）添加 MailList/MailView/FolderList/Theme 别名

### 6. 单元测试

- （1）`tests/unit/test_tui.lua` - TUI 组件测试（29 个用例）

**测试结果**：

| 测试类型 | 用例数 | 状态 |
|----------|--------|------|
| TUI 组件测试 | 29 | ✅ 通过 |
| **总计** | **29** | ✅ **全部通过** |

---

## 🌊 Phase 32：数据库持久化存储

**完成时间**：2024 年

**新增模块**：

### 1. 邮件数据库模型

- （1）`src/storage/xiyuan_db/mail.lua` - 邮件 DAO
- （2）支持邮件 CRUD 操作
- （3）支持邮件搜索、分页、批量操作
- （4）支持线程管理、星标、未读状态

### 2. 文件夹数据库模型

- （1）`src/storage/xiyuan_db/folder.lua` - 文件夹 DAO
- （2）支持文件夹 CRUD 操作
- （3）支持特殊文件夹（INBOX/草稿/已发送/垃圾箱等）
- （4）支持文件夹同步和订阅

### 3. 附件数据库模型

- （1）`src/storage/xiyuan_db/attachment.lua` - 附件 DAO
- （2）支持附件元数据管理
- （3）支持附件下载状态追踪
- （4）支持按类型统计

### 4. 数据库表结构

- （1）`folders` 表 - 文件夹信息
- （2）`mails` 表 - 邮件信息
- （3）`attachments` 表 - 附件信息
- （4）完整索引设计

### 5. 数据库管理器更新

- （1）`src/storage/xiyuan_db/init.lua` - 添加 mail/folder/attachment DAO
- （2）添加 get_mail_dao/get_folder_dao/get_attachment_dao 方法
- （3）添加 query_one 别名方法

### 6. 单元测试

- （1）`tests/unit/test_database.lua` - 数据库模块测试（19 个用例）

**测试结果**：

| 测试类型 | 用例数 | 状态 |
|----------|--------|------|
| 数据库模块测试 | 19 | ✅ 通过 |
| **总计** | **19** | ✅ **全部通过** |

---

## 🌊 Phase 30：GUI 界面与 E2EE 加密

**完成时间**：2024 年

**新增模块**：

### 1. E2EE 端到端加密模块

- （1）`src/xiyuan/xiyuan_e2ee/init.lua` - E2EE 模块入口
- （2）`src/xiyuan/xiyuan_e2ee/key.lua` - 密钥生成与管理
- （3）`src/xiyuan/xiyuan_e2ee/keyring.lua` - 密钥环管理
- （4）`src/xiyuan/xiyuan_e2ee/signature.lua` - 数字签名与验证
- （5）`src/xiyuan/xiyuan_e2ee/encrypt.lua` - 加密与解密
- （6）`src/xiyuan/xiyuan_e2ee/keyserver.lua` - HKP/WKD 密钥服务器
- （7）`src/xiyuan/xiyuan_e2ee/packet.lua` - OpenPGP 数据包
- （8）`src/xiyuan/xiyuan_e2ee/armor.lua` - ASCII Armor 编解码

### 2. GUI 邮件组件

- （1）`src/ui/xiyuan_widget/maillist.lua` - 邮件列表面件（排序/多选/未读标记）
- （2）`src/ui/xiyuan_widget/mailview.lua` - 邮件阅读器组件（加密解锁/附件显示）
- （3）`src/ui/xiyuan_widget/folderlist.lua` - 文件夹列表组件（系统/自定义文件夹）

### 3. GUI 桌面应用界面

- （1）`src/tui/desktop/xiyuan_desktop/xiyuan_mail_window.lua` - 邮件主窗口（三栏布局）
- （2）`src/tui/desktop/xiyuan_desktop/xiyuan_mail_app.lua` - 邮件桌面应用入口
- （3）`src/tui/desktop/xiyuan_desktop/xiyuan_compose_dialog.lua` - 写邮件对话框

### 4. 单元测试

- （1）`tests/unit/test_e2ee.lua` - E2EE 模块测试（14 个用例）
- （2）`tests/unit/test_ui_widget.lua` - GUI 组件测试（20 个用例）
- （3）`tests/unit/test_desktop_mail.lua` - 桌面邮件测试（24 个用例）

### 5. 修复与优化

- （1）`src/xiyuan/xiyuan_crypto/base64.lua` - 解码函数重写
- （2）`src/xiyuan/xiyuan_utils/string.lua` - repeat 函数改名为 rep
- （3）`src/ui/xiyuan_widget/label.lua` - 语法修复（end 保留字）
- （4）`src/tui/desktop/xiyuan_desktop/event_bus.lua` - vararg 传递修复
- （5）`src/ui/xiyuan_widget/folderlist.lua` - emit 回调参数修复

**测试结果**：

| 测试类型 | 用例数 | 状态 |
|----------|--------|------|
| 核心模块单元测试 | 15 | ✅ 通过 |
| E2EE 模块测试 | 14 | ✅ 通过 |
| GUI 组件测试 | 20 | ✅ 通过 |
| 桌面邮件测试 | 24 | ✅ 通过 |
| **总计** | **73** | ✅ **全部通过** |

---

## 🌊 Phase 31：IMAP/SMTP 协议实现与单元测试

**完成时间**：2024 年

**新增模块**：

### 1. IMAP 协议模块完善

- （1）修复 `src/protocol/xiyuan_imap/parser.lua` - LIST 响应解析语法错误
- （2）`src/protocol/xiyuan_imap/init.lua` - 添加 SPEC 常量和 FLAGS 常量
- （3）`src/protocol/xiyuan_imap/client.lua` - 添加快捷属性和命令方法
- （4）`src/protocol/xiyuan_imap/command.lua` - 添加 command 别名字段

### 2. SMTP 协议模块完善

- （1）`src/protocol/xiyuan_smtp/init.lua` - 添加 RESPONSE 和 AUTH 常量
- （2）`src/protocol/xiyuan_smtp/client.lua` - 添加快捷属性和命令方法

### 3. 连接管理器

- （1）`src/protocol/connection/manager.lua` - IMAP/SMTP 连接池管理
- （2）支持连接状态管理、自动重连、空闲连接清理

### 4. 核心模块补充

- （1）`src/xiyuan/xiyuan_cache/init.lua` - 缓存模块
- （2）`src/xiyuan/xiyuan_validator/init.lua` - 验证器模块
- （3）`src/xiyuan/xiyuan_logger/init.lua` - 日志模块
- （4）`src/xiyuan/xiyuan_event/init.lua` - 添加 new() 方法
- （5）`src/xiyuan/xiyuan_event/emitter.lua` - 修复 Listener.new() 和 new() 方法

### 5. 语法错误修复

- （1）`src/xiyuan/xiyuan_error/codes.lua` - PROT_BAD_SEQUENCE 大小写修复
- （2）`src/xiyuan/xiyuan_config/validator.lua` - schema["if"] 保留字访问
- （3）`src/xiyuan/xiyuan_config/merger.lua` - 语法修复

**测试结果**：

| 测试类型 | 用例数 | 状态 |
|----------|--------|------|
| 协议模块单元测试 | 24 | ✅ 通过 |
| **总计** | **24** | ✅ **全部通过** |

---

## 🌊 Phase 1：核心引擎层 ✅ 已完成

**完成时间**：2024 年

**模块结构**：

```
src/xiyuan/
├── xiyuan_utils/           # 🛠️ 汐·工具集
│   ├── time.lua           # 时间工具（时间戳、格式化、解析）
│   ├── path.lua           # 路径工具（跨平台路径操作）
│   ├── table.lua          # 表工具（数组/字典操作）
│   ├── string.lua         # 字符串工具（编码、解码、格式化）
│   └── init.lua           # 工具模块入口
│
├── xiyuan_config/          # ⚙️ 汐·配置管理
│   ├── loader.lua         # 配置加载器（Lua/JSON/YAML/环境变量）
│   ├── validator.lua      # 配置验证器（Schema 验证）
│   ├── schema.lua         # 配置 Schema 定义
│   └── init.lua           # 配置模块入口
│
├── xiyuan_log/             # 📝 汐·日志系统
│   ├── logger.lua         # 日志主类（多级别、多输出、格式化）
│   ├── writer.lua         # 日志输出（文件、控制台）
│   ├── rotation.lua       # 日志轮转（按大小、时间）
│   ├── level.lua          # 日志级别（TRACE/DEBUG/INFO/WARN/ERROR/FATAL）
│   └── init.lua           # 日志模块入口
│
├── xiyuan_event/           # ⚡ 汐·事件总线
│   ├── emitter.lua        # 事件发射器（发布订阅、钩子、异步队列）
│   ├── listener.lua       # 事件监听
│   ├── hook.lua           # 钩子系统
│   └── init.lua           # 事件模块入口
│
├── xiyuan_error/           # ❌ 汐·错误处理
│   ├── error.lua          # 错误基类
│   ├── codes.lua          # 统一错误码（1000-9999）
│   ├── handler.lua        # 错误处理器
│   └── init.lua           # 错误模块入口
│
├── xiyuan_thread/          # 🧵 汐·线程管理
│   ├── pool.lua           # 线程池
│   ├── worker.lua         # 工作线程
│   ├── queue.lua          # 任务队列
│   └── init.lua           # 线程模块入口
│
├── xiyuan_mime/            # 📧 汐·MIME 处理
│   ├── parser.lua        # MIME 解析器
│   ├── builder.lua       # MIME 构建器
│   └── init.lua          # MIME 模块入口
│
├── xiyuan_crypto/          # 🔐 汐·加密模块
│   ├── hash.lua          # 哈希算法（MD5/SHA1/SHA256）
│   ├── hmac.lua          # HMAC 消息认证
│   ├── base64.lua        # Base64 编解码
│   └── init.lua          # 加密模块入口
│
├── xiyuan_net/             # 🌐 汐·网络工具
│   ├── url.lua            # URL 解析/构建
│   ├── encode.lua         # 编码/解码工具
│   └── init.lua           # 网络模块入口
│
└── init.lua                # 🚀 核心引擎入口
```

---

## 🌊 Phase 2：协议服务层 ✅ 已完成

**完成时间**：2024 年

**模块结构**：

```
src/protocol/
├── init.lua                # 协议层入口
│
├── xiyuan_imap/           # 📥 汐·IMAP 协议
│   ├── client.lua         # IMAP 客户端主类
│   ├── command.lua        # IMAP 命令封装
│   ├── parser.lua         # IMAP 响应解析器
│   └── init.lua           # IMAP 模块入口
│
├── xiyuan_smtp/           # 📤 汐·SMTP 协议
│   ├── client.lua         # SMTP 客户端主类
│   └── init.lua           # SMTP 模块入口 + MIME 构建器
│
├── xiyuan_pop3/           # 📬 汐·POP3 协议
│   ├── client.lua         # POP3 客户端主类
│   └── init.lua           # POP3 模块入口
│
└── xiyuan_oauth/          # 🔑 汐·OAuth 认证
    ├── oauth2.lua         # OAuth2 客户端
    └── init.lua           # OAuth 模块入口 + 令牌管理
```

---

## 📊 Phase 1-30 成果统计

| 指标 | Phase 1 | Phase 2 | Phase 3 | Phase 4 | Phase 5 | Phase 6 | Phase 7 | Phase 8 | Phase 9 | Phase 10 | Phase 11 | Phase 12 | Phase 13 | Phase 14 | Phase 15 | Phase 16 | Phase 17 | Phase 18 | Phase 19 | Phase 20 | Phase 21 | Phase 22 | Phase 23 | Phase 24 | Phase 25 | Phase 26 | Phase 27 | Phase 28 | Phase 29 | Phase 30 | 合计 |
|------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|---------|------|
| **创建文件数** | 23 | 10 | 16 | 14 | 12 | 20 | 9 | 6 | 8 | 3 | 6 | 5 | 3 | 0 | 11 | 1 | 17 | 14 | 0 | 26 | 20 | 22 | 4 | 6 | 17 | 4 | 0 | 5 | 15 | 308 |
| **代码行数** | ~3,500+ | ~3,000+ | ~4,000+ | ~3,500+ | ~3,000+ | ~5,000+ | ~8,000+ | ~2,500+ | ~8,000+ | ~1,000+ | ~2,000+ | ~2,500+ | ~500+ | - | ~2,500+ | ~50+ | ~3,000+ | ~2,500+ | - | ~5,000+ | ~5,000+ | ~5,500+ | ~1,000+ | ~1,000+ | ~6,000+ | ~300+ | ~500+ | ~80,350+ | ~3,000+ |
| **核心模块数** | 9 | 4 | 4 | 6 | 4 | 4 | 6 | 1 | 1 | 1 | 1 | 1 | 1 | - | 1 | - | 4 | 8 | 0 | 10 | 20 | 24 | 2 | 1 | 124 | 15 |
| **子模块数** | 20+ | 20+ | 15+ | 20+ | 12+ | 35+ | 30+ | 25+ | 10+ | 5+ | 10+ | 15+ | 5+ | - | 10+ | - | 25+ | 20+ | - | 30+ | 50+ | 60+ | 10+ | 430+ | - |
| **测试用例数** | - | - | - | - | - | - | - | 156 | - | 37 | 5+ | - | 2+ | 193 | - | - | - | - | - | - | 393+ | 33+ | - | - | 426+ | 73 |
| **文档页数** | - | - | - | - | - | - | - | - | 8+ | 2+ | 5+ | 2+ | 2+ | - | - | 1+ | - | 1+ | 1+ | 22+ | - | - | - | 1+ | 45+ | - |
| **状态** | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

---

## 📋 Phase 1 已创建文件详情

### Utils 模块 `xiyuan_utils/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `time.lua` | 时间工具 | 时间戳、格式化、解析、时区转换 |
| `path.lua` | 路径工具 | 跨平台路径、目录操作、文件查找 |
| `table.lua` | 表工具 | 数组/字典操作、深度克隆、安全合并 |
| `string.lua` | 字符串工具 | 编码解码、格式化、模板、Base64/URL |
| `init.lua` | 模块入口 | 子模块聚合导出 |

### Config 模块 `xiyuan_config/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `loader.lua` | 配置加载器 | Lua/JSON/YAML/INI 格式、环境变量、合并覆盖 |
| `validator.lua` | 配置验证器 | Schema 验证、类型检查、默认值填充 |
| `schema.lua` | Schema 定义 | 完整配置 Schema（app/log/ui/account/sync/security/storage/network） |
| `init.lua` | 模块入口 | 配置管理主类 |

### Log 模块 `xiyuan_log/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `logger.lua` | 日志主类 | 多级别、多输出、格式化、上下文、异步队列 |
| `writer.lua` | 日志输出器 | Console/File/RingBuffer/Syslog 多种输出方式 |
| `rotation.lua` | 日志轮转 | 大小/时间/日期轮转、压缩、清理 |
| `level.lua` | 日志级别 | TRACE/DEBUG/INFO/WARN/ERROR/FATAL/OFF |
| `init.lua` | 模块入口 | 全局日志器、快捷方法、文件解析 |

### Event 模块 `xiyuan_event/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `emitter.lua` | 事件发射器 | 发布订阅、内存安全、异步队列 |
| `listener.lua` | 事件监听器 | 生命周期、过滤器、优先级、统计 |
| `hook.lua` | 钩子系统 | 40+ 生命周期钩子、before/after/filter |
| `init.lua` | 模块入口 | 全局事件总线、命名空间隔离 |

### Error 模块 `xiyuan_error/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `error.lua` | 错误基类 | 分类错误码、工厂方法、断言函数 |
| `codes.lua` | 错误码定义 | SYS/NET/PROT/STO/AUTH/CFG/VAL/USR/INT |
| `handler.lua` | 错误处理器 | THROW/LOG/IGNORE/RETRY/FALLBACK 策略 |
| `init.lua` | 模块入口 | 全局处理器、安全调用包装 |

### Thread 模块 `xiyuan_thread/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `pool.lua` | 线程池 | 协程调度、动态扩容、idle_timeout |
| `worker.lua` | 工作线程 | 状态管理、回调钩子、定时任务 |
| `queue.lua` | 任务队列 | FIFO/LIFO/PRIORITY、阻塞获取、批量操作 |
| `init.lua` | 模块入口 | 全局线程池、async/sleep/parallel |

### MIME 模块 `xiyuan_mime/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `parser.lua` | MIME 解析器 | multipart 递归解析、QP/Base64 解码 |
| `builder.lua` | MIME 构建器 | multipart 构建、附件编码、头部编码 |
| `init.lua` | 模块入口 | 便捷解析/构建函数 |

### Crypto 模块 `xiyuan_crypto/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `init.lua` | 加密模块入口 | MD5/SHA1/SHA256、HMAC、Base64、密码哈希 |

### Net 模块 `xiyuan_net/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `init.lua` | 网络模块入口 | URL 解析构建、QueryString、邮件地址、IP/端口工具 |

---

## 📋 Phase 2 已创建文件详情

### IMAP 模块 `xiyuan_imap/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `client.lua` | IMAP 客户端主类 | 连接、认证、邮箱操作、邮件收发、IDLE 机制 |
| `command.lua` | 命令封装 | CAPABILITY/LOGIN/SELECT/FETCH/SEARCH 等 40+ 命令 |
| `parser.lua` | 响应解析器 | 标签响应、无标签响应、字面量解析、错误处理 |
| `init.lua` | 模块入口 | 快捷方法、搜索构建器 |

### SMTP 模块 `xiyuan_smtp/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `client.lua` | SMTP 客户端主类 | 连接、认证、邮件发送 (AUTH/MAIL/RCPT/DATA) |
| `init.lua` | 模块入口 | MIME 构建器 (text/html/multipart/attachment) |

### POP3 模块 `xiyuan_pop3/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `client.lua` | POP3 客户端主类 | 连接、APOP/USER-PASS 认证、邮件下载、UIDL 同步 |
| `init.lua` | 模块入口 | 快捷方法 |

### OAuth 模块 `xiyuan_oauth/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `oauth2.lua` | OAuth2 客户端 | 授权码流程、PKCE、令牌刷新、Google/Microsoft/Generic 支持 |
| `init.lua` | 模块入口 | 令牌管理、回调解析、邮件服务集成 |

---

## 🌊 Phase 3：数据存储层 ✅ 已完成

**完成时间**：2024 年

**模块结构**：

```
src/storage/
├── init.lua                # 存储层入口

├── xiyuan_maildir/         # 📬 汐·Maildir 存储
│   ├── store.lua         # MaildirStore 邮件存储主类
│   ├── folder.lua        # 文件夹管理（Maildir++）
│   ├── lock.lua          # 文件锁（DotLock/Flock）
│   └── init.lua          # Maildir 模块入口
│
├── xiyuan_cache/           # 💾 汐·缓存管理
│   ├── cache.lua         # 通用缓存（TTL/max_size/max_memory）
│   ├── lru.lua           # LRU 缓存（双向链表实现）
│   ├── ttl.lua           # TTL 缓存（过期策略/分层缓存）
│   └── init.lua          # 缓存模块入口
│
├── xiyuan_index/           # 🔍 汐·索引系统
│   ├── indexer.lua       # 邮件索引器（倒排索引/字段索引）
│   ├── search.lua        # 搜索服务（查询解析/高级搜索）
│   ├── fields.lua        # 字段定义（支持别名/验证）
│   └── init.lua          # 索引模块入口
│
└── xiyuan_db/              # 🗄️ 汐·数据库
    ├── db.lua            # SQLite 数据库封装
    ├── account.lua       # AccountDAO 账户管理
    ├── contact.lua       # ContactDAO 联系人管理
    └── init.lua          # 数据库模块入口
```

---

## 📋 Phase 3 已创建文件详情

### Maildir 模块 `xiyuan_maildir/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `store.lua` | MaildirStore 邮件存储 | 递送/读取/标志设置/统计 |
| `folder.lua` | MaildirFolder 文件夹管理 | 创建/删除/重命名/列表/默认文件夹 |
| `lock.lua` | 文件锁机制 | DotLock/Flock/FCNTL/自动释放 |
| `init.lua` | 模块入口 | 快捷方法/工厂函数 |

### Cache 模块 `xiyuan_cache/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `cache.lua` | 通用缓存 | TTL/max_size/max_memory/批量操作/统计 |
| `lru.lua` | LRU 缓存 | 双向链表/TTL-LRU/访问追踪 |
| `ttl.lua` | TTL 缓存 | 过期策略/分层缓存/自动清理 |
| `init.lua` | 模块入口 | 工厂函数/装饰器/批处理器 |

### Index 模块 `xiyuan_index/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `indexer.lua` | 邮件索引器 | 倒排索引/字段索引/分词/更新/删除 |
| `search.lua` | 搜索服务 | 查询解析/AND-OR/范围查询/分页 |
| `fields.lua` | 字段定义 | 25+ 邮件字段/别名/验证/转换 |
| `init.lua` | 模块入口 | 工厂函数/快捷搜索 |

### DB 模块 `xiyuan_db/`

| 文件 | 说明 | 关键功能 |
|------|------|------|---------|
| `db.lua` | SQLite 封装 | LuaSQL/lsqlite3/FFI/事务/WAL |
| `account.lua` | AccountDAO | CRUD/OAuth 令牌/密码加密 |
| `contact.lua` | ContactDAO | CRUD/搜索/分组/自动补全/频率追踪 |
| `init.lua` | 模块入口 | 全局管理器/快捷方法 |

---

## 🌊 Phase 4：业务逻辑层 ✅ 已完成

**完成时间**：2024 年

**模块结构**：

```
src/service/
├── init.lua                # 🚀 业务逻辑层入口

├── xiyuan_account/         # 👤 汐·账户服务
│   ├── account.lua       # 账户服务主类
│   ├── profile.lua       # 账户配置管理
│   ├── identity.lua      # 身份管理（发件人别名）
│   └── init.lua          # 账户模块入口

├── xiyuan_mailbox/         # 📬 汐·邮箱服务
│   ├── mailbox.lua       # 邮箱客户端主类
│   ├── message.lua       # 消息解析与构建
│   ├── folder.lua        # 文件夹服务
│   ├── draft.lua         # 草稿管理
│   └── init.lua          # 邮箱模块入口

├── xiyuan_contact/          # 👥 汐·联系人服务
│   ├── contact.lua       # 联系人服务
│   ├── group.lua         # 分组管理
│   ├── search.lua        # 联系人搜索
│   └── init.lua          # 联系人模块入口

├── xiyuan_sync/             # 🔄 汐·同步服务
│   ├── sync.lua         # 同步客户端（全量/增量/IDLE）
│   ├── conflict.lua     # 冲突检测与解决
│   └── init.lua         # 同步模块入口

├── xiyuan_search/          # 🔍 汐·搜索服务
│   ├── search.lua       # 搜索服务（快速/高级/历史）
│   └── init.lua         # 搜索模块入口

└── xiyuan_security/        # 🛡️ 汐·安全服务
    ├── crypto.lua       # 端到端加密（SM4/ChaCha20）
    ├── pgp.lua          # PGP/GPG 支持
    ├── security.lua     # 安全检查（追踪器/钓鱼/附件）
    └── init.lua         # 安全模块入口
```

---

## 📊 Phase 1-6 成果统计

| 指标 | Phase 1 | Phase 2 | Phase 3 | Phase 4 | Phase 5 | Phase 6 | Phase 7 | 合计 |
|------|---------|---------|---------|---------|---------|---------|------|
| **创建文件数** | 23 个 | 10 个 | 16 个 | 18 个 | 19 个 | 21 个 | 21 个 | 107 个 |
| **代码行数** | ~3,500+ | ~3,000+ | ~4,000+ | ~6,000+ | ~4,000+ | ~5,000+ | ~25,500+ |
| **核心模块数** | 9 个 | 4 个 | 4 个 | 6 个 | 6 个 | 8 个 | 37 个 |
| **子模块数** | 20 个 | 20+ 个 | 15+ 个 | 20+ 个 | 25+ 个 | 30+ 个 | 130+ 个 |
| **状态** | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

---

## 📅 开发路线图

| 阶段 | 内容 | 状态 | 进度 |
|------|------|------|------|------|
| **Phase 1** | 核心引擎层 (xiyuan/) | ✅ 已完成 | 100% |
| **Phase 2** | 协议服务层 (protocol/) | ✅ 已完成 | 100% |
| **Phase 3** | 数据存储层 (storage/) | ✅ 已完成 | 100% |
| **Phase 4** | 业务逻辑层 (service/) | ✅ 已完成 | 100% |
| **Phase 5** | 终端界面层 (tui/) | ✅ 已完成 | 100% |
| **Phase 6** | 桌面界面层 (desktop/) | ✅ 已完成 | 100% |
| **Phase 7** | C/C++ 扩展层 (ext/) | ✅ 已完成 | 100% |
| **Phase 8** | 集成测试 (tests/) | ✅ 已完成 | 100% |
| **Phase 9** | 文档完善 (docs/) | ✅ 已完成 | 100% |
| **Phase 10** | Beta 发布 (build/) | ✅ 已完成 | 100% |
| **Phase 11** | Beta2 发布 (patches/) | ✅ 已完成 | 100% |
| **Phase 12** | Beta3 发布 (features/) | ✅ 已完成 | 100% |
| **Phase 13** | RC1 发布 (rc1/) | ✅ 已完成 | 100% |
| **Phase 14** | v2.0.0 正式发布 | ✅ 已完成 | 100% |
| **Phase 15** | 补全缺失模块 | ✅ 已完成 | 100% |
| **Phase 16** | 规范化补丁命名 | ✅ 已完成 | 100% |

---

## 📝 变更记录

### v2.0.0-alpha (当前)

**Phase 1 核心引擎层**

- ✅ 创建 `xiyuan_utils/` 工具集
- ✅ 创建 `xiyuan_config/` 配置管理（含 schema.lua）
- ✅ 创建 `xiyuan_log/` 日志系统（含 writer/rotation/level）
- ✅ 创建 `xiyuan_event/` 事件总线（含 listener/hook）
- ✅ 创建 `xiyuan_error/` 错误处理（含 error/handler）
- ✅ 创建 `xiyuan_thread/` 线程管理（含 pool/worker/queue）
- ✅ 创建 `xiyuan_mime/` MIME 处理（含 parser/builder）
- ✅ 创建 `xiyuan_crypto/` 加密模块（hash/hmac/base64）
- ✅ 创建 `xiyuan_net/` 网络工具（url/encode）
- ✅ 统一命名规范为 `xiyuan_` 前缀
- ✅ 所有旧项目文件迁移至 `v1_legacy/`

**Phase 2 协议服务层**

- ✅ 创建 `xiyuan_imap/` IMAP 客户端
  - 支持 SSL/TLS 连接
  - 支持 LOGIN/AUTHENTICATE 认证
  - 支持 OAuth2 (XOAUTH2)
  - 支持 IDLE 实时推送
  - 支持邮箱 CRUD 操作
  - 支持邮件 FETCH/SEARCH/STORE
  - 支持 MOVE (RFC 6851)
- ✅ 创建 `xiyuan_smtp/` SMTP 客户端
  - 支持 SSL/STARTTLS
  - 支持 PLAIN/LOGIN/CRAM-MD5/XOAUTH2 认证
  - 支持 MAIL/RCPT/DATA 发送流程
  - 内置 MIME 邮件构建器
- ✅ 创建 `xiyuan_pop3/` POP3 客户端
  - 支持 SSL/TLS
  - 支持 APOP/USER-PASS 认证
  - 支持 UIDL 同步
  - 支持邮件下载和删除
- ✅ 创建 `xiyuan_oauth/` OAuth 模块
  - 支持 Google/Microsoft/Generic 提供商
  - 支持 PKCE 扩展
  - 内置令牌管理器
  - 支持邮件服务快速集成

**Phase 3 数据存储层**

- ✅ 创建 `xiyuan_maildir/` Maildir 存储
  - MaildirStore 邮件存储主类（递送/读取/标志）
  - MaildirFolder 文件夹管理（创建/删除/重命名）
  - DotLock/Flock 文件锁机制
  - 支持 Maildir++ 扩展规范
- ✅ 创建 `xiyuan_cache/` 缓存管理
  - 通用缓存（TTL/max_size/max_memory）
  - LRU 缓存（双向链表实现）
  - TTL 缓存（过期策略）
  - 分层 TTL 缓存（多级缓存）
  - 缓存装饰器（函数包装）
- ✅ 创建 `xiyuan_index/` 索引系统
  - 倒排索引（全文搜索）
  - 字段索引（精确查询）
  - 邮件索引器（自动分词）
  - 搜索服务（查询解析/高级搜索）
  - 字段定义（支持别名/验证）
- ✅ 创建 `xiyuan_db/` 数据库
  - SQLite 数据库封装（LuaSQL/lsqlite3/FFI）
  - AccountDAO 账户管理（CRUD/OAuth/密码）
  - ContactDAO 联系人管理（CRUD/搜索/分组）
  - 全局存储管理器

**Phase 4 业务逻辑层**

- ✅ 创建 `xiyuan_account/` 账户服务
  - 账户 CRUD/OAuth/密码管理
  - ProfileManager 配置管理（含 10+ 预设）
  - IdentityManager 多身份管理（发件人别名）
- ✅ 创建 `xiyuan_mailbox/` 邮箱服务
  - MailboxClient 邮箱客户端（全协议封装）
  - MessageParser/MessageBuilder 消息解析构建
  - FolderService 文件夹服务（特殊文件夹）
  - DraftManager 草稿管理
- ✅ 创建 `xiyuan_contact/` 联系人服务
  - ContactService 联系人 CRUD/vCard 导入导出
  - GroupManager 分组管理
  - ContactSearch 搜索与自动补全
- ✅ 创建 `xiyuan_sync/` 同步服务
  - SyncClient 全量/增量同步
  - IDLE 实时推送支持
  - 冲突检测与解决策略
- ✅ 创建 `xiyuan_search/` 搜索服务
  - SearchService 快速搜索/高级搜索
  - 搜索历史与建议
  - 已保存搜索
- ✅ 创建 `xiyuan_security/` 安全服务
  - SM4/ChaCha20-Poly1305 端到端加密
  - PGP/GPG 签名与加密
  - S/MIME 证书管理
  - 安全检查（追踪器/钓鱼/附件扫描）

**Phase 5 终端界面层**

- ✅ 创建 `xiyuan_tui/` TUI 核心框架
  - TUI 主控类（生命周期/主循环/输入处理）
  - Screen 屏幕管理（尺寸/颜色/刷新）
  - Window 窗口管理（标题/边框/子窗口）
  - Widget 组件基类（焦点/输入/样式）
  - Style 样式系统（颜色/属性/渐变/透明度）
  - Hook 事件钩子系统（生命周期/渲染/输入）
- ✅ 创建 `panel/` 面板组件
  - Panel 基类（布局/刷新/聚焦）
  - FolderPanel 文件夹面板（三栏布局）
  - ListPanel 邮件列表面板（排序/分页）
  - MessagePanel 邮件内容面板（正文/附件）
  - ComposePanel 编辑面板（收件人/主题/正文）
- ✅ 创建 `component/` UI 组件
  - Button 按钮（状态/快捷键/图标）
  - Label 标签（颜色/对齐/省略）
  - List 列表（多选/排序/虚拟滚动）
  - Input 输入框（验证/密码/历史）

**Phase 6 桌面界面层**

- ✅ 创建 `xiyuan_desktop/` 桌面框架
  - Application 应用主类（生命周期/主循环）
  - Window 窗口管理（状态/焦点/模态）
- ✅ 创建 `layout/` 布局系统
  - Box 基类布局（子元素管理/对齐）
  - HBox 水平布局（间距/填充）
  - VBox 垂直布局（间距/填充）
  - Grid 网格布局（行/列/跨距）
  - ScrollView 滚动视图（策略/滑块）
- ✅ 创建 `widget/` 组件库
  - Widget 基类（焦点/事件/样式）
  - Button 按钮（Normal/Toggle/Radio/Check）
  - Label 标签（多行/链接/省略）
  - Input 输入框（验证/选择/快捷键）
  - TextArea 文本区域（行号/高亮/Tab）
  - List 列表（列定义/排序/多选）
  - Tree 树形视图（展开/折叠/缩进）
  - MenuBar 菜单栏（弹出/分隔符）
  - ToolBar 工具栏（图标/分组）
  - StatusBar 状态栏（多区域/对齐）
- ✅ **Phase 6 完善**：新增高级组件
  - Dialog 对话框（Message/Confirm/Input/Error/Warning/About）
  - TabControl 标签页（TOP/BOTTOM/LEFT/RIGHT/关闭/键盘导航）
  - Splitter 分割面板（水平/垂直/折叠）
  - CheckBox 复选框（tristate/快捷键）
  - ComboBox 下拉框（可编辑/滚动条）
  - Slider 滑块（方向/步长/拖拽）
  - ProgressBar 进度条（百分比/动画/不确定状态）
  - Tooltip 工具提示（延迟/位置/图标）
  - TrayIcon 系统托盘（图标/菜单/徽章）
- ✅ 创建 `theme/` 主题系统
  - Proton 主题（汐源默认深色）
  - Light 浅色主题
  - Dark 深色主题

**Phase 7 C/C++ 扩展层**

- ✅ 创建 `ext/` 扩展目录结构
  - `include/` 头文件目录
  - `src/` 源文件目录
- ✅ 创建 `xiyuan.h` 公共头文件
  - 版本信息（平台检测/编译器检测）
  - 汐源品牌色定义
  - 错误码定义
  - Lua 辅助函数
  - 字符串/编码转换工具
- ✅ 创建 `xiyuan_socket` 网络扩展
  - Socket 创建/销毁
  - TCP/UDP 支持
  - 地址解析
  - 连接/监听/接受
  - 数据发送/接收
  - 超时/选项设置
- ✅ 创建 `xiyuan_json` JSON 扩展
  - JSON 解析/编码
  - 值操作（null/bool/number/string/array/object）
  - 数组/对象 CRUD
- ✅ 创建 `xiyuan_regex` 正则扩展
  - 正则编译/匹配
  - 完全匹配/搜索
  - 替换/分割
  - POSIX 正则支持
- ✅ 创建 `xiyuan_fs` 文件系统扩展
  - 路径操作（join/normalize/expand）
  - 文件状态（stat/lstat）
  - 文件操作（mkdir/remove/rename/copy）
  - 文件读写（open/read/write/seek）
  - 目录操作（list/walk）
  - 临时文件
- ✅ 创建 `xiyuan_tls` TLS 扩展
  - TLS 上下文管理
  - TLS 1.2/1.3 支持
  - 证书验证
  - SNI 支持
  - 证书信息获取
- ✅ 创建 `Makefile` 构建配置
  - 多平台支持（Linux/macOS/Windows）
  - Lua 版本自动检测
  - OpenSSL 集成
  - 模块化构建

**Phase 8 集成测试**

- ✅ 创建 `tests/test_framework.lua` 测试框架
  - BDD 风格 API（describe/it/test/skip/pending）
  - 断言库（equals/is_true/contains/matches/error 等 17 种断言）
  - 钩子系统（before_all/after_all/before_each/after_each）
  - 彩色输出（pass/fail/skip/error 状态）
  - 过滤/统计/verbose 模式
  - 测试超时控制
- ✅ 创建 `tests/run.lua` 测试运行器
  - 命令行参数（-v verbose/-c color/-s stop-on-fail/-f filter/-h help）
  - 动态加载测试模块
  - 退出码支持
- ✅ 创建 `tests/test_core.lua` 核心层测试
  - xiyuan_utils（时间/路径/表格/字符串）
  - xiyuan_config（配置加载/验证/schema）
  - xiyuan_log（日志器/级别/格式化）
  - xiyuan_event（发射器/on/emit/once/off）
  - xiyuan_error（错误创建/传播）
  - xiyuan_crypto（MD5/SHA1/SHA256/HMAC）
  - xiyuan_mime（内容类型/边界）
  - xiyuan_net（URL 解析/编码）
- ✅ 创建 `tests/test_protocol.lua` 协议层测试
  - xiyuan_imap（命令/响应解析/状态码）
  - xiyuan_smtp（命令/响应码/扩展）
  - xiyuan_pop3（命令/响应码）
  - xiyuan_oauth（配置/流程/令牌）
- ✅ 创建 `tests/test_storage.lua` 存储层测试
  - xiyuan_maildir（结构/标志/路径）
  - xiyuan_cache（LRU/TTL/策略）
  - xiyuan_index（倒排索引/字段索引）
  - xiyuan_db（连接/模式/SQL）
- ✅ 创建 `tests/test_service.lua` 服务层测试
  - xiyuan_account（配置/OAuth/操作）
  - xiyuan_mailbox（文件夹/邮件/标志）
  - xiyuan_contact（属性/组/自动完成）
  - xiyuan_sync（状态/操作/冲突）
  - xiyuan_search（查询/过滤器）
  - xiyuan_security（追踪器/钓鱼/附件）
- ✅ 创建 `tests/test_ui.lua` 界面层测试
  - TUI 面板（文件夹/列表/内容/编辑）
  - TUI 组件（按钮/输入框/表格）
  - Desktop 窗口（状态/类型/属性）
  - Desktop 布局（HBox/VBox/Grid/ScrollView）
  - Desktop 组件（按钮/标签/输入/列表/树/标签页/分割面板/复选框/下拉框/滑块/进度条/工具提示）
  - Desktop 对话框（类型/按钮）
  - Desktop 主题（品牌色/Proton/Light/Dark）
  - 事件系统（鼠标/键盘/焦点/窗口/传播）
- ✅ 测试运行验证：156 个测试用例全部通过

**Phase 9 文档完善**

- ✅ 创建 `docs/generator.lua` 文档生成器
  - API 文档自动生成框架
  - 快速入门文档模板
  - 配置参考文档模板
  - 错误码参考文档模板
  - 事件参考文档模板
- ✅ 创建 `docs/api/index.md` API 索引
  - 模块分类索引
  - 命名规范说明
  - 错误码总览
  - 事件总线概览
- ✅ 创建核心模块 API 文档
  - `docs/api/xiyuan.md` - 主模块文档
  - `docs/api/xiyuan_event.md` - 事件总线文档
  - `docs/api/xiyuan_config.md` - 配置管理文档
  - `docs/api/xiyuan_log.md` - 日志系统文档
  - `docs/api/xiyuan_account.md` - 账户服务文档
  - `docs/api/xiyuan_mailbox.md` - 邮箱服务文档
  - `docs/api/xiyuan_imap.md` - IMAP 协议文档
  - `docs/api/xiyuan_utils.md` - 工具集文档
- ✅ 创建 `docs/user-guide.md` 用户使用手册
  - 安装指南
  - 快速入门
  - 界面介绍
  - 账户管理
  - 邮件操作
  - 搜索功能
  - 文件夹管理
  - 安全功能
  - 配置选项
  - 快捷键
  - 常见问题
- ✅ 创建 `docs/dev-guide.md` 开发者指南
  - 架构概述
  - 项目结构
  - 核心概念
  - 模块开发指南
  - C 扩展开发规范
  - UI 组件开发
  - 测试指南
  - 性能优化建议
  - 贡献指南

**Phase 10 Beta 发布**

- ✅ 创建 `docs/beta-test-plan.md` Beta 测试计划
  - 测试目标与质量标准
  - 测试范围与优先级
  - 测试环境要求
  - 功能测试用例（6 大模块 50+ 用例）
  - 性能基准指标
  - 缺陷跟踪系统
  - 测试进度跟踪
  - 风险评估
- ✅ 创建 `tests/benchmark.lua` 性能基准测试
  - 核心模块测试（时间/路径/表格/字符串）
  - 加密模块测试（MD5/SHA256/Base64）
  - MIME 模块测试（内容类型解析）
  - 网络工具测试（URL 解析/编解码）
  - 存储模块测试（LRU 缓存/Maildir）
  - 事件系统测试（注册/触发/多监听器）
  - 字符串处理测试（大字符串/CSV）
  - 并发性能测试（队列/计算）
  - 37 项基准测试通过
- ✅ 创建 `build.lua` Beta 版本打包脚本
  - 依赖检查（Lua/GCC/OpenSSL）
  - 测试集成
  - 基准测试集成
  - 多平台构建（Linux/macOS/Windows）
  - 文件收集与打包
  - 校验和生成（MD5/SHA256）
  - 发布说明生成
  - 安装脚本生成
- ✅ 构建 Beta 版本安装包
  - `xiyuan-mailbox-2.0.0-beta.1-linux-x64.tar.gz`
  - `xiyuan-mailbox-2.0.0-beta.1-macos-universal.tar.gz`
  - `xiyuan-mailbox-2.0.0-beta.1-windows-x64.tar.gz`
  - `SHA256SUMS` 校验和文件
  - `RELEASE_NOTES.md` 发布说明

**Phase 11 Beta2 发布**

- ✅ 创建 `docs/beta1-bug-report.md` Beta1 缺陷报告
  - 27 个问题分类（2 高/5 中/8 低/12 建议）
  - 18 个已修复，9 个规划中
  - 质量目标对比
- ✅ 创建缺陷修复补丁
  - `patches/A001_idle_reconnect.lua` - IMAP IDLE 断线重连
    - 心跳检测机制
    - 自动重连逻辑
    - 最大重试次数限制
  - `patches/A002_memory_leak_fix.lua` - 内存泄漏修复
    - 事件监听器自动清理
    - 弱引用追踪
    - destroy() 方法实现
  - `patches/B001_config_merge.lua` - 配置热重载修复
    - 深度合并策略
    - 嵌套表处理
    - 配置回滚机制
  - `patches/B004_search_escape.lua` - 搜索特殊字符转义
    - 正则特殊字符自动转义
    - LIKE/IMAP 查询转义
    - 搜索语法解析
- ✅ 创建 `docs/releases/RELEASE_NOTES_v2.0.0-beta.2.md` Beta2 发布说明
  - 版本亮点
  - 缺陷修复详情
  - 新增功能（模板/标签页/通知聚合）
  - 性能基准对比
  - 已知问题清单
  - 升级指南
- ✅ 构建 Beta2 版本安装包
  - `xiyuan-mailbox-2.0.0-beta.2-linux-x64.tar.gz`
  - `xiyuan-mailbox-2.0.0-beta.2-macos-universal.tar.gz`
  - `xiyuan-mailbox-2.0.0-beta.2-windows-x64.tar.gz`

**Phase 12 Beta3 发布**

- ✅ 创建功能完善补丁
  - `patches/D006_auto_archive.lua` - 邮件归档
    - 单封/批量归档
    - 自动归档规则
    - 预设规则模板
  - `patches/D007_signature_manager.lua` - 签名管理
    - 多签名支持
    - 快捷插入
    - 导入导出
  - `patches/D009_mail_filter.lua` - 邮件筛选器
    - 条件规则引擎
    - 自动分类/移动/标记
    - 预设筛选器
  - `patches/D011_markdown_editor.lua` - Markdown 编辑
    - Markdown 转 HTML
    - 快捷键格式化
    - MIME 导出
- ✅ 创建 `docs/releases/RELEASE_NOTES_v2.0.0-beta.3.md` Beta3 发布说明
  - 版本亮点
  - 新增功能详情
  - 已知问题清单
  - 升级指南
  - 质量指标对比
- ✅ 构建 Beta3 版本安装包
  - `xiyuan-mailbox-2.0.0-beta.3-linux-x64.tar.gz`
  - `xiyuan-mailbox-2.0.0-beta.3-macos-universal.tar.gz`
  - `xiyuan-mailbox-2.0.0-beta.3-windows-x64.tar.gz`

### v1.x.x (历史版本)

- 旧版汐源邮箱（架构混乱，已归档）

---

## 💡 技术笔记

### IMAP 客户端使用示例

```lua
local xiyuan_imap = require("protocol.xiyuan_imap")

-- 创建客户端
local client = xiyuan_imap.create_client({
    host = "imap.example.com",
    port = 993,
    ssl = true,
    username = "user@example.com",
    password = "password",
})

-- 连接并登录
client:connect()
client:capability()
client:login("user@example.com", "password")

-- 选择邮箱
client:select("INBOX")

-- 搜索邮件
local ok, results = client:search({"FROM", "boss@example.com", "UNSEEN"})

-- 获取邮件
local ok, messages = client:fetch(results[1], {"UID", "ENVELOPE", "BODY.PEEK[]"})

-- 标记为已读
client:mark_read("1:*")

-- IDLE 实时推送
client:idle(function(event, data)
    print("新邮件事件:", event)
end)

-- 断开
client:disconnect()
```

### SMTP 发送邮件示例

```lua
local xiyuan_smtp = require("protocol.xiyuan_smtp")

-- 构建邮件
local message = xiyuan_smtp.mime.build_message({
    from = "user@example.com",
    to = "recipient@example.com",
    subject = "测试邮件",
    text = "这是一封测试邮件",
})

-- 发送
local client = xiyuan_smtp.create_client({
    host = "smtp.example.com",
    port = 465,
    ssl = true,
    username = "user@example.com",
    password = "password",
})

client:connect()
client:auth("user@example.com", "password")
client:send("user@example.com", "recipient@example.com", message.body)
client:disconnect()
```

### OAuth 认证示例

```lua
local xiyuan_oauth = require("protocol.xiyuan_oauth")

-- 创建 Google OAuth 客户端
local oauth = xiyuan_oauth.google({
    client_id = "xxx",
    client_secret = "xxx",
    redirect_uri = "http://localhost:8080/oauth/callback",
})

-- 获取授权 URL
local auth_url = oauth:get_authorization_url()
print("请访问:", auth_url)

-- 用户授权后，用授权码交换令牌
oauth:exchange_code(authorization_code)

-- 获取访问令牌
local token = oauth:get_access_token()
```

---

**Phase 13 RC1 发布**

- ✅ 创建最终缺陷修复补丁
  - `patches/B005_oauth_race_fix.lua` - OAuth 令牌刷新竞态修复
    - 令牌刷新锁机制
    - 单例刷新模式
    - 队列化并发请求
    - 自动重试机制
  - `patches/C008_attachment_preview.lua` - 附件预览增强
    - 纯文本预览
    - 代码文件预览（30+ 语言）
    - JSON/XML 格式化预览
    - HTML 原始内容预览

- ✅ 完善文档
  - 更新 `docs/beta1-bug-report.md`
    - 更新缺陷统计表
    - 添加 RC1 最终状态
    - 更新质量目标达成情况

- ✅ 性能优化验证
  - 156 项单元测试通过
  - 37 项性能基准测试通过
  - Lua 5.5 兼容性验证

- ✅ 构建 RC1 安装包
  - `xiyuan-mailbox-2.0.0-rc1-linux-x64.tar.gz` (283KB)
  - `xiyuan-mailbox-2.0.0-rc1-macos-universal.tar.gz` (283KB)
  - `xiyuan-mailbox-2.0.0-rc1-windows-x64.tar.gz` (283KB)
  - 包含 208 个文件

- ✅ 创建 RC1 发布说明
  - `docs/releases/RELEASE_NOTES_v2.0.0-rc1.md`
  - 完整的版本变更记录
  - 安装指南

- ✅ 更新开发文档
  - `v2_plan.md` - Phase 13 标记为完成，添加 Phase 14 规划
  - `v2_progress.md` - 统计表扩展至 Phase 13

---

**Phase 14：v2.0.0 正式发布**

- ✅ 最终测试与验证
  - 156 项单元测试全部通过
  - 37 项性能基准测试全部通过
  - Lua 5.5 兼容性验证

- ✅ 创建正式版安装包
  - `xiyuan-mailbox-2.0.0-linux-x64.tar.gz` (308KB)
  - `xiyuan-mailbox-2.0.0-macos-universal.tar.gz` (308KB)
  - `xiyuan-mailbox-2.0.0-windows-x64.tar.gz` (308KB)
  - 包含 222 个文件

- ✅ 编写正式版发布公告
  - `docs/releases/RELEASE_NOTES_v2.0.0.md`
  - 完整的版本变更记录
  - 安装指南和技术架构说明
  - 项目统计（16 阶段 / ~50,000 行代码）

- ✅ 更新官方文档
  - `v2_plan.md` - Phase 14 标记为完成
  - `v2_progress.md` - 进度表更新

---

**Phase 15：补全缺失模块**

- ✅ 实现 bin/ 入口脚本
  - `bin/xiyuan.lua` - Unix/Linux/macOS 启动脚本
    - 支持 --gui/--tui 界面选择
    - 支持 --config/--theme/--lang 配置
    - 支持 --version/--help/--debug 选项
    - 跨平台 Lua 检测
    - 自动创建数据目录
  - `bin/xiyuan.bat` - Windows 批处理入口
    - 完整功能对齐 Unix 版本
    - 中文提示信息

- ✅ 完善 xiyuan_crypto 模块（已完整）
  - hash.lua - MD5/SHA1/SHA256 哈希
  - hmac.lua - HMAC 签名
  - base64.lua - Base64 编解码

- ✅ 完善 xiyuan_net 模块（已完整）
  - url.lua - URL 解析
  - encode.lua - URL 编码

- ✅ 完善 xiyuan_smtp 模块（已完整）
  - parser.lua - SMTP 响应解析
  - command.lua - SMTP 命令封装
  - auth.lua - SMTP 认证机制
  - mime.lua - MIME 邮件构建

- ✅ 完善 xiyuan_oauth 模块（已完整）
  - token.lua - OAuth 令牌管理
  - google.lua - Google OAuth 集成
  - microsoft.lua - Microsoft OAuth 集成

- ✅ 实现 theme/ 主题系统
  - `theme/init.lua` - 主题管理器
    - 主题切换（proton/light/dark）
    - CSS 变量生成
    - 事件监听器
    - 主题持久化
  - `theme/proton.lua` - Proton Mail 风格主题
    - 汐蓝主色调 (#194D7E)
    - 完整颜色/字体/间距/阴影定义
  - `theme/light.lua` - 浅色主题
  - `theme/dark.lua` - 深色主题
    - 护眼深色配色
    - 柔和阴影效果

- ✅ 实现 service/xiyuan_search/filter.lua
  - FilterRule 类 - 过滤规则定义
  - FilterManager 类 - 规则管理器
  - 15+ 操作类型（MOVE/COPY/LABEL/STAR 等）
  - 10+ 条件操作符
  - 预设过滤器（垃圾邮件/新闻/快递/系统）
  - 批量处理支持

- ✅ 更新开发文档
  - `v2_plan.md` - 添加 Phase 15 完成状态
  - `v2_progress.md` - 统计表扩展至 Phase 15

---

**Phase 16：规范化补丁命名**

- ✅ 补丁命名规范化
  - 统一 `xiyuan_patch_<功能>_<版本>.lua` 命名规范
  - 10 个补丁文件重命名：
    - `A001_idle_reconnect.lua` → `xiyuan_patch_idle_reconnect_beta2.lua`
    - `A002_memory_leak_fix.lua` → `xiyuan_patch_event_listener_beta2.lua`
    - `B001_config_merge.lua` → `xiyuan_patch_config_merge_beta2.lua`
    - `B004_search_escape.lua` → `xiyuan_patch_search_escape_beta2.lua`
    - `B005_oauth_race_fix.lua` → `xiyuan_patch_oauth_sync_rc1.lua`
    - `C008_attachment_preview.lua` → `xiyuan_patch_attachment_viewer_rc1.lua`
    - `D006_auto_archive.lua` → `xiyuan_patch_archive_beta3.lua`
    - `D007_signature_manager.lua` → `xiyuan_patch_signature_beta3.lua`
    - `D009_mail_filter.lua` → `xiyuan_patch_filter_beta3.lua`
    - `D011_markdown_editor.lua` → `xiyuan_patch_markdown_beta3.lua`

- ✅ 创建补丁索引文档
  - `patches/README.md` - 补丁说明和使用方法
  - 按版本分类（Beta2/Beta3/RC1）
  - 使用方法示例

- ✅ 更新开发文档
  - `v2_plan.md` - 添加 Phase 16 完成状态

---

**Phase 17：UI 组件完善**

- ✅ 实现 tui/window/ 窗口系统
  - `tui/window/init.lua` - TUI 窗口管理器
    - WindowManager 类 - 窗口创建/布局/焦点管理
    - 窗口属性（id/title/x/y/width/height/visible/focused/modal）
    - 窗口渲染（边框/标题/内容区域）
    - 按键处理和焦点管理
  - `tui/window/dialog.lua` - TUI 对话框组件
    - 8 种对话框类型（OK/OK_CANCEL/YES_NO/INPUT/PASSWORD/SELECT/LIST/ERROR）
    - 3 种对话框样式（default/error/warning）
    - 预设对话框工厂函数
    - 键盘导航支持
  - `tui/window/input.lua` - TUI 输入框组件
    - 5 种输入类型（TEXT/PASSWORD/SEARCH/NUMBER/EMAIL）
    - 占位符和光标管理
    - 键盘快捷键支持
    - 输入验证机制
  - `tui/window/list.lua` - TUI 列表组件
    - 3 种选择模式（SINGLE/MULTIPLE/RANGE）
    - 滚动条和行高亮
    - 键盘导航（上下/翻页/跳转）
    - 可自定义项渲染器
  - `tui/window/table.lua` - TUI 表格组件
    - 可排序列和可选择行
    - 多列布局和单元格格式化
    - 滚动条和状态栏
    - 键盘导航支持

- ✅ 实现 desktop/menu/ 菜单系统
  - `desktop/menu/init.lua` - 菜单模块入口
  - `desktop/menu/menubar.lua` - 菜单栏组件
    - 菜单项类型（ACTION/CHECK/RADIO/SEPARATOR/SUBMENU）
    - 下拉菜单渲染
    - 键盘导航和快捷键支持
    - 鼠标交互处理
  - `desktop/menu/context_menu.lua` - 上下文菜单
    - 右键弹出菜单
    - 预设菜单工厂（邮件/文件夹/附件）
    - 加速键支持
    - 子菜单嵌套

- ✅ 实现 desktop/toolbar/ 工具栏系统
  - `desktop/toolbar/init.lua` - 工具栏模块入口
  - `desktop/toolbar/toolbar.lua` - 工具栏主组件
    - 4 种工具栏样式（ICON_ONLY/TEXT_ONLY/ICON_TEXT/TEXT_BOTTOM）
    - 按钮/分隔符/弹簧布局
    - 工具按钮组工厂
    - 键盘导航支持
  - `desktop/toolbar/tool_button.lua` - 工具按钮
    - 4 种按钮状态（NORMAL/HOVERED/PRESSED/DISABLED）
    - 图标和标签渲染
    - 选中/复选状态
    - 提示文本支持
  - `desktop/toolbar/separator.lua` - 工具栏分隔符
    - 3 种分隔符类型（VERTICAL/HORIZONTAL/SPACE）
    - 预设分隔符样式（标准/粗/点）
    - 自定义宽度高度

- ✅ 实现 desktop/shortcut/ 快捷键系统
  - `desktop/shortcut/init.lua` - 快捷键模块入口
  - `desktop/shortcut/shortcut_manager.lua` - 快捷键管理器
    - 3 种快捷键模式（GLOBAL/CONTEXT/TEXT_INPUT）
    - 快捷键注册/注销/启用
    - 冲突检测机制
    - 上下文切换
    - 导入导出功能
  - `desktop/shortcut/key_binding.lua` - 按键绑定
    - 按键序列解析
    - 修饰键支持（Ctrl/Alt/Shift/Meta）
    - 按键匹配和哈希
    - 显示名称生成
  - `desktop/shortcut/shortcut_registry.lua` - 快捷键注册表
    - 10 个快捷键分类
    - 预设快捷键加载
    - 冲突检测报告
    - 分类重置功能
    - 搜索功能

- ✅ 更新开发文档
  - `v2_plan.md` - 添加 Phase 17 完成状态
  - `v2_progress.md` - 统计表扩展至 Phase 17

---

**Phase 18：补丁整合主线**

- ✅ 整合 IMAP IDLE 断线重连
  - `src/protocol/xiyuan_imap/idle.lua` - IDLE 会话管理
    - IdleSession 类（start/stop/_idle_loop/_send_idle）
    - 自动心跳检测（可配置间隔）
    - 断线自动重连（指数退避）
    - 回调钩子（on_disconnect/on_reconnect）

- ✅ 整合事件监听器内存泄漏修复
  - `src/xiyuan/xiyuan_event/listener.lua` - 监听器存储管理
    - ListenerStore 类（注册/获取/清理/统计）
    - ListenerContext 类（上下文生命周期）
    - 自动清理机制（max_age/max_uses）
    - 全局监听器追踪

- ✅ 整合配置深度合并
  - `src/xiyuan/xiyuan_config/merger.lua` - 配置合并工具
    - merge() 深度合并
    - get_nested/set_nested/delete_nested 嵌套操作
    - rollback_manager 回滚支持

- ✅ 整合搜索特殊字符转义
  - `src/service/xiyuan_search/escape.lua` - 转义处理
    - escape_imap() IMAP 特殊字符
    - escape_regex() 正则表达式
    - escape_sql() SQL 安全
    - escape_html() HTML 安全
    - build_imap_search() 搜索命令构建

- ✅ 整合邮件归档服务
  - `src/service/xiyuan_mailbox/archive.lua` - 归档引擎
    - ArchiveRule 类（年龄/发件人/主题/标签匹配）
    - ArchiveManager 类（批量归档/进度回调）
    - create_preset_rules() 预设规则

- ✅ 整合多签名管理
  - `src/service/xiyuan_signature/init.lua` - 签名模块入口
  - `src/service/xiyuan_signature/manager.lua` - 签名管理器
    - Signature 类（TEXT/HTML/MARKDOWN 类型）
    - SignatureManager 类（按账户/文件夹/场景选择）
  - `src/service/xiyuan_signature/editor.lua` - 签名编辑器
    - 变量替换（{name}/{email}/{phone} 等）
    - 预设模板支持

- ✅ 整合附件预览服务
  - `src/service/xiyuan_attachment/init.lua` - 附件模块入口
  - `src/service/xiyuan_attachment/viewer.lua` - 预览查看器
    - 30+ 格式支持（图片/文档/代码/Office）
    - PREVIEW_TYPE 分类（IMAGE/DOCUMENT/CODE/OFFICE/PDF/ARCHIVE）
    - EXT_TO_MIME 扩展名映射
    - JSON/XML 格式化预览

- ✅ 整合 Markdown 编辑器
  - `src/ui/xiyuan_markdown/init.lua` - Markdown 模块入口
  - `src/ui/xiyuan_markdown/editor.lua` - 编辑器
    - 格式应用（bold/italic/code/link/image）
    - 插入工具（table/code_block/horizontal_rule）
    - 编辑模式（EDIT/PREVIEW/SPLIT）
    - 统计信息（行数/字数/段落数）

- ✅ 更新主线模块导出
  - `src/protocol/xiyuan_imap/init.lua` - 导出 IdleSession
  - `src/service/xiyuan_search/init.lua` - 整合 search 服务
  - `src/xiyuan/xiyuan_config/init.lua` - 导出 merger 工具

- ✅ 更新补丁目录
  - `patches/README.md` - 更新整合记录
  - 移除已整合的补丁文件

- ✅ 更新开发文档
  - `v2_plan.md` - 添加 Phase 18 完成状态
  - `v2_progress.md` - 统计表扩展至 Phase 18

---

**Phase 19：文档架构更新**

- ✅ 更新架构总览图
  - 第六层界面展现层：添加 Window/Menu/Toolbar/Shortcut
  - 第五层业务逻辑层：添加 Archive/Signature/Attachment/Markdown
  - 第四层协议服务层：添加 IDLE 实时推送
  - 第二层核心引擎层：添加 Merger/Listener

- ✅ 更新目录结构
  - 新增 bin/ 程序入口目录（Phase 15）
  - 新增 xiyuan_config/merger.lua 标记（Phase 18）
  - 新增 xiyuan_event/listener.lua 标记（Phase 18）
  - 新增 xiyuan_imap/idle.lua 标记（Phase 18）
  - 新增 xiyuan_mailbox/ 邮件箱服务目录（Phase 18）
  - 新增 xiyuan_signature/ 签名服务目录（Phase 18）
  - 新增 xiyuan_attachment/ 附件服务目录（Phase 18）
  - 新增 xiyuan_search/escape.lua 标记（Phase 18）
  - 新增 xiyuan_markdown/ 编辑器目录（Phase 18）
  - 新增 tui/window/ TUI 窗口目录（Phase 17）
  - 新增 desktop/menu/ 菜单目录（Phase 17）
  - 新增 desktop/toolbar/ 工具栏目录（Phase 17）
  - 新增 desktop/shortcut/ 快捷键目录（Phase 17）

- ✅ 更新开发文档
  - `v2_plan.md` - 添加 Phase 19 完成状态
  - `v2_progress.md` - 统计表扩展至 Phase 19

---

**Phase 20：核心模块实现**

- ✅ TUI 核心组件
  - `src/tui/xiyuan_tui/widget.lua` - Widget 基类（STATE/BORDER 常量、渲染/交互方法）
  - `src/tui/xiyuan_tui/layout.lua` - Layout 布局管理器（VBOX/HBOX/GRID/BORDER/STACK）
  - `src/tui/xiyuan_tui/input.lua` - Input 输入处理（原始模式、鼠标追踪、按键解析）
  - `src/tui/xiyuan_tui/panel.lua` - Panel 面板组件（容器功能、子元素管理）
  - `src/tui/xiyuan_tui/themes/init.lua` - Themes 主题系统（Proton/Light/Dark 三主题）

- ✅ TUI UI 组件
  - `src/tui/xiyuan_tui/component/button.lua` - Button 按钮组件（状态、回调、对齐）
  - `src/tui/xiyuan_tui/component/label.lua` - Label 标签组件（文本、链接、对齐）

- ✅ Desktop 核心组件
  - `src/desktop/xiyuan_desktop/application.lua` - Application 应用主类（生命周期管理）
  - `src/desktop/xiyuan_desktop/window.lua` - Window 窗口组件（状态、边界、焦点）
  - `src/desktop/xiyuan_desktop/event_bus.lua` - EventBus 事件总线（发布订阅）
  - `src/desktop/xiyuan_desktop/storage.lua` - Storage 存储服务（数据持久化、缓存）

- ✅ Desktop 布局组件
  - `src/desktop/xiyuan_desktop/layout/box.lua` - BoxLayout 盒子布局
  - `src/desktop/xiyuan_desktop/layout/hbox.lua` - HBox 水平布局
  - `src/desktop/xiyuan_desktop/layout/vbox.lua` - VBox 垂直布局
  - `src/desktop/xiyuan_desktop/layout/grid.lua` - GridLayout 网格布局
  - `src/desktop/xiyuan_desktop/layout/scroll_view.lua` - ScrollView 滚动视图

- ✅ 模块入口
  - `src/init.lua` - 主入口（版本信息、模块导出、应用启动）
  - `src/xiyuan/init.lua` - 核心模块入口
  - `src/tui/init.lua` - TUI 模块入口（组件工厂函数）
  - `src/tui/xiyuan_tui/tui.lua` - TUI 主控模块（主循环、事件处理）
  - `src/desktop/init.lua` - Desktop 模块入口
  - `src/tui/xiyuan_tui/component/init.lua` - Component 模块入口
  - `src/desktop/xiyuan_desktop/layout/init.lua` - Layout 模块入口

- ✅ 更新开发文档
  - `v2_plan.md` - 添加 Phase 20 完成状态
  - `v2_progress.md` - 统计表扩展至 Phase 20

---
## 🙏 致谢

感谢汐源的坚持和热爱，让汐源邮箱 v2.0 从构想到实现。

---

> *「汐之渊深，源之流长」—— 汐源邮箱 v2.0，正在成长中...*

---

**Phase 21：协议与业务模块补全**

- ✅ 核心引擎层补全
  - `src/xiyuan/xiyuan_mime/content.lua` - MIME 内容类型解析（标准类型/扩展名映射）
  - `src/xiyuan/xiyuan_mime/encoding.lua` - MIME 编码转换（QP/Base64/MIME Word）
  - `src/xiyuan/xiyuan_net/url.lua` - URL 解析和构建（RFC 3986）
  - `src/xiyuan/xiyuan_net/encode.lua` - 网络编码工具（HTML/JSON/IP/Punycode）

- ✅ IMAP 协议补全
  - `src/protocol/xiyuan_imap/folder.lua` - 文件夹操作（订阅/创建/删除/重命名/列表）
  - `src/protocol/xiyuan_imap/message.lua` - 消息操作（标志/获取/移动/复制/部分获取）
  - `src/protocol/xiyuan_imap/search.lua` - 搜索命令（多种条件/Gmail 语法/日期范围）

- ✅ SMTP 协议补全
  - `src/protocol/xiyuan_smtp/parser.lua` - 响应解析（状态码/多行/能力/地址）
  - `src/protocol/xiyuan_smtp/command.lua` - 命令封装（HELO/EHLO/MAIL/RCPT/DATA）
  - `src/protocol/xiyuan_smtp/auth.lua` - 认证机制（PLAIN/LOGIN/CRAM/XOAUTH2）
  - `src/protocol/xiyuan_smtp/mime.lua` - MIME 消息构建（多部分/附件/编码）

- ✅ POP3 协议补全
  - `src/protocol/xiyuan_pop3/parser.lua` - 响应解析
  - `src/protocol/xiyuan_pop3/command.lua` - 命令封装

- ✅ OAuth 认证补全
  - `src/protocol/xiyuan_oauth/token.lua` - Token 管理（存储/刷新/过期检测）
  - `src/protocol/xiyuan_oauth/google.lua` - Google OAuth 2.0（PKCE/Scopes/用户信息）
  - `src/protocol/xiyuan_oauth/microsoft.lua` - Microsoft OAuth 2.0（Azure AD/Outlook）

- ✅ 业务服务补全
  - `src/service/xiyuan_sync/imap_sync.lua` - IMAP 邮件同步（增量/全量/文件夹）
  - `src/service/xiyuan_sync/smtp_sync.lua` - SMTP 草稿同步（发送队列/重试/清理）
  - `src/service/xiyuan_search/engine.lua` - 搜索引擎（索引/分词/词干/评分）
  - `src/service/xiyuan_search/query.lua` - 查询构建（布尔/短语/范围/自然语言）

- ✅ 更新开发文档
  - `v2_plan.md` - 添加 Phase 21 完成状态
  - `v2_progress.md` - 统计表扩展至 Phase 21

---

**Phase 22：第三轮查缺补漏**

- ✅ 密码学模块补全
  - `src/xiyuan/xiyuan_crypto/hmac.lua` - HMAC 消息认证码（SHA1/SHA256/MD5，PBKDF2）
  - `src/xiyuan/xiyuan_crypto/aes.lua` - AES 加密（CBC 模式，PKCS7 填充）
  - `src/xiyuan/xiyuan_crypto/rsa.lua` - RSA 加密（密钥生成，OAEP 填充）
  - `src/xiyuan/xiyuan_crypto/random.lua` - 安全随机数（多源优先级，回退机制）

- ✅ UI 组件库补全
  - `src/ui/xiyuan_widget/widget.lua` - Widget 基类（状态/变换/事件/布局）
  - `src/ui/xiyuan_widget/button.lua` - Button 按钮（多种类型）
  - `src/ui/xiyuan_widget/label.lua` - Label 标签（对齐/省略/链接）
  - `src/ui/xiyuan_widget/input.lua` - Input 输入框（光标/选择/验证）
  - `src/ui/xiyuan_widget/list.lua` - List 列表（多选/滚动/排序）
  - `src/ui/xiyuan_widget/dialog.lua` - Dialog 对话框（模态/预设对话框）
  - `src/ui/xiyuan_widget/checkbox.lua` - CheckBox 复选框
  - `src/ui/xiyuan_widget/combobox.lua` - ComboBox 下拉框
  - `src/ui/xiyuan_widget/tree.lua` - Tree 树形控件
  - `src/ui/xiyuan_widget/box_layout.lua` - BoxLayout 盒子布局
  - `src/ui/xiyuan_widget/grid_layout.lua` - GridLayout 网格布局
  - `src/ui/xiyuan_widget/scroll_view.lua` - ScrollView 滚动视图
  - `src/ui/xiyuan_widget/panel.lua` - Panel 面板容器
  - `src/ui/xiyuan_widget/tab_control.lua` - TabControl 选项卡
  - `src/ui/xiyuan_widget/splitter.lua` - Splitter 分割器
  - `src/ui/xiyuan_widget/progress_bar.lua` - ProgressBar 进度条
  - `src/ui/xiyuan_widget/tooltip.lua` - Tooltip 工具提示
  - `src/ui/xiyuan_widget/menu.lua` - Menu/MenuBar 菜单
  - `src/ui/xiyuan_widget/menu_item.lua` - MenuItem 菜单项
  - `src/ui/xiyuan_widget/init.lua` - UI 组件库入口

- ✅ Desktop 主题系统
  - `src/tui/desktop/xiyuan_desktop/theme/light.lua` - 汐光浅色主题
  - `src/tui/desktop/xiyuan_desktop/theme/dark.lua` - 汐夜深色主题
  - `src/tui/desktop/xiyuan_desktop/theme/manager.lua` - ThemeManager 主题管理器
  - `src/tui/desktop/xiyuan_desktop/theme/init.lua` - 主题模块入口

- ✅ 更新开发文档
  - `v2_plan.md` - 添加 Phase 22 完成状态
  - `v2_progress.md` - 统计表扩展至 Phase 22

---


**Phase 23：配置文件补全**

- ✅ 配置系统
  - `config/xiyuan.toml` - 汐源邮箱主配置文件
  - `config/account.example.toml` - 账户配置示例
  - `config/theme/theme.toml` - 主题配置文件
  - `config/shortcuts.lua` - 快捷键配置

---

## 🌊 Phase 24：第四轮查缺补漏

**完成时间**：2024 年

**新增模块**：

- ✅ 密码学补全
  - `src/xiyuan/xiyuan_crypto/hash.lua` - 密码学哈希函数（MD5/SHA1/SHA256）

- ✅ 脚本工具
  - `scripts/build_ext.sh` - C/C++ 扩展编译脚本
  - `scripts/setup.sh` - 安装脚本
  - `scripts/package.sh` - 打包脚本
  - `scripts/test.sh` - 测试脚本
  - `scripts/README.md` - 脚本使用文档

---

## 🌊 Phase 25：第五轮查缺补漏

**完成时间**：2024 年

**新增模块**：

- ✅ C 扩展补全
  - `ext/src/xiyuan_thread.c` - 多线程扩展（pthread/mutex/cond/sem/rwlock）
  - `ext/src/xiyuan_dns.c` - DNS 解析扩展（getaddrinfo/reverse/is_ip）

- ✅ 构建系统
  - `build/cmake/XiYuanConfig.cmake` - CMake 主配置
  - `build/cmake/XiYuanModules.cmake` - CMake 模块配置
  - `build/cmake/xiyuan.pc.in` - pkg-config 模板
  - `build/Makefile` - 主 Makefile
  - `build/package/package.py` - Python 打包工具

- ✅ 数据目录
  - `data/README.md` - 数据目录说明
  - `data/accounts/` - 账户数据目录
  - `data/cache/` - 缓存目录
  - `data/index/` - 搜索索引目录

- ✅ 主题配置
  - `config/theme/proton.toml` - Proton 风格主题
  - `config/theme/dark.toml` - 汐夜深色主题
  - `config/theme/light.toml` - 汐光浅色主题

- ✅ 资源目录
  - `assets/README.md` - 资源目录说明
  - `assets/icons/` - 图标资源目录
  - `assets/fonts/` - 字体资源目录
  - `assets/themes/` - 主题资源目录

- ✅ 项目配置
  - `LICENSE` - GPLv3 许可证
  - `VERSION` - 版本文件

- ✅ 测试目录
  - `tests/README.md` - 测试说明
  - `tests/unit/` - 单元测试目录
  - `tests/integration/` - 集成测试目录
  - `tests/fixtures/` - 测试数据目录

---

## 🌊 Phase 26：第六轮查缺补漏

**完成时间**：2024 年

**新增模块**：

- ✅ TUI 界面模块
  - `src/ui/tui/init.lua` - TUI 模块入口
  - `src/ui/tui/screen.lua` - 屏幕管理
  - `src/ui/tui/draw.lua` - 绘图函数
  - `src/ui/tui/color.lua` - 颜色管理
  - `src/ui/tui/widget.lua` - 组件基类
  - `src/ui/tui/window.lua` - 窗口管理
  - `src/ui/tui/input.lua` - 输入处理
  - `src/ui/tui/box.lua` - 布局盒子

- ✅ 项目文档
  - `README.md` - 项目说明
  - `CHANGELOG.md` - 更新日志

- ✅ 桌面组件
  - `src/tui/desktop/xiyuan_desktop/component/init.lua` - 组件库入口

---

## 🌊 Phase 27：第七轮查缺补漏

**完成时间**：2024 年

**对照检查**：

| 目录/模块 | 状态 | 说明 |
|-----------|------|------|
| bin/ | ✅ 存在 | xiyuan.lua, xiyuan.bat |
| xiyuan_utils/ | ✅ 存在 | time/path/table/string |
| storage/ | ✅ 存在 | maildir/cache/index/db |
| xiyuan_crypto/ | ✅ 存在 | 缺少 base64.lua |
| service/ | ✅ 存在 | sync/search/contact/account |
| docs/ | ✅ 存在 | API/ARCHITECTURE/IMPLEMENTATION |
| tui/panel/ | ✅ 存在 | panel/folder/list/message/compose |
| tui/window/ | ✅ 存在 | dialog/input/listview/table |
| v1_legacy/ | ✅ 存在 | v1 参考 |

**新增模块**：

- ✅ 密码学补全
  - `src/xiyuan/xiyuan_crypto/base64.lua` - Base64 编解码（RFC 4648）

- ✅ 目录结构重组
  - 移动 `src/desktop/` → `src/tui/desktop/xiyuan_desktop/`
  - 合并 `src/ui/tui/` → `src/tui/xiyuan_tui/` 并删除重复文件
  - 创建 `src/ui/init.lua` - UI 模块入口（仅导出 Widget 和 Markdown）
  - 创建 `src/ui/xiyuan_markdown/init.lua` - Markdown 解析器

---

## 🌊 Phase 28：2.0.1 测试版准备

**完成时间**：2024 年

**版本更新**：

- 更新 VERSION → `2.0.1-beta`
- 更新 CHANGELOG.md 添加 2.0.1-beta 记录
- 更新 v2_plan.md 版本号 → v2.0.1-beta

**目录结构验证**：

| 目录/模块 | 状态 | 说明 |
|-----------|------|------|
| src/tui/ | ✅ 规范 | TUI 模块入口 |
| src/tui/xiyuan_tui/ | ✅ 规范 | TUI 核心模块 |
| src/tui/desktop/ | ✅ 规范 | Desktop 桌面模块 |
| src/tui/desktop/xiyuan_desktop/ | ✅ 规范 | Desktop 核心 |
| src/tui/themes/ | ✅ 规范 | TUI 主题系统 |
| src/ui/ | ✅ 规范 | UI 组件入口 |
| src/ui/xiyuan_widget/ | ✅ 规范 | Widget 组件库 |
| src/ui/xiyuan_markdown/ | ✅ 规范 | Markdown 解析器 |

**待办事项**：

- [x] 完善 C 扩展实现
- [x] 编写单元测试
- [x] 编写集成测试
- [x] TLS/SSL 支持
- [x] Alpha 版本发布

---

## 🌊 Phase 29：2.0.1 Alpha 版本发布

**完成时间**：2024 年

**版本更新**：

- 更新 VERSION → `2.0.1-alpha`
- 更新 CHANGELOG.md 添加 2.0.1-alpha 记录
- 更新 v2_plan.md 版本号 → v2.0.1-alpha
- 更新 README.md 版本号

**C 扩展编译**：

| 扩展 | 状态 | 功能 |
|------|------|------|
| xiyuan_socket.so | ✅ 成功 | 网络 Socket 支持 |
| xiyuan_tls.so | ✅ 成功 | TLS/SSL 加密 |
| xiyuan_json.so | ✅ 成功 | JSON 编解码 |
| xiyuan_regex.so | ✅ 成功 | 正则表达式 |
| xiyuan_thread.so | ✅ 成功 | 多线程支持 |
| xiyuan_dns.so | ✅ 成功 | DNS 解析 |
| xiyuan_fs.so | ✅ 成功 | 文件系统 |

**测试框架**：

| 测试类型 | 用例数 | 状态 |
|----------|--------|------|
| 核心模块单元测试 | 14 | ✅ 通过 |
| C 扩展单元测试 | 11 | ✅ 通过 |
| 集成测试 | 8 | ✅ 通过 |

**发布包**：

- 包名：`xiyuan-mailbox-2.0.1-alpha.tar.gz`
- 大小：28 MB
- SHA256：`6b1483575721c38658d5815afd3f5f66490c755e494defb4a8028bd0e4977954`

**发布脚本**：

- 创建 `scripts/release.sh` - 自动化发布脚本

**发布文件**：

- `releases/xiyuan-mailbox-2.0.1-alpha.tar.gz` - 发布包
- `releases/RELEASE_NOTES.md` - 发布说明
- `releases/SHA256SUMS` - 校验文件

---

