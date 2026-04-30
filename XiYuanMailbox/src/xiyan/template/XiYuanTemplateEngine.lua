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
    BLOCK_END = "{{/",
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

    -- 处理变量替换
    result = self:_render_variables(result, data)

    -- 处理块 (if, each, with)
    result = self:_render_blocks(result, data, depth)

    return result
end

--- 渲染变量
-- @local
-- @tparam string template 模板
-- @tparam table data 数据
-- @treturn string 渲染后的模板
function XiYuanTemplateEngine:_render_variables(template, data)
    return template:gsub(self.SYNTAX.VARIABLE_START .. "%s*(.-)%s*" .. self.SYNTAX.VARIABLE_END, function(var)
        local value = self:_get_value(var, data)

        if value == nil then
            if self._strict then
                return "[Undefined: " .. var .. "]"
            else
                return ""
            end
        end

        -- 类型处理
        if type(value) == "table" then
            if value._is XiYuanTemplate then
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
    local block_start = self.SYNTAX.BLOCK_START
    local block_end = self.SYNTAX.BLOCK_END

    return template:gsub(block_start .. "%s*each%s+(%S+)%s+as%s+(%S+)%s*" .. block_end .. "(.-)" .. block_end .. "each", function(array_expr, item_name, content)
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
end

--- 渲染 with 块
-- @local
-- @tparam string template 模板
-- @tparam table data 数据
-- @tparam number depth 深度
-- @treturn string 渲染后的模板
function XiYuanTemplateEngine:_render_with_blocks(template, data, depth)
    local block_start = self.SYNTAX.BLOCK_START
    local block_end = self.SYNTAX.BLOCK_END

    return template:gsub(block_start .. "%s*with%s+(.-)%s*" .. block_end .. "(.-)" .. block_end .. "with", function(expr, content)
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
    local help_start = self.SYNTAX.HELP_START

    return template:gsub(help_start .. "%s*(%S+)%s*(.-)%s*" .. self.SYNTAX.VARIABLE_END .. "(.-)" .. self.SYNTAX.VARIABLE_END, function(helper_name, helper_args, content)
        local helper = self._helpers[helper_name]
        if not helper then
            return "[Helper not found: " .. helper_name .. "]"
        end

        -- 解析参数
        local args = self:_parse_helper_args(helper_args, data)

        -- 执行助手
        local ok, result = pcall(helper, unpack(args, 1, #args))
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
    local parts = XiYuanStrings.split(path, ".")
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
    for arg in args_str:gmatch("[^,]+") do
        arg = XiYuanStrings.trim(arg)
        -- 尝试作为变量获取值
        local value = self:_get_value(arg, data)
        if value == nil then
            -- 作为字面量
            value = arg
        end
        args[#args + 1] = value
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
        length = length or 50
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
