--[[
XiYuanTemplateEngine.lua - XiYuan Mailbox 模板引擎

汐源邮箱 - 潮汐之源，连接无限

模板渲染引擎，支持变量、条件、循环等模板语法。
]]

local XiYuanTemplate = require("xiyan.template.XiYuanTemplate")
local XiYuanStrings = require("xiyan.core.XiYuanStrings")

local XiYuanTemplateEngine = {}
XiYuanTemplateEngine.__index = XiYuanTemplateEngine

-- 模板语法标记
XiYuanTemplateEngine.SYNTAX = {
    VARIABLE_START = "{{",
    VARIABLE_END = "}}",
    BLOCK_START = "{{#",
    BLOCK_END = "}}",
    BLOCK_CLOSE = "{{/",
    PARTIAL_START = "{{>",
    HELP_START = "{{?",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建模板引擎实例
-- @tparam table options 配置选项
-- @treturn XiYuanTemplateEngine 引擎实例
function XiYuanTemplateEngine.new(options)
    local self = setmetatable({}, XiYuanTemplateEngine)

    options = options or {}

    -- 配置
    self._strict = options.strict or false           -- 严格模式：未定义变量报错
    self._auto_escape = options.auto_escape or true   -- 自动转义 HTML
    self._trim_whitespace = options.trim_whitespace or true  -- 去除空白

    -- 自定义分隔符
    self._left_delimiter = options.left_delimiter or "{{"
    self._right_delimiter = options.right_delimiter or "}}"

    -- 助手函数
    self._helpers = {}

    -- 注册默认助手
    self:_register_default_helpers()

    return self
end

------------------------------------------------------------------------------
-- 渲染
------------------------------------------------------------------------------

--- 渲染模板
-- @tparam string template 模板字符串
-- @tparam table data 数据
-- @tparam table options 选项
-- @treturn string, string|nil 渲染结果和错误信息
function XiYuanTemplateEngine:render(template, data, options)
    options = options or {}
    data = data or {}

    -- 预处理
    template = self:_preprocess(template)

    -- 渲染
    local result, err = self:_render_template(template, data, 0)
    if not result then
        return nil, err
    end

    -- 后处理
    result = self:_postprocess(result, options)

    return result, nil
end

--- 渲染模板对象
-- @tparam XiYuanTemplate template 模板对象
-- @tparam table data 数据
-- @tparam table options 选项
-- @treturn table, string|nil 渲染结果和错误信息
function XiYuanTemplateEngine:render_template(template_obj, data, options)
    local subject, err = self:render(template_obj:get_subject(), data, options)
    if not subject then
        return nil, err
    end

    local body, err = self:render(template_obj:get_body(), data, options)
    if not body then
        return nil, err
    end

    local html_body
    if template_obj:get_html_body() then
        html_body, err = self:render(template_obj:get_html_body(), data, options)
        if not html_body then
            return nil, err
        end
    end

    -- 增加使用计数
    template_obj:increment_usage()

    return {
        subject = subject,
        body = body,
        html_body = html_body,
    }, nil
end

--- 预处理
-- @local
-- @tparam string template 模板
-- @treturn string 处理后的模板
function XiYuanTemplateEngine:_preprocess(template)
    if self._trim_whitespace then
        -- 去除行首尾空白
        template = template:gsub("[ \t]+\n", "\n")
        template = template:gsub("\n[ \t]+", "\n")
    end
    return template
end

--- 后处理
-- @local
-- @tparam string result 结果
-- @tparam table options 选项
-- @treturn string 处理后的结果
function XiYuanTemplateEngine:_postprocess(result, options)
    if self._trim_whitespace then
        -- 去除多余空行
        result = result:gsub("\n\n+", "\n\n")
        result = result:gsub("\n%s*\n$", "\n")
    end

    return result
end

--- 递归渲染模板
-- @local
-- @tparam string template 模板
-- @tparam table data 数据
-- @tparam number depth 递归深度
-- @treturn string, string|nil 渲染结果和错误信息
function XiYuanTemplateEngine:_render_template(template, data, depth)
    -- 防止无限递归
    if depth > 100 then
        return nil, "Template recursion limit exceeded"
    end

    local result = template

    -- 处理块 (if, each, with) - 需要先处理以正确处理嵌套变量
    result = self:_render_blocks(result, data, depth)

    -- 然后处理变量替换
    result = self:_render_variables(result, data)

    return result
end

--- 渲染变量
-- @local
-- @tparam string template 模板
-- @tparam table data 数据
-- @treturn string 渲染后的模板
function XiYuanTemplateEngine:_render_variables(template, data)
    local left = self._left_delimiter
    local right = self._right_delimiter
    
    -- 转义分隔符用于 Lua pattern
    local left_esc = left:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1")
    local right_esc = right:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1")
    
    return template:gsub(left_esc .. "%s*(.-)%s*" .. right_esc, function(expr)
        -- 跳过块标签表达式（以 #、/、? 开头）
        if expr:sub(1, 1) == "#" or expr:sub(1, 1) == "/" or expr:sub(1, 1) == "?" then
            return left .. expr .. right
        end

        -- 检查是否是助手调用（带括号的形式）
        if expr:match("^%(") then
            -- 匹配 (helper args) 形式
            local inner = expr:match("%(([^)]+)%)")
            if inner then
                local helper_name = inner:match("^(%S+)")
                local helper_args_str = inner:match("^%S+%s+(.+)$")
                if helper_name and self._helpers[helper_name] then
                    local args = helper_args_str and self:_parse_helper_args(helper_args_str, data) or {}
                    local helper = self._helpers[helper_name]
                    local ok, result = pcall(function()
                        return helper(table.unpack(args, 1, #args))
                    end)
                    if ok then
                        -- 特殊处理助手返回的数组
                        if type(result) == "table" then
                            return table.concat(result, ", ")
                        else
                            return tostring(result)
                        end
                    else
                        return "[Helper error: " .. tostring(result) .. "]"
                    end
                end
            end
        end

        -- 检查是否是助手调用
        local helper_name, helper_args = expr:match("^(%S+)%s+(.+)$")
        if helper_name and self._helpers[helper_name] then
            local args = helper_args and self:_parse_helper_args(helper_args, data) or {}
            local helper = self._helpers[helper_name]
            local ok, result = pcall(function()
                return helper(table.unpack(args, 1, #args))
            end)
            if ok then
                -- 特殊处理助手返回的数组
                if type(result) == "table" then
                    return table.concat(result, ", ")
                else
                    return tostring(result)
                end
            else
                return "[Helper error: " .. tostring(result) .. "]"
            end
        elseif self._helpers[expr] then
            -- 无参数的助手调用（如 {{uuid}}）
            local helper = self._helpers[expr]
            local ok, result = pcall(function()
                return helper()
            end)
            if ok then
                return tostring(result)
            else
                return "[Helper error: " .. tostring(result) .. "]"
            end
        end

        -- 否则作为变量处理
        local value = self:_get_value(expr, data)

        if value == nil then
            if self._strict then
                return "[Undefined: " .. expr .. "]"
            else
                return ""
            end
        end

        -- 类型处理
        if type(value) == "table" then
            if value._is == XiYuanTemplate then
                return tostring(value)
            else
                return table.concat(value, ", ")
            end
        elseif type(value) == "function" then
            return "[Function]"
        else
            -- HTML 转义
            if self._auto_escape and type(value) == "string" then
                value = self:_html_escape(value)
            end
            return tostring(value)
        end
    end)
end

--- 渲染块
-- @local
-- @tparam string template 模板
-- @tparam table data 数据
-- @tparam number depth 深度
-- @treturn string 渲染后的模板
function XiYuanTemplateEngine:_render_blocks(template, data, depth)
    local result = template

    -- 处理 if 块
    result = self:_render_if_blocks(result, data, depth)

    -- 处理 each 块
    result = self:_render_each_blocks(result, data, depth)

    -- 处理 with 块
    result = self:_render_with_blocks(result, data, depth)

    -- 处理部分 (partials)
    result = self:_render_partials(result, data, depth)

    -- 处理帮助块
    result = self:_render_helper_blocks(result, data, depth)

    return result
end

--- 渲染 if 块
-- @local
-- @tparam string template 模板
-- @tparam table data 数据
-- @tparam number depth 深度
-- @treturn string 渲染后的模板
function XiYuanTemplateEngine:_render_if_blocks(template, data, depth)
    local block_start = self.SYNTAX.BLOCK_START
    local block_end = self.SYNTAX.BLOCK_END

    -- 匹配 if/elseif/else 块
    return template:gsub(block_start .. "%s*if%s+(.-)%s*" .. block_end .. "(.-)" ..
                         "(" .. block_end .. "%s*if%s*)?", function(condition, content)
        local if_end = block_end .. "if" .. condition .. block_end
        local parts = XiYuanStrings.split(content, block_end .. "else" .. block_end)
        local result = ""

        for i, part in ipairs(parts) do
            local is_else = part:sub(1, 4) == "else"
            local part_condition = condition

            if is_else then
                part_condition = "true"
                part = part:sub(5)
            end

            -- 解析条件
            local cond_result = self:_evaluate_condition(part_condition, data)
            if cond_result then
                local rendered, err = self:_render_template(part, data, depth + 1)
                if err then
                    return "[Error: " .. err .. "]"
                end
                result = result .. rendered
                break
            end
        end

        return result
    end)
end

--- 渲染 each 块
-- @local
-- @tparam string template 模板
-- @tparam table data 数据
-- @tparam number depth 深度
-- @treturn string 渲染后的模板
function XiYuanTemplateEngine:_render_each_blocks(template, data, depth)
    local self = self

    -- 首先处理 #each (helper call) 语法，使用 {{this}} 引用当前项
    local function handle_helper_call(helper_expr, content)
        -- 解析助手调用，如 (slice items 1 3)
        local inner = helper_expr:match("%(([^)]+)%)")
        if not inner then
            inner = helper_expr
        end

        local helper_name = inner:match("^(%S+)")
        local helper_args_str = inner:match("^%S+%s+(.+)$")
        local args = {}
        if helper_args_str then
            args = self:_parse_helper_args(helper_args_str, data)
        end

        local array = {}
        if self._helpers[helper_name] then
            local ok, result_val = pcall(function()
                return self._helpers[helper_name](table.unpack(args, 1, #args))
            end)
            if ok and type(result_val) == "table" then
                array = result_val
            end
        end

        if type(array) ~= "table" or #array == 0 then
            return ""
        end

        local results = {}
        for i, item in ipairs(array) do
            local loop_data = self:_deep_copy(data)
            loop_data["this"] = item
            loop_data._index = i
            loop_data._first = (i == 1)
            loop_data._last = (i == #array)

            -- 渲染 {{this}} 为实际值
            local rendered = content:gsub("{{this}}", tostring(item))
            results[#results + 1] = rendered
        end

        return table.concat(results)
    end

    -- 匹配 {{#each (helper args)}}{{content}}{{/each}}
    local result = template:gsub("{{#each%s+%(([^)]+)%)%s*}}(.-){{/each}}", function(helper_expr, content)
        return handle_helper_call(helper_expr, content)
    end)

    -- 处理 #each array as item 语法
    result = result:gsub("{{#each%s+(%S+)%s+as%s+(%S+)%s*}}(.-){{/each}}", function(array_expr, item_name, content)
        local array = self:_get_value(array_expr, data)
        if type(array) ~= "table" then
            return ""
        end

        local results = {}
        for i, item in ipairs(array) do
            local loop_data = self:_deep_copy(data)
            loop_data[item_name] = item
            loop_data._index = i
            loop_data._first = (i == 1)
            loop_data._last = (i == #array)

            local rendered, err = self:_render_template(content, loop_data, depth + 1)
            if err then
                return "[Error: " .. err .. "]"
            end
            results[#results + 1] = rendered
        end

        return table.concat(results)
    end)

    -- 处理简单的 #each array 语法 (使用 {{this}} 引用当前项)
    return result:gsub("{{#each%s+(%w+)%s*}}(.-){{/each}}", function(array_expr, content)
        local array = self:_get_value(array_expr, data)
        if type(array) ~= "table" then
            return ""
        end

        local results = {}
        for i, item in ipairs(array) do
            local loop_data = self:_deep_copy(data)
            loop_data.this = item  -- 设置 this 引用
            loop_data._this = item
            loop_data._index = i
            loop_data._first = (i == 1)
            loop_data._last = (i == #array)

            local rendered, err = self:_render_template(content, loop_data, depth + 1)
            if err then
                return "[Error: " .. err .. "]"
            end
            results[#results + 1] = rendered
        end

        return table.concat(results)
    end)
end

--- 渲染 with 块
-- @local
-- @tparam string template 模板
-- @tparam table data 数据
-- @tparam number depth 深度
-- @treturn string 渲染后的模板
function XiYuanTemplateEngine:_render_with_blocks(template, data, depth)
    return template:gsub("{{#with%s+(.-)%s*}}(.-){{/with}}", function(expr, content)
        local value = self:_get_value(expr, data)
        if value == nil then
            return ""
        end

        local with_data = self:_deep_copy(data)
        with_data._this = value

        -- 将表达式的值提升到上下文
        if type(value) == "table" then
            for k, v in pairs(value) do
                if type(k) == "string" then
                    with_data[k] = v
                end
            end
        end

        local rendered, err = self:_render_template(content, with_data, depth + 1)
        if err then
            return "[Error: " .. err .. "]"
        end

        return rendered
    end)
end

--- 渲染部分
-- @local
-- @tparam string template 模板
-- @tparam table data 数据
-- @tparam number depth 深度
-- @treturn string 渲染后的模板
function XiYuanTemplateEngine:_render_partials(template, data, depth)
    local partial_start = self.SYNTAX.PARTIAL_START

    return template:gsub(partial_start .. "%s*(%S+)%s*" .. self.SYNTAX.VARIABLE_END, function(partial_name)
        -- 获取部分模板
        local partial_template = self._partials and self._partials[partial_name]
        if not partial_template then
            return "[Partial not found: " .. partial_name .. "]"
        end

        local rendered, err = self:_render_template(partial_template, data, depth + 1)
        if err then
            return "[Error: " .. err .. "]"
        end

        return rendered
    end)
end

--- 渲染帮助块
-- @local
-- @tparam string template 模板
-- @tparam table data 数据
-- @tparam number depth 深度
-- @treturn string 渲染后的模板
function XiYuanTemplateEngine:_render_helper_blocks(template, data, depth)
    local help_start = "{{%?"  -- 转义的 {{? 模式

    return template:gsub(help_start .. "%s*(%S+)%s*(.-)%s*" .. self.SYNTAX.VARIABLE_END .. "(.-)" .. self.SYNTAX.VARIABLE_END, function(helper_name, helper_args, content)
        local helper = self._helpers[helper_name]
        if not helper then
            return "[Helper not found: " .. helper_name .. "]"
        end

        -- 解析参数
        local args = self:_parse_helper_args(helper_args, data)

        -- 执行助手
        local ok, result = pcall(helper, table.unpack(args, 1, #args))
        if not ok then
            return "[Helper error: " .. tostring(result) .. "]"
        end

        return tostring(result)
    end)
end

------------------------------------------------------------------------------
-- 数据处理
------------------------------------------------------------------------------

--- 获取值
-- @local
-- @tparam string path 路径
-- @tparam table data 数据
-- @treturn any 值
function XiYuanTemplateEngine:_get_value(path, data)
    -- 支持点号路径
    local parts = {}
    for part in path:gmatch("[^.]+") do
        table.insert(parts, part)
    end

    local value = data

    for _, part in ipairs(parts) do
        if type(value) ~= "table" then
            return nil
        end

        -- 检查特殊属性
        if part == "first" and #value > 0 then
            return value[1]
        elseif part == "last" and #value > 0 then
            return value[#value]
        elseif part == "size" and type(value) == "table" then
            return #value
        else
            value = value[part]
        end

        if value == nil then
            return nil
        end
    end

    return value
end

--- 深度拷贝
-- @local
-- @tparam table obj 对象
-- @treturn table 拷贝
function XiYuanTemplateEngine:_deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end

    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = self:_deep_copy(v)
    end
    return copy
end

--- 评估条件
-- @local
-- @tparam string condition 条件字符串
-- @tparam table data 数据
-- @treturn boolean 条件结果
function XiYuanTemplateEngine:_evaluate_condition(condition, data)
    condition = XiYuanStrings.trim(condition)

    -- 支持 not
    local negated = false
    if condition:sub(1, 3) == "not" then
        negated = true
        condition = condition:sub(4)
        condition = XiYuanStrings.trim(condition)
    end

    -- 获取值
    local value = self:_get_value(condition, data)

    -- 空值检查
    if value == nil or value == false then
        return not negated
    end

    -- 字符串长度检查
    if type(value) == "string" then
        return not negated
    end

    -- 数组长度检查
    if type(value) == "table" then
        return not negated
    end

    return negated
end

--- HTML 转义
-- @local
-- @tparam string str 字符串
-- @treturn string 转义后的字符串
function XiYuanTemplateEngine:_html_escape(str)
    local escapes = {
        ["&"] = "&amp;",
        ["<"] = "&lt;",
        [">"] = "&gt;",
        ['"'] = "&quot;",
        ["'"] = "&#39;",
    }
    return (str:gsub("[&<>\"']", escapes))
end

--- 解析助手参数
-- @local
-- @tparam string args_str 参数字符串
-- @tparam table data 数据
-- @treturn table 参数列表
function XiYuanTemplateEngine:_parse_helper_args(args_str, data)
    local args = {}

    -- 检查字符串是否看起来像变量名（以字母或下划线开头）
    local function looks_like_variable(str)
        return str:match("^[a-zA-Z_]") ~= nil
    end

    -- 辅助函数：解析并执行嵌套的助手调用
    local function eval_nested_helper(helper_expr)
        -- helper_expr 格式: "(helper_name args)" 或 "(helper_name)"
        local inner = helper_expr:match("%(([^)]+)%)")
        if not inner then
            return nil
        end

        local helper_name = inner:match("^(%S+)")
        local helper_args_str = inner:match("^%S+%s+(.+)$")

        -- 解析助手参数
        local helper_args = {}
        if helper_args_str then
            -- 递归解析参数
            local i = 1
            while i <= #helper_args_str do
                local c = helper_args_str:sub(i, i)
                if c:match("%s") then
                    i = i + 1
                elseif c == "(" then
                    -- 嵌套的助手调用
                    local end_paren = helper_args_str:find("%)", i)
                    if end_paren then
                        local nested_result = eval_nested_helper(helper_args_str:sub(i, end_paren))
                        if nested_result then
                            table.insert(helper_args, nested_result)
                        end
                        i = end_paren + 1
                    else
                        i = i + 1
                    end
                elseif c == '"' or c == "'" then
                    local quote = c
                    local start = i + 1
                    i = i + 1
                    while i <= #helper_args_str and not (helper_args_str:sub(i, i) == quote and helper_args_str:sub(i - 1, i - 1) ~= "\\") do
                        i = i + 1
                    end
                    table.insert(helper_args, helper_args_str:sub(start, i - 1))
                    i = i + 1
                else
                    local start = i
                    while i <= #helper_args_str and not helper_args_str:sub(i, i):match("[,%s]") do
                        i = i + 1
                    end
                    local token = helper_args_str:sub(start, i - 1)
                    if #token > 0 then
                        if looks_like_variable(token) then
                            local value = self:_get_value(token, data)
                            if value ~= nil then
                                table.insert(helper_args, value)
                            else
                                table.insert(helper_args, token)
                            end
                        else
                            table.insert(helper_args, tonumber(token) or token)
                        end
                    end
                end
            end
        end

        -- 执行助手
        if self._helpers[helper_name] then
            local ok, result = pcall(function()
                return self._helpers[helper_name](table.unpack(helper_args, 1, #helper_args))
            end)
            if ok then
                return result
            end
        end
        return nil
    end

    -- 解析参数
    local i = 1
    while i <= #args_str do
        local c = args_str:sub(i, i)

        -- 跳过空白
        if c:match("%s") then
            i = i + 1

        -- 处理带引号的字符串
        elseif c == '"' or c == "'" then
            local quote = c
            local start = i + 1
            i = i + 1

            while i <= #args_str do
                if args_str:sub(i, i) == quote and args_str:sub(i - 1, i - 1) ~= "\\" then
                    break
                end
                i = i + 1
            end

            local str_content = args_str:sub(start, i - 1)
            args[#args + 1] = str_content
            i = i + 1

        -- 处理嵌套助手调用 (helper args)
        elseif c == "(" then
            local end_paren = args_str:find("%)", i)
            if end_paren then
                local nested_expr = args_str:sub(i, end_paren)
                local result = eval_nested_helper(nested_expr)
                if result ~= nil then
                    args[#args + 1] = result
                end
                i = end_paren + 1
            else
                i = i + 1
            end

        -- 处理变量或普通字面量
        else
            local start = i
            while i <= #args_str and not args_str:sub(i, i):match("[,%s]") do
                i = i + 1
            end

            local token = args_str:sub(start, i - 1)
            if #token > 0 then
                if looks_like_variable(token) then
                    local value = self:_get_value(token, data)
                    if value ~= nil then
                        args[#args + 1] = value
                    else
                        args[#args + 1] = token
                    end
                else
                    args[#args + 1] = tonumber(token) or token
                end
            end
        end
    end

    return args
end

------------------------------------------------------------------------------
-- 助手函数
------------------------------------------------------------------------------

--- 注册助手
-- @tparam string name 助手名称
-- @tparam function fn 助手函数
function XiYuanTemplateEngine:register_helper(name, fn)
    self._helpers[name] = fn
end

--- 注册默认助手
-- @local
function XiYuanTemplateEngine:_register_default_helpers()
    -- 格式化日期
    self:register_helper("date", function(format, timestamp)
        format = format or "%Y-%m-%d"
        timestamp = timestamp or os.time()
        return os.date(format, timestamp)
    end)

    -- 大写
    self:register_helper("upper", function(str)
        return str and str:upper() or ""
    end)

    -- 小写
    self:register_helper("lower", function(str)
        return str and str:lower() or ""
    end)

    -- 首字母大写
    self:register_helper("capitalize", function(str)
        if not str or str == "" then return "" end
        return str:sub(1, 1):upper() .. str:sub(2):lower()
    end)

    -- 截断
    self:register_helper("truncate", function(str, length, suffix)
        length = tonumber(length) or 50
        suffix = suffix or "..."
        if not str or #str <= length then
            return str or ""
        end
        return str:sub(1, length) .. suffix
    end)

    -- 替换
    self:register_helper("replace", function(str, from, to)
        if not str then return "" end
        return (str:gsub(from, to))
    end)

    -- 默认值
    self:register_helper("default", function(value, default)
        if value == nil or value == "" then
            return default or ""
        end
        return value
    end)

    -- 条件助手
    self:register_helper("eq", function(a, b)
        return a == b
    end)

    self:register_helper("ne", function(a, b)
        return a ~= b
    end)

    self:register_helper("gt", function(a, b)
        return a > b
    end)

    self:register_helper("lt", function(a, b)
        return a < b
    end)

    self:register_helper("and", function(...)
        for i = 1, select("#", ...) do
            if not select(i, ...) then
                return false
            end
        end
        return true
    end)

    self:register_helper("or", function(...)
        for i = 1, select("#", ...) do
            if select(i, ...) then
                return true
            end
        end
        return false
    end)

    -- 长度
    self:register_helper("length", function(arr)
        if type(arr) == "table" then
            return #arr
        elseif type(arr) == "string" then
            return #arr
        end
        return 0
    end)

    -- 重复
    self:register_helper("repeat", function(str, count)
        count = tonumber(count) or 1
        local result = {}
        for i = 1, count do
            result[i] = str
        end
        return table.concat(result)
    end)

    -- 替换
    self:register_helper("replace", function(str, from, to)
        if not str then return "" end
        return (str:gsub(from, to))
    end)

    -- 分割
    self:register_helper("split", function(str, sep)
        if not str then return {} end
        sep = sep or " "
        local result = {}
        for part in str:gmatch("[^" .. sep .. "]+") do
            table.insert(result, part)
        end
        return result
    end)

    -- 连接
    self:register_helper("join", function(arr, sep)
        if type(arr) ~= "table" then return tostring(arr) end
        sep = sep or ", "
        return table.concat(arr, sep)
    end)

    -- 去除空白
    self:register_helper("trim", function(str)
        if not str then return "" end
        return (str:gsub("^%s+", ""):gsub("%s+$", ""))
    end)

    -- 缩进
    self:register_helper("indent", function(str, spaces)
        str = tostring(str or "")
        spaces = tonumber(spaces) or 2
        local prefix = string.rep(" ", spaces)
        -- 在每一行（包括第一行）前面添加前缀
        return prefix .. str:gsub("\n", "\n" .. prefix)
    end)

    -- 左填充
    self:register_helper("leftPad", function(str, width, char)
        if not str then str = "" end
        width = tonumber(width) or 0
        char = char or " "
        local pad = string.rep(char, math.max(0, width - #tostring(str)))
        return pad .. tostring(str)
    end)

    -- 右填充
    self:register_helper("rightPad", function(str, width, char)
        if not str then str = "" end
        width = tonumber(width) or 0
        char = char or " "
        local pad = string.rep(char, math.max(0, width - #tostring(str)))
        return tostring(str) .. pad
    end)

    -- 去除HTML标签
    self:register_helper("stripTags", function(str)
        if not str then return "" end
        return (str:gsub("<[^>]+>", ""))
    end)

    -- 换行转BR
    self:register_helper("nl2br", function(str)
        if not str then return "" end
        return (str:gsub("\n", "<br>"))
    end)

    -- JSON编码
    self:register_helper("json_encode", function(obj)
        -- 尝试使用 cjson
        local ok, json = pcall(require, "cjson")
        if ok then
            return json.encode(obj)
        end
        -- 回退到纯 Lua 实现
        local function encode_value(v)
            if type(v) == "nil" then
                return "null"
            elseif type(v) == "boolean" then
                return tostring(v)
            elseif type(v) == "number" then
                return tostring(v)
            elseif type(v) == "string" then
                -- 转义字符串
                return '"' .. v:gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n'):gsub('\r', '\\r'):gsub('\t', '\\t') .. '"'
            elseif type(v) == "table" then
                local is_array = #v > 0 or next(v) == nil
                local parts = {}
                if is_array then
                    for _, item in ipairs(v) do
                        table.insert(parts, encode_value(item))
                    end
                    return "[" .. table.concat(parts, ",") .. "]"
                else
                    for k, val in pairs(v) do
                        if type(k) == "string" then
                            table.insert(parts, '"' .. k:gsub('\\', '\\\\'):gsub('"', '\\"') .. '":' .. encode_value(val))
                        end
                    end
                    return "{" .. table.concat(parts, ",") .. "}"
                end
            else
                return "null"
            end
        end
        return encode_value(obj)
    end)

    -- URL编码
    self:register_helper("urlencode", function(str)
        if not str then return "" end
        return (str:gsub("[^%w]", function(c)
            return string.format("%%%02X", string.byte(c))
        end))
    end)

    -- 加法
    self:register_helper("add", function(a, b)
        return (tonumber(a) or 0) + (tonumber(b) or 0)
    end)

    -- 减法
    self:register_helper("subtract", function(a, b)
        return (tonumber(a) or 0) - (tonumber(b) or 0)
    end)

    -- 乘法
    self:register_helper("multiply", function(a, b)
        return (tonumber(a) or 1) * (tonumber(b) or 1)
    end)

    -- 除法
    self:register_helper("divide", function(a, b)
        b = tonumber(b) or 1
        if b == 0 then return 0 end
        return (tonumber(a) or 0) / b
    end)

    -- 取模
    self:register_helper("modulo", function(a, b)
        b = tonumber(b) or 1
        if b == 0 then return 0 end
        return (tonumber(a) or 0) % b
    end)

    -- 四舍五入
    self:register_helper("round", function(num)
        return math.floor((tonumber(num) or 0) + 0.5)
    end)

    -- 向下取整
    self:register_helper("floor", function(num)
        return math.floor(tonumber(num) or 0)
    end)

    -- 向上取整
    self:register_helper("ceil", function(num)
        return math.ceil(tonumber(num) or 0)
    end)

    -- 绝对值
    self:register_helper("abs", function(num)
        return math.abs(tonumber(num) or 0)
    end)

    -- 最小值
    self:register_helper("min", function(a, b)
        return math.min(tonumber(a) or 0, tonumber(b) or 0)
    end)

    -- 最大值
    self:register_helper("max", function(a, b)
        return math.max(tonumber(a) or 0, tonumber(b) or 0)
    end)

    -- 随机数
    self:register_helper("random", function(min, max)
        min = tonumber(min) or 0
        max = tonumber(max) or 100
        return math.random(min, max)
    end)

    -- UUID
    self:register_helper("uuid", function()
        return string.format("%08x-%04x-%04x-%04x-%012x",
            math.random(0, 0xffffffff),
            math.random(0, 0xffff),
            math.random(0, 0xffff),
            math.random(0, 0xffff),
            math.random(0, 0xffffffffffff))
    end)

    -- 居中
    self:register_helper("center", function(str, width)
        str = tostring(str or "")
        width = tonumber(width) or 80
        local padding = math.max(0, width - #str)
        local left_pad = math.floor(padding / 2)
        return string.rep(" ", left_pad) .. str .. string.rep(" ", padding - left_pad)
    end)

    -- 首元素
    self:register_helper("first", function(arr)
        if type(arr) == "table" and #arr > 0 then
            return arr[1]
        end
        return nil
    end)

    -- 末元素
    self:register_helper("last", function(arr)
        if type(arr) == "table" and #arr > 0 then
            return arr[#arr]
        end
        return nil
    end)

    -- 切片
    self:register_helper("slice", function(arr, start, end_idx)
        if type(arr) ~= "table" then return {} end
        start = tonumber(start) or 1
        end_idx = tonumber(end_idx) or #arr
        local result = {}
        for i = start, end_idx do
            if arr[i] then
                table.insert(result, arr[i])
            end
        end
        return result
    end)

    -- 反转
    self:register_helper("reverse", function(arr)
        if type(arr) ~= "table" then return {} end
        local result = {}
        for i = #arr, 1, -1 do
            table.insert(result, arr[i])
        end
        return result
    end)

    -- 排序
    self:register_helper("sort", function(arr)
        if type(arr) ~= "table" then return {} end
        local result = {}
        for i, v in ipairs(arr) do
            result[i] = v
        end
        table.sort(result)
        return result
    end)

    -- 去重
    self:register_helper("uniq", function(arr)
        if type(arr) ~= "table" then return {} end
        local seen = {}
        local result = {}
        for _, v in ipairs(arr) do
            if not seen[v] then
                seen[v] = true
                table.insert(result, v)
            end
        end
        return result
    end)

    -- 紧凑
    self:register_helper("compact", function(arr)
        if type(arr) ~= "table" then return {} end
        local result = {}
        -- 使用原始的 for i, v in pairs(arr) 来遍历，跳过 nil 键
        for _, v in pairs(arr) do
            if v ~= nil and v ~= false and v ~= "" then
                table.insert(result, v)
            end
        end
        return result
    end)

    -- 键
    self:register_helper("keys", function(obj)
        if type(obj) ~= "table" then return {} end
        local result = {}
        for k, _ in pairs(obj) do
            table.insert(result, k)
        end
        return result
    end)

    -- 值
    self:register_helper("values", function(obj)
        if type(obj) ~= "table" then return {} end
        local result = {}
        for _, v in pairs(obj) do
            table.insert(result, v)
        end
        return result
    end)

    -- 取属性
    self:register_helper("pick", function(obj, key)
        if type(obj) ~= "table" then return nil end
        return obj[key]
    end)

    -- 忽略属性
    self:register_helper("omit", function(obj, key)
        if type(obj) ~= "table" then return {} end
        local result = {}
        for k, v in pairs(obj) do
            if k ~= key then
                result[k] = v
            end
        end
        return result
    end)

    -- 类型
    self:register_helper("typeof", function(val)
        return type(val)
    end)

    -- 自增
    self:register_helper("increment", function(val)
        return (tonumber(val) or 0) + 1
    end)

    -- 自减
    self:register_helper("decrement", function(val)
        return (tonumber(val) or 0) - 1
    end)

    -- 取反
    self:register_helper("negate", function(val)
        return not val
    end)

    -- 大于等于
    self:register_helper("gte", function(a, b)
        return (tonumber(a) or 0) >= (tonumber(b) or 0)
    end)

    -- 小于等于
    self:register_helper("lte", function(a, b)
        return (tonumber(a) or 0) <= (tonumber(b) or 0)
    end)
end

------------------------------------------------------------------------------
-- 编译优化
------------------------------------------------------------------------------

--- 编译模板 (缓存优化)
-- @tparam string template 模板
-- @treturn function 编译后的函数
function XiYuanTemplateEngine:compile(template)
    return function(data)
        return self:render(template, data)
    end
end

--- 解析模板（语法检查）
-- @tparam string template 模板
-- @treturn table|nil, string|nil AST 或错误信息
function XiYuanTemplateEngine:parse(template)
    -- 简单的语法检查
    local err = nil

    -- 检查未闭合的块标签
    local depth = 0
    local pos = 1
    while pos <= #template do
        local block_start = template:match("{{#", pos)
        local block_end = template:match("{{/%s*[a-zA-Z_][a-zA-Z0-9_]*%s*}}", pos)

        if block_start then
            depth = depth + 1
            pos = block_start + 1
        elseif block_end then
            depth = depth - 1
            pos = block_end + 1
        else
            pos = pos + 1
        end

        if depth < 0 then
            return nil, "Unexpected closing tag"
        end
    end

    if depth > 0 then
        return nil, "Unclosed block tag"
    end

    return { type = "parsed", raw = template }, nil
end

--- 清除缓存
function XiYuanTemplateEngine:clear_cache()
    self._compiled = {}
end

--- 获取缓存大小
-- @treturn number 缓存中的模板数量
function XiYuanTemplateEngine:get_cache_size()
    local count = 0
    for _ in pairs(self._compiled or {}) do
        count = count + 1
    end
    return count
end

--- 验证模板语法
-- @tparam string template 模板
-- @treturn boolean, string|nil 验证结果和错误信息
function XiYuanTemplateEngine:validate(template)
    local ast, err = self:parse(template)
    return ast ~= nil, err
end

--- 获取助手列表
-- @treturn table 助手名称列表
function XiYuanTemplateEngine:list_helpers()
    local helpers = {}
    for name, _ in pairs(self._helpers or {}) do
        table.insert(helpers, name)
    end
    return helpers
end

--- 预编译助手
function XiYuanTemplateEngine:precompile_helpers()
    -- 默认助手已注册
    self:_register_default_helpers()
end

------------------------------------------------------------------------------
-- 部分 (Partials)
------------------------------------------------------------------------------

--- 注册部分模板
-- @tparam string name 名称
-- @tparam string template 模板内容
function XiYuanTemplateEngine:register_partial(name, template)
    self._partials = self._partials or {}
    self._partials[name] = template
end

--- 加载部分模板文件
-- @tparam string path 文件路径
-- @tparam string name 名称
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanTemplateEngine:load_partial(path, name)
    local file, err = io.open(path, "r")
    if not file then
        return false, err
    end

    local content = file:read("*a")
    file:close()

    self:register_partial(name, content)
    return true
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanTemplateEngine
