# XiYuan Mailbox 协议层设计

> **已归档**（2026-12-12）：协议层迁移到 Rust 之前的设计参考，其中的 Lua 伪代码与结构不代表现状实现。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[ARCHITECTURE.md](../ARCHITECTURE.md)、[DOC_INVENTORY.md](../DOC_INVENTORY.md)

> **注意**: 协议层已完整迁移至 Rust (`rust/src/protocol/`)。本文档保留作为设计参考。
> Rust 实现: IMAP (`protocol/imap/`), SMTP (`protocol/smtp/`), POP3 (`protocol/pop3/`)
> 代码示例中的 Lua 语法为历史设计阶段的伪代码，实际实现见 `rust/src/protocol/`。

> 潮汐之源，连接无限
>
> 全新实现，拒绝复用

---

## 一、设计概述

协议层负责邮件系统的网络通信，实现 IMAP、SMTP、POP3 等邮件协议。

### 1.1 设计目标

```
┌─────────────────────────────────────────────────────────────────┐
│                       Protocol Layer Goals                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  🎯 完整性     完整实现 RFC 规范，无功能阉割                     │
│  🎯 可靠性     稳定的连接管理，断线重连                         │
│  🎯 安全性     TLS 加密，认证保护                               │
│  🎯 性能       高效的数据传输，减少 round-trip                   │
│  🎯 可扩展性   模块化设计，易于添加新协议                       │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 1.2 协议支持

| 协议 | RFC | 用途 | 优先级 |
|------|-----|------|--------|
| IMAP4rev1 | RFC 3501 | 邮件同步 (核心) | P0 |
| SMTP | RFC 5321 | 邮件发送 | P0 |
| POP3 | RFC 1939 | 邮件下载 (可选) | P1 |
| MIME | RFC 2045-2049 | 邮件格式 | P0 |
| OAuth 2.0 | RFC 6749 | 认证授权 | P0 |

---

## 二、架构设计

### 2.1 模块结构 (当前: Rust 实现)

```
rust/src/protocol/
├── imap/                    # IMAP4rev1 客户端 (imap crate + rustls-connector)
├── smtp/                    # SMTP 客户端 (lettre crate + 内建 rustls)
├── pop3/                    # POP3 客户端 (手写 RFC 1939 + rustls-connector)
├── pool.rs                  # 会话池管理，UUID 标识
├── account.rs               # 账户配置结构体 (AccountConfig, AuthMethod)
└── auth.rs                  # OAuth2 token 存储

rust/src/mail/
├── types.rs                 # 邮件数据模型 (MailMessage, MailPart, MailAttachment)
└── helpers.rs               # 地址解析、头部解析、正文提取
```

### 2.2 类图

```
┌─────────────────────────────────────────────────────────────────┐
│                       Protocol Class Hierarchy                    │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│                        ┌─────────────────┐                        │
│                        │ XiYuanProtocol  │                        │
│                        │   (Protocol)    │                        │
│                        └────────┬────────┘                        │
│                                 │                                 │
│           ┌─────────────────────┼─────────────────────┐          │
│           │                     │                     │          │
│           ▼                     ▼                     ▼          │
│  ┌────────────────┐   ┌────────────────┐   ┌────────────────┐   │
│  │   XiYuanIMAP   │   │   XiYuanSMTP   │   │   XiYuanPOP3   │   │
│  │  (IMAP Client) │   │  (SMTP Client) │   │  (POP3 Client) │   │
│  └────────────────┘   └────────────────┘   └────────────────┘   │
│                                                                 │
│  ┌────────────────────────────────────────────────────────┐     │
│  │                    Supporting Classes                  │     │
│  ├────────────────────────────────────────────────────────┤     │
│  │  XiYuanSocket  │  XiYuanTLS  │  XiYuanOAuth2          │     │
│  │  XiYuanMIME    │  XiYuanMail  │  XiYuanAddress        │     │
│  └────────────────────────────────────────────────────────┘     │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 2.3 数据流

