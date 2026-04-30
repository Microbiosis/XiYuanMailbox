--[[
    XYuan Core - 配置加载器
    支持多种格式：Lua、JSON、YAML、环境变量
]]

local _M = {
    _VERSION = "2.0.0",
}

--------------------------------------------------------------------------------
-- 内部依赖
--------------------------------------------------------------------------------

local type = type
local pairs = pairs
local ipairs = ipairs
local tostring = tostring
local io_open = io.open
local io_close = io.close
local os_getenv = os.getenv
local table_concat = table.concat

-- 工具模块
local utils

--------------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------------

local function lazy_load_utils()
    if not utils then
        utils = require("xiyuan_utils.init")
    end
    return utils
end

local function read_file(path)
    local file, err = io_open(path, "r")
    if not file then
        return nil, err
    end
    local content = file:read("*a")
    file:close()
    return content
end

local function write_file(path, content)
    local file, err = io_open(path, "w")
    if not file then
        return false, err
    end
    file:write(content)
    file:close()
    return true
end

--------------------------------------------------------------------------------
-- Lua 格式
--------------------------------------------------------------------------------

local function load_lua(content, name)
    local func, err = load(content, name or "config", "t", {})
    if not func then
        return nil, "加载 Lua 配置失败: " .. tostring(err)
    end

    local ok, result = pcall(func)
    if not ok then
        return nil, "执行 Lua 配置失败: " .. tostring(result)
    end

    if type(result) ~= "table" then
        return nil, "Lua 配置必须返回表"
    end

    return result
end

local function load_lua_file(path)
    local content, err = read_file(path)
    if not content then
        return nil, err
    end
    return load_lua(content, "@" .. path)
end

local function save_lua(data, pretty)
    if type(data) ~= "table" then
        return nil, "数据必须是表"
    end

    local lines = {"return {"}

    local function format_value(v, indent)
        indent = indent or 1
        local prefix = ("\t"):rep(indent)

        if v == nil then
            return "nil"
        elseif type(v) == "boolean" then
            return tostring(v)
        elseif type(v) == "number" then
            return tostring(v)
        elseif type(v) == "string" then
            -- 转义特殊字符
            local escaped = v:gsub("\\", "\\\\")
                             :gsub("\n", "\\n")
                             :gsub("\r", "\\r")
                             :gsub("\t", "\\t")
                             :gsub("\"", "\\\"")
            return "\"" .. escaped .. "\""
        elseif type(v) == "table" then
            if #v > 0 then
                -- 数组
                local items = {}
                for i, item in ipairs(v) do
                    table.insert(items, format_value(item, indent + 1))
                end
                if pretty then
                    return "{\n" .. prefix .. table_concat(items, ",\n" .. prefix) .. "}"
                else
                    return "{" .. table_concat(items, ", ") .. "}"
                end
            else
                -- 字典
                local items = {}
                for k, val in pairs(v) do
                    if type(k) == "string" then
                        table.insert(items, "[\"" .. k .. "\"] = " .. format_value(val, indent + 1))
                    else
                        table.insert(items, "[" .. tostring(k) .. "] = " .. format_value(val, indent + 1))
                    end
                end
                if pretty then
                    return "{\n" .. prefix .. table_concat(items, ",\n" .. prefix) .. "}"
                else
                    return "{" .. table_concat(items, ", ") .. "}"
                end
            end
        else
            return "nil"
        end
    end

    for k, v in pairs(data) do
        if type(k) == "string" then
            table.insert(lines, "\t[\"" .. k .. "\"] = " .. format_value(v, 1) .. ",")
        else
            table.insert(lines, "\t[" .. tostring(k) .. "] = " .. format_value(v, 1) .. ",")
        end
    end

    table.insert(lines, "}")
    return table_concat(lines, "\n")
end

--------------------------------------------------------------------------------
-- JSON 格式
--------------------------------------------------------------------------------

