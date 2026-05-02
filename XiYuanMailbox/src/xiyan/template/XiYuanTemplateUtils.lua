--[[
XiYuanTemplateUtils.lua - XiYuan Mailbox 模板引擎工具函数

汐源邮箱 - 潮汐之源，连接无限

提供模板引擎使用的辅助函数。
]]

local XiYuanTemplateUtils = {}

------------------------------------------------------------------------------
-- 数据处理
------------------------------------------------------------------------------

--- 获取值（支持点号路径）
-- @tparam string path 路径
-- @tparam table data 数据
-- @treturn any 值
--- function XiYuanTemplateUtils.get value @en Function XiYuanTemplateUtils.get value
function XiYuanTemplateUtils.get_value(path, data)
    local parts = {}
    for part in path:gmatch("[^.]+") do
        table.insert(parts, part)
    end

    local value = data

    for _, part in ipairs(parts) do
        if type(value) ~= "table" then
            return nil
        end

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
-- @tparam table obj 对象
-- @treturn table 拷贝
function XiYuanTemplateUtils.deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end

    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = XiYuanTemplateUtils.deep_copy(v)
    end
    return copy
end

--- HTML 转义
-- @tparam string str 字符串
-- @treturn string 转义后的字符串
function XiYuanTemplateUtils.html_escape(str)
    local escapes = {
        ["&"] = "&amp;",
        ["<"] = "&lt;",
        [">"] = "&gt;",
        ['"'] = "&quot;",
        ["'"] = "&#39;",
    }
    return (str:gsub("[&<>\"']", escapes))
end

--- 评估条件
-- @tparam string condition 条件字符串
-- @tparam table data 数据
-- @tparam XiYuanStrings strings 字符串工具
-- @treturn boolean 条件结果
function XiYuanTemplateUtils.evaluate_condition(condition, data, strings)
    condition = strings.trim(condition)

    local negated = false
    if condition:sub(1, 3) == "not" then
        negated = true
        condition = condition:sub(4)
        condition = strings.trim(condition)
    end

    local value = XiYuanTemplateUtils.get_value(condition, data)

    if value == nil or value == false then
        return not negated
    end

    if type(value) == "string" then
        return not negated
    end

    if type(value) == "table" then
        return not negated
    end

    return negated
end

--- 检查字符串是否像变量名
-- @tparam string str 字符串
-- @treturn boolean
local function looks_like_variable(str)
    return str:match("^[a-zA-Z_]") ~= nil
end

--- 解析助手参数
-- @tparam string args_str 参数字符串
-- @tparam table data 数据
-- @tparam table helpers 助手函数表
-- @tparam XiYuanTemplateEngine engine 引擎实例
-- @treturn table 参数列表
function XiYuanTemplateUtils.parse_helper_args(args_str, data, helpers, engine)
    local args = {}

    -- 辅助函数：解析并执行嵌套的助手调用
    local function eval_nested_helper(helper_expr)
        local inner = helper_expr:match("%(([^)]+)%)")
        if not inner then
            return nil
        end

        local helper_name = inner:match("^(%S+)")
        local helper_args_str = inner:match("^%S+%s+(.+)$")

        local helper_args = {}
        if helper_args_str then
            helper_args = XiYuanTemplateUtils.parse_helper_args(helper_args_str, data, helpers, engine)
        end

        if helpers[helper_name] then
            local ok, result = pcall(function()
                return helpers[helper_name](table.unpack(helper_args, 1, #helper_args))
            end)
            if ok then
                return result
            end
        end
        return nil
    end

    local i = 1
    while i <= #args_str do
        local c = args_str:sub(i, i)

        if c:match("%s") then
            i = i + 1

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

        else
            local start = i
            while i <= #args_str and not args_str:sub(i, i):match("[,%s]") do
                i = i + 1
            end

            local token = args_str:sub(start, i - 1)
            if #token > 0 then
                if looks_like_variable(token) then
                    local value = XiYuanTemplateUtils.get_value(token, data)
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
-- 语法检查
------------------------------------------------------------------------------

--- 解析模板语法检查
-- @tparam string template 模板
-- @treturn table|nil, string|nil AST 或错误信息
function XiYuanTemplateUtils.parse_syntax(template)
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

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanTemplateUtils
