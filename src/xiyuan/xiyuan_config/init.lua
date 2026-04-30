--[[
    XYuan Core - 配置管理模块
    提供配置加载、验证、保存等功能
]]

local _M = {
    _VERSION = "2.0.0",
}

--------------------------------------------------------------------------------
-- 内部状态
--------------------------------------------------------------------------------

local _config = {}           -- 主配置表
local _defaults = {}         -- 默认配置
local _schema = nil          -- 配置 Schema
local _loaded = false        -- 是否已加载
local _source = nil          -- 配置来源

--------------------------------------------------------------------------------
-- 加载子模块
--------------------------------------------------------------------------------

local loader = require("xiyuan_config.loader")
local validator = require("xiyuan_config.validator")

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

-- 默认配置文件名
local DEFAULT_CONFIG_NAME = "config.lua"

-- 配置目录
local CONFIG_DIR
do
    local ok, path = pcall(require, "xiyuan_utils.path")
    if ok and path then
        CONFIG_DIR = path.USER_DIR
    else
        CONFIG_DIR = os.getenv("HOME") .. "/.xiyuan"
    end
end

_M.CONFIG_DIR = CONFIG_DIR

--------------------------------------------------------------------------------
-- 加载配置
--------------------------------------------------------------------------------

--[[
    加载配置
    @param options table 选项
        - path: string 配置文件路径
        - source: string|"env"|"default"|"merge" 配置来源
        - schema: table 配置 Schema
        - defaults: table 默认配置
        - validate: boolean 是否验证
    @return table, string (配置, 错误)
]]
function _M.load(options)
    options = options or {}

    local source = options.source or "file"
    local schema = options.schema
    local defaults = options.defaults or _defaults
    local validate = options.validate ~= false

    _schema = schema

    local config, err

    if source == "file" then
        local config_path = options.path or (CONFIG_DIR .. "/" .. DEFAULT_CONFIG_NAME)
        config, err = loader.load(config_path)
        if not config then
            -- 文件不存在时使用默认配置
            if err:match("不存在") or err:match("No such file") then
                config = {}
            else
                return nil, "加载配置文件失败: " .. err
            end
        end
        _source = config_path

    elseif source == "env" then
        config = loader.load_env(options.env_prefix or "XYUAN_")
        _source = "environment"

    elseif source == "default" then
        config = {}
        _source = "default"

    elseif source == "merge" then
        -- 合并多个来源
        config = {}

        -- 1. 加载默认配置
        for k, v in pairs(defaults) do
            config[k] = v
        end

        -- 2. 尝试加载文件
        local config_path = options.path or (CONFIG_DIR .. "/" .. DEFAULT_CONFIG_NAME)
        local file_config, file_err = loader.load(config_path)
        if file_config then
            config = loader.merge(config, file_config)
            _source = config_path
        end

        -- 3. 加载环境变量（覆盖）
        local env_config = loader.load_env(options.env_prefix or "XYUAN_")
        if next(env_config) then
            config = loader.merge(config, env_config)
            _source = _source .. " + environment"
        end

    else
        return nil, "不支持的配置来源: " .. source
    end

    -- 合并默认配置
    if defaults and next(defaults) and source ~= "merge" then
        config = loader.merge(defaults, config)
    end

    -- 应用默认值
    if schema then
        config = validator.apply_defaults(config, schema)
    end

    -- 验证配置
    if validate and schema then
        local ok, errors = validator.validate(config, schema)
        if not ok then
            local err_msg = "配置验证失败:\n"
            for _, err in ipairs(errors) do
                err_msg = err_msg .. "  - " .. err.path .. ": " .. err.message .. "\n"
            end
            -- 不中断，仅警告
            if _M._on_validation_error then
                _M._on_validation_error(errors)
            end
        end
    end

    _config = config
    _loaded = true

    return _config
end

--[[
    重新加载配置
    @param options table
    @return table, string
]]
function _M.reload(options)
    return _M.load(options)
end

--------------------------------------------------------------------------------
-- 访问配置
--------------------------------------------------------------------------------

--[[
    获取配置值
    @param key string 键（支持点号路径）
    @param default any 默认值
    @return any
]]
function _M.get(key, default)
    if not _loaded then
        return default
    end
    return loader.get(_config, key, default)
end

--[[
    设置配置值
    @param key string 键（支持点号路径）
    @param value any 值
]]
function _M.set(key, value)
    loader.set(_config, key, value)
end

--[[
    获取整个配置表
    @return table
]]
function _M.all()
    return _config
end

--[[
    检查是否已加载
    @return boolean
]]
function _M.is_loaded()
    return _loaded
end

--[[
    获取配置来源
    @return string
]]
function _M.get_source()
    return _source or "none"
end

