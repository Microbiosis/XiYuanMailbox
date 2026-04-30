--[[
    Configuration Management Module
    配置管理模块
    Lua 5.5 Modern Implementation

    Responsible for loading and managing application configuration
    负责加载和管理应用程序配置

    Security: Sensitive values (passwords, tokens) are loaded from
    environment variables or secrets file, never hardcoded.
    安全：敏感值（密码、令牌）从环境变量或密钥文件加载，永不硬编码。

    模块拆分说明:
    - config_core.lua: 核心配置管理
    - config_path.lua: 路径解析
    - config_security.lua: 安全函数
]]
local _M = {}
-- ============================================================================
-- 子模块引用 (Submodule References)
-- ============================================================================
local core = require("xiyuan.core.config.config_core")
local path = require("xiyuan.core.config.config_path")
local security = require("xiyuan.core.config.config_security")
-- ============================================================================
-- Re-export default config / 重新导出默认配置
-- ============================================================================
_M.default_config = core.default_config
-- ============================================================================
-- Core Config API (Re-exported from core module)
-- ============================================================================
function _M.init(config)
    core.init(config)
end
function _M.get(key)
    return core.get(key)
end
function _M.set(key, value)
    core.set(key, value)
end
function _M.get_all()
    return core.get_all()
end
function _M.reset()
    core.reset()
end
function _M.get_default()
    return core.get_default()
end
-- ============================================================================
-- Path Resolution Functions / 路径解析函数
-- ============================================================================
function _M.resolve_path(p, ptype)
    return path.resolve(p, ptype)
end
-- ============================================================================
-- Security Functions / 安全函数
-- ============================================================================
function _M.validate_filepath(filepath)
    return security.validate_filepath(filepath)
end
function _M.create_sandbox_env(env)
    return security.create_sandbox_env(env)
end
--[[
    从文件加载配置
    Load configuration from file with security protections

    @param filepath string 配置文件路径
    @return boolean 是否成功
    @return error_code 错误码（失败时）
]]
function _M.load_file(filepath)
    local ok, err = security.load_file(filepath)
    if not ok then
        return false, err
    end

    local common = require("xiyuan.lib.utils.common")
    local loader = common.safe_loadfile(filepath)
    if not loader then
        return false, "配置文件加载失败"
    end

    local sandbox = security.create_sandbox_env()
    local env = setmetatable(sandbox, { __index = _ENV })
    local loader_with_env = loadfile(filepath, nil, env)
    if not loader_with_env then
        return false, "配置文件加载失败"
    end

    local success, config_or_err = pcall(loader_with_env)
    if not success then
        return false, config_or_err
    end

    local config = config_or_err
    if config and type(config) == "table" then
        core.init(config)
        return true
    end

    return false, "配置格式错误"
end
--[[
    保存配置到文件
    @param filepath string 配置文件路径
    @return boolean 是否成功
]]
function _M.save_file(filepath)
    local content = "return " .. _M.dump_config()
    local file, err = io.open(filepath, "w")
    if not file then
        return false, err
    end

    file:write(content)
    file:close()
    return true
end
--[[
    导出配置为字符串
    @return string 配置字符串
]]
function _M.dump_config()
    local config = core.get_all()
    local lines = {"{"}
    for k, v in pairs(config) do
        if type(v) == "string" then
            table.insert(lines, string.format('    %s = "%s",', k, v))
        elseif type(v) == "number" then
            table.insert(lines, string.format('    %s = %s,', k, tostring(v)))
        elseif type(v) == "boolean" then
            table.insert(lines, string.format('    %s = %s,', k, tostring(v)))
        elseif type(v) == "nil" then
            table.insert(lines, string.format('    %s = nil,', k))
        end
    end
    table.insert(lines, "}")
    return table.concat(lines, "\n")
end
-- ============================================================================
-- 子模块导出 (Submodule Exports)
-- 允许直接访问子模块功能
-- ============================================================================
_M.core = core
_M.path = path
_M.security = security
return _M
