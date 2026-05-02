--[[
XiYuanTemplateRenderer.lua - XiYuan Mailbox 模板渲染器

汐源邮箱 - 潮汐之源，连接无限

处理模板的渲染逻辑。
]]

local XiYuanStrings = require("xiyan.core.XiYuanStrings")
local XiYuanTemplateUtils = require("xiyan.template.XiYuanTemplateUtils")

local XiYuanTemplateRenderer = {}
XiYuanTemplateRenderer.__index = XiYuanTemplateRenderer

--- 创建渲染器实例 @en Create new instance
-- @tparam XiYuanTemplateEngine engine 引擎实例 @en Create new instance
-- @treturn XiYuanTemplateRenderer 渲染器实例 @en Create new instance
--- function XiYuanTemplateRenderer.new @en Function XiYuanTemplateRenderer.new
function XiYuanTemplateRenderer.new(engine)
    local self = setmetatable({}, XiYuanTemplateRenderer)
    self._engine = engine
    return self
end

--- 渲染模板
-- @tparam string template 模板字符串
-- @tparam table data 数据 @en Render
-- @tparam table options 选项
-- @treturn string, string|nil 渲染结果和错误信息
function XiYuanTemplateRenderer:render(template, data, options)
    options = options or {}
    data = data or {}

    -- 预处理
    template = self._engine:_preprocess(template)

    -- 渲染
    local result, err = self:_render_template(template, data, 0)
    if not result then
        return nil, err
    end

    -- 后处理
    result = self._engine:_postprocess(result, options)

    return result, nil
end

