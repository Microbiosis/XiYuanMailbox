# XiYuan Mailbox - 代码风格规范

## 文件命名 / File Naming

### 规则
- 使用 `snake_case`（全小写 + 下划线）
- 模块入口文件统一命名为 `init.lua`
- 不要在文件名中使用大写字母

### 示例
```
✓ cli/init.lua
✓ cli/commands.lua
✓ cli/shortcuts.lua
✗ cli/Commands.lua
✗ cli/ShortCuts.lua
```

---

## 模块结构 / Module Structure

### 标准模块模板
```lua
--[[
    Module Name - Description
    模块名称 - 描述

    Features:
    - Feature 1 / 功能1
    - Feature 2 / 功能2
]]
local _M = {}
_M._VERSION = "1.0"

-- ============================================================================
-- Section Title / 章节标题
-- ============================================================================

-- Private variables / 私有变量
local _private_var = nil

-- Constants / 常量
_M.CONSTANT_NAME = "value"

--- Function description / 函数描述
--- @param param1 string Description / 描述
--- @return boolean Success / 成功
function _M.public_function(param1)
    return true
end

-- Module export / 模块导出
return _M
```

---

## 命名规范 / Naming Conventions

### 变量和函数
- 使用 `snake_case`（蛇形命名）
- 私有变量以 `_` 开头

```lua
-- 正确
local user_name = "Alice"
local _internal_cache = {}

function get_user_id()
    return 123
end

-- 错误
local userName = "Alice"  -- camelCase
local UserName = "Alice"  -- PascalCase
```

### 常量
- 使用 `UPPER_SNAKE_CASE`

```lua
_M.MAX_RETRY_COUNT = 3
_M.DEFAULT_TIMEOUT = 30
```

### 模块名
- 统一使用 `local _M = {}`
- 末尾统一使用 `return _M`

---

## 注释规范 / Comment Conventions

### 文件头注释（必须）
```lua
--[[
    Module Name - Description
    模块名称 - 描述

    Features:
    - Feature 1 / 功能1
    - Feature 2 / 功能2

    Author: Author Name
    Version: 1.0
]]
```

### 章节分隔（建议）
```lua
-- ============================================================================
-- Section Title / 章节标题
-- ============================================================================
```

### 函数注释（建议）
```lua
--- Function description / 函数描述
--- @param param1 string Description / 描述
--- @param param2 number Value / 值
--- @return boolean Success / 成功
--- @return string|nil Error / 错误
function _M.function_name(param1, param2)
    -- implementation / 实现
end
```

### 行内注释
- 英文为主，中英双语注释使用 `/` 分隔

```lua
-- Single line comment / 单行注释
local x = 10  -- inline comment / 行内注释
```

---

## 代码格式 / Code Formatting

### 缩进
- 使用 4 个空格（不要使用 Tab）

### 行长度
- 建议不超过 100 字符
- 长字符串可以换行

### 空格
- 运算符前后加空格：`a + b`
- 逗号后加空格：`{a, b, c}`
- 函数参数逗号后加空格：`foo(a, b, c)`
- 不要在括号内加空格：`foo(a, b)`

### 空行
- 函数之间空一行
- 章节之间空两行

---

## Lua 特性使用 / Lua Features

### 推荐使用
- 显式作用域：`local function` 而非全局函数
- table.create()（Lua 5.3+）
- 整数除法 `//`
- 位运算 `& | ~ << >>`
- goto 语句（有限使用）

### 避免使用
- 全局变量
- eval()
- setfenv() / getfenv()（已废弃）

---

## 错误处理 / Error Handling

### 统一错误格式
```lua
--- Validate email format / 验证邮箱格式
--- @param email string Email address / 邮箱地址
--- @return boolean Is valid / 是否有效
--- @return string|nil Error message / 错误消息
function _M.validate_email(email)
    if not email or email == "" then
        return false, "Email is required / 邮箱不能为空"
    end
    -- ...
    return true
end
```

### pcall 使用
```lua
local ok, result = pcall(safe_function, arg1, arg2)
if not ok then
    -- handle error / 处理错误
    return nil, result
end
return result
```

---

## 表格构造 / Table Construction

### 简洁写法
```lua
-- 推荐
local config = {
    host = "localhost",
    port = 8080,
}

-- 简单数组
local colors = {"red", "green", "blue"}
```

---

## 字符串处理 / String Handling

### 字符串拼接
- 使用 `..` 拼接短字符串
- 使用 `table.concat` 拼接长字符串或数组

```lua
-- 短字符串
local path = base_dir .. "/" .. filename

-- 长字符串
local parts = {}
for i, v in ipairs(list) do
    table.insert(parts, tostring(v))
end
local result = table.concat(parts, ", ")
```

---

## 跨平台考虑 / Cross-Platform

### 路径处理
```lua
-- 使用 platform 模块
local platform = require("xiyuan.platform")
local path = platform.join("dir", "file.lua")
```

### 换行符
- 网络协议使用 `\r\n`
- 文件读写注意平台差异

---

## 代码审查检查清单 / Code Review Checklist

- [ ] 文件命名使用 snake_case
- [ ] 模块结构符合模板
- [ ] 函数和变量使用 snake_case
- [ ] 常量使用 UPPER_SNAKE_CASE
- [ ] 文件头有双语注释
- [ ] 关键函数有注释说明
- [ ] 无全局变量
- [ ] 错误处理完整
- [ ] 无语法警告
