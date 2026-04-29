--[[
    XYuan Core - 核心层主入口
    提供统一的模块加载和初始化接口
]]

local _M = {
    _VERSION = "2.0.0",
    _NAME = "XiYuan Mailbox Core",
}

--------------------------------------------------------------------------------
-- 模块缓存
--------------------------------------------------------------------------------

local _modules = {}

--------------------------------------------------------------------------------
-- 加载子模块的辅助函数
--------------------------------------------------------------------------------

local function load_module(name)
    if _modules[name] then
        return _modules[name]
    end

    local ok, mod = pcall(require, "xiyuan." .. name)
    if ok then
        _modules[name] = mod
        return mod
    end

    return nil, "Failed to load module: " .. name
end

--------------------------------------------------------------------------------
-- 延迟加载模块
--------------------------------------------------------------------------------

local function lazy_loader(name)
    return function()
        return load_module(name)
    end
end

--------------------------------------------------------------------------------
-- 核心模块访问
--------------------------------------------------------------------------------

-- 配置管理
_M.config = setmetatable({}, {
    __index = function(self, key)
        local mod = load_module("_config")
        if mod then
            if key then
                return mod[key]
            end
            return mod
        end
    end,
})

-- 日志系统
_M.log = setmetatable({}, {
    __index = function(self, key)
        local mod = load_module("xiyuan_log.logger")
        if mod then
            if key then
                return mod[key]
            end
            return mod
        end
    end,
})

-- 事件总线
_M.event = setmetatable({}, {
    __index = function(self, key)
        local mod = load_module("xiyuan_event.emitter")
        if mod then
            if key then
                return mod[key]
            end
            return mod
        end
    end,
})

-- 错误处理
_M.error = setmetatable({}, {
    __index = function(self, key)
        local mod = load_module("xiyuan_error")
        if mod then
            if key then
                return mod[key]
            end
            return mod
        end
    end,
})

-- 线程管理
_M.thread = setmetatable({}, {
    __index = function(self, key)
        local mod = load_module("xiyuan_thread")
        if mod then
            if key then
                return mod[key]
            end
            return mod
        end
    end,
})

-- 工具模块
_M.utils = setmetatable({}, {
    __index = function(self, key)
        local mod = load_module("xiyuan_utils")
        if mod then
            if key then
                return mod[key]
            end
            return mod
        end
    end,
})

-- MIME 处理
_M.mime = setmetatable({}, {
    __index = function(self, key)
        local mod = load_module("xiyuan_mime")
        if mod then
            if key then
                return mod[key]
            end
            return mod
        end
    end,
})

-- 加密模块
_M.crypto = setmetatable({}, {
    __index = function(self, key)
        local mod = load_module("xiyuan_crypto")
        if mod then
            if key then
                return mod[key]
            end
            return mod
        end
    end,
})

-- 网络模块
_M.net = setmetatable({}, {
    __index = function(self, key)
        local mod = load_module("xiyuan_net")
        if mod then
            if key then
                return mod[key]
            end
            return mod
        end
    end,
})

--------------------------------------------------------------------------------
-- 初始化
--------------------------------------------------------------------------------

--[[
    初始化核心模块
    @param options table 配置选项
    @return table 核心模块
]]
function _M.init(options)
    options = options or {}

    -- 初始化日志
    local log = load_module("_log.logger")
    if log and options.log_level then
        log:set_level(options.log_level)
    end

    -- 初始化配置
    local config = load_module("_config")
    if config and options.config then
        config:load(options.config)
    end

    -- 初始化事件系统
    local event = load_module("_event.emitter")

    -- 发送初始化完成事件
    if event then
        event.emit("core:init", {options = options})
    end

    return _M
end

--[[
    获取已加载的模块
    @param name string 模块名
    @return table|nil
]]
function _M.get_module(name)
    return _modules[name]
end

--[[
    获取所有已加载的模块名
    @return table
]]
function _M.loaded_modules()
    local names = {}
    for name in pairs(_modules) do
        table.insert(names, name)
    end
    return names
end

--------------------------------------------------------------------------------
-- 版本信息
--------------------------------------------------------------------------------

_M.VERSION_FULL = _M._VERSION
_M.VERSION_NAME = "XiYuan Core"
_M.VERSION_BUILD = os.date("%Y%m%d")

--[[
    获取版本字符串
    @return string
]]
function _M.version()
    return string.format("%s v%s (build %s)", _M.VERSION_NAME, _M.VERSION_FULL, _M.VERSION_BUILD)
end

--------------------------------------------------------------------------------
-- 健康检查
--------------------------------------------------------------------------------

--[[
    执行健康检查
    @return table {ok = boolean, errors = table}
]]
function _M.health_check()
    local errors = {}

    -- 检查必要模块
    local required = {"_utils", "_config", "_log.logger", "_event.emitter"}
    for _, name in ipairs(required) do
        if not _modules[name] then
            table.insert(errors, "Module not loaded: " .. name)
        end
    end

    -- 检查关键功能
    if _modules._utils then
        local utils = _modules._utils
        if not utils.time or not utils.path then
            table.insert(errors, "Utils module incomplete")
        end
    end

    return {
        ok = #errors == 0,
        errors = errors,
    }
end

--------------------------------------------------------------------------------
-- 导出
--------------------------------------------------------------------------------

return _M