--- 递归渲染模板
-- @local
-- @tparam string template 模板
-- @tparam table data 数据
-- @tparam number depth 递归深度
-- @treturn string, string|nil 渲染结果和错误信息
function XiYuanTemplateRenderer:_render_template(template, data, depth)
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
function XiYuanTemplateRenderer:_render_variables(template, data)
    local left = self._engine._left_delimiter
    local right = self._engine._right_delimiter
    local engine = self._engine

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
            local inner = expr:match("%(([^)]+)%)")
            if inner then
                local helper_name = inner:match("^(%S+)")
                local helper_args_str = inner:match("^%S+%s+(.+)$")
                if helper_name and engine._helpers[helper_name] then
                    local args = helper_args_str and XiYuanTemplateUtils.parse_helper_args(helper_args_str, data, engine._helpers, engine) or {}
                    local helper = engine._helpers[helper_name]
                    local ok, result = pcall(function()
                        return helper(table.unpack(args, 1, #args))
                    end)
                    if ok then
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
        if helper_name and engine._helpers[helper_name] then
            local args = helper_args and XiYuanTemplateUtils.parse_helper_args(helper_args, data, engine._helpers, engine) or {}
            local helper = engine._helpers[helper_name]
            local ok, result = pcall(function()
                return helper(table.unpack(args, 1, #args))
            end)
            if ok then
                if type(result) == "table" then
                    return table.concat(result, ", ")
                else
                    return tostring(result)
                end
            else
                return "[Helper error: " .. tostring(result) .. "]"
            end
        elseif engine._helpers[expr] then
            local helper = engine._helpers[expr]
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
        local value = XiYuanTemplateUtils.get_value(expr, data)

        if value == nil then
            if engine._strict then
                return "[Undefined: " .. expr .. "]"
            else
                return ""
            end
        end

        if type(value) == "table" then
            if value._is then
                return tostring(value)
            else
                return table.concat(value, ", ")
            end
        elseif type(value) == "function" then
            return "[Function]"
        else
            if engine._auto_escape and type(value) == "string" then
                value = XiYuanTemplateUtils.html_escape(value)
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
function XiYuanTemplateRenderer:_render_blocks(template, data, depth)
    local result = template

    result = self:_render_if_blocks(result, data, depth)
    result = self:_render_each_blocks(result, data, depth)
    result = self:_render_with_blocks(result, data, depth)
    result = self:_render_partials(result, data, depth)
    result = self:_render_helper_blocks(result, data, depth)

    return result
end

--- 渲染 if 块
-- @local
function XiYuanTemplateRenderer:_render_if_blocks(template, data, depth)
    local block_start = self._engine.SYNTAX.BLOCK_START
    local block_end = self._engine.SYNTAX.BLOCK_END

    return template:gsub(block_start .. "%s*if%s+(.-)%s*" .. block_end .. "(.-)" ..
                         "(" .. block_end .. "%s*if%s*)?", function(condition, content)
        local parts = XiYuanStrings.split(content, block_end .. "else" .. block_end)
        local result = ""

        for i, part in ipairs(parts) do
            local is_else = part:sub(1, 4) == "else"
            local part_condition = condition

            if is_else then
                part_condition = "true"
                part = part:sub(5)
            end

            local cond_result = XiYuanTemplateUtils.evaluate_condition(part_condition, data, XiYuanStrings)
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
function XiYuanTemplateRenderer:_render_each_blocks(template, data, depth)
    local self_renderer = self
    local engine = self._engine

    -- 处理 #each (helper call) 语法
    local function handle_helper_call(helper_expr, content)
        local inner = helper_expr:match("%(([^)]+)%)")
        if not inner then
            inner = helper_expr
        end

        local helper_name = inner:match("^(%S+)")
        local helper_args_str = inner:match("^%S+%s+(.+)$")
        local args = {}
        if helper_args_str then
            args = XiYuanTemplateUtils.parse_helper_args(helper_args_str, data, engine._helpers, engine)
        end

        local array = {}
        if engine._helpers[helper_name] then
            local ok, result_val = pcall(function()
                return engine._helpers[helper_name](table.unpack(args, 1, #args))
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
            local loop_data = XiYuanTemplateUtils.deep_copy(data)
            loop_data["this"] = item
            loop_data._index = i
            loop_data._first = (i == 1)
            loop_data._last = (i == #array)

            local rendered = content:gsub("{{this}}", tostring(item))
            results[#results + 1] = rendered
        end

        return table.concat(results)
    end

    local result = template:gsub("{{#each%s+%(([^)]+)%)%s*}}(.-){{/each}}", function(helper_expr, content)
        return handle_helper_call(helper_expr, content)
    end)

    -- 处理 #each array as item 语法
    result = result:gsub("{{#each%s+(%S+)%s+as%s+(%S+)%s*}}(.-){{/each}}", function(array_expr, item_name, content)
        local array = XiYuanTemplateUtils.get_value(array_expr, data)
        if type(array) ~= "table" then
            return ""
        end

        local results = {}
        for i, item in ipairs(array) do
            local loop_data = XiYuanTemplateUtils.deep_copy(data)
            loop_data[item_name] = item
            loop_data._index = i
            loop_data._first = (i == 1)
            loop_data._last = (i == #array)

            local rendered, err = self_renderer:_render_template(content, loop_data, depth + 1)
            if err then
                return "[Error: " .. err .. "]"
            end
            results[#results + 1] = rendered
        end

        return table.concat(results)
    end)

    -- 处理简单的 #each array 语法
    return result:gsub("{{#each%s+(%w+)%s*}}(.-){{/each}}", function(array_expr, content)
        local array = XiYuanTemplateUtils.get_value(array_expr, data)
        if type(array) ~= "table" then
            return ""
        end

        local results = {}
        for i, item in ipairs(array) do
            local loop_data = XiYuanTemplateUtils.deep_copy(data)
            loop_data.this = item
            loop_data._this = item
            loop_data._index = i
            loop_data._first = (i == 1)
            loop_data._last = (i == #array)

            local rendered, err = self_renderer:_render_template(content, loop_data, depth + 1)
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
function XiYuanTemplateRenderer:_render_with_blocks(template, data, depth)
    local self_renderer = self

    return template:gsub("{{#with%s+(.-)%s*}}(.-){{/with}}", function(expr, content)
        local value = XiYuanTemplateUtils.get_value(expr, data)
        if value == nil then
            return ""
        end

        local with_data = XiYuanTemplateUtils.deep_copy(data)
        with_data._this = value

        if type(value) == "table" then
            for k, v in pairs(value) do
                if type(k) == "string" then
                    with_data[k] = v
                end
            end
        end

        local rendered, err = self_renderer:_render_template(content, with_data, depth + 1)
        if err then
            return "[Error: " .. err .. "]"
        end

        return rendered
    end)
end

--- 渲染部分
-- @local
function XiYuanTemplateRenderer:_render_partials(template, data, depth)
    local partial_start = self._engine.SYNTAX.PARTIAL_START
    local self_renderer = self

    return template:gsub(partial_start .. "%s*(%S+)%s*" .. self._engine.SYNTAX.VARIABLE_END, function(partial_name)
        local partial_template = self._engine._partials and self._engine._partials[partial_name]
        if not partial_template then
            return "[Partial not found: " .. partial_name .. "]"
        end

        local rendered, err = self_renderer:_render_template(partial_template, data, depth + 1)
        if err then
            return "[Error: " .. err .. "]"
        end

        return rendered
    end)
end

--- 渲染帮助块
-- @local
function XiYuanTemplateRenderer:_render_helper_blocks(template, data, depth)
    local help_start = "{{%?"
    local engine = self._engine

    return template:gsub(help_start .. "%s*(%S+)%s*(.-)%s*" .. self._engine.SYNTAX.VARIABLE_END .. "(.-)" .. self._engine.SYNTAX.VARIABLE_END, function(helper_name, helper_args, content)
        local helper = engine._helpers[helper_name]
        if not helper then
            return "[Helper not found: " .. helper_name .. "]"
        end

        local args = XiYuanTemplateUtils.parse_helper_args(helper_args, data, engine._helpers, engine)

        local ok, result = pcall(helper, table.unpack(args, 1, #args))
        if not ok then
            return "[Helper error: " .. tostring(result) .. "]"
        end

        return tostring(result)
    end)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanTemplateRenderer
