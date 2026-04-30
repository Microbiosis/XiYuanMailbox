--[[
    XYuan Core - 事件总线
    发布订阅模式实现
]]

local _M = {
    _VERSION = "2.0.0",
}

-- 创建新实例
function _M.new()
    local instance = {
        _listeners = {},
        _hooks = {},
        _once_cache = {},
        _event_queue = {},
        _processing = false,
    }
    return setmetatable(instance, { __index = _M })
end

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

_M.EVENT_STATUS = {
    SUCCESS = "success",
    SKIPPED = "skipped",
    STOPPED = "stopped",
    ERROR = "error",
}

--------------------------------------------------------------------------------
-- 内部状态
--------------------------------------------------------------------------------

local _listeners = {}      -- 事件监听器
local _hooks = {}          -- 钩子函数
local _once_cache = {}      -- once 缓存
local _event_queue = {}     -- 异步事件队列
local _processing = false   -- 是否正在处理

--------------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------------

local type = type
local pairs = pairs
local ipairs = ipairs
local pcall = pcall
local tostring = tostring

--------------------------------------------------------------------------------
-- Listener 类
--------------------------------------------------------------------------------

local Listener = {}
Listener.__index = Listener

function Listener.new(callback, options)
    options = options or {}
    local self = setmetatable({
        callback = callback,
        once = options.once or false,
        async = options.async or false,
        priority = options.priority or 0,
        filter = options.filter,
        context = options.context,
        id = nil,  -- 会被 emitter 赋值
    }, Listener)
    return self
end

function Listener:execute(args, status)
    if self.filter and type(self.filter) == "function" then
        local ok, result = pcall(self.filter, args)
        if not ok or result == false then
            return _M.EVENT_STATUS.SKIPPED
        end
    end

    local ok, result = pcall(self.callback, args)
    if not ok then
        return _M.EVENT_STATUS.ERROR, result
    end

    return _M.EVENT_STATUS.SUCCESS, result
end

--------------------------------------------------------------------------------
-- Emitter 类
--------------------------------------------------------------------------------

local Emitter = {}
Emitter.__index = Emitter

function Emitter.new()
    local self = setmetatable({
        _listeners = {},
        _next_id = 1,
    }, Emitter)
    return self
end

--[[
    注册事件监听
    @param event string 事件名
    @param callback function 回调函数
    @param options table 选项
    @return number listener_id
]]
function Emitter:on(event, callback, options)
    options = options or {}
    if not self._listeners[event] then
        self._listeners[event] = {}
    end

    local listener = Listener.new(Listener, callback, options)
    listener.id = self._next_id
    self._next_id = self._next_id + 1

    table.insert(self._listeners[event], listener)

    -- 按优先级排序
    table.sort(self._listeners[event], function(a, b)
        return a.priority > b.priority
    end)

    return listener.id
end

--[[
    注册一次性监听
    @param event string 事件名
    @param callback function 回调函数
    @param options table 选项
    @return number listener_id
]]
function Emitter:once(event, callback, options)
    options = options or {}
    options.once = true
    return self:on(event, callback, options)
end

--[[
    注册异步监听
    @param event string 事件名
    @param callback function 回调函数
    @param options table 选项
    @return number listener_id
]]
function Emitter:async(event, callback, options)
    options = options or {}
    options.async = true
    return self:on(event, callback, options)
end

--[[
    移除监听器
    @param event string 事件名
    @param listener_id number 监听器 ID
    @return boolean 是否成功
]]
function Emitter:off(event, listener_id)
    if not self._listeners[event] then
        return false
    end

    for i, listener in ipairs(self._listeners[event]) do
        if listener.id == listener_id then
            table.remove(self._listeners[event], i)
            return true
        end
    end

    return false
end

--[[
    移除所有监听器
    @param event string 事件名（可选）
]]
function Emitter:off_all(event)
    if event then
        self._listeners[event] = nil
    else
        self._listeners = {}
    end
end

--[[
    触发事件
    @param event string 事件名
    @param args any 事件参数
    @return table 结果信息
]]
function Emitter:emit(event, args)
    local results = {
        event = event,
        args = args,
        status = _M.EVENT_STATUS.SUCCESS,
        listeners = 0,
        stopped = false,
    }

    local listeners = self._listeners[event]
    if not listeners or #listeners == 0 then
        return results
    end

    results.listeners = #listeners

    local to_remove = {}

    for i, listener in ipairs(listeners) do
        -- 检查是否已停止传播
        if results.stopped then
            break
        end

        -- 执行监听器
        local status, result = listener:execute(args, results)

        if status == _M.EVENT_STATUS.ERROR then
            results.status = _M.EVENT_STATUS.ERROR
            results.error = result
        elseif status == _M.EVENT_STATUS.STOPPED then
            results.stopped = true
            results.status = _M.EVENT_STATUS.STOPPED
        elseif status == _M.EVENT_STATUS.SKIPPED then
            -- 跳过，不计入
            results.listeners = results.listeners - 1
        end

        -- 标记为一次性
        if listener.once then
            table.insert(to_remove, i)
        end
    end

    -- 移除一次性监听器
    for i = #to_remove, 1, -1 do
        table.remove(listeners, to_remove[i])
    end

    return results
end

--[[
    异步触发事件
    @param event string 事件名
    @param args any 事件参数
]]
function Emitter:emit_async(event, args)
    -- 添加到队列
    table.insert(_event_queue, {
        emitter = self,
        event = event,
        args = args,
    })

    -- 如果没有正在处理，启动处理
    if not _processing then
        _M.process_queue()
    end
end

--[[
    等待事件（仅支持同步）
    @param event string 事件名
    @param timeout number 超时（秒）
    @return any, any (结果, 错误)
]]
function Emitter:wait(event, timeout)
    local result
    local done = false
    local err

    local id = self:on(event, function(args)
        result = args
        done = true
    end)

    -- 简单轮询等待
    local start = os.time()
    while not done do
        if timeout and (os.time() - start) >= timeout then
            err = "timeout"
            break
        end
        -- 简短睡眠
        for i = 1, 100 do end
    end

    self:off(event, id)
    return result, err
end

--[[
    获取监听器数量
    @param event string 事件名
    @return number
]]
function Emitter:listener_count(event)
    if not self._listeners[event] then
        return 0
    end
    return #self._listeners[event]
end

--[[
    检查是否有监听器
    @param event string 事件名
    @return boolean
]]
function Emitter:has_listener(event)
    return self:listener_count(event) > 0
end

--[[
    获取所有事件名
    @return table
]]
function Emitter:event_names()
    local names = {}
    for name in pairs(self._listeners) do
        table.insert(names, name)
    end
    return names
end

--------------------------------------------------------------------------------
-- 全局事件总线
--------------------------------------------------------------------------------

local _global_emitter = Emitter.new()

--[[
    全局 on
]]
function _M.on(event, callback, options)
    return _global_emitter:on(event, callback, options)
end

--[[
    全局 once
]]
function _M.once(event, callback, options)
    return _global_emitter:once(event, callback, options)
end

--[[
    全局 async
]]
function _M.async(event, callback, options)
    return _global_emitter:async(event, callback, options)
end

--[[
    全局 off
]]
function _M.off(event, listener_id)
    return _global_emitter:off(event, listener_id)
end

--[[
    全局 off_all
]]
function _M.off_all(event)
    _global_emitter:off_all(event)
end

--[[
    全局 emit
]]
function _M.emit(event, args)
    return _global_emitter:emit(event, args)
end

--[[
    全局 emit_async
]]
function _M.emit_async(event, args)
    return _global_emitter:emit_async(event, args)
end

--[[
    创建新的事件总线
    @return Emitter
]]
function _M.create()
    return Emitter.new()
end

--[[
    创建代理对象（用于模块隔离）
    @param name string 模块名
    @return table
]]
function _M.namespace(name)
    return setmetatable({}, {
        __index = function(self, event)
            return function(callback, options)
                return _global_emitter:on(name .. ":" .. event, callback, options)
            end
        end,
        __newindex = function() end,
    })
end

--------------------------------------------------------------------------------
-- 异步队列处理
--------------------------------------------------------------------------------

--[[
    处理事件队列
]]
function _M.process_queue()
    _processing = true

    while #_event_queue > 0 do
        local item = table.remove(_event_queue, 1)
        item.emitter:emit(item.event, item.args)
    end

    _processing = false
end

--[[
    清空事件队列
]]
function _M.clear_queue()
    _event_queue = {}
end

--------------------------------------------------------------------------------
-- Hook 系统
--------------------------------------------------------------------------------

--[[
    注册钩子（在事件触发前/后执行）
    @param name string 钩子名
    @param callback function
    @return number hook_id
]]
function _M.hook(name, callback)
    if not _hooks[name] then
        _hooks[name] = {}
    end
    local id = #_hooks[name] + 1
    table.insert(_hooks[name], callback)
    return id
end

--[[
    执行钩子
    @param name string 钩子名
    @param args any 参数
    @return any 钩子结果
]]
function _M.do_hook(name, args)
    if not _hooks[name] then
        return args
    end

    local result = args
    for _, callback in ipairs(_hooks[name]) do
        local ok, new_result = pcall(callback, result)
        if ok then
            result = new_result
        end
    end

    return result
end

--[[
    移除钩子
    @param name string 钩子名
    @param hook_id number 钩子 ID
]]
function _M.unhook(name, hook_id)
    if not _hooks[name] then
        return
    end
    table.remove(_hooks[name], hook_id)
end

--------------------------------------------------------------------------------
-- 事件名称常量
--------------------------------------------------------------------------------

_M.EVENTS = {
    -- 生命周期
    INIT = "init",
    START = "start",
    STOP = "stop",
    READY = "ready",

    -- 配置
    CONFIG_LOADED = "config:loaded",
    CONFIG_CHANGED = "config:changed",

    -- 账户
    ACCOUNT_ADDED = "account:added",
    ACCOUNT_REMOVED = "account:removed",
    ACCOUNT_SYNC_START = "account:sync:start",
    ACCOUNT_SYNC_DONE = "account:sync:done",
    ACCOUNT_SYNC_ERROR = "account:sync:error",

    -- 邮件
    MAIL_RECEIVED = "mail:received",
    MAIL_SENT = "mail:sent",
    MAIL_DELETED = "mail:deleted",
    MAIL_MOVED = "mail:moved",
    MAIL_FLAG_CHANGED = "mail:flag:changed",

    -- 网络
    NETWORK_CONNECTED = "network:connected",
    NETWORK_DISCONNECTED = "network:disconnected",
    NETWORK_ERROR = "network:error",

    -- UI
    UI_READY = "ui:ready",
    UI_REFRESH = "ui:refresh",
    UI_VIEW_CHANGED = "ui:view:changed",

    -- 错误
    ERROR = "error",
    UNCAUGHT_ERROR = "error:uncaught",
}

return _M
