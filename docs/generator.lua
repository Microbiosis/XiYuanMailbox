---
--- 汐源邮箱 API 文档自动生成器
--- 从源代码提取文档注释并生成 Markdown 格式
---

local docs = {}

-- ============================================
-- 工具函数
-- ============================================

--- 解析 Lua 代码块
---@param code string Lua 代码
---@return table 函数信息列表
local function parse_code_block(code)
    local functions = {}
    local current = nil
    local lines = {}
    local in_multiline = false
    local multiline_start = 0

    for i, line in ipairs(code) do
        -- 检查多行注释开始/结束
        if line:match("^%s*%-%-%[%[") then
            in_multiline = true
            multiline_start = i
            -- 检查是否是 --[[...]] 单行形式
            if line:match("%]%]$") and not line:match("%[%[.+%]%]") then
                in_multiline = false
            end
        elseif line:match("^%s*%]%]$") and in_multiline then
            in_multiline = false
        end

        -- 在多行注释中查找 @module @class @function @param @return @see
        if in_multiline then
            local doc_tag = line:match("^%s*@([a-z]+)")
            if doc_tag then
                if not current then
                    current = { params = {}, returns = {}, sees = {}, examples = {} }
                end
                if doc_tag == "param" then
                    local p_name, p_type, p_desc = line:match("@param%s+(%S+)%s+([^%s]+)%s+(.+)")
                    if p_name then
                        table.insert(current.params, { name = p_name, type = p_type, desc = p_desc })
                    end
                elseif doc_tag == "return" or doc_tag == "returns" then
                    local r_type, r_desc = line:match("@returns?%s+([^%s]+)%s+(.+)")
                    if r_type then
                        table.insert(current.returns, { type = r_type, desc = r_desc })
                    else
                        local r_type2 = line:match("@returns?%s+(.+)")
                        if r_type2 then
                            table.insert(current.returns, { type = r_type2, desc = "" })
                        end
                    end
                elseif doc_tag == "see" then
                    local ref = line:match("@see%s+(.+)")
                    if ref then
                        table.insert(current.sees, ref)
                    end
                elseif doc_tag == "example" then
                    current.has_example = true
                elseif doc_tag == "function" then
                    local fn_name = line:match("@function%s+(.+)")
                    if fn_name then
                        if current and current.name then
                            table.insert(functions, current)
                        end
                        current = { name = fn_name, params = {}, returns = {}, sees = {}, examples = {} }
                    end
                end
            end
        end

        -- 检查函数定义
        local fn_line = line:match("^%s*---%s*(.+)")

        -- 检查 local function
        local is_local = line:match("^%s*local%s+function")
        if is_local then
            fn_line = nil
        end

        if fn_line then
            -- 处理 function module:method() 或 function module.method()
            local fn_name, fn_desc = fn_line:match("^function%s+([%w_]+[%w_.:]*):([%w_]+)%s*%(")
            local module_name = fn_line:match("^function%s+([%w_]+)[%w_.:]*:[%w_]+%s*%(")

            if not fn_name then
                fn_name, fn_desc = fn_line:match("^function%s+([%w_]+%.[%w_]+)%s*%(%s*%)")
                module_name = fn_line:match("^function%s+([%w_]+)%.")
            end

            if not fn_name then
                fn_name = fn_line:match("^function%s+([%w_]+)")
                module_name = nil
            end

            -- 提取简短描述（第一行注释）
            local short_desc = ""
            if i > 1 and code[i-1]:match("^%s*---") then
                short_desc = code[i-1]:match("^%s*---%s*(.+)")
            end

            if fn_name and fn_name ~= "" then
                if current and current.name then
                    table.insert(functions, current)
                end
                current = {
                    name = fn_name,
                    module = module_name,
                    short_desc = short_desc,
                    params = {},
                    returns = {},
                    sees = {}
                }
            end
        end

        -- 检查 @param 注释（在函数定义后）
        local param_line = line:match("^%s*---%s*@param%s+(%S+)%s+(%S+)%s+(.+)")
        if param_line and current then
            table.insert(current.params, { name = param_line, type = "", desc = "" })
        end
    end

    if current and current.name then
        table.insert(functions, current)
    end

    return functions
end

--- 转义 Markdown 特殊字符
---@param text string 原文
---@return string 转义后文本
local function escape_md(text)
    if not text then return "" end
    return text:gsub("[\\`%*_%{%}%[%]]", "\\%1")
end