```
┌─────────────────────────────────────────────────────────────────┐
│                          Protocol Data Flow                       │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌─────────┐      ┌───────────┐      ┌─────────────────┐      │
│  │  User   │─────▶│  Service  │─────▶│    Protocol     │      │
│  │  Code   │◀─────│   Layer   │◀─────│     Layer       │      │
│  └─────────┘      └───────────┘      └────────┬────────┘      │
│                                                │                 │
│                          ┌─────────────────────┼───────┐        │
│                          ▼                     ▼       ▼        │
│                   ┌───────────┐   ┌───────────┐ ┌────────┐     │
│                   │  Socket   │   │    TLS    │ │ OAuth │     │
│                   │  (TCP)    │   │ (SSL/TLS) │ │  2.0  │     │
│                   └─────┬─────┘   └─────┬─────┘ └───┬────┘     │
│                         │               │            │          │
│                         ▼               ▼            │          │
│                   ┌────────────────────────────────────────┐   │
│                   │              Network (TCP/IP)           │   │
│                   └────────────────────────────────────────┘   │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## 三、XiYuanProtocol 基类

### 3.1 设计

```lua
--- XiYuanProtocol 协议基类
-- @type XiYuanProtocol
local XiYuanProtocol = {}
XiYuanProtocol.__index = XiYuanProtocol

-- 协议状态
XiYuanProtocol.STATE = {
    DISCONNECTED = 0,
    CONNECTING = 1,
    CONNECTED = 2,
    AUTHENTICATED = 3,
    ERROR = 4,
}

-- 连接选项
local DEFAULT_OPTIONS = {
    host = "localhost",
    port = 0,
    username = nil,
    password = nil,
    use_tls = true,
    tls_version = "TLSv1.2",
    timeout = 30,
    keepalive = true,
    debug = false,
}
```

### 3.2 接口定义

```lua
-- 连接
function XiYuanProtocol:connect(options) end
function XiYuanProtocol:disconnect() end
function XiYuanProtocol:is_connected() end

-- 认证
function XiYuanProtocol:authenticate(credentials) end
function XiYuanProtocol:logout() end

-- 状态
function XiYuanProtocol:get_state() end
function XiYuanProtocol:on_state_change(callback) end
```

---

## 四、XiYuanIMAP 实现

### 4.1 功能范围

```
┌─────────────────────────────────────────────────────────────────┐
│                        IMAP4rev1 Features                       │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  📁 邮箱访问                                                    │
│  ├── LIST       - 列出邮箱                                      │
│  ├── LSUB       - 列出订阅邮箱                                 │
│  ├── CREATE     - 创建邮箱                                      │
│  ├── DELETE     - 删除邮箱                                      │
│  ├── RENAME     - 重命名邮箱                                    │
│  └── SUBSCRIBE  - 订阅邮箱                                      │
│                                                                 │
│  📧 邮件操作                                                    │
│  ├── SELECT     - 选择邮箱                                      │
│  ├── EXAMINE    - 只读访问邮箱                                  │
│  ├── STATUS     - 获取邮箱状态                                  │
│  ├── SEARCH     - 搜索邮件                                      │
│  ├── FETCH      - 获取邮件内容                                  │
│  ├── STORE      - 修改邮件标志                                  │
│  ├── COPY       - 复制邮件                                      │
│  ├── MOVE       - 移动邮件 (扩展)                               │
│  ├── APPEND     - 添加邮件                                      │
│  └── EXPUNGE    - 彻底删除                                      │
│                                                                 │
│  🔄 实时更新                                                    │
│  ├── IDLE       - 空闲等待通知                                  │
│  └── NOTIFY     - 通知机制 (扩展)                               │
│                                                                 │
│  📌 线程视图                                                    │
│  └── THREAD     - 线程分组                                      │
│                                                                 │
│  🏷️ 特殊文件夹                                                  │
│  ├── INBOX      - 收件箱                                        │
│  ├── DRAFTS     - 草稿箱                                        │
│  ├── SENT       - 已发送                                        │
│  ├── TRASH      - 垃圾箱                                        │
│  └── SPAM       - 垃圾邮件 (扩展)                               │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 4.2 类定义

```lua
--- XiYuanIMAP IMAP4rev1 客户端
-- @type XiYuanIMAP
local XiYuanIMAP = {}
XiYuanIMAP.__index = XiYuanIMAP

-- IMAP 响应类型
XiYuanIMAP.RESPONSE_TYPE = {
    UNTAGGED = "untagged",
    TAGGED = "tagged",
    CONTINUATION = "continuation",
}

-- 邮箱标志
XiYuanIMAP.FLAG = {
    SEEN = "\\Seen",
    ANSWERED = "\\Answered",
    FLAGGED = "\\Flagged",
    DELETED = "\\Deleted",
    DRAFT = "\\Draft",
    RECENT = "\\Recent",
}

-- 系统标志
XiYuanIMAP.SYSTEM_FLAG = {
    INBOX = "INBOX",
    DRAFTS = "[Gmail]/Drafts",
    SENT = "[Gmail]/Sent Mail",
    TRASH = "[Gmail]/Trash",
    SPAM = "[Gmail]/Spam",
    STARRED = "[Gmail]/Starred",
    IMPORTANT = "[Gmail]/Important",
    ALL = "[Gmail]/All Mail",
}
```

