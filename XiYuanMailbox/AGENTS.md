# XiYuan Mailbox v3.0 - Agent 开发规范

> 汐源邮箱 - 潮汐之源，连接无限

---

## 项目概述

XiYuan Mailbox (汐源邮箱) 是一款面向追求品质生活的用户设计的原生桌面邮件系统。

### 核心目标

- 原生 GUI + TUI + CLI 三界面支持
- IMAP / SMTP / POP3 协议实现
- OAuth 2.0 认证支持
- 端到端加密 (E2EE)
- 本地数据存储

### 技术栈

- **主语言**: Lua 5.5
- **扩展语言**: C/C++ (性能关键模块)
- **GUI**: 原生控件 (GTK/Qt/Cocoa) + Lua FFI
- **TUI**: LPeg + CDK
- **协议**: IMAP4rev1, SMTP, POP3
- **认证**: OAuth 2.0, SASL
- **加密**: OpenSSL, Sodium
- **数据库**: SQLite

---

## 目录结构

```
XiYuanMailbox/
├── src/xiyan/                 # 核心引擎 (xiyan - 汐源)
│   ├── core/                  # 核心模块
│   │   ├── XiYuanConfig.lua   # 配置管理
│   │   ├── XiYuanLog.lua      # 日志系统
│   │   ├── XiYuanEvent.lua    # 事件总线
│   │   ├── XiYuanUtils.lua    # 工具函数
│   │   └── XiYuanError.lua    # 错误处理
│   ├── protocol/              # 协议层
│   │   ├── XiYuanIMAP.lua     # IMAP4 客户端
│   │   ├── XiYuanSMTP.lua     # SMTP 客户端
│   │   ├── XiYuanPOP3.lua     # POP3 客户端
│   │   └── XiYuanOAuth2.lua   # OAuth2 认证
│   ├── service/              # 业务服务
│   │   ├── XiYuanAccount.lua  # 账户服务
│   │   ├── XiYuanMail.lua      # 邮件服务
│   │   ├── XiYuanContact.lua  # 联系人服务
│   │   ├── XiYuanSync.lua     # 同步服务
│   │   ├── XiYuanSearch.lua   # 搜索服务
│   │   └── XiYuanLabel.lua    # 标签服务
│   ├── storage/              # 存储层
│   │   ├── XiYuanDB.lua       # 数据库抽象
│   │   ├── XiYuanCache.lua    # 缓存管理
│   │   ├── XiYuanIndex.lua    # 索引引擎
│   │   └── XiYuanMaildir.lua  # Maildir 格式
│   ├── crypto/               # 加密层
│   │   ├── XiYuanE2EE.lua     # 端到端加密
│   │   ├── XiYuanPGP.lua      # OpenPGP
│   │   ├── XiYuanTLS.lua      # TLS 封装
│   │   └── XiYuanKey.lua      # 密钥管理
│   └── ui/                   # 界面层
│       ├── gui/              # 原生 GUI
│       ├── tui/              # 终端 UI
│       └── cli/              # 命令行
├── ext/                      # C/C++ 扩展
│   ├── include/             # 头文件 (xiyuan_*.h)
│   ├── src/                 # C 源码 (xiyuan_*.c)
│   └── bindings/            # Lua 绑定 (*.lua)
├── assets/                   # 静态资源
├── config/                   # 配置文件
├── docs/                     # 文档
├── scripts/                  # 构建脚本
├── tests/                    # 测试
├── tools/                    # 开发工具
├── platform/                 # 平台特定代码
├── plugins/                  # 插件
├── locales/                  # 国际化
├── XiYuan.toml              # 项目配置
└── README.md
```

---

## 命名规范

### 文件命名

| 类型 | 规范 | 示例 |
|------|------|------|
| Lua 模块 | XiYuan 前缀, PascalCase | `XiYuanConfig.lua` |
| C 头文件 | xiyuan_ 前缀, 小写下划线 | `xiyuan_json.h` |
| C 源文件 | xiyuan_ 前缀, 小写下划线 | `xiyuan_json.c` |
| Lua 绑定 | 小写下划线 | `json.lua` |
| 测试文件 | Test_ 前缀 | `Test_XiYuanConfig.lua` |
| 配置文件 | 小写 | `default.toml` |

### 类/模块命名

```lua
-- 核心类 (XiYuan 前缀, PascalCase)
XiYuanApp
XiYuanConfig
XiYuanIMAP
XiYuanMail

-- 工具类
XiYuanUtils
XiYuanLogger
XiYuanEvent

-- UI 组件 (XiYuan + Widget)
XiYuanMailList
XiYuanMailView
XiYuanFolderTree
XiYuanCompose

-- 服务类
XiYuanAccountService
XiYuanSyncService
```

### 方法命名

