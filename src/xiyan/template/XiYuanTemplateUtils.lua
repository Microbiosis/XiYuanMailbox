--[[
    XiYuanTemplateUtils.lua - 模板工具函数（薄封装层）
    -- @module XiYuanTemplateUtils

    V3.5.2: 工具函数迁移到 Flutter (template_utils.dart)。
    保留 Lua 实现供渲染器直接调用。
]]

local XiYuanTemplateUtils = {}

function XiYuanTemplateUtils.get_value(path, data)
    local parts = {}
    for part in path:gmatch("[^.]+") do parts[#parts + 1] = part end
    local value = data
    for _, part in ipairs(parts) do
        if type(value) ~= "table" then return nil end
        if part == "first" and #value > 0 then return value[1]
        elseif part == "last" and #value > 0 then return value[#value]
        elseif part == "size" then return #value
        else value = value[part] end
        if value == nil then return nil end
    end
    return value
end

function XiYuanTemplateUtils.deep_copy(obj)
    if type(obj) ~= "table" then return obj end
    local copy = {}
    for k, v in pairs(obj) do copy[k] = XiYuanTemplateUtils.deep_copy(v) end
    return copy
end

function XiYuanTemplateUtils.html_escape(str)
    return (str:gsub("[&<>\"']", { ["&"]="&amp;", ["<"]="&lt;", [">"]="&gt;", ['"']="&quot;", ["'"]="&#39;" }))
end

function XiYuanTemplateUtils.evaluate_condition(condition, data, strings)
    condition = strings.trim(condition)
    local negated = false
    if condition:sub(1,3) == "not" then negated = true; condition = strings.trim(condition:sub(4)) end
    local value = XiYuanTemplateUtils.get_value(condition, data)
    if value == nil or value == false then return not negated end
    if type(value) == "string" or type(value) == "table" then return not negated end
    return negated
end

function XiYuanTemplateUtils.parse_helper_args(args_str, data, helpers, engine)
    local args = {}
    local i = 1
    while i <= #args_str do
        local c = args_str:sub(i, i)
        if c:match("%s") then
            i = i + 1
        elseif c == '"' or c == "'" then
            local q = c; local s = i + 1; i = i + 1
            while i <= #args_str do
                if args_str:sub(i,i) == q and args_str:sub(i-1,i-1) ~= "\\" then break end
                i = i + 1
            end
            args[#args + 1] = args_str:sub(s, i - 1); i = i + 1
        else
            local s = i
            while i <= #args_str and not args_str:sub(i,i):match("[,%s]") do i = i + 1 end
            local token = args_str:sub(s, i - 1)
            if #token > 0 then
                if token:match("^[a-zA-Z_]") then
                    local v = XiYuanTemplateUtils.get_value(token, data)
                    args[#args + 1] = v ~= nil and v or token
                else
                    args[#args + 1] = tonumber(token) or token
                end
            end
        end
    end
    return args
end

function XiYuanTemplateUtils.parse_syntax(template)
    local depth, pos = 0, 1
    while pos <= #template do
        local bs = template:match("{{#", pos)
        local be = template:match("{{/%s*[a-zA-Z_][a-zA-Z0-9_]*%s*}}", pos)
        if bs then depth = depth + 1; pos = bs + 1
        elseif be then depth = depth - 1; pos = be + 1; if depth < 0 then return nil, "Unexpected closing tag" end
        else pos = pos + 1 end
    end
    if depth > 0 then return nil, "Unclosed block tag" end
    return { type = "parsed", raw = template }, nil
end

return XiYuanTemplateUtils
