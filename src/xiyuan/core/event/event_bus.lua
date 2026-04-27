--[[
    Event Bus Module - Centralized Event System
    事件总线模块 - 集中式事件系统
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Provides a centralized pub/sub event system to decouple modules
    and eliminate circular dependencies.
    提供集中式发布/订阅事件系统，解耦模块并消除循环依赖。

    Usage:
    ```lua
    local event_bus = require("xiyuan.core.event")

    -- Subscribe to events
    event_bus:on("mail.received", function(data)
        print("Mail received:", data.subject)
    end)

    -- Publish events
    event_bus:emit("mail.received", {subject = "Hello"})

    -- Unsubscribe
    event_bus:off("mail.received", handler_id)
    ```

    @version 1.0.0
    @date 2025-01-27
    @see xiyuan.core.di
]]
-- ============================================================================
-- Module Definition
-- ============================================================================
local EventBus = {}
EventBus.__index = EventBus
-- ============================================================================
-- Constants
-- ============================================================================
-- Event lifecycle phases / 事件生命周期阶段 (unused - kept for documentation)
-- ============================================================================
-- Module State
-- ============================================================================
-- Event listeners storage / 事件监听器存储
local listeners = {}
-- Wildcard listeners (for pattern matching) / 通配符监听器
local wildcard_listeners = {}
-- Once listeners (auto-remove after first call) / 单次监听器
-- Note: tracking removed - values stored but never read / 跟踪已移除
-- Local once tracking table / 本地单次跟踪表
local _once_map = setmetatable({}, {__mode = "k"})
-- Event history (for debugging) / 事件历史 (调试用)
local event_history = {}
-- Maximum history size / 最大历史记录数
local MAX_HISTORY_SIZE = 1000
-- Global event bus instance / 全局事件总线实例
local _instance = nil
-- ============================================================================
-- Private Functions
-- ============================================================================
--- Create a unique listener ID / 创建唯一监听器ID
--- @return string listener_id 监听器ID
local function _generate_id()
    return string.format("listener_%s_%d",
        os.date("%Y%m%d%H%M%S"),
        math.random(100000, 999999))
end
--- Check if pattern matches event name / 检查模式是否匹配事件名
--- @param event string Event name / 事件名
--- @param pattern string Pattern / 模式
--- @return boolean matches 是否匹配
local function _matches_pattern(event, pattern)
    -- Simple wildcard support: * matches anything
    -- Convert * to Lua pattern
    local lua_pattern = pattern:gsub("%.", "%%."):gsub("%*", ".*")
    return event:match("^" .. lua_pattern .. "$") ~= nil
end
--- Add listener to storage / 添加监听器到存储
--- @param event string Event name / 事件名
--- @param callback function Callback function / 回调函数
--- @param once boolean Whether to remove after first call / 是否在首次调用后移除
--- @return string listener_id Listener ID / 监听器ID
local function _add_listener(event, callback, once)
    local listener_id = _generate_id()
    local entry = {
        id = listener_id,
        callback = callback,
        once = once or false,
        created_at = os.time(),
    }

    if once then
        _once_map[listener_id] = entry
    else
        listeners[event] = listeners[event] or {}
        table.insert(listeners[event], entry)
    end

    return listener_id
end
--- Remove listener from storage / 从存储中移除监听器
--- @param event string Event name / 事件名
--- @param listener_id string Listener ID / 监听器ID
--- @return boolean removed Whether listener was removed / 是否移除成功
local function _remove_listener(event, listener_id)
    if listeners[event] then
        for i, listener in ipairs(listeners[event]) do
            if listener.id == listener_id then
                table.remove(listeners[event], i)
                _once_map[listener_id] = nil
                return true
            end
        end
    end
    _once_map[listener_id] = nil
    return false
end
--- Record event in history / 记录事件到历史
--- @param event string Event name / 事件名
--- @param data any Event data / 事件数据
local function _record_history(event, data)
    table.insert(event_history, {
        event = event,
        data = data,
        timestamp = os.time(),
    })

    -- Trim history if too large
    while #event_history > MAX_HISTORY_SIZE do
        table.remove(event_history, 1)
    end
end
--- Notify wildcard listeners / 通知通配符监听器
--- @param event string Event name / 事件名
--- @param data any Event data / 事件数据
local function _notify_wildcards(event, data)
    for pattern, handlers in pairs(wildcard_listeners) do
        if _matches_pattern(event, pattern) then
            for _, handler in ipairs(handlers) do
                local success, err = pcall(handler.callback, event, data)
                if not success then
                    -- Log error but don't break the chain
                    io.stderr:write(string.format(
                        "[EventBus] Error in wildcard handler for '%s': %s\n",
                        pattern, tostring(err)))
                end

                if handler.once then
                    _remove_listener(pattern, handler.id)
                end
            end
        end
    end
end
-- ============================================================================
-- Public API
-- ============================================================================
--- Subscribe to an event / 订阅事件
--- @param event string Event name / 事件名
--- @param callback function Callback function / 回调函数
--- @param once boolean|nil Remove after first call / 是否在首次调用后移除
--- @return string listener_id Listener ID / 监听器ID
function EventBus.on(_, event, callback, once)
    if type(event) ~= "string" or type(callback) ~= "function" then
        error("EventBus.on requires (string, function)")
    end

    -- Support wildcard patterns like "mail.*"
    if event:find("%*") then
        wildcard_listeners[event] = wildcard_listeners[event] or {}
        local listener_id = _generate_id()
        table.insert(wildcard_listeners[event], {
            id = listener_id,
            callback = callback,
            once = once or false,
        })
        return listener_id
    end

    return _add_listener(event, callback, once)