--- 格式化类型
---@param type_str string 类型字符串
---@return string 格式化后类型
local function format_type(type_str)
    if not type_str or type_str == "" then
        return "`any`"
    end
    -- 链接化常用类型
    local linked = type_str
        :gsub("xiyuan_([%w_]+)", "`xiyuan_%1`")
        :gsub("Xiyuan([%w_]+)", "`Xi Yuan%1`")
        :gsub("Emitter", "`Emitter`")
        :gsub("Listener", "`Listener`")
        :gsub("Hook", "`Hook`")
        :gsub("Window", "`Window`")
        :gsub("Theme", "`Theme`")
    return "`" .. linked .. "`"
end

-- ============================================
-- 文档生成器
-- ============================================

--- 创建新生成器实例
---@param opts table 配置选项
---@return table 生成器实例
function docs.generator(opts)
    opts = opts or {}
    local self = {
        output_dir = opts.output_dir or "./docs/api",
        title = opts.title or "汐源邮箱 API 文档",
        version = opts.version or "2.0.0",
    }

    --- 生成模块文档
    ---@param module_path string 模块路径
    ---@param source_code string 源代码
    ---@return string Markdown 文档
    function self:generate_module(module_path, source_code)
        local lines = {}
        local code_lines = {}

        -- 解析文件
        local file_lines = {}
        for line in source_code:gmatch("[^\r\n]+") do
            table.insert(file_lines, line)
        end

        -- 提取模块注释
        local module_name = module_path:match("([^/]+)$") or module_path
        local module_desc = ""
        local module_author = ""
        local module_since = ""
        local functions = {}
        local current_fn = nil
        local in_doc = false
        local doc_block = {}

        for i, line in ipairs(file_lines) do
            -- 模块头部注释
            if line:match("^%s*---$") and i == 1 then
                module_desc = file_lines[i+1] or ""
                module_desc = module_desc:gsub("^%s*---%s*", "")

                -- 查找 @author @since
                for j = i+1, #file_lines do
                    local l = file_lines[j]
                    if l:match("^%s*---") then
                        local author = l:match("@author%s+(.+)")
                        local since = l:match("@since%s+(.+)")
                        if author then module_author = author end
                        if since then module_since = since end
                    elseif not l:match("^%s*---") and not l:match("^%s*%-%-") then
                        break
                    end
                end
            end

            -- 函数注释
            if line:match("^%s*---") and not line:match("@") then
                in_doc = true
                doc_block = {}
                local desc = line:match("^%s*---%s*(.+)")
                if desc then
                    table.insert(doc_block, desc)
                end
            elseif in_doc and line:match("^%s*---") then
                local tag_line = line:match("^%s*---%s*(.+)")
                if tag_line then
                    if tag_line:match("^@") then
                        -- 解析标签
                        if tag_line:match("^@param") then
                            local p_name, p_type, p_desc = tag_line:match("@param%s+(%S+)%s+([%w{}|]+)%s*(.*)")
                            if not current_fn then
                                current_fn = { name = "", params = {}, returns = {}, desc = table.concat(doc_block, " ") }
                            end
                            if p_name then
                                table.insert(current_fn.params, { name = p_name, type = p_type or "any", desc = p_desc or "" })
                            end
                        elseif tag_line:match("^@return") or tag_tag:match("^@returns") then
                            local r_type, r_desc = tag_line:match("@returns?%s+([%w{}|]+)%s*(.*)")
                            if not current_fn then
                                current_fn = { name = "", params = {}, returns = {}, desc = table.concat(doc_block, " ") }
                            end
                            if r_type then
                                table.insert(current_fn.returns, { type = r_type, desc = r_desc or "" })
                            end
                        end
                    else
                        table.insert(doc_block, tag_line)
                    end
                end
            elseif in_doc and not line:match("^%s*---") and not line:match("^%s*%-%-") then
                in_doc = false
            end

            -- 函数定义
            local fn_def = line:match("^%s*function%s+([%w_.:]+)%s*%(")
            if fn_def then
                if current_fn and current_fn.name ~= "" then
                    table.insert(functions, current_fn)
                end
                local fn_name = fn_def:match(":[%w_]+$") and fn_def or fn_def
                current_fn = {
                    name = fn_name,
                    params = {},
                    returns = {},
                    desc = table.concat(doc_block, " ")
                }
                doc_block = {}
            end
        end

        if current_fn and current_fn.name ~= "" then
            table.insert(functions, current_fn)
        end

        -- 生成 Markdown
        table.insert(lines, "# " .. module_name)
        table.insert(lines, "")
        table.insert(lines, "**模块路径：** `" .. module_path .. "`")
        table.insert(lines, "")

        if module_desc ~= "" then
            table.insert(lines, module_desc)
            table.insert(lines, "")
        end

        if module_author ~= "" then
            table.insert(lines, "> **作者：** " .. module_author)
        end
        if module_since ~= "" then
            table.insert(lines, "> **版本：** " .. module_since)
        end
        if module_author ~= "" or module_since ~= "" then
            table.insert(lines, "")
        end

        -- 函数列表
        if #functions > 0 then
            table.insert(lines, "## 函数参考")
            table.insert(lines, "")

            for _, fn in ipairs(functions) do
                table.insert(lines, "### `" .. fn.name .. "`")
                table.insert(lines, "")
                if fn.desc and fn.desc ~= "" then
                    table.insert(lines, fn.desc)
                    table.insert(lines, "")
                end

                if #fn.params > 0 then
                    table.insert(lines, "**参数：**")
                    table.insert(lines, "")
                    table.insert(lines, "| 参数名 | 类型 | 说明 |")
                    table.insert(lines, "|--------|------|------|")
                    for _, p in ipairs(fn.params) do
                        table.insert(lines, "| `" .. p.name .. "` | " .. format_type(p.type) .. " | " .. escape_md(p.desc) .. " |")
                    end
                    table.insert(lines, "")
                end

                if #fn.returns > 0 then
                    table.insert(lines, "**返回值：**")
                    table.insert(lines, "")
                    for _, r in ipairs(fn.returns) do
                        table.insert(lines, "- " .. format_type(r.type) .. " " .. escape_md(r.desc))
                    end
                    table.insert(lines, "")
                end
            end
        end

        return table.concat(lines, "\n")
    end

    --- 扫描目录生成索引
    ---@param src_dir string 源码目录
    ---@return table 模块列表
    function self:scan_modules(src_dir)
        local modules = {}

        local function scan(dir, prefix)
            local handle = io.popen('find "' .. dir .. '" -name "*.lua" -type f 2>/dev/null || ls -R "' .. dir .. '"')
            if handle then
                local output = handle:read("*a")
                handle:close()

                for line in output:gmatch("[^\r\n]+") do
                    if line:match("%.lua$") and not line:match("init%.lua$") then
                        local rel_path = line:gsub(dir .. "/?", "")
                        local module_name = rel_path:gsub("%.lua$", ""):gsub("/", ".")
                        table.insert(modules, {
                            path = line,
                            module = module_name,
                            name = module_name:match("%.([^.]+)$") or module_name
                        })
                    end
                end
            end
        end

        if src_dir then
            scan(src_dir, "")
        end

        return modules
    end

    --- 生成索引页
    ---@param categories table 分类模块
    ---@return string Markdown 内容
    function self:generate_index(categories)
        local lines = {}
        table.insert(lines, "# " .. self.title)
        table.insert(lines, "")
        table.insert(lines, "> 版本：" .. self.version .. " | 生成时间：" .. os.date("%Y-%m-%d %H:%M:%S"))
        table.insert(lines, "")
        table.insert(lines, "---")
        table.insert(lines, "")

        for cat_name, modules in pairs(categories) do
            table.insert(lines, "## " .. cat_name)
            table.insert(lines, "")
            table.insert(lines, "| 模块 | 说明 |")
            table.insert(lines, "|------|------|")
            for _, mod in ipairs(modules) do
                local desc = mod.desc or ""
                table.insert(lines, "| [`" .. mod.module .. "`](" .. mod.path .. ") | " .. desc .. " |")
            end
            table.insert(lines, "")
        end

        return table.concat(lines, "\n")
    end

    return self