local function load_json(content)
    -- 简单的 JSON 解析器
    local pos = 1
    local len = #content

    local function skip_whitespace()
        while pos <= len and content:match("^%s", pos) do
            pos = pos + 1
        end
    end

    local function parse_value()
        skip_whitespace()
        if pos > len then
            return nil, "意外的结束"
        end

        local char = content:sub(pos, pos)

        if char == "{" then
            return parse_object()
        elseif char == "[" then
            return parse_array()
        elseif char == "\"" then
            return parse_string()
        elseif char == "t" and content:sub(pos, pos + 3) == "true" then
            pos = pos + 4
            return true
        elseif char == "f" and content:sub(pos, pos + 4) == "false" then
            pos = pos + 5
            return false
        elseif char == "n" and content:sub(pos, pos + 3) == "null" then
            pos = pos + 4
            return nil
        else
            return parse_number()
        end
    end

    function parse_object()
        pos = pos + 1  -- skip {
        local obj = {}

        skip_whitespace()
        if content:sub(pos, pos) == "}" then
            pos = pos + 1
            return obj
        end

        while true do
            skip_whitespace()
            local key, err = parse_string()
            if not key then
                return nil, err or "解析对象键失败"
            end

            skip_whitespace()
            if content:sub(pos, pos) ~= ":" then
                return nil, "期望 ':'"
            end
            pos = pos + 1

            local value, err = parse_value()
            if not value and err then
                return nil, err
            end

            obj[key] = value

            skip_whitespace()
            local delim = content:sub(pos, pos)
            if delim == "}" then
                pos = pos + 1
                break
            elseif delim == "," then
                pos = pos + 1
            else
                return nil, "期望 ',' 或 '}'"
            end
        end

        return obj
    end

    function parse_array()
        pos = pos + 1  -- skip [
        local arr = {}

        skip_whitespace()
        if content:sub(pos, pos) == "]" then
            pos = pos + 1
            return arr
        end

        while true do
            local value, err = parse_value()
            if err then
                return nil, err
            end
            table.insert(arr, value)

            skip_whitespace()
            local delim = content:sub(pos, pos)
            if delim == "]" then
                pos = pos + 1
                break
            elseif delim == "," then
                pos = pos + 1
            else
                return nil, "期望 ',' 或 ']'"
            end
        end

        return arr
    end

    function parse_string()
        pos = pos + 1  -- skip opening quote
        local str = ""

        while pos <= len do
            local char = content:sub(pos, pos)

            if char == "\"" then
                pos = pos + 1
                return str
            elseif char == "\\" then
                pos = pos + 1
                local esc = content:sub(pos, pos)
                if esc == "n" then
                    str = str .. "\n"
                elseif esc == "r" then
                    str = str .. "\r"
                elseif esc == "t" then
                    str = str .. "\t"
                elseif esc == "u" then
                    -- Unicode
                    local hex = content:sub(pos + 1, pos + 4)
                    str = str .. string.char(tonumber(hex, 16))
                    pos = pos + 4
                else
                    str = str .. esc
                end
                pos = pos + 1
            else
                str = str .. char
                pos = pos + 1
            end
        end

        return nil, "未结束的字符串"
    end

    function parse_number()
        local start = pos
        if content:sub(pos, pos) == "-" then
            pos = pos + 1
        end
        while pos <= len and content:match("%d", content:sub(pos, pos)) do
            pos = pos + 1
        end
        if content:sub(pos, pos) == "." then
            pos = pos + 1
            while pos <= len and content:match("%d", content:sub(pos, pos)) do
                pos = pos + 1
            end
        end
        if content:sub(pos, pos):match("[eE]") then
            pos = pos + 1
            if content:sub(pos, pos):match("[+-]") then
                pos = pos + 1
            end
            while pos <= len and content:match("%d", content:sub(pos, pos)) do
                pos = pos + 1
            end
        end
        return tonumber(content:sub(start, pos - 1))
    end

    skip_whitespace()
    local result, err = parse_value()
    if err then
        return nil, "JSON 解析错误: " .. err
    end
    return result
end

local function load_json_file(path)
    local content, err = read_file(path)
    if not content then
        return nil, err
    end
    return load_json(content)
end

local function save_json(data, pretty)
    local indent = pretty and "  " or ""
    local function encode(v, lvl)
        lvl = lvl or 0
        local prefix = indent:rep(lvl)
        local new_prefix = indent:rep(lvl + 1)

        if v == nil then
            return "null"
        elseif type(v) == "boolean" then
            return tostring(v)
        elseif type(v) == "number" then
            return tostring(v)
        elseif type(v) == "string" then
            return "\"" .. v:gsub("\\", "\\\\")
                              :gsub("\n", "\\n")
                              :gsub("\r", "\\r")
                              :gsub("\t", "\\t")
                              :gsub("\"", "\\\"") .. "\""
        elseif type(v) == "table" then
            if #v > 0 then
                -- 数组
                if #v == 0 then
                    return "[]"
                end
                local items = {}
                for _, item in ipairs(v) do
                    table.insert(items, new_prefix .. encode(item, lvl + 1))
                end
                return "[\n" .. table.concat(items, ",\n") .. "\n" .. prefix .. "]"
            else
                -- 对象
                local keys = {}
                for k in pairs(v) do
                    table.insert(keys, k)
                end
                table.sort(keys, function(a, b)
                    return tostring(a) < tostring(b)
                end)
                if #keys == 0 then
                    return "{}"
                end
                local items = {}
                for _, k in ipairs(keys) do
                    local item_key = type(k) == "string" and "\"" .. k .. "\"" or tostring(k)
                    table.insert(items, new_prefix .. item_key .. ": " .. encode(v[k], lvl + 1))
                end
                return "{\n" .. table.concat(items, ",\n") .. "\n" .. prefix .. "}"
            end
        else
            return "null"
        end
    end

    return encode(data)
end

--------------------------------------------------------------------------------
-- 环境变量
--------------------------------------------------------------------------------

local function load_env(prefix)
    prefix = prefix or ""
    local config = {}

    for key, value in pairs(os_getenv) do
        if prefix == "" or key:find("^" .. prefix) then
            -- 移除前缀
            local config_key = key
            if prefix ~= "" then
                config_key = key:sub(#prefix + 1)
            end

            -- 转换为小写和下划线格式
            config_key = config_key
                :gsub("__+", "_")
                :gsub("^[A-Z]", function(c) return c:lower() end)
                :gsub("([A-Z]+)", function(c) return "_" .. c:lower() end)

            -- 尝试解析值
            if value == "true" or value == "false" then
                config[config_key] = value == "true"
            elseif value:match("^%-?%d+$") then
                config[config_key] = tonumber(value)
            elseif value:match("^%-?%d+%.%d+$") then
                config[config_key] = tonumber(value)
            else
                config[config_key] = value
            end
        end
    end

    return config
end

--------------------------------------------------------------------------------
-- YAML 简化实现
--------------------------------------------------------------------------------

local function load_yaml(content)
    -- 简化 YAML 解析器，支持基本结构
    local config = {}
    local current_section = config
    local section_stack = {config}

    local lines = {}
    for line in content:gmatch("[^\r\n]+") do
        table.insert(lines, line)
    end

    local function parse_value(str)
        str = str:gsub("^%s+", ""):gsub("%s+$", "")

        -- 字符串
        if str:match("^\"") then
            return str:match("^\"(.+)\"$") or str
        elseif str:match("^'") then
            return str:match("^'(.+)'$") or str
        end

        -- 布尔值
        if str == "true" then return true end
        if str == "false" then return false end
        if str == "null" or str == "~" then return nil end

        -- 数字
        local num = tonumber(str)
        if num then return num end

        -- 数组字面量
        if str:match("^%[") then
            local items = {}
            for item in str:gmatch("[^,%[%]]+") do
                local v = parse_value(item)
                if v then table.insert(items, v) end
            end
            return items
        end

        return str
    end

    for _, line in ipairs(lines) do
        -- 跳过注释和空行
        if not line:match("^%s*#") and not line:match("^%s*$") then
            local indent = #line - #line:gsub("^%s+", "")

            -- 检测缩进变化
            while #section_stack > 1 and indent <= (section_stack[#section_stack]._indent or 0) do
                table.remove(section_stack)
            end
            current_section = section_stack[#section_stack]

            if line:match("^%s+.-:%s*$") then
                -- 键值对
                local key, value = line:match("^%s*(.-):%s*(.*)$")
                key = key:gsub("^%s+", ""):gsub("%s+$", "")
                value = value:gsub("^%s+", ""):gsub("%s+$", "")

                if value == "" or value == "|" or value == ">" then
                    -- 新章节
                    local new_section = {}
                    new_section._indent = indent + #key + 2
                    current_section[key] = new_section
                    table.insert(section_stack, new_section)
                else
                    -- 普通值
                    current_section[key] = parse_value(value)
                end
            elseif line:match("^%s+-%s*.+") then
                -- 数组项
                local value = line:match("^%s+%-%s*(.+)$")
                if value then
                    if not current_section._array then
                        current_section._array = {}
                    end
                    table.insert(current_section._array, parse_value(value))
                end
            end
        end
    end

    -- 清理内部字段
    local function cleanup(t)
        if t._array then
            for k, v in pairs(t) do
                if k ~= "_indent" then
                    t[k] = cleanup(v)
                end
            end
            for _, v in ipairs(t._array) do
                table.insert(t, cleanup(v))
            end
            t._array = nil
        elseif t._indent then
            t._indent = nil
            for k, v in pairs(t) do
                t[k] = cleanup(v)
            end
        end
        return t
    end

    return cleanup(config)
end

local function load_yaml_file(path)
    local content, err = read_file(path)
    if not content then
        return nil, err
    end
    return load_yaml(content)
end

--------------------------------------------------------------------------------
-- 文件检测
--------------------------------------------------------------------------------

local function detect_format(path)
    if type(path) ~= "string" then
        return nil, "路径必须是字符串"
    end

    local ext = path:match("%.([^.]+)$")
    if ext then
        ext = ext:lower()
        if ext == "lua" then return "lua" end
        if ext == "json" then return "json" end
        if ext == "yaml" or ext == "yml" then return "yaml" end
        if ext == "env" then return "env" end
    end

    -- 检测内容
    local content, err = read_file(path)
    if not content then
        return nil, err
    end

    content = content:gsub("%s+", "")

    if content:match("^return%{") then
        return "lua"
    end
    if content:match("^%{") then
        return "json"
    end
    if content:match("^%w+:") or content:match("^%w+:%s*\n") then
        return "yaml"
    end

    return "lua"  -- 默认
end

--------------------------------------------------------------------------------
-- 主接口
--------------------------------------------------------------------------------

--[[
    加载配置文件
    @param path_or_data string|table 路径或数据
    @param options table 选项 {format = "lua"|"json"|"yaml"|"auto", env_prefix = "XYUAN_"}
    @return table, string (配置, 错误)
]]
function _M.load(path_or_data, options)
    options = options or {}
    local format = options.format or "auto"

    -- 如果是表，直接返回
    if type(path_or_data) == "table" then
        return path_or_data
    end

    -- 如果是字符串，可能是内容或路径
    if type(path_or_data) == "string" then
        -- 检测是否是路径还是内容
        if path_or_data:match("^[%w_%/\\%.-]+$") and not path_or_data:match("[{}%[%]]") then
            -- 可能是路径
            local path = path_or_data
            if format == "auto" then
                format = detect_format(path)
            end

            if format == "lua" then
                return load_lua_file(path)
            elseif format == "json" then
                return load_json_file(path)
            elseif format == "yaml" then
                return load_yaml_file(path)
            else
                return nil, "不支持的格式: " .. format
            end
        else
            -- 是内容
            if format == "auto" then
                if path_or_data:match("^return%{") or path_or_data:match("^return%s") then
                    format = "lua"
                elseif path_or_data:match("^%{") then
                    format = "json"
                else
                    format = "lua"  -- 默认 Lua
                end
            end

            if format == "lua" then
                return load_lua(path_or_data)
            elseif format == "json" then
                return load_json(path_or_data)
            else
                return nil, "不支持的格式: " .. format
            end
        end
    end

    return nil, "无效的输入"
end

--[[
    保存配置到文件
    @param path string 路径
    @param data table 数据
    @param options table 选项 {format = "lua"|"json", pretty = true}
    @return boolean, string (成功, 错误)
]]
function _M.save(path, data, options)
    options = options or {}
    local format = options.format or "lua"
    local pretty = options.pretty ~= false

    local content
    local err

    if format == "lua" then
        content, err = save_lua(data, pretty)
    elseif format == "json" then
        content, err = save_json(data, pretty)
    else
        return false, "不支持的格式: " .. format
    end

    if not content then
        return false, err
    end

    return write_file(path, content)
end

--[[
    加载环境变量为配置
    @param prefix string 前缀
    @return table
]]
function _M.load_env(prefix)
    return load_env(prefix)
end

--[[
    获取配置值（支持点号路径）
    @param config table 配置
    @param path string 路径，如 "database.host"
    @param default any 默认值
    @return any
]]
function _M.get(config, path, default)
    if type(config) ~= "table" then
        return default
    end

    if not path or path == "" then
        return config
    end

    local parts = {}
    for part in path:gmatch("[^.]+") do
        table.insert(parts, part)
    end

    local current = config
    for _, part in ipairs(parts) do
        if type(current) ~= "table" then
            return default
        end
        current = current[part]
        if current == nil then
            return default
        end
    end

    return current
end

--[[
    设置配置值（支持点号路径）
    @param config table 配置
    @param path string 路径
    @param value any 值
    @return table
]]
function _M.set(config, path, value)
    if type(config) ~= "table" then
        return config
    end

    if not path or path == "" then
        return value
    end

    local parts = {}
    for part in path:gmatch("[^.]+") do
        table.insert(parts, part)
    end

    local current = config
    for i = 1, #parts - 1 do
        local part = parts[i]
        if type(current[part]) ~= "table" then
            current[part] = {}
        end
        current = current[part]
    end

    current[parts[#parts]] = value
    return config
end

--[[
    合并配置
    @param ... table 配置表
    @return table
]]
function _M.merge(...)
    local result = {}
    for _, cfg in ipairs({...}) do
        if type(cfg) == "table" then
            for k, v in pairs(cfg) do
                if type(v) == "table" and type(result[k]) == "table" then
                    result[k] = _M.merge(result[k], v)
                else
                    result[k] = v
                end
            end
        end
    end
    return result
end

return _M