end
--- Subscribe once (auto-removes after first call) / 订阅一次 (首次调用后自动移除)
--- @param event string Event name / 事件名
--- @param callback function Callback function / 回调函数
--- @return string listener_id Listener ID / 监听器ID
function EventBus:once(event, callback)
    return self:on(event, callback, true)
end
--- Unsubscribe from an event / 取消订阅事件
--- @param event string Event name / 事件名
--- @param listener_id string|nil Listener ID to remove / 要移除的监听器ID
--- @return boolean success Whether operation succeeded / 操作是否成功
function EventBus.off(event, listener_id)
    if type(event) ~= "string" then
        error("EventBus.off requires (string)")
    end

    if listener_id then
        -- Remove specific listener
        return _remove_listener(event, listener_id)
    else
        -- Remove all listeners for this event
        listeners[event] = nil
        wildcard_listeners[event] = nil
        return true
    end
end
--- Publish an event / 发布事件
--- @param event string Event name / 事件名
--- @param data any Event data / 事件数据
--- @return integer count Number of handlers called / 调用的处理器数量
function EventBus.emit(event, data)
    if type(event) ~= "string" then
        error("EventBus.emit requires (string)")
    end

    local count = 0

    -- Record in history
    _record_history(event, data)

    -- Notify wildcard listeners
    _notify_wildcards(event, data)

    -- Notify direct listeners
    local event_listeners = listeners[event] or {}

    -- Create copy to iterate safely (handlers might modify listeners)
    local handlers_to_call = {}
    for _, listener in ipairs(event_listeners) do
        table.insert(handlers_to_call, listener)
    end

    for _, listener in ipairs(handlers_to_call) do
        local success, err = pcall(listener.callback, data)
        count = count + 1

        if not success then
            -- Log error but don't break the chain
            io.stderr:write(string.format(
                "[EventBus] Error in handler for '%s': %s\n",
                event, tostring(err)))
        end

        -- Remove once listeners
        if listener.once then
            _remove_listener(event, listener.id)
        end
    end

    return count
end
--- Check if event has listeners / 检查事件是否有监听器
--- @param event string Event name / 事件名
--- @return boolean has_listeners 是否有监听器
function EventBus.has_listeners(event)
    local event_listeners = listeners[event] or {}
    local wildcard_count = 0

    if wildcard_listeners then
        for pattern, _ in pairs(wildcard_listeners) do
            if _matches_pattern(event, pattern) then
                wildcard_count = wildcard_count + 1
            end
        end
    end

    return #event_listeners > 0 or wildcard_count > 0
end
--- Get listener count for an event / 获取事件的监听器数量
--- @param event string Event name / 事件名
--- @return integer count 监听器数量
function EventBus.listener_count(event)
    local event_listeners = listeners[event] or {}
    return #event_listeners
end
--- Get event history / 获取事件历史
--- @param event string|nil Filter by event name / 按事件名过滤
--- @param limit integer|nil Maximum number of records / 最大记录数
--- @return table history 事件历史
function EventBus.history(event, limit)
    local history = {}
    local max = limit or 100

    for i = #event_history, 1, -1 do
        local record = event_history[i]
        if not event or record.event == event then
            table.insert(history, record)
            if #history >= max then
                break
            end
        end
    end

    return history
end
--- Clear all listeners / 清除所有监听器
--- @return void
function EventBus.clear()
    listeners = {}
    wildcard_listeners = {}
    for k in pairs(_once_map) do
        _once_map[k] = nil
    end
end
--- Get all registered events / 获取所有注册的事件
--- @return table events 事件列表
function EventBus.events()
    local events = {}
    for event, _ in pairs(listeners) do
        table.insert(events, event)
    end
    for event, _ in pairs(wildcard_listeners) do
        table.insert(events, event)
    end
    return events
end
--- Create or get singleton instance / 创建或获取单例实例
--- @return EventBus instance 事件总线实例
function EventBus.get_instance()
    if not _instance then
        _instance = setmetatable({}, EventBus)
    end
    return _instance
end
-- ============================================================================
-- Built-in Events
-- ============================================================================
--- System event names / 系统事件名称
EventBus.Events = {
    -- Lifecycle events / 生命周期事件
    APP_INIT = "app.init",
    APP_START = "app.start",
    APP_STOP = "app.stop",

    -- Logger events / 日志事件
    LOG = "log",
    LOG_DEBUG = "log.debug",
    LOG_INFO = "log.info",
    LOG_WARN = "log.warn",
    LOG_ERROR = "log.error",
    LOG_FATAL = "log.fatal",

    -- Mail events / 邮件事件
    MAIL_RECEIVED = "mail.received",
    MAIL_SENT = "mail.sent",
    MAIL_FAILED = "mail.failed",
    MAIL_DELETED = "mail.deleted",

    -- Account events / 账户事件
    ACCOUNT_ADDED = "account.added",
    ACCOUNT_REMOVED = "account.removed",
    ACCOUNT_SYNCED = "account.synced",

    -- Network events / 网络事件
    NETWORK_ONLINE = "network.online",
    NETWORK_OFFLINE = "network.offline",
    CONNECTION_ERROR = "connection.error",

    -- Config events / 配置事件
    CONFIG_CHANGED = "config.changed",
    CONFIG_LOADED = "config.loaded",
}
-- ============================================================================
-- Module Export
-- ============================================================================
return EventBus:get_instance()