end

-- ============================================
-- 预设文档模板
-- ============================================

--- 生成快速入门文档
---@return string Markdown 内容
function docs.quickstart()
    return [[# 汐源邮箱快速入门

## 安装

### 环境要求

- Lua 5.4+ 或 LuaJIT
- OpenSSL (用于 TLS 加密)
- POSIX 兼容系统 (Linux/macOS) 或 Windows

### 编译 C 扩展

```bash
cd ext
make
sudo make install
```

## 快速开始

### 1. 初始化应用

```lua
local xiyuan = require("xiyuan")

-- 创建应用实例
local app = xiyuan.app.new({
    data_dir = "~/.local/share/xiyuan",
    config_dir = "~/.config/xiyuan"
})

-- 启动应用
app:start()
```

### 2. 添加邮箱账户

```lua
local account = xiyuan.account.new({
    email = "your.email@example.com",
    imap_host = "imap.example.com",
    imap_port = 993,
    smtp_host = "smtp.example.com",
    smtp_port = 465,
    username = "your.email@example.com",
    password = "your-password"
})

-- 保存账户
app:add_account(account)
```

### 3. 收发邮件

```lua
-- 同步邮件
app:get_mailbox():sync_all()

-- 获取邮件列表
local emails = app:get_mailbox():get_emails("INBOX")

-- 读取邮件
local email = emails[1]
print("主题:", email:get_subject())
print("发件人:", email:get_from())

-- 发送邮件
local mail = xiyuan.mail.new({
    to = "recipient@example.com",
    subject = "测试邮件",
    body = "这是一封测试邮件"
})
app:send(mail)
```

### 4. 搜索邮件

```lua
-- 搜索主题包含"重要"的邮件
local results = app:get_mailbox():search({
    query = "subject:重要",
    folder = "INBOX"
})

-- 高级搜索
local results = app:get_mailbox():search({
    query = "from:boss AND subject:报告",
    folder = "INBOX",
    criteria = {
        read = false,
        starred = true
    }
})
```

### 5. 使用事件系统

```lua
-- 监听新邮件事件
xiyuan.event.on("mail:receive", function(data)
    print("收到新邮件:", data.mail:get_subject())
end)

-- 监听同步完成事件
xiyuan.event.on("sync:complete", function(data)
    print("同步完成:", data.count, "封邮件")
end)
```

## 下一步

- 查看 [用户手册](./user-guide.md) 了解更多功能
- 查看 [开发者指南](./dev-guide.md) 了解扩展开发
- 查看 [API 文档](./api/) 了解完整 API 参考
]]
end