```lua
-- 普通方法 (snake_case)
function XiYuanConfig:load()
function XiYuanMail:get_subject()
function XiYuanIMAP:connect()

-- 私有方法 (_ 前缀)
function XiYuanConfig:_parse_file()
function XiYuanIMAP:_parse_response()

-- 常量 (全大写)
XiYuanConfig.DEFAULT_TIMEOUT
XiYuanIMAP.SOCKET_TIMEOUT
```

---

## 模块导出模式

```lua
-- 模块模式
local M = {}
M.__index = M

-- 公开 API
function M.new(options)
    local self = setmetatable({}, M)
    self._options = options
    return self
end

function M:method()
    -- 实现
end

-- 常量
M.DEFAULT_TIMEOUT = 30

-- 私有方法
local function _private_method()
end

return M
```

---

## 错误处理

```lua
-- 统一错误类型
local XiYuanError = require("xiyan.core.XiYuanError")

-- 错误传播
local function safe_call(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        return false, XiYuanError.new("ERR_CALL_FAILED", err)
    end
    return true, err
end

-- 错误类型
XiYuanError.TYPE = {
    CONFIG = "config_error",
    NETWORK = "network_error",
    PROTOCOL = "protocol_error",
    STORAGE = "storage_error",
    CRYPTO = "crypto_error",
}
```

---

## 事件系统

```lua
local XiYuanEvent = require("xiyan.core.XiYuanEvent")

-- 创建事件总线
local event_bus = XiYuanEvent.new()

-- 订阅事件
event_bus:on("mail_received", function(mail)
    print("收到新邮件:", mail.subject)
end)

-- 发布事件
event_bus:emit("mail_received", mail)

-- 取消订阅
event_bus:off("mail_received", handler)
```

---

## 配置管理

```lua
local XiYuanConfig = require("xiyan.core.XiYuanConfig")

-- 加载配置
local config = XiYuanConfig.new()
config:load("config/default.toml")

-- 访问配置
local host = config:get("server.imap.host")
config:set("server.imap.port", 993)

-- 保存配置
config:save()
```

---

## 日志系统

```lua
local XiYuanLog = require("xiyan.core.XiYuanLog")

-- 创建日志实例
local log = XiYuanLog.new({
    level = XiYuanLog.LEVEL.DEBUG,
    file = "logs/xiyuan.log",
})

-- 记录日志
log:debug("调试信息")
log:info("普通信息")
log:warn("警告信息")
log:error("错误信息")
log:fatal("致命错误")
```

---

## C 扩展使用

```lua
-- C 扩展通过 Lua 绑定使用
local json = require("ext.bindings.json")

local data = json.parse('{"key": "value"}')
local str = json.stringify(data)
```

---

## 测试规范

```lua
-- 测试文件命名: Test_<Module>.lua
-- 测试函数命名: test_<description>

local function test_config_load()
    local config = XiYuanConfig.new()
    local ok, err = config:load("config/default.toml")
    assert(ok, "配置加载失败: " .. tostring(err))
    assert(config:get("app.name") == "XiYuan Mailbox")
end

return {
    test_config_load = test_config_load,
}
```

---

## 约束与规则

### 绝对禁止

- 🚫 引用 v1/v2 任何文件
- 🚫 循环依赖
- 🚫 全局变量 (除非在 foundation)
- 🚫 硬编码路径
- 🚫 magic number (使用常量)

### 必需遵循

- ✅ 所有模块必须有文档注释
- ✅ 所有公开 API 必须有接口文档
- ✅ 所有新增代码必须包含测试
- ✅ 所有配置必须通过 schema 验证
- ✅ 所有错误必须正确传播

---

## 用户偏好

- 用户使用中文界面优先
- 配置文件使用 TOML 格式
- 日志级别默认 INFO
- 默认主题: 月光主题 (Moonlight)

---

## 常见模式

### 生命周期

```lua
-- 应用生命周期
local app = XiYuanApp.new()
app:init(config)
app:run()
app:stop()
```

### 模块初始化

```lua
local M = {}
M.__index = M

function M.new(...)
    local self = setmetatable({}, M)
    self:_init(...)
    return self
end

function M:_init(options)
    -- 初始化逻辑
end

function M:destroy()
    -- 清理资源
end

return M
```

---

## 已知约束

- Lua 5.5 为目标版本
- 跨平台支持需要处理路径分隔符
- C 扩展需要在构建时编译
- 不使用 LuaJIT 特有功能

---

## 意象与品牌

| 意象 | 象征 | 实现 |
|------|------|------|
| 月亮 | 皎洁、安全、守护 | 月夜配色 |
| 潮汐 | 规律、连接、流动 | 潮汐动画 |
| 海洋 | 广阔、包容、深邃 | 蓝色渐变 |
| 源头 | 纯净、可信、起源 | 数据加密 |
