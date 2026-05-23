--[[
    XiYuanTemplateRenderer.lua - 模板渲染器（薄封装层）
    -- @module XiYuanTemplateRenderer

    V3.5.2: 渲染逻辑迁移到 Flutter (TemplateEngine + template_utils.dart)。
    保留 OOP API 供 Lua 侧兼容调用。
]]

local XiYuanStrings = require("xiyan.core.XiYuanStrings")
local XiYuanTemplateUtils = require("xiyan.template.XiYuanTemplateUtils")

local XiYuanTemplateRenderer = {}
XiYuanTemplateRenderer.__index = XiYuanTemplateRenderer

function XiYuanTemplateRenderer.new(engine)
    local self = setmetatable({}, XiYuanTemplateRenderer)
    self._engine = engine
    return self
end

--- 渲染模板
function XiYuanTemplateRenderer:render(template, data, options)
    options = options or {}
    data = data or {}

    template = self._engine:_preprocess(template)
    local result, err = self:_render_template(template, data, 0)
    if not result then return nil, err end
    result = self._engine:_postprocess(result, options)
    return result, nil
end

function XiYuanTemplateRenderer:_render_template(template, data, depth)
    if depth > 100 then return nil, "Template recursion limit exceeded" end
    local result = self:_render_blocks(template, data, depth)
    result = self:_render_variables(result, data)
    return result
end

function XiYuanTemplateRenderer:_render_variables(template, data)
    local left = self._engine._left_delimiter
    local right = self._engine._right_delimiter
    local engine = self._engine

    local left_esc = left:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1")
    local right_esc = right:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1")

    return template:gsub(left_esc .. "%s*(.-)%s*" .. right_esc, function(expr)
        if expr:sub(1,1) == "#" or expr:sub(1,1) == "/" or expr:sub(1,1) == "?" then
            return left .. expr .. right
        end

        -- 助手调用 (带括号)
        if expr:match("^%(") then
            local inner = expr:match("%(([^)]+)%)")
            if inner then
                local helper_name = inner:match("^(%S+)")
                local args_str = inner:match("^%S+%s+(.+)$")
                if helper_name and engine._helpers[helper_name] then
                    local args = args_str and XiYuanTemplateUtils.parse_helper_args(args_str, data, engine._helpers, engine) or {}
                    local ok, result = pcall(function() return engine._helpers[helper_name](table.unpack(args, 1, #args)) end)
                    if ok then return type(result) == "table" and table.concat(result, ", ") or tostring(result) end
                    return "[Helper error: " .. tostring(result) .. "]"
                end
            end
        end

        -- 助手调用
        local helper_name, helper_args = expr:match("^(%S+)%s+(.+)$")
        if helper_name and engine._helpers[helper_name] then
            local args = helper_args and XiYuanTemplateUtils.parse_helper_args(helper_args, data, engine._helpers, engine) or {}
            local ok, result = pcall(function() return engine._helpers[helper_name](table.unpack(args, 1, #args)) end)
            if ok then return type(result) == "table" and table.concat(result, ", ") or tostring(result) end
            return "[Helper error: " .. tostring(result) .. "]"
        elseif engine._helpers[expr] then
            local ok, result = pcall(function() return engine._helpers[expr]() end)
            if ok then return tostring(result) end
            return "[Helper error: " .. tostring(result) .. "]"
        end

        -- 变量
        local value = XiYuanTemplateUtils.get_value(expr, data)
        if value == nil then return engine._strict and ("[Undefined: " .. expr .. "]") or "" end
        if type(value) == "table" then return value._is and tostring(value) or table.concat(value, ", ") end
        if type(value) == "function" then return "[Function]" end
        if engine._auto_escape and type(value) == "string" then value = XiYuanTemplateUtils.html_escape(value) end
        return tostring(value)
    end)
end

function XiYuanTemplateRenderer:_render_blocks(template, data, depth)
    local result = template
    result = self:_render_if_blocks(result, data, depth)
    result = self:_render_each_blocks(result, data, depth)
    result = self:_render_with_blocks(result, data, depth)
    result = self:_render_partials(result, data, depth)
    return result
end

function XiYuanTemplateRenderer:_render_if_blocks(template, data, depth)
    local bs = self._engine.SYNTAX.BLOCK_START
    local be = self._engine.SYNTAX.BLOCK_END
    return template:gsub(bs .. "%s*if%s+(.-)%s*" .. be .. "(.-)(" .. be .. "%s*if%s*)?", function(condition, content)
        local parts = XiYuanStrings.split(content, be .. "else" .. be)
        for _, part in ipairs(parts) do
            local is_else = part:sub(1,4) == "else"
            if is_else then part = part:sub(5) end
            local cond = is_else or XiYuanTemplateUtils.evaluate_condition(condition, data, XiYuanStrings)
            if cond then
                local rendered = self:_render_template(is_else and part or part, data, depth + 1)
                return rendered or ""
            end
        end
        return ""
    end)
end

function XiYuanTemplateRenderer:_render_each_blocks(template, data, depth)
    local self_r = self
    -- #each array as item
    local result = template:gsub("{{#each%s+(%S+)%s+as%s+(%S+)%s*}}(.-){{/each}}", function(arr_expr, item_name, content)
        local arr = XiYuanTemplateUtils.get_value(arr_expr, data)
        if type(arr) ~= "table" then return "" end
        local results = {}
        for i, item in ipairs(arr) do
            local loop_data = XiYuanTemplateUtils.deep_copy(data)
            loop_data[item_name] = item
            loop_data._index = i
            loop_data._first = (i == 1)
            loop_data._last = (i == #arr)
            results[#results + 1] = self_r:_render_template(content, loop_data, depth + 1) or ""
        end
        return table.concat(results)
    end)
    -- #each array
    return result:gsub("{{#each%s+(%w+)%s*}}(.-){{/each}}", function(arr_expr, content)
        local arr = XiYuanTemplateUtils.get_value(arr_expr, data)
        if type(arr) ~= "table" then return "" end
        local results = {}
        for i, item in ipairs(arr) do
            local loop_data = XiYuanTemplateUtils.deep_copy(data)
            loop_data.this = item; loop_data._this = item
            loop_data._index = i; loop_data._first = (i == 1); loop_data._last = (i == #arr)
            results[#results + 1] = self_r:_render_template(content, loop_data, depth + 1) or ""
        end
        return table.concat(results)
    end)
end

function XiYuanTemplateRenderer:_render_with_blocks(template, data, depth)
    local self_r = self
    return template:gsub("{{#with%s+(.-)%s*}}(.-){{/with}}", function(expr, content)
        local value = XiYuanTemplateUtils.get_value(expr, data)
        if value == nil then return "" end
        local with_data = XiYuanTemplateUtils.deep_copy(data)
        with_data._this = value
        if type(value) == "table" then
            for k, v in pairs(value) do if type(k) == "string" then with_data[k] = v end end
        end
        return self_r:_render_template(content, with_data, depth + 1) or ""
    end)
end

function XiYuanTemplateRenderer:_render_partials(template, data, depth)
    local ps = self._engine.SYNTAX.PARTIAL_START
    local ve = self._engine.SYNTAX.VARIABLE_END
    local self_r = self
    return template:gsub(ps .. "%s*(%S+)%s*" .. ve, function(name)
        local partial = self._engine._partials and self._engine._partials[name]
        if not partial then return "[Partial not found: " .. name .. "]" end
        return self_r:_render_template(partial, data, depth + 1) or ""
    end)
end

return XiYuanTemplateRenderer