--- 生成配置参考文档
---@return string Markdown 内容
function docs.config_reference()
    return [[# 汐源邮箱配置参考

## 配置文件位置

| 平台 | 配置文件路径 |
|------|-------------|
| Linux | `~/.config/xiyuan/config.toml` |
| macOS | `~/Library/Application Support/xiyuan/config.toml` |
| Windows | `%APPDATA%\xiyuan\config.toml` |

## 配置结构

```toml
[app]
name = "xiyuan"
version = "2.0.0"
debug = false

[app.data_dir]
path = "~/.local/share/xiyuan"
fallback = "/tmp/xiyuan"

[log]
level = "INFO"           # TRACE, DEBUG, INFO, WARN, ERROR, FATAL
file = "~/.local/share/xiyuan/logs/xiyuan.log"
rotation = "daily"       # daily, weekly, monthly
max_size = "10MB"
max_age = 7
compress = true

[ui]
type = "desktop"         # desktop, tui
theme = "proton"         # proton, dark, light
font = "JetBrains Mono"
font_size = 14
density = "comfortable"  # compact, comfortable, spacious

[ui.window]
width = 1200
height = 800
min_width = 800
min_height = 600
maximized = false
fullscreen = false

[accounts]
default = "your.email@example.com"

[account."your.email@example.com"]
email = "your.email@example.com"
display_name = "你的名字"

[account."your.email@example.com".imap]
host = "imap.example.com"
port = 993
ssl = true
username = "your.email@example.com"

[account."your.email@example.com".smtp]
host = "smtp.example.com"
port = 465
ssl = true
username = "your.email@example.com"

[security]
check_trackers = true
check_phishing = true
block_attachments = ["exe", "bat", "cmd", "ps1"]
max_attachment_size = "25MB"

[sync]
interval = 300          # 秒
auto_sync = true
sync_on_start = true
watch_for_changes = true
```
]]
end

--- 生成错误码参考文档
---@return string Markdown 内容
function docs.error_reference()
    return [[# 汐源邮箱错误码参考

## 错误码结构

错误码格式：`XY-####`

| 前缀 | 分类 | 范围 |
|------|------|------|
| XY | 汐源 | 固定前缀 |
| X | 大类 | 1-9 |
| #### | 序号 | 0001-9999 |

## 错误分类

### 1xxx - 系统错误 (SYS)

| 错误码 | 常量 | 说明 |
|--------|------|------|
| 1001 | `XIYUAN_ERR_SYS_INIT` | 系统初始化失败 |
| 1002 | `XIYUAN_ERR_SYS_SHUTDOWN` | 系统关闭失败 |
| 1003 | `XIYUAN_ERR_SYS_MEMORY` | 内存分配失败 |
| 1004 | `XIYUAN_ERR_SYS_THREAD` | 线程创建失败 |
| 1005 | `XIYUAN_ERR_SYS_TIMEOUT` | 操作超时 |

### 2xxx - 网络错误 (NET)

| 错误码 | 常量 | 说明 |
|--------|------|------|
| 2001 | `XIYUAN_ERR_NET_CONNECT` | 连接失败 |
| 2002 | `XIYUAN_ERR_NET_TIMEOUT` | 连接超时 |
| 2003 | `XIYUAN_ERR_NET_DNS` | DNS 解析失败 |
| 2004 | `XIYUAN_ERR_NET_REFUSED` | 连接被拒绝 |
| 2005 | `XIYUAN_ERR_NET_RESET` | 连接被重置 |
| 2006 | `XIYUAN_ERR_NET_TLS` | TLS 握手失败 |
| 2007 | `XIYUAN_ERR_NET_CERT` | 证书验证失败 |

### 3xxx - 协议错误 (PROT)

| 错误码 | 常量 | 说明 |
|--------|------|------|
| 3001 | `XIYUAN_ERR_PROT_IMAP` | IMAP 协议错误 |
| 3002 | `XIYUAN_ERR_PROT_SMTP` | SMTP 协议错误 |
| 3003 | `XIYUAN_ERR_PROT_POP3` | POP3 协议错误 |
| 3004 | `XIYUAN_ERR_PROT_PARSE` | 协议解析错误 |
| 3005 | `XIYUAN_ERR_PROT_RESPONSE` | 无效响应 |

### 4xxx - 存储错误 (STO)

| 错误码 | 常量 | 说明 |
|--------|------|------|
| 4001 | `XIYUAN_ERR_STO_OPEN` | 存储打开失败 |
| 4002 | `XIYUAN_ERR_STO_WRITE` | 写入失败 |
| 4003 | `XIYUAN_ERR_STO_READ` | 读取失败 |
| 4004 | `XIYUAN_ERR_STO_SPACE` | 空间不足 |
| 4005 | `XIYUAN_ERR_STO_LOCK` | 锁定失败 |

### 5xxx - 认证错误 (AUTH)

| 错误码 | 常量 | 说明 |
|--------|------|------|
| 5001 | `XIYUAN_ERR_AUTH_LOGIN` | 登录失败 |
| 5002 | `XIYUAN_ERR_AUTH_TOKEN` | 令牌无效 |
| 5003 | `XIYUAN_ERR_AUTH_EXPIRED` | 认证过期 |
| 5004 | `XIYUAN_ERR_AUTH_PERM` | 权限不足 |
| 5005 | `XIYUAN_ERR_AUTH_2FA` | 2FA 验证失败 |

### 6xxx - 配置错误 (CFG)

| 错误码 | 常量 | 说明 |
|--------|------|------|
| 6001 | `XIYUAN_ERR_CFG_PARSE` | 配置解析失败 |
| 6002 | `XIYUAN_ERR_CFG_MISSING` | 缺少必需配置 |
| 6003 | `XIYUAN_ERR_CFG_INVALID` | 配置值无效 |
| 6004 | `XIYUAN_ERR_CFG_PERM` | 权限不足 |

### 7xxx - 验证错误 (VAL)

| 错误码 | 常量 | 说明 |
|--------|------|------|
| 7001 | `XIYUAN_ERR_VAL_EMAIL` | 邮箱格式无效 |
| 7002 | `XIYUAN_ERR_VAL_URL` | URL 格式无效 |
| 7003 | `XIYUAN_ERR_VAL_SCHEMA` | Schema 验证失败 |
| 7004 | `XIYUAN_ERR_VAL_SIZE` | 大小超限 |

### 8xxx - 用户错误 (USR)

| 错误码 | 常量 | 说明 |
|--------|------|------|
| 8001 | `XIYUAN_ERR_USR_CANCEL` | 用户取消 |
| 8002 | `XIYUAN_ERR_USR_INPUT` | 无效输入 |
| 8003 | `XIYUAN_ERR_USR_ABORT` | 操作中止 |

### 9xxx - 内部错误 (INT)

| 错误码 | 常量 | 说明 |
|--------|------|------|
| 9001 | `XIYUAN_ERR_INT_ASSERT` | 断言失败 |
| 9002 | `XIYUAN_ERR_INT_STATE` | 状态错误 |
| 9003 | `XIYUAN_ERR_INT_NOTIMPL` | 功能未实现 |
| 9004 | `XIYUAN_ERR_INT_BUG` | 代码 bug |

## 错误处理示例

```lua
local ok, err = pcall(function()
    account:login()
end)

if not ok then
    if err.code == 5001 then
        print("登录失败：用户名或密码错误")
    elseif err.code == 5006 then
        print("TLS 证书验证失败")
    else
        print("未知错误:", err.message)
    end
end
```
]]
end