--------------------------------------------------------------------------------
-- 保存配置
--------------------------------------------------------------------------------

--[[
    保存配置到文件
    @param path string 路径（可选）
    @param options table 选项 {format = "lua"|"json", pretty = true}
    @return boolean, string
]]
function _M.save(path, options)
    path = path or (CONFIG_DIR .. "/" .. DEFAULT_CONFIG_NAME)
    options = options or {}

    -- 确保目录存在
    local ok, err = pcall(require, "xiyuan_utils.path")
    if ok then
        local path_mod = require("xiyuan_utils.path")
        local dir = path_mod.dirname(path)
        path_mod.mkdir(dir)
    end

    return loader.save(path, _config, options)
end

--------------------------------------------------------------------------------
-- 验证
--------------------------------------------------------------------------------

--[[
    验证当前配置
    @param schema table Schema（可选）
    @return boolean, table
]]
function _M.validate(schema)
    schema = schema or _schema
    if not schema then
        return true, {}
    end
    return validator.validate(_config, schema)
end

--[[
    验证单个值
    @param value any 值
    @param schema table Schema
    @return boolean, table
]]
function _M.validate_value(value, schema)
    return validator.validate(value, schema)
end

--[[
    创建验证器
    @param schema table
    @return function
]]
function _M.create_validator(schema)
    return validator.create_validator(schema)
end

--------------------------------------------------------------------------------
-- Schema 定义
--------------------------------------------------------------------------------

--[[
    设置配置 Schema
    @param schema table
]]
function _M.set_schema(schema)
    _schema = schema
end

--[[
    获取配置 Schema
    @return table
]]
function _M.get_schema()
    return _schema
end

--[[
    注册默认值
    @param defaults table
]]
function _M.set_defaults(defaults)
    _defaults = defaults
    -- 合并到当前配置
    if _loaded and next(defaults) then
        _config = loader.merge(defaults, _config)
    end
end

--[[
    获取默认值
    @param key string 键
    @return any
]]
function _M.get_default(key)
    return loader.get(_defaults, key)
end

--------------------------------------------------------------------------------
-- 事件
--------------------------------------------------------------------------------

--[[
    设置验证失败回调
    @param callback function
]]
function _M.on_validation_error(callback)
    _M._on_validation_error = callback
end

--------------------------------------------------------------------------------
-- 预设 Schema
--------------------------------------------------------------------------------

_M.SCHEMAS = {
    -- 基础配置
    base = {
        type = "object",
        properties = {
            debug = {
                type = "boolean",
                default = false,
            },
            log_level = {
                type = "string",
                enum = {"debug", "info", "warn", "error"},
                default = "info",
            },
            data_dir = {
                type = "string",
                default = "~/.xiyuan/data",
            },
            cache_dir = {
                type = "string",
                default = "~/.xiyuan/cache",
            },
        },
    },

    -- 网络配置
    network = {
        type = "object",
        properties = {
            timeout = {
                type = "integer",
                minimum = 1,
                maximum = 300,
                default = 30,
            },
            proxy = {
                type = "string",
                default = nil,
            },
            ssl_verify = {
                type = "boolean",
                default = true,
            },
            max_retries = {
                type = "integer",
                minimum = 0,
                maximum = 10,
                default = 3,
            },
        },
    },

    -- 账户配置
    account = {
        type = "object",
        properties = {
            email = {
                type = "string",
            },
            imap_host = {
                type = "string",
            },
            imap_port = {
                type = "integer",
                minimum = 1,
                maximum = 65535,
                default = 993,
            },
            smtp_host = {
                type = "string",
            },
            smtp_port = {
                type = "integer",
                minimum = 1,
                maximum = 65535,
                default = 465,
            },
            username = {
                type = "string",
            },
            password = {
                type = "string",
            },
            oauth2 = {
                type = "object",
                properties = {
                    enabled = { type = "boolean" },
                    client_id = { type = "string" },
                    client_secret = { type = "string" },
                    refresh_token = { type = "string" },
                },
            },
        },
        required = {"email", "imap_host", "smtp_host"},
    },
}

--------------------------------------------------------------------------------
-- 合并工具
--------------------------------------------------------------------------------

-- 加载合并模块
local merger = require("xiyuan_config.merger")

_M.merge = merger.merge
_M.merge_all = merger.merge_all
_M.get_nested = merger.get_nested
_M.set_nested = merger.set_nested
_M.delete_nested = merger.delete_nested
_M.rollback_manager = merger.rollback_manager

--------------------------------------------------------------------------------
-- 初始化
--------------------------------------------------------------------------------

-- 默认配置
_M.set_defaults({
    debug = false,
    log_level = "info",
    data_dir = "~/.xiyuan/data",
    cache_dir = "~/.xiyuan/cache",
})

return _M
