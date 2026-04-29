# 汐源邮箱 XiYuan Mailbox v2.0 开发进度

> *「汐之渊深，源之流长」—— 记录汐源邮箱的每一步成长*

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

## 📊 Phase 1 + Phase 2 成果统计

| 指标 | Phase 1 | Phase 2 | 合计 |
|------|---------|---------|------|
| **创建文件数** | 23 个 | 10 个 | 33 个 |
| **代码行数** | ~3,500+ | ~3,000+ | ~6,500+ |
| **核心模块数** | 9 个 | 4 个 | 13 个 |
| **子模块数** | 20 个 | 20+ 个 | 40+ 个 |
| **状态** | ✅ 已完成 | ✅ 已完成 | ✅ |

---

## 📋 Phase 1 已创建文件详情

### Utils 模块 `xiyuan_utils/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `time.lua` | 时间工具 | 时间戳、格式化、解析、时区转换 |
| `path.lua` | 路径工具 | 跨平台路径、目录操作、文件查找 |
| `table.lua` | 表工具 | 数组/字典操作、深度克隆、安全合并 |
| `string.lua` | 字符串工具 | 编码解码、格式化、模板、Base64/URL |
| `init.lua` | 模块入口 | 子模块聚合导出 |

### Config 模块 `xiyuan_config/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `loader.lua` | 配置加载器 | Lua/JSON/YAML/INI 格式、环境变量、合并覆盖 |
| `validator.lua` | 配置验证器 | Schema 验证、类型检查、默认值填充 |
| `schema.lua` | Schema 定义 | 完整配置 Schema（app/log/ui/account/sync/security/storage/network） |
| `init.lua` | 模块入口 | 配置管理主类 |

### Log 模块 `xiyuan_log/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `logger.lua` | 日志主类 | 多级别、多输出、格式化、上下文、异步队列 |
| `writer.lua` | 日志输出器 | Console/File/RingBuffer/Syslog 多种输出方式 |
| `rotation.lua` | 日志轮转 | 大小/时间/日期轮转、压缩、清理 |
| `level.lua` | 日志级别 | TRACE/DEBUG/INFO/WARN/ERROR/FATAL/OFF |
| `init.lua` | 模块入口 | 全局日志器、快捷方法、文件解析 |

### Event 模块 `xiyuan_event/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `emitter.lua` | 事件发射器 | 发布订阅、内存安全、异步队列 |
| `listener.lua` | 事件监听器 | 生命周期、过滤器、优先级、统计 |
| `hook.lua` | 钩子系统 | 40+ 生命周期钩子、before/after/filter |
| `init.lua` | 模块入口 | 全局事件总线、命名空间隔离 |

### Error 模块 `xiyuan_error/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `error.lua` | 错误基类 | 分类错误码、工厂方法、断言函数 |
| `codes.lua` | 错误码定义 | SYS/NET/PROT/STO/AUTH/CFG/VAL/USR/INT |
| `handler.lua` | 错误处理器 | THROW/LOG/IGNORE/RETRY/FALLBACK 策略 |
| `init.lua` | 模块入口 | 全局处理器、安全调用包装 |

### Thread 模块 `xiyuan_thread/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `pool.lua` | 线程池 | 协程调度、动态扩容、idle_timeout |
| `worker.lua` | 工作线程 | 状态管理、回调钩子、定时任务 |
| `queue.lua` | 任务队列 | FIFO/LIFO/PRIORITY、阻塞获取、批量操作 |
| `init.lua` | 模块入口 | 全局线程池、async/sleep/parallel |

### MIME 模块 `xiyuan_mime/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `parser.lua` | MIME 解析器 | multipart 递归解析、QP/Base64 解码 |
| `builder.lua` | MIME 构建器 | multipart 构建、附件编码、头部编码 |
| `init.lua` | 模块入口 | 便捷解析/构建函数 |

### Crypto 模块 `xiyuan_crypto/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `init.lua` | 加密模块入口 | MD5/SHA1/SHA256、HMAC、Base64、密码哈希 |

### Net 模块 `xiyuan_net/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `init.lua` | 网络模块入口 | URL 解析构建、QueryString、邮件地址、IP/端口工具 |

---

## 📋 Phase 2 已创建文件详情

### IMAP 模块 `xiyuan_imap/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `client.lua` | IMAP 客户端主类 | 连接、认证、邮箱操作、邮件收发、IDLE 机制 |
| `command.lua` | 命令封装 | CAPABILITY/LOGIN/SELECT/FETCH/SEARCH 等 40+ 命令 |
| `parser.lua` | 响应解析器 | 标签响应、无标签响应、字面量解析、错误处理 |
| `init.lua` | 模块入口 | 快捷方法、搜索构建器 |

### SMTP 模块 `xiyuan_smtp/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `client.lua` | SMTP 客户端主类 | 连接、认证、邮件发送 (AUTH/MAIL/RCPT/DATA) |
| `init.lua` | 模块入口 | MIME 构建器 (text/html/multipart/attachment) |

### POP3 模块 `xiyuan_pop3/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `client.lua` | POP3 客户端主类 | 连接、APOP/USER-PASS 认证、邮件下载、UIDL 同步 |
| `init.lua` | 模块入口 | 快捷方法 |

### OAuth 模块 `xiyuan_oauth/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `oauth2.lua` | OAuth2 客户端 | 授权码流程、PKCE、令牌刷新、Google/Microsoft/Generic 支持 |
| `init.lua` | 模块入口 | 令牌管理、回调解析、邮件服务集成 |

---

## 🔜 Phase 3 预告：数据存储层

**状态**：📦 **待开发**

**预计功能**：

| 模块 | 说明 |
|------|------|
| `xiyuan_maildir/` | Maildir 存储 |
| `xiyuan_cache/` | 缓存管理 |
| `xiyuan_index/` | 索引系统 |
| `xiyuan_db/` | SQLite 数据库 |

### Maildir 模块计划

```
xiyuan_maildir/
├── store.lua      # 邮件存储主类
├── folder.lua     # 文件夹管理
├── lock.lua       # 锁机制
└── init.lua
```

### Cache 模块计划

```
xiyuan_cache/
├── cache.lua      # 缓存主类
├── lru.lua        # LRU 策略
├── ttl.lua        # TTL 策略
└── init.lua
```

---

## 📅 开发路线图

| 阶段 | 内容 | 状态 | 进度 |
|------|------|------|------|
| **Phase 1** | 核心引擎层 (xiyuan/) | ✅ 已完成 | 100% |
| **Phase 2** | 协议服务层 (protocol/) | ✅ 已完成 | 100% |
| **Phase 3** | 数据存储层 (storage/) | 📦 待开发 | 0% |
| **Phase 4** | 业务逻辑层 (service/) | 🛠️ 待开发 | 0% |
| **Phase 5** | 终端界面层 (tui/) | 🖥️ 待开发 | 0% |
| **Phase 6** | 桌面界面层 (desktop/) | 🖼️ 待开发 | 0% |
| **Phase 7** | C/C++ 扩展层 (ext/) | 🔧 待开发 | 0% |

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
- ✅ 所有旧项目文件迁移至 `legacy/`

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

## 🙏 致谢

感谢汐源的坚持和热爱，让汐源邮箱 v2.0 从构想到实现。

---

> *「汐之渊深，源之流长」—— 汐源邮箱 v2.0，正在成长中...*