--- 生成事件参考文档
---@return string Markdown 内容
function docs.event_reference()
    return [[# 汐源邮箱事件参考

## 事件系统概述

汐源邮箱使用发布-订阅模式的事件系统，支持：

- 同步/异步事件触发
- 事件命名空间
- 一次性订阅
- 事件传播（冒泡/捕获）
- 钩子系统

## 全局事件

### 应用事件

| 事件名 | 说明 | 参数 |
|--------|------|------|
| `app:start` | 应用启动 | - |
| `app:ready` | 启动完成 | `{ version }` |
| `app:quit` | 应用退出 | `{ code }` |
| `app:error` | 应用错误 | `{ error }` |
| `app:update` | 应用更新 | `{ from, to }` |

### 账户事件

| 事件名 | 说明 | 参数 |
|--------|------|------|
| `account:add` | 添加账户 | `{ account }` |
| `account:remove` | 删除账户 | `{ account }` |
| `account:login` | 账户登录 | `{ account, method }` |
| `account:logout` | 账户登出 | `{ account }` |
| `account:error` | 账户错误 | `{ account, error }` |

### 邮件事件

| 事件名 | 说明 | 参数 |
|--------|------|------|
| `mail:receive` | 收到邮件 | `{ mail }` |
| `mail:send` | 发送邮件 | `{ mail, status }` |
| `mail:read` | 阅读邮件 | `{ mail }` |
| `mail:delete` | 删除邮件 | `{ mail }` |
| `mail:move` | 移动邮件 | `{ mail, from, to }` |
| `mail:flag` | 标记邮件 | `{ mail, flag }` |

### 同步事件

| 事件名 | 说明 | 参数 |
|--------|------|------|
| `sync:start` | 同步开始 | `{ account }` |
| `sync:progress` | 同步进度 | `{ account, current, total }` |
| `sync:complete` | 同步完成 | `{ account, result }` |
| `sync:error` | 同步错误 | `{ account, error }` |
| `sync:idle` | IDLE 通知 | `{ account, folder }` |

### UI 事件

| 事件名 | 说明 | 参数 |
|--------|------|------|
| `ui:theme` | 主题切换 | `{ theme }` |
| `ui:focus` | 焦点变化 | `{ widget }` |
| `ui:resize` | 窗口调整 | `{ width, height }` |

## 使用示例

### 基本用法

```lua
-- 监听事件
xiyuan.event.on("mail:receive", function(data)
    print("收到邮件:", data.mail:get_subject())
end)

-- 一次性监听
xiyuan.event.once("sync:complete", function(data)
    print("同步完成！")
end)

-- 触发事件
xiyuan.event.emit("mail:send", { mail = mail })
```

### 事件命名空间

```lua
-- 使用冒号分隔命名空间
xiyuan.event.on("account:login", handler)
xiyuan.event.on("account:logout", handler)

-- 监听所有 account 相关事件
xiyuan.event.on("account:*", function(event, data)
    print("账户事件:", event)
end)
```

### 异步事件

```lua
-- 异步触发，不阻塞
xiyuan.event.emit_async("mail:receive", { mail = mail })
```

### 事件传播

```lua
-- 启用事件传播
xiyuan.event.emit("mail:receive", { mail = mail }, { bubbles = true })

-- 捕获阶段
widget:on("click", handler, { phase = "capture" })

-- 冒泡阶段
widget:on("click", handler, { phase = "bubble" })
```

### 钩子系统

```lua
-- 注册前置钩子
xiyuan.hook.add_action("mail:send:before", function(mail)
    -- 验证邮件内容
    if not mail:validate() then
        return false, "邮件验证失败"
    end
    return true
end)

-- 注册后置钩子
xiyuan.hook.add_action("mail:send:after", function(mail, result)
    -- 记录发送日志
    log:info("邮件已发送:", mail:get_subject())
end)
```
]]
end

-- 导出
return docs
