--[[
    XiYuan Mail - Main Entry Module
    汐源Lua邮箱 - 主入口模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    This module is the entry point of the entire mail library,
    responsible for loading and initializing various submodules.
    本模块是整个邮件库的入口点，负责加载和初始化各个子模块。
]]
local _M = {}
local _VERSION = "v1.0.0"
local _config = nil
-- ============================================================================
-- Lua Version Check / Lua 版本检测
-- ============================================================================
-- 在初始化前检测Lua版本 / Check Lua version before initialization
local function check_lua_version()
    -- 使用全局 _VERSION（Lua 版本），不是模块 _VERSION
    local ver = rawget(_G, "_VERSION") or "Lua 5.5"
    local major, minor = ver:match("Lua (%d+)%.(%d+)")
    major = tonumber(major) or 5
    minor = tonumber(minor) or 5

    -- 检测是否为LuaJIT / Detect LuaJIT
    local is_luajit = false
    if jit then
        is_luajit = true
        minor = 1  -- LuaJIT 2.x 基于 Lua 5.1
    end

    local is_lua55_plus = (major > 5) or (major == 5 and minor >= 5) or is_luajit

    if not is_lua55_plus then
        -- Lua 5.4 兼容模式：降级警告但不阻止运行
        -- 提供 table.create 和 coroutine.isyieldable 的 polyfill
        if not table.create then
            table.create = function(narr, nrec)
                local t = {}
                if narr and narr > 0 then
                    for i = 1, narr do t[i] = 0 end
                end
                if nrec and nrec > 0 then
                    for i = 1, nrec do t["_" .. i] = nil end
                end
                return t
            end
        end
        if not coroutine.isyieldable then
            coroutine.isyieldable = function() return false end
        end
    end

    return {
        major = major,
        minor = minor,
        version = ver,
        is_luajit = is_luajit,
        is_lua55_plus = is_lua55_plus
    }
end
-- 导出版本信息供其他模块使用 / Export version info for other modules
_M.LUA_VERSION = check_lua_version()
-- ============================================================================
-- Path and Separator Detection / 路径分隔符检测
-- ============================================================================
local sep = package.config:sub(1, 1)
--[[
    获取脚本所在目录
]]
local function get_script_path()
    local info = debug.getinfo(2, "S")
    local path = info.source:match("@(.*)")
    path = path:gsub("[^" .. sep .. "]+$", "")
    return path
end
--[[
    加载子模块
    @param module_name string 模块名称
    @return table 模块内容
]]
local function load_module(module_name)
    local success, module = pcall(require, "xiyuan." .. module_name)
    if not success then
        -- 尝试从相对路径加载
        local script_path = get_script_path()
        package.path = package.path .. ";" .. script_path .. "?.lua;" .. script_path .. "?/init.lua"
        local ok, result = pcall(require, module_name)
        if ok then
            module = result
        else
            module = nil
        end
    end
    return module
end
--[[
    初始化邮件库
    @param config table 配置表
    @return boolean 是否成功
]]
function _M.init(config)
    _config = config or {}

    -- 加载配置模块并初始化
    local config_module = load_module("core.config")
    if config_module and type(config_module.init) == "function" then
        config_module.init(_config)
    end

    -- 加载核心模块（直接获取子模块）
    _M.imap = load_module("lib.net.imap")
    _M.smtp = load_module("lib.net.smtp")
    _M.pop3 = load_module("core.pop3")
    _M.net = load_module("lib.net")
    _M.ssl = load_module("lib.security.ssl")

    -- 加载工具模块
    _M.logger = load_module("core.logger")
    _M.utils = load_module("lib.utils.platform")

    -- 初始化日志
    if _M.logger and type(_M.logger.init) == "function" then
        _M.logger.init(_config.log_level or "INFO")
    end

    return true
end
--[[
    获取版本信息
    @return string 版本号
]]
function _M.version()
    return _VERSION
end
--[[
    获取Lua版本信息
    Get Lua version information

    @return table Lua版本信息表
        - major: 主版本号
        - minor: 次版本号
        - version: 完整版本字符串
        - is_luajit: 是否为LuaJIT
        - is_lua55_plus: 是否满足5.5+
]]
function _M.get_lua_version()
    return _M.LUA_VERSION
end
--[[
    获取当前配置
    @return table 配置表
]]
function _M.get_config()
    return _config
end
--[[
    关闭连接
]]
function _M.close()
    if _M.imap then
        _M.imap.disconnect()
    end
    if _M.pop3 then
        _M.pop3.disconnect()
    end
end
-- 模块版本信息
_M._VERSION = _VERSION
_M._AUTHOR = "明微"
_M._DESCRIPTION = "汐源Lua邮箱 - 纯Lua实现的跨平台邮件客户端库"
return _M
