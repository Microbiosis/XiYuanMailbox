--[[
XiYuanConfig.lua - XiYuan Mailbox 配置管理模块

汐源邮箱 - 潮汐之源，连接无限
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanConfig 配置管理类
-- @type XiYuanConfig
local setmetatable = setmetatable
local XiYuanConfig = {}
XiYuanConfig.__index = XiYuanConfig

------------------------------------------------------------------------------
-- 依赖模块
------------------------------------------------------------------------------

local type = type
local pairs = pairs
local ipairs = ipairs
local error = error
local io = io
local os = os

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 默认配置值
local DEFAULTS = {
    app = {
        name = "XiYuan Mailbox",
        version = "3.3.0",
        debug = false,
    },
    logging = {
        level = "INFO",
        file = "logs/xiyuan.log",
        max_size = "10MB",
        max_files = 5,
    },
    server = {
        imap = {
            host = "imap.example.com",
            port = 993,
            use_tls = true,
            timeout = 30,
        },
        smtp = {
            host = "smtp.example.com",
            port = 587,
            use_tls = true,
            timeout = 30,
        },
    },
    ui = {
        theme = "moonlight",
        locale = "zh_CN",
        font_size = 14,
    },
}

--- 配置值类型
local VALUE_TYPES = {
    STRING = "string",
    NUMBER = "number",
    BOOLEAN = "boolean",
    TABLE = "table",
}

------------------------------------------------------------------------------
-- 辅助函数
------------------------------------------------------------------------------

--- 分割字符串 @en Split
-- @local @en Split
-- @tparam string str 输入字符串 @en Split
-- @tparam string delim 分隔符 @en Split
-- @treturn table 分割后的数组 @en Split
local function split(str, delim)
    if str == "" then
        return {}
    end

    local result = {}
    local pattern = string.format("([^%s]+)", delim)

    for match in string.gmatch(str, pattern) do
        table.insert(result, match)
    end

    return result
end

--- 去除字符串首尾空白 @en Trim whitespace
-- @local @en Trim whitespace
-- @tparam string str 输入字符串 @en Trim whitespace
-- @treturn string 处理后的字符串 @en Trim whitespace
local function trim(str)
    return string.match(str, "^%s*(.-)%s*$") or ""
end

--- 深拷贝表
-- @local
-- @tparam table obj 源表
-- @treturn table 拷贝后的表
local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end

    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end

    return copy
end

--- 合并配置
-- @local
-- @tparam table base 基础配置
-- @tparam table override 覆盖配置
-- @treturn table 合并后的配置
local function merge_config(base, override)
    local result = deep_copy(base)

    for k, v in pairs(override) do
        if type(v) == "table" and type(result[k]) == "table" then
            result[k] = merge_config(result[k], v)
        else
            result[k] = v
        end
    end

    return result
end

------------------------------------------------------------------------------
-- XiYuanConfig 方法
------------------------------------------------------------------------------ @en Create new instance

--- 创建配置实例 @en Create new instance
-- @function new @en Create new instance
-- @treturn XiYuanConfig 配置实例 @en Create new instance
--- 初始化配置 @en Initialize config
function XiYuanConfig.new()
    local self = setmetatable({}, XiYuanConfig)

    self._config = deep_copy(DEFAULTS)
    self._loaded = false
    self._path = nil
    self._dirty = false

    return self
end

--- 加载配置文件 (TOML 简化版) @en Load
-- @function load @en Load
-- @tparam string path 配置文件路径 @en Load configuration
-- @treturn boolean 成功返回 true @en Load
-- @treturn[opt] string 失败返回错误信息 @en Load
--- 加载配置 @en Load config
function XiYuanConfig:load(path)
    path = path or "config/default.toml"

    local file = io.open(path, "r")
    if not file then
        -- 文件不存在，使用默认值
        self._loaded = true
        self._path = path
        return true
    end

    local content = file:read("*all")
    file:close()

    local current_section = nil
    local in_multiline = false
    local multiline_key = nil
    local multiline_value = {}

    for raw_line in string.gmatch(content, "[^\r\n]+") do
        local line = trim(raw_line)

        -- 处理多行字符串
        if in_multiline then
            if line == '"""' then
                local full_value = table.concat(multiline_value, "\n")
                local full_key = current_section and (current_section .. "." .. multiline_key) or multiline_key
                self:set(full_key, full_value)
                in_multiline = false
                multiline_key = nil
                multiline_value = {}
            else
                table.insert(multiline_value, line)
            end
        elseif line ~= "" and not line:match("^%s*#") then
            -- 解析节 [section] 或 [[array]]
            local section = line:match("^%[%[?([^%]]+)%]?%]$")
            if section then
                current_section = section
            end

            -- 解析键值对
            local key, value = line:match("^([%w_]+)%s*=%s*(.+)$")
            if key and value then
                value = trim(value)

                -- 多行字符串开始
                if value == '"""' then
                    in_multiline = true
                    multiline_key = key
                else
                    local parsed = self:_parse_toml_value(value)
                    local full_key = current_section and (current_section .. "." .. key) or key
                    self:set(full_key, parsed)
                end
            end
        end
    end

    self._loaded = true
    self._path = path
    return true
end

--- 解析 TOML 值（字符串/数字/布尔/数组）
-- @local
function XiYuanConfig:_parse_toml_value(value)
    -- 去除引号包裹的字符串
    local quoted = value:match('^"(.*)"$') or value:match("^'(.*)'$")
    if quoted then return quoted end
    -- 布尔值
    if value == "true" then return true end
    if value == "false" then return false end
    -- 整数
    local int_val = tonumber(value)
    if int_val and value:match("^%-?%d+$") then return int_val end
    -- 浮点数
    local float_val = tonumber(value)
    if float_val then return float_val end
    -- 数组 [1, 2, 3]
    if value:match("^%[.*%]$") then
        local items = {}
        for item in value:gmatch("%[?(.-)%]?"):gmatch("[^,]+") do
            local trimmed = trim(item)
            if trimmed ~= "" then
                table.insert(items, self:_parse_toml_value(trimmed))
            end
        end
        return items
    end
    return value
end

--- 保存配置文件 @en Save
-- @function save @en Save
-- @tparam[opt] string path 保存路径 @en Save configuration
-- @treturn boolean 成功返回 true @en Save
-- @treturn[opt] string 失败返回错误信息 @en Save
--- 保存配置 @en Save config
function XiYuanConfig:save(path)
    path = path or self._path or "config/default.toml"

    local file, err = io.open(path, "w")
    if not file then
        return false, err
    end

    -- 序列化配置
    local function serialize_value(value, indent)
        indent = indent or ""
        local result = {}

        if type(value) == "table" then
            local keys = {}
            for k in pairs(value) do
                table.insert(keys, k)
            end
            table.sort(keys)

            for _, k in ipairs(keys) do
                local v = value[k]
                if type(v) == "table" then
                    table.insert(result, string.format("[%s.%s]", indent, k))
                    local sub = serialize_value(v, indent .. k)
                    for _, line in ipairs(sub) do
                        table.insert(result, line)
                    end
                else
                    local vstr = tostring(v)
                    if type(v) == "string" then
                        vstr = "\"" .. vstr .. "\""
                    end
                    table.insert(result, string.format("%s = %s", k, vstr))
                end
            end
        end

        return result
    end

    file:write("# XiYuan Mailbox Configuration\n")
    file:write("# 汐源邮箱配置文件\n\n")

    local lines = serialize_value(self._config)
    for _, line in ipairs(lines) do
        file:write(line .. "\n")
    end

    file:close()
    self._dirty = false

    return true
end

--- 获取配置值 @en Get
-- @function get @en Get
-- @tparam string key 键路径 (如 "server.imap.host") @en Get configuration value
-- @tparam[opt] mixed default 默认值 @en Get
-- @treturn mixed 配置值 @en Get
--- 获取配置 @en Get config value
function XiYuanConfig:get(key, default)
    local keys = split(key, ".")
    local value = self._config

    for _, k in ipairs(keys) do
        if type(value) ~= "table" then
            return default
        end
        value = value[k]
    end

    return value ~= nil and value or default
end

--- 设置配置值 @en Set
-- @function set @en Set
-- @tparam string key 键路径 @en Set configuration value
-- @tparam mixed value 值 @en Set
-- @treturn XiYuanConfig self @en Set
--- 设置配置 @en Set config value
function XiYuanConfig:set(key, value)
    local keys = split(key, ".")
    local target = self._config

    for i = 1, #keys - 1 do
        local k = keys[i]
        if type(target[k]) ~= "table" then
            target[k] = {}
        end
        target = target[k]
    end

    target[keys[#keys]] = value
    self._dirty = true

    return self
end

--- 检查配置键是否存在 @en Has
-- @function has @en Check if config exists
-- @tparam string key 键路径 @en Has
-- @treturn boolean 存在返回 true @en Has
--- 检查配置存在 @en Check if key exists
function XiYuanConfig:has(key)
    local keys = split(key, ".")
    local value = self._config

    for _, k in ipairs(keys) do
        if type(value) ~= "table" then
            return false
        end
        value = value[k]
    end

    return value ~= nil
end

--- 获取所有配置
-- @function all
-- @treturn table 完整配置
--- 获取所有配置 @en Get all config
function XiYuanConfig:all()
    return deep_copy(self._config)
end

--- 重置为默认值 @en Reset to defaults
-- @function reset @en Reset
-- @treturn XiYuanConfig self @en Reset
--- 重置配置 @en Reset config
function XiYuanConfig:reset()
    self._config = deep_copy(DEFAULTS)
    self._dirty = true
    return self
end

--- 检查是否已修改
-- @function is_dirty
-- @treturn boolean 已修改返回 true
--- 检查是否脏 @en Check if dirty
function XiYuanConfig:is_dirty()
    return self._dirty
end

--- 获取配置文件路径
-- @function get_path
-- @treturn string 配置文件路径
--- 获取配置路径 @en Get config path
function XiYuanConfig:get_path()
    return self._path
end

--- 删除配置项 @en Delete
-- @function delete @en Delete
-- @tparam string key 键 @en Delete
-- @treturn boolean 成功返回 true @en Delete
--- 删除配置 @en Delete config key
function XiYuanConfig:delete(key)
    local keys = split(key, ".")
    local current = self._config

    for i = 1, #keys - 1 do
        local k = keys[i]
        if type(current[k]) ~= "table" then
            return false
        end
        current = current[k]
    end

    local last_key = keys[#keys]
    if current[last_key] ~= nil then
        current[last_key] = nil
        self._dirty = true
        return true
    end

    return false
end

--- 批量设置配置
-- @function set_many
-- @tparam table items 配置项数组 [{key, value}, ...]
--- 批量设置 @en Set many values
function XiYuanConfig:set_many(items)
    for _, item in ipairs(items) do
        self:set(item[1], item[2])
    end
end

--- 批量获取配置
-- @function get_many
-- @tparam table keys 键数组
-- @treturn table 结果数组
--- 批量获取 @en Get many values
function XiYuanConfig:get_many(keys)
    local result = {}
    for _, key in ipairs(keys) do
        result[key] = self:get(key)
    end
    return result
end

--- 转换为字符串 @en Convert to string
-- @function to_string @en Serialize
-- @treturn string 配置字符串 @en Convert to string
--- 转为字符串 @en Convert to string
function XiYuanConfig:to_string()
    local function serialize(obj, indent)
        indent = indent or ""
        if type(obj) ~= "table" then
            return string.format("%q", tostring(obj))
        end

        local lines = {}
        for k, v in pairs(obj) do
            if type(k) == "string" then
                if type(v) == "table" then
                    table.insert(lines, indent .. k .. " = {")
                    table.insert(lines, serialize(v, indent .. "  "))
                    table.insert(lines, indent .. "}")
                else
                    table.insert(lines, indent .. k .. " = " .. string.format("%q", tostring(v)))
                end
            end
        end
        return "{" .. table.concat(lines, ", ") .. "}"
    end

    return serialize(self._config)
end

--- 合并配置 @en Merge configurations
-- @function merge
-- @tparam table override 覆盖配置
--- 合并配置 @en Merge config
function XiYuanConfig:merge(override)
    -- 如果是 Config 对象，获取其内部配置
    local override_config = override._config or override
    self._config = merge_config(self._config, override_config)
    self._dirty = true
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanConfig
