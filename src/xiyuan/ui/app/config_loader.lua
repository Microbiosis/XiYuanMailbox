--[[
    Configuration Loader Module
    配置加载器模块

    Provides configuration loading and management
    提供配置加载和管理

    Lua 5.5 Features Used:
    - {) - 高效表创建
]]
local _M = {}
-- Config formats / 配置格式
_M.Format = {
    LUA = "lua",
    JSON = "json",
    YAML = "yaml",
    ENV = "env"
}
--[[
    ConfigLoader class
    ConfigLoader 类
]]
local ConfigLoader = {}
ConfigLoader.__index = ConfigLoader
_M.ConfigLoader = ConfigLoader
--[[
    Create new config loader
    创建新的配置加载器

    @param options table Loader options / 加载器选项
    @return table ConfigLoader instance / ConfigLoader 实例
]]
function ConfigLoader.new(options)
    local loader = {
        options = options or {},
        configs = {},
        env_prefix = options.env_prefix or "XIYUAN_",
        config_dirs = options.config_dirs or {"./config", "~/.xiyuan", "/etc/xiyuan"}
    }
    setmetatable(loader, ConfigLoader)
    return loader
end
--[[
    Load config from file
    从文件加载配置

    @param filepath string Config file path / 配置文件路径
    @param format string Config format / 配置格式
    @return table|nil Config data / 配置数据
    @return string|nil Error message / 错误消息
]]
function ConfigLoader:load_file(filepath, format)
    local f = io.open(filepath, "r")
    if not f then
        return nil, "Failed to open file: " .. filepath
    end

    local content = f:read("*a")
    f:close()

    format = format or self:detect_format(filepath)
    return self:parse(content, format)
end
--[[
    Detect config format from file extension
    从文件扩展名检测配置格式

    @param filepath string File path / 文件路径
    @return string Config format / 配置格式
]]
function ConfigLoader.detect_format(path)
    local ext = path:match("%.(%w+)$")
    if ext then
        ext = ext:lower()
        if ext == "lua" then return _M.Format.LUA end
        if ext == "json" then return _M.Format.JSON end
        if ext == "yaml" or ext == "yml" then return _M.Format.YAML end
        if ext == "env" then return _M.Format.ENV end
    end
    return _M.Format.LUA
end
--[[
    Parse config content
    解析配置内容

    @param content string Config content / 配置内容
    @param format string Config format / 配置格式
    @return table|nil Config data / 配置数据
    @return string|nil Error message / 错误消息
]]
function ConfigLoader:parse(content, format)
    if format == _M.Format.LUA then
        return self:parse_lua(content)
    elseif format == _M.Format.JSON then
        return self:parse_json(content)
    elseif format == _M.Format.YAML then
        return self:parse_yaml(content)
    elseif format == _M.Format.ENV then
        return self:parse_env(content)
    end
    return nil, "Unknown format: " .. format
end
--[[
    Parse Lua config
    解析 Lua 配置
]]
function ConfigLoader.parse_lua(content)
    local chunk, err = load("return " .. content)
    if not chunk then
        return nil, "Failed to parse Lua: " .. err
    end
    local ok, result = pcall(chunk)
    if not ok then
        return nil, "Failed to execute Lua: " .. result
    end
    if type(result) ~= "table" then
        return nil, "Config must return a table"
    end
    return result
end
--[[
    Parse JSON config (simple implementation)
    解析 JSON 配置（简单实现）
]]
function ConfigLoader.parse_json(content)
    local json = require("xiyuan.lib.json")
    return json.decode(content)
end
--[[
    Parse YAML config (placeholder)
    解析 YAML 配置（占位符）
]]
function ConfigLoader.parse_yaml(content)
    -- Simple YAML parsing for key: value pairs / 简单的键值对 YAML 解析
    local result = {}
    for line in content:gmatch("[^\r\n]+") do
        local key, value = line:match("^%s*(%S+)%s*:%s*(.+)$")
        if key then
            result[key] = value
        end
    end
    return result