### 4.3 使用示例

```lua
-- 创建 IMAP 客户端
local imap = XiYuanIMAP.new()

-- 连接配置
imap:connect({
    host = "imap.gmail.com",
    port = 993,
    use_tls = true,
})

-- 认证
imap:authenticate({
    username = "user@gmail.com",
    password = "app_password",  -- 或使用 OAuth2 token
})

-- 选择邮箱
local mailbox = imap:select("INBOX")

-- 获取邮件列表
local messages = imap:search({
    criteria = "UNSEEN",
    charset = "UTF-8",
})

-- 获取邮件
local mail = imap:fetch(messages[1], {
    "FLAGS",
    "ENVELOPE",
    "BODY.PEEK[]",
})

-- 修改标志
imap:store(messages[1], "+FLAGS", { "\\Seen" })

-- 关闭连接
imap:logout()
```

---

## 五、XiYuanSMTP 实现

### 5.1 功能范围

```
┌─────────────────────────────────────────────────────────────────┐
│                        SMTP Features                              │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  📤 发送邮件                                                    │
│  ├── MAIL FROM   - 发件人                                      │
│  ├── RCPT TO     - 收件人 (可多个)                             │
│  ├── DATA        - 邮件内容                                     │
│  └── VRFY        - 验证用户存在                                 │
│                                                                 │
│  🔐 认证方式                                                    │
│  ├── PLAIN       - 明文认证                                     │
│  ├── LOGIN       - LOGIN 认证                                   │
│  ├── CRAM-MD5    - 挑战响应                                     │
│  └── XOAUTH2     - OAuth 2.0                                    │
│                                                                 │
│  🔒 安全                                                        │
│  ├── STARTTLS    - 启动 TLS                                     │
│  ├── SMTPS       - 隐式 TLS                                     │
│  └── 证书验证    - 证书链验证                                    │
│                                                                 │
│  📝 扩展                                                        │
│  ├── SMTPUTF8    - Unicode 邮件地址                             │
│  ├── SIZE        - 邮件大小限制                                 │
│  └── 8BITMIME    - 8位 MIME                                     │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 5.2 类定义

```lua
--- XiYuanSMTP SMTP 客户端
-- @type XiYuanSMTP
local XiYuanSMTP = {}
XiYuanSMTP.__index = XiYuanSMTP

-- SMTP 扩展
XiYuanSMTP.EXTENSION = {
    STARTTLS = "STARTTLS",
    SMTPUTF8 = "SMTPUTF8",
    SIZE = "SIZE",
    EIGHT_BIT_MIME = "8BITMIME",
    AUTH = "AUTH",
}
```

### 5.3 使用示例

```lua
-- 创建 SMTP 客户端
local smtp = XiYuanSMTP.new()

-- 连接
smtp:connect({
    host = "smtp.gmail.com",
    port = 587,
    use_tls = "STARTTLS",
})

-- 认证
smtp:authenticate({
    mechanism = "XOAUTH2",
    username = "user@gmail.com",
    token = oauth2_token,
})

-- 发送邮件
smtp:send({
    from = "user@gmail.com",
    to = {"recipient@example.com"},
    cc = {"cc@example.com"},
    subject = "Test Subject",
    body = "Email body",
    attachments = {
        {
            name = "file.pdf",
            content = binary_data,
            mime_type = "application/pdf",
        }
    },
})

-- 关闭
smtp:quit()
```

---

## 六、XiYuanMIME 实现

### 6.1 功能范围

```
┌─────────────────────────────────────────────────────────────────┐
│                        MIME Features                              │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  📦 编码/解码                                                   │
│  ├── Quoted-Printable  (RFC 2045)                               │
│  ├── Base64           (RFC 2045)                               │
│  ├── 7bit/8bit        (RFC 2045)                               │
│  └── URL Encoding     (RFC 6068)                               │
│                                                                 │
│  📧 邮件结构                                                    │
│  ├── multipart/mixed        - 混合内容                         │
│  ├── multipart/alternative  - 多版本内容                        │
│  ├── multipart/related      - 内联资源                         │
│  └── multipart/signed       - 签名                             │
│                                                                 │
│  📎 附件处理                                                    │
│  ├── Content-Disposition                                  │
│  ├── Content-ID                                         │
│  ├── Content-Location                                   │
│  └── filename* (RFC 5987)                                   │
│                                                                 │
│  📝 头部处理                                                    │
│  ├── RFC 2047 Encoded-Word                                   │
│  ├── RFC 2231 Parameter Value Continuation                    │
│  └── Internationalized Headers (RFC 6532)                     │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 6.2 类定义

```lua
--- XiYuanMIME MIME 编解码
-- @type XiYuanMIME
local XiYuanMIME = {}
XiYuanMIME.__index = XiYuanMIME

-- 编码类型
XiYuanMIME.ENCODING = {
    SEVEN_BIT = "7bit",
    EIGHT_BIT = "8bit",
    QUOTED_PRINTABLE = "quoted-printable",
    BASE64 = "base64",
}

-- 内容类型
XiYuanMIME.CONTENT_TYPE = {
    TEXT_PLAIN = "text/plain",
    TEXT_HTML = "text/html",
    MULTIPART_MIXED = "multipart/mixed",
    MULTIPART_ALTERNATIVE = "multipart/alternative",
    MULTIPART_RELATED = "multipart/related",
    APPLICATION_OCTET_STREAM = "application/octet-stream",
}

-- 传输编码
XiYuanMIME.TRANSFER_ENCODING = {
    QUOTED_PRINTABLE = "quoted-printable",
    BASE64 = "base64",
}
```

### 6.3 使用示例

```lua
-- 创建 MIME 解析器
local mime = XiYuanMIME.new()

-- 解析邮件
local parsed = mime:parse(raw_email)

-- 访问各部分
local from = parsed.headers["from"]
local subject = parsed:get_decoded_header("subject")
local body = parsed:get_body()
local attachments = parsed:get_attachments()

-- 构建邮件
local builder = mime:builder()

builder:set_header("From", "user@example.com")
builder:set_header("To", "recipient@example.com")
builder:set_header("Subject", "Test Email")

-- 添加文本部分
builder:add_part({
    type = "text/plain",
    content = "Hello, World!",
    charset = "UTF-8",
})

-- 添加 HTML 部分
builder:add_part({
    type = "text/html",
    content = "<p>Hello, World!</p>",
    charset = "UTF-8",
})

-- 添加附件
builder:add_attachment({
    name = "document.pdf",
    content = pdf_data,
    mime_type = "application/pdf",
})

-- 生成原始邮件
local raw = builder:build()
```

---

## 七、XiYuanOAuth2 实现

### 7.1 支持的提供商

```
┌─────────────────────────────────────────────────────────────────┐
│                       OAuth 2.0 Providers                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  🌐 Google                                                     │
│  ├── 授权端点: accounts.google.com/o/oauth2/v2/auth             │
│  ├── Token 端点: oauth2.googleapis.com/token                    │
│  └── 范围: email, profile, https://mail.google.com/             │
│                                                                 │
│  🌐 Microsoft (Outlook)                                        │
│  ├── 授权端点: login.microsoftonline.com/common/oauth2/v2.0/authorize │
│  ├── Token 端点: login.microsoftonline.com/common/oauth2/v2.0/token  │
│  └── 范围: offline_access, Mail.Read, Mail.Send                │
│                                                                 │
│  🌐 Yahoo                                                       │
│  ├── 授权端点: api.login.yahoo.com/oauth2/request_auth         │
│  ├── Token 端点: api.login.yahoo.com/oauth2/get_token           │
│  └── 范围: mail-w, sdct-w                                      │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 7.2 类定义

```lua
--- XiYuanOAuth2 OAuth 2.0 认证
-- @type XiYuanOAuth2
local XiYuanOAuth2 = {}
XiYuanOAuth2.__index = XiYuanOAuth2

-- OAuth 提供商
XiYuanOAuth2.PROVIDER = {
    GOOGLE = "google",
    MICROSOFT = "microsoft",
    YAHOO = "yahoo",
    CUSTOM = "custom",
}
```

### 7.3 使用示例

```lua
-- 创建 OAuth2 客户端
local oauth = XiYuanOAuth2.new()

-- 配置
oauth:configure({
    provider = XiYuanOAuth2.PROVIDER.GOOGLE,
    client_id = "your_client_id",
    client_secret = "your_client_secret",
    redirect_uri = "http://localhost:8080/callback",
})

-- 获取授权 URL
local auth_url = oauth:get_authorization_url({
    scope = {"email", "profile", "https://mail.google.com/"},
    state = "random_state_string",
})

-- 打开浏览器
os.execute("open " .. auth_url)

-- 交换 code 获取 token
local token = oauth:exchange_code(code)

-- 使用 token
local imap = XiYuanIMAP.new()
imap:authenticate({
    mechanism = "XOAUTH2",
    username = "user@gmail.com",
    token = token.access_token,
})

-- 刷新 token
local new_token = oauth:refresh_token(token.refresh_token)
```

---

## 八、错误处理

### 8.1 错误类型

```lua
--- 协议错误类型
XiYuanProtocolError = {
    -- 连接错误
    CONNECTION_FAILED = "connection_failed",
    CONNECTION_TIMEOUT = "connection_timeout",
    CONNECTION_REFUSED = "connection_refused",
    NETWORK_UNREACHABLE = "network_unreachable",

    -- TLS 错误
    TLS_HANDSHAKE_FAILED = "tls_handshake_failed",
    TLS_CERTIFICATE_INVALID = "tls_certificate_invalid",

    -- 认证错误
    AUTH_FAILED = "auth_failed",
    AUTH_REQUIRED = "auth_required",
    AUTH_MECHANISM_UNSUPPORTED = "auth_mechanism_unsupported",

    -- 协议错误
    PROTOCOL_ERROR = "protocol_error",
    COMMAND_REJECTED = "command_rejected",
    RESPONSE_PARSE_ERROR = "response_parse_error",

    -- 服务器错误
    SERVER_ERROR = "server_error",
    SERVICE_UNAVAILABLE = "service_unavailable",
}
```

### 8.2 错误传播

```
┌─────────────────────────────────────────────────────────────────┐
│                       Error Propagation                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  Network Error                                                 │
│       │                                                        │
│       ▼                                                        │
│  Socket Error ──────────────────────────────▶ XiYuanError      │
│       │                                      │                 │
│       ▼                                      │                 │
│  TLS Error ──────────────────────────────────▶ 统一错误处理    │
│       │                                      │                 │
│       ▼                                      │                 │
│  Protocol Error ───────────────────────────▶ 日志记录          │
│       │                                      │                 │
│       ▼                                      ▼                 │
│  Application Error                      Event Emit             │
│       │                                      │                 │
│       ▼                                      ▼                 │
│  User Callback ◀─────────────────────────────────────────────  │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## 九、性能考虑

### 9.1 优化策略

| 策略 | 说明 | 效果 |
|------|------|------|
| 连接池 | 复用连接，减少建立连接开销 | 减少延迟 |
| 批量操作 | 合并多个操作，减少 round-trip | 提高吞吐 |
| 增量同步 | 只同步变化部分 | 减少流量 |
| 压缩 | gzip 压缩传输数据 | 减少带宽 |
| 缓存 | 缓存目录列表、邮件元数据 | 减少请求 |
| IDLE | 服务器推送而非轮询 | 实时性 |

### 9.2 并发控制

```lua
-- 连接池配置
local pool_config = {
    min_size = 1,
    max_size = 5,
    max_idle_time = 300,  -- 秒
    acquire_timeout = 10, -- 秒
}
```

---

## 十、安全考虑

### 10.1 传输安全

- 所有连接默认使用 TLS
- 证书链验证
- 证书固定 (可选)
- 安全 cipher suites

### 10.2 认证安全

- 密码不存储本地
- OAuth2 token 安全存储
- 敏感数据内存加密
- 自动 token 刷新

### 10.3 数据安全

- 本地数据加密存储
- 缓存数据定期清理
- 敏感信息不写入日志

---

## 十一、实现优先级

| 模块 | 优先级 | 预估工作量 | 依赖 |
|------|--------|-----------|------|
| XiYuanProtocol 基类 | P0 | 1 周 | 无 |
| XiYuanIMAP | P0 | 2 周 | Protocol |
| XiYuanSMTP | P0 | 1 周 | Protocol |
| XiYuanMIME | P0 | 1 周 | 无 |
| XiYuanOAuth2 | P0 | 1 周 | Protocol |
| XiYuanSocket | P1 | 1 周 | 无 |
| XiYuanTLS | P1 | 1 周 | Socket |
| XiYuanPOP3 | P2 | 1 周 | Protocol |

**总计 Phase 2: 约 6 周**

---

> **汐源邮箱 v3.0 协议层设计**
>
> 潮汐之源，连接无限
