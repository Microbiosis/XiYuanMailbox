# 汐源邮箱开发者指南

> 版本：2.0.0

---

## 目录

1. [架构概述](#架构概述)
2. [项目结构](#项目结构)
3. [核心概念](#核心概念)
4. [模块开发](#模块开发)
5. [扩展开发](#扩展开发)
6. [UI 组件](#ui-组件)
7. [测试指南](#测试指南)
8. [性能优化](#性能优化)
9. [贡献指南](#贡献指南)

---

## 架构概述

### 六层架构

```
┌─────────────────────────────────────────────────────────┐
│                     界面展现层 (UI)                      │
│              TUI (终端) / Desktop (桌面)                 │
├─────────────────────────────────────────────────────────┤
│                   业务逻辑层 (Service)                   │
│     Account / Mailbox / Contact / Sync / Search         │
├─────────────────────────────────────────────────────────┤
│                   协议服务层 (Protocol)                   │
│           IMAP / SMTP / POP3 / OAuth                   │
├─────────────────────────────────────────────────────────┤
│                   数据存储层 (Storage)                   │
│         Maildir / Cache / Index / Database             │
├─────────────────────────────────────────────────────────┤
│                   核心引擎层 (Core)                      │
│  Config / Log / Event / Error / Thread / Crypto / MIME │
├─────────────────────────────────────────────────────────┤
│                 C/C++ 扩展层 (Extension)                 │
│      Socket / JSON / Regex / TLS / FileSystem          │
└─────────────────────────────────────────────────────────┘
```

### 设计原则

1. **模块化**：每个模块职责单一，低耦合高内聚
2. **可扩展**：支持插件和自定义扩展
3. **跨平台**：统一接口屏蔽平台差异
4. **命名规范**：统一 `xiyuan_` 前缀
5. **延迟加载**：按需加载模块，提高启动速度

---

## 项目结构

```
xiyuan-mailbox/
├── src/                      # Lua 源代码
│   ├── xiyuan/              # 核心引擎层
│   │   ├── xiyuan_config/
│   │   ├── xiyuan_log/
│   │   ├── xiyuan_event/
│   │   ├── xiyuan_error/
│   │   ├── xiyuan_thread/
│   │   ├── xiyuan_mime/
│   │   ├── xiyuan_crypto/
│   │   └── xiyuan_net/
│   ├── protocol/            # 协议服务层
│   │   ├── xiyuan_imap/
│   │   ├── xiyuan_smtp/
│   │   ├── xiyuan_pop3/
│   │   └── xiyuan_oauth/
│   ├── storage/            # 数据存储层
│   │   ├── xiyuan_maildir/
│   │   ├── xiyuan_cache/
│   │   ├── xiyuan_index/
│   │   └── xiyuan_db/
│   ├── service/           # 业务逻辑层
│   │   ├── xiyuan_account/
│   │   ├── xiyuan_mailbox/
│   │   ├── xiyuan_contact/
│   │   ├── xiyuan_sync/
│   │   ├── xiyuan_search/
│   │   └── xiyuan_security/
│   ├── tui/              # 终端界面层
│   └── desktop/          # 桌面界面层
├── ext/                   # C/C++ 扩展
│   ├── include/          # 头文件
│   └── src/             # 源文件
├── tests/                # 测试文件
├── docs/                 # 文档
├── assets/              # 资源文件
└── v1_legacy/              # 旧版本归档
```

---

## 核心概念

### 模块入口模式

每个模块使用统一的入口模式：

```lua
--- 模块说明
local M = {}

-- 导入依赖
local emitter = require("xiyuan.xiyuan_event.emitter")

-- 创建类
function M.new(opts)
    local self = {}
    setmetatable(self, { __index = M })
    -- 初始化
    return self
end

-- 导出方法
function M:do_something()
    -- 实现
end

return M
```

### 事件系统

汐源邮箱使用发布-订阅模式的事件系统：

```lua
local event = require("xiyuan.xiyuan_event")

-- 监听事件
event.on("mail:receive", function(data)
    print("收到邮件:", data.mail:get_subject())
end)

-- 触发事件
event.emit("mail:send", {
    mail = mail,
    status = "success"
})
```

### 错误处理

统一的错误码体系：

```lua
local error = require("xiyuan.xiyuan_error")

-- 创建错误
local err = error.new({
    code = 2001,           -- NET_CONNECT
    message = "连接失败",
    cause = "timeout",
    context = { host = "imap.example.com" }
})

-- 错误传播
if not ok then
    return nil, err
end
```

---

## 模块开发

### 创建新模块

1. 在对应层创建目录
2. 创建 `init.lua` 入口文件
3. 实现核心功能
4. 添加测试用例

**示例：创建自定义服务模块**

```lua
-- src/service/xiyuan_myservice/init.lua
---
--- 我的自定义服务
---

local M = {}
M.__index = M

-- 模块元数据
M._name = "myservice"
M._version = "1.0.0"

--- 创建服务实例
function M.new(opts)
    local self = setmetatable({}, M)
    self.opts = opts or {}
    return self
end

--- 初始化服务
function M:init()
    -- 订阅事件
    self:on("ready", self._on_ready)
    return true
end

--- 清理服务
function M:cleanup()
    -- 取消事件订阅
    return true
end

return M
```

### 扩展现有模块

通过事件钩子扩展功能：

```lua
-- 扩展邮件发送流程
xiyuan.hook.add_action("mail:send:before", function(mail)
    -- 验证邮件
    if not mail:validate() then
        return false, "邮件验证失败"
    end
    return true
end)

xiyuan.hook.add_action("mail:send:after", function(mail, result)
    -- 记录日志
    if result then
        log:info("邮件发送成功:", mail:get_subject())
    end
end)
```

### 协议实现

实现自定义协议：

```lua
-- 协议状态机
local states = {
    DISCONNECTED = 0,
    CONNECTING = 1,
    CONNECTED = 2,
    AUTHENTICATED = 3,
    READY = 4
}

local protocol = {}

function protocol.new(socket)
    local self = {
        socket = socket,
        state = states.DISCONNECTED
    }
    return setmetatable(self, { __index = protocol })
end

function protocol:connect(host, port)
    self.socket:connect(host, port)
    self.state = states.CONNECTING
    -- 等待响应并转换状态
end
```

---

## 扩展开发

### C 扩展规范

汐源邮箱的 C 扩展遵循以下规范：

**头文件模板：**

```c
#ifndef XIYUAN_EXTENSION_H
#define XIYUAN_EXTENSION_H

#include "xiyuan.h"

// 版本信息
#define XIYUAN_EXT_VERSION_MAJOR 1
#define XIYUAN_EXT_VERSION_MINOR 0
#define XIYUAN_EXT_VERSION_PATCH 0

#ifdef __cplusplus
extern "C" {
#endif

// 导出函数
XIYUAN_API int xiyuan_ext_init(lua_State* L);
XIYUAN_API const char* xiyuan_ext_version(void);

#ifdef __cplusplus
}
#endif

#endif /* XIYUAN_EXTENSION_H */
```

**Lua 注册：**

```c
static const luaL_Reg xiyuan_ext_lib[] = {
    {"new", xiyuan_ext_new},
    {"destroy", xiyuan_ext_destroy},
    {"do_something", xiyuan_ext_do_something},
    {NULL, NULL}
};

int xiyuan_ext_init(lua_State* L) {
    luaL_newlib(L, xiyuan_ext_lib);
    return 1;
}
```

### 编译扩展

```bash
cd ext
make MODULE=my_extension
```

### 加载扩展

```lua
-- 在代码中加载
local ext = require("xiyuan.my_extension")
local obj = ext.new(opts)
```

---

## UI 组件

### 创建自定义组件

桌面界面组件继承体系：

```lua
-- src/desktop/xiyuan_desktop/widget/my_widget.lua
---
--- 自定义组件
---

local widget = require("xiyuan.desktop.widget")
local MyWidget = widget.define("MyWidget", {
    -- 组件属性
    width = 100,
    height = 50,
    text = "",

    -- 样式
    style = {
        background = "#194D7E",
        foreground = "#FFFFFF",
        border = 1,
        border_color = "#2E8B8B"
    }
})

function MyWidget:on_init()
    -- 初始化
end

function MyWidget:on_draw(ctx)
    -- 绘制
    ctx:fill_rect(0, 0, self.width, self.height, self.style.background)
    ctx:draw_text(self.text, 5, 5, self.style.foreground)
end

function MyWidget:on_click(x, y, button)
    -- 处理点击
end

return MyWidget
```

### 布局系统

```lua
-- 布局示例
local layout = require("xiyuan.desktop.layout")

-- 垂直布局
local vbox = layout.VBox.new({
    spacing = 10,
    padding = 5
})

-- 添加组件
vbox:add(header_label)
vbox:add(content_area)

-- 嵌套水平布局
local hbox = layout.HBox.new({
    spacing = 5
})
hbox:add(sidebar)
hbox:add(main_content)
vbox:add(hbox)
```

---

## 测试指南

### 测试框架

汐源邮箱使用 BDD 风格的测试框架：

```lua
-- tests/test_example.lua
local test = require("tests.test_framework")
local Assert = test.assert

describe("我的模块", function()
    before_each(function()
        -- 每个测试前的准备
    end)

    it("应该正确初始化", function()
        local obj = my_module.new()
        Assert.is_not_nil(obj)
    end)

    it("应该正确计算", function()
        local result = my_module.calculate(2, 3)
        Assert.equals(5, result)
    end)

    it("应该处理错误", function()
        local ok, err = pcall(function()
            my_module.invalid_operation()
        end)
        Assert.is_false(ok)
        Assert.contains("invalid", err.message)
    end)
end)
```

### 运行测试

```bash
# 运行所有测试
lua tests/run.lua

# 运行特定测试
lua tests/run.lua test_core

# 详细输出
lua tests/run.lua -v

# 过滤测试
lua tests/run.lua -f "event"
```

### 断言参考

| 断言 | 说明 |
|------|------|
| `equals(a, b)` | 值相等 |
| `not_equals(a, b)` | 值不等 |
| `is_true(v)` | 为 true |
| `is_false(v)` | 为 false |
| `is_nil(v)` | 为 nil |
| `is_number(v)` | 是数字 |
| `is_string(v)` | 是字符串 |
| `is_table(v)` | 是表 |
| `is_function(v)` | 是函数 |
| `contains(s, substr)` | 包含子串 |
| `matches(s, pattern)` | 匹配正则 |
| `error(fn)` | 抛出错误 |
| `has_keys(t, ...)` | 包含键 |

---

## 性能优化

### 延迟加载

```lua
-- 模块延迟加载
local _cache = setmetatable({}, { __mode = "v" })

local function get_heavy_module()
    if _cache.module then
        return _cache.module
    end
    _cache.module = require("xiyuan.heavy_module")
    return _cache.module
end
```

### 批量操作

```lua
-- 批量更新标志
account:get_mailbox():batch(function()
    for _, email in ipairs(emails) do
        email:set_flag("\\Seen")
    end
end)
```

### 缓存策略

```lua
local cache = require("xiyuan.xiyuan_cache")

local my_cache = cache.new({
    max_size = 1000,      -- 最大条目数
    ttl = 3600,          -- 过期时间（秒）
    strategy = "lru"     -- LRU 策略
})

-- 使用缓存
local value = my_cache:get("key")
if not value then
    value = compute_expensive()
    my_cache:set("key", value)
end
```

---

## 贡献指南

### 代码规范

1. **命名**：使用 `xiyuan_` 前缀
2. **注释**：使用 `--` 单行注释
3. **文档**：导出函数添加 `@param` `@return` 注释
4. **缩进**：4 空格
5. **行长**：不超过 120 字符

### 提交流程

1. Fork 仓库
2. 创建功能分支 (`git checkout -b feature/my-feature`)
3. 编写代码和测试
4. 确保所有测试通过 (`lua tests/run.lua`)
5. 提交更改 (`git commit -m "feat: 添加新功能"`)
6. 推送到分支 (`git push origin feature/my-feature`)
7. 创建 Pull Request

### Commit 消息规范

```
<type>(<scope>): <subject>

<body>

<footer>
```

**类型：**

| 类型 | 说明 |
|------|------|
| feat | 新功能 |
| fix | 修复 bug |
| docs | 文档更新 |
| style | 代码格式 |
| refactor | 重构 |
| test | 测试相关 |
| chore | 构建/工具 |

**示例：**

```
feat(account): 添加 OAuth 认证支持

- 实现 Google OAuth 流程
- 添加令牌刷新机制
- 更新账户配置格式

Closes #123
```

---

## API 参考

完整 API 文档请查看：

- [API 索引](./api/index.md)
- [核心模块](./api/xiyuan.md)
- [事件系统](./api/xiyuan_event.md)
- [协议模块](./api/xiyuan_imap.md)
- [存储模块](./api/xiyuan_maildir.md)
