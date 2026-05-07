--[[
core/index.lua - XiYuan Mailbox 核心模块索引

汐源邮箱 - 潮汐之源，连接无限

所有核心模块的统一导出点。
]]

------------------------------------------------------------------------------
-- 模块索引
------------------------------------------------------------------------------

--- 核心模块表
-- @table xiyan.core
local M = {
    -- 基础模块
    Config = nil,        -- XiYuanConfig (延迟加载)
    Log = nil,           -- XiYuanLog (延迟加载)
    Event = nil,         -- XiYuanEventBus (延迟加载)
    Error = nil,         -- XiYuanError (延迟加载)
    Utils = nil,         -- XiYuanUtils (延迟加载)
    Strings = nil,       -- XiYuanStrings (延迟加载)
    Paths = nil,         -- XiYuanPaths (延迟加载)
    GC = nil,            -- XiYuanGC (延迟加载, Lua 5.5 增量 GC)
}

--- 加载模块
-- @local
-- @tparam string name 模块名
-- @treturn table 模块
local function load_module(name)
    local ok, module = pcall(require, "xiyan.core." .. name)
    if ok then
        return module
    else
        return nil
    end
end

--- 获取配置模块
-- @function get_config
-- @treturn XiYuanConfig 配置模块
function M.get_config()
    if not M.Config then
        M.Config = load_module("XiYuanConfig")
    end
    return M.Config
end

--- 获取日志模块
-- @function get_log
-- @treturn XiYuanLog 日志模块
function M.get_log()
    if not M.Log then
        M.Log = load_module("XiYuanLog")
    end
    return M.Log
end

--- 获取事件模块
-- @function get_event
-- @treturn XiYuanEvent 事件模块
function M.get_event()
    if not M.Event then
        M.Event = load_module("XiYuanEventBus")
    end
    return M.Event
end

--- 获取错误模块
-- @function get_error
-- @treturn XiYuanError 错误模块
function M.get_error()
    if not M.Error then
        M.Error = load_module("XiYuanError")
    end
    return M.Error
end

--- 获取工具模块
-- @function get_utils
-- @treturn XiYuanUtils 工具模块
function M.get_utils()
    if not M.Utils then
        M.Utils = load_module("XiYuanUtils")
    end
    return M.Utils
end

--- 获取字符串模块
-- @function get_strings
-- @treturn XiYuanStrings 字符串模块
function M.get_strings()
    if not M.Strings then
        M.Strings = load_module("XiYuanStrings")
    end
    return M.Strings
end

--- 获取路径模块
-- @function get_paths
-- @treturn XiYuanPaths 路径模块
function M.get_paths()
    if not M.Paths then
        M.Paths = load_module("XiYuanPaths")
    end
    return M.Paths
end

------------------------------------------------------------------------------
-- 便捷访问
------------------------------------------------------------------------------

--- XiYuanConfig
setmetatable(M, {
    __index = function(self, key)
        if key == "Config" then
            self.Config = load_module("XiYuanConfig")
            return self.Config
        elseif key == "Log" then
            self.Log = load_module("XiYuanLog")
            return self.Log
        elseif key == "Event" then
            self.Event = load_module("XiYuanEventBus")
            return self.Event
        elseif key == "Error" then
            self.Error = load_module("XiYuanError")
            return self.Error
        elseif key == "Utils" then
            self.Utils = load_module("XiYuanUtils")
            return self.Utils
        elseif key == "Strings" then
            self.Strings = load_module("XiYuanStrings")
            return self.Strings
        elseif key == "Paths" then
            self.Paths = load_module("XiYuanPaths")
            return self.Paths
        elseif key == "GC" then
            self.GC = load_module("XiYuanGC")
            return self.GC
        end
    end,
})

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 列出所有已注册模块名
-- @function list_modules
-- @treturn table 模块名数组
function M.list_modules()
    local modules = {}
    for k in pairs(M) do
        if type(M[k]) == "table" then
            modules[#modules + 1] = k
        end
    end
    return modules
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return M