end
--[[
    Parse ENV format config
    解析 ENV 格式配置
]]
function ConfigLoader.parse_env(content)
    local result = {}
    for line in content:gmatch("[^\r\n]+") do
        -- Skip comments / 跳过注释
        if not line:match("^%s*#") then
            local key, value = line:match("^%s*(%S+)%s*=%s*(.+)$")
            if key then
                -- Remove quotes / 移除引号
                value = value:gsub("^[\"']", ""):gsub("[\"']$", "")
                result[key] = value
            end
        end
    end
    return result
end
--[[
    Load from environment
    从环境变量加载
]]
function ConfigLoader:load_env()
    local result = {}
    for k, v in pairs(os.getenv and os.getenv() or {}) do
        if k:sub(1, #self.env_prefix) == self.env_prefix then
            local key = k:sub(#self.env_prefix + 1)
            result[key:lower()] = v
        end
    end
    return result
end
--[[
    Find config file
    查找配置文件

    @param filename string Config filename / 配置文件名
    @return string|nil Config file path / 配置文件路径
]]
function ConfigLoader:find_config(filename)
    for _, dir in ipairs(self.config_dirs) do
        local path = dir .. "/" .. filename
        local f = io.open(path, "r")
        if f then
            f:close()
            return path
        end
    end
    return nil
end
--[[
    Load all configs with merge
    加载并合并所有配置

    @param primary string Primary config file / 主配置文件
    @return table Merged config / 合并后的配置
]]
function ConfigLoader:load_all(primary)
    local configs = {}

    -- Load from file if exists / 如果存在则从文件加载
    local filepath = self:find_config(primary)
    if filepath then
        local cfg = self:load_file(filepath)
        if cfg then
            configs[1] = cfg
        end
    end

    -- Load from environment / 从环境变量加载
    configs[2] = self:load_env()

    -- Load defaults / 加载默认值
    configs[3] = self:get_defaults()

    -- Merge configs / 合并配置
    return self:merge(configs)
end
--[[
    Get default configuration
    获取默认配置
]]
function ConfigLoader.get_defaults()
    return {
        smtp_host = "localhost",
        smtp_port = 25,
        imap_host = "localhost",
        imap_port = 143,
        maildir_path = "./maildir",
        log_level = "info",
        theme = "dark"
    }
end
--[[
    Merge multiple configs
    合并多个配置

    @param configs table List of configs / 配置列表
    @return table Merged config / 合并后的配置
]]
function ConfigLoader.merge(configs)
    local result = {}

    -- Simple merge (later configs override earlier) / 简单合并（后面的覆盖前面的）
    for _, cfg in ipairs(configs) do
        for k, v in pairs(cfg or {}) do
            result[k] = v
        end
    end

    return result
end
--[[
    Save config to file
    保存配置到文件

    @param filepath string File path / 文件路径
    @param config table Config data / 配置数据
    @param format string Config format / 配置格式
    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
]]
function ConfigLoader:save(filepath, config, format)
    format = format or self:detect_format(filepath)
    local content

    if format == _M.Format.LUA then
        content = self:serialize_lua(config)
    elseif format == _M.Format.JSON then
        local json = require("xiyuan.lib.json")
        content = json.encode(config)
    else
        return false, "Unsupported format for saving"
    end

    local f = io.open(filepath, "w")
    if not f then
        return false, "Failed to open file for writing"
    end

    f:write(content)
    f:close()
    return true
end
--[[
    Serialize config to Lua format
    序列化为 Lua 格式
]]
function ConfigLoader:serialize_lua(config, indent)
    indent = indent or 0
    local lines = {}
    local prefix = string.rep("  ", indent)

    table.insert(lines, "{")
    for k, v in pairs(config) do
        local key = type(k) == "string" and string.format('["%s"]', k) or string.format("[%s]", k)
        if type(v) == "table" then
            table.insert(lines, prefix .. "  " .. key .. " = ")
            local nested = self:serialize_lua(v, indent + 1)
            for _, line in ipairs(nested) do
                table.insert(lines, prefix .. "  " .. line)
            end
        else
            local val_str = type(v) == "string" and string.format('"%s"', v) or tostring(v)
            table.insert(lines, prefix .. "  " .. key .. " = " .. val_str .. ",")
        end
    end
    table.insert(lines, prefix .. "}")

    return lines
end
-- Module export / 模块导出
_M._VERSION = "1.0.0"
return _M
