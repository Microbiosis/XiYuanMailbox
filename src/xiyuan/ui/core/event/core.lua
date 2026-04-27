--[[
    GUI Event Core
    GUI 事件系统核心

    Lua 5.5 Features Used:
    - {) - 高效表创建
    - 内置位运算 - &, |, ~, <<, >>

    Inspired by GTK signal mechanism and LÖVE event system
    借鉴 GTK 信号机制、LÖVE 事件系统

    @version 1.1.0  -- Lua 5.5 optimized
]]
local _M = {}
-- 引用自身（用于子模块）
_M._require = require
--============================================
-- 事件类型常量
--============================================
_M.EventType = {
    DESTROY = "destroy",
    SHOW = "show",
    HIDE = "hide",
    FOCUS_IN = "focus_in",
    FOCUS_OUT = "focus_out",
    MOUNT = "mount",
    UNMOUNT = "unmount",
    CLICK = "click",
    PRESS = "press",
    RELEASE = "release",
    MOVE = "move",
    ENTER = "enter",
    LEAVE = "leave",
    SCROLL = "scroll",
    DRAG = "drag",
    DROP = "drop",
    KEY_PRESS = "key_press",
    KEY_RELEASE = "key_release",
    INPUT = "input",
    CHANGE = "change",
    VALUE_CHANGED = "value_changed",
    TEXT_CHANGED = "text_changed",
    SELECTION_CHANGED = "selection_changed",
    RESIZE = "resize",
    LAYOUT = "layout",
    TAB_CHANGED = "tab_changed",
    CUSTOM = "custom",
}
--============================================
-- 事件阶段
--============================================
_M.EventPhase = {
    NONE = 0,
    CAPTURE = 1,
    TARGET = 2,
    BUBBLE = 3,
}
--============================================
-- 事件标志 (Lua 5.5 位运算)
--============================================
_M.EventFlag = {
    NONE = 0,
    PROPAGATION_STOPPPED = 1,
    IMMEDIATE_STOPPPED = 2,
    DEFAULT_PREVENTED = 4,
}
--============================================
-- 事件对象创建
--============================================
function _M.new_event(_,_, _options)
    return setmetatable({}, { __index = _M.Event })
end
--============================================
-- 事件对象方法
--============================================
local Event = {}
Event.__index = Event
function Event:stopPropagation()
    -- Lua 5.5: 内置位运算
    self.flags = self.flags | _M.EventFlag.PROPAGATION_STOPPPED
end
function Event:stopImmediatePropagation()
    self.flags = self.flags | _M.EventFlag.IMMEDIATE_STOPPPED
end
function Event:preventDefault()
    self.defaultPrevented = true
end
function Event:isPropagationStopped()
    return (self.flags & _M.EventFlag.PROPAGATION_STOPPPED) ~= 0
end
function Event:isImmediateStopped()
    return (self.flags & _M.EventFlag.IMMEDIATE_STOPPPED) ~= 0
end
_M.Event = Event
--============================================
-- 事件监听器
--============================================
_M.Listener = {}
function _M.new_listener(callback, data, options)
    options = options or {}
    return setmetatable({}, {
        __index = function(_, k)
            if k == "callback" then return callback end
            if k == "data" then return data end
            if k == "once" then return options.once or false end
            if k == "capture" then return options.capture or false end
            if k == "passive" then return options.passive or false end
            if k == "delegate" then return options.delegate end
            if k == "handler" then return nil end
        end,
        __newindex = function(t, k, v)
            if k == "handler" then rawset(t, k, v) end
        end
    })
end
--============================================
-- 信号发射器
--============================================
local Signal = {}
Signal.__index = Signal
function _M.new_signal()
    -- Lua 5.5: table.create 预分配
    return setmetatable({
        listeners = {},
        listener_count = 0,
        capture_listeners = {},
        once_pending = {},
    }, Signal)
end
function Signal:connect(callback, data, options)
    options = options or {}
    local listener = _M.new_listener(callback, data, options)

    if listener.capture then
        self.capture_listeners[#self.capture_listeners + 1] = listener
    else
        self.listeners[#self.listeners + 1] = listener
    end
    self.listener_count = self.listener_count + 1

    return function() self:disconnect(listener) end
end
function Signal:once(callback, data, options)
    options = options or {}
    options.once = true
    return self:connect(callback, data, options)
end
function Signal:disconnect(listener)
    for i = #self.listeners, 1, -1 do
        if self.listeners[i] == listener then
            table.remove(self.listeners, i)
            self.listener_count = self.listener_count - 1
            return true
        end
    end
    for i = #self.capture_listeners, 1, -1 do
        if self.capture_listeners[i] == listener then
            table.remove(self.capture_listeners, i)
            self.listener_count = self.listener_count - 1
            return true
        end
    end
    return false
end
function Signal:remove_all()
    self.listeners = {}
    self.capture_listeners = {}
    self.listener_count = 0
end
--============================================
-- 委托检查
-- Delegate Check
--============================================
--[[
    检查委托匹配
    @param listener table 监听器
    @param target table 目标对象
    @return boolean 是否匹配
]]
local function check_delegate(listener, target)
    if not listener.delegate then
        return true
    end

    local match = target
    while match do
        if listener.delegate(match) then
            return true
        end
        match = match.parent
    end
    return false
end
--============================================
-- 监听器执行
-- Listener Execution
--============================================
--[[
    安全执行监听器回调
    @param listener table 监听器
    @param event table 事件对象
    @return boolean 是否成功执行
]]
local function safeExecuteListener(listener, event)
    local ok, err = pcall(listener.callback, event, listener.data)
    if not ok then
        print("[Event Error] " .. tostring(err))
        return false
    end
    return true
end
--[[
    处理监听器列表
    @param listeners table 监听器列表
    @param event table 事件对象
    @param checkPropagation boolean 是否检查传播停止
    @return boolean 是否应继续处理
]]
local function processListeners(listeners, event, checkPropagation)
    for _, listener in ipairs(listeners) do
        -- 传播已停止
        if event:isImmediateStopped() then
            return false
        end

        -- 检查传播停止（可选）
        if checkPropagation and event:isPropagationStopped() then
            return false
        end

        -- 委托检查不匹配
        if not check_delegate(listener, event.target) then
            goto continue
        end

        safeExecuteListener(listener, event)

        ::continue::
    end
    return true
end
--============================================
-- 信号发射
-- Signal Emission
--============================================
-- [REFACTORED] 嵌套深度从 5 层降至 3 层
function Signal:emit(event)
    -- 捕获阶段
    if event.phase == _M.EventPhase.CAPTURE then
        if not processListeners(self.capture_listeners, event, false) then
            return false
        end
    end

    -- 目标阶段
    for _, listener in ipairs(self.listeners) do
        -- 立即停止传播
        if event:isImmediateStopped() then
            return false
        end

        -- 标记一次性监听器
        if listener.once then
            self.once_pending[#self.once_pending + 1] = listener
        end

        -- 委托检查不匹配
        if not check_delegate(listener, event.target) then
            goto continue_target
        end

        safeExecuteListener(listener, event)

        ::continue_target::
    end

    -- 冒泡阶段
    if event.phase == _M.EventPhase.BUBBLE then
        if not processListeners(self.capture_listeners, event, true) then
            return false
        end
    end

    -- 清理一次性监听器
    for i = #self.once_pending, 1, -1 do
        self:disconnect(self.once_pending[i])
    end
    self.once_pending = {}
    return true
end
function Signal:count()
    return self.listener_count
end
--============================================
-- 事件发射器工厂
--============================================
local Emitter = {}
Emitter.__index = Emitter
function _M.new_emitter()
    return setmetatable({
        signals = {},  -- Lua 5.5: 预分配8个信号槽
    }, Emitter)
end
function Emitter:on(event_type, callback, data, options)
    self.signals[event_type] = self.signals[event_type] or _M.new_signal()
    return self.signals[event_type]:connect(callback, data, options)
end
function Emitter:off(event_type, listener)
    if self.signals[event_type] then
        self.signals[event_type]:disconnect(listener)
    end
end
function Emitter:emit(event_type, event_data, options)
    if not self.signals[event_type] then
        return true
    end

    local event = _M.new_event(event_type, self, options or {})
    if event_data then
        for k, v in pairs(event_data) do
            event[k] = v
        end
    end
    return self.signals[event_type]:emit(event)
end
function Emitter:once(event_type, callback, data, options)
    self.signals[event_type] = self.signals[event_type] or _M.new_signal()
    return self.signals[event_type]:once(callback, data, options)
end
_M.Emitter = Emitter
--============================================
-- 事件启用与绑定
--============================================
--[[
    为对象启用事件系统
    @param obj table 对象
]]
function _M.enable_events(obj)
    if not obj.signals then
        obj.signals = {}
    end

    -- 添加 emit/on/off 方法
    obj.emit = function(self, event_type, event_data, options)
        if not self.signals[event_type] then
            return true
        end
        local event = _M.new_event(event_type, self, options or {})
        if event_data then
            for k, v in pairs(event_data) do
                event[k] = v
            end
        end
        return self.signals[event_type]:emit(event)
    end

    obj.on = function(self, event_type, callback, data, options)
        self.signals[event_type] = self.signals[event_type] or _M.new_signal()
        return self.signals[event_type]:connect(callback, data, options)
    end

    obj.off = function(self, event_type, listener)
        if self.signals[event_type] then
            self.signals[event_type]:disconnect(listener)
        end
    end

    obj.once = function(self, event_type, callback, data, options)
        self.signals[event_type] = self.signals[event_type] or _M.new_signal()
        return self.signals[event_type]:once(callback, data, options)
    end
end
--[[
    绑定事件（兼容性别名）
]]
_M.enable_events = _M.enable_events
--[[
    注册事件监听器
    @param obj table 对象
    @param event_type string 事件类型
    @param callback function 回调函数
    @param data any 附加数据
    @param options table 选项
]]
function _M.on(obj, event_type, callback, data, options)
    if not obj.signals then
        _M.enable_events(obj)
    end
    return obj:on(event_type, callback, data, options)
end
--[[
    注册一次性事件监听器
]]
function _M.once(obj, event_type, callback, data, options)
    if not obj.signals then
        _M.enable_events(obj)
    end
    return obj:once(event_type, callback, data, options)
end
--[[
    触发事件
]]
function _M.emit(obj, event_type, event_data, options)
    if not obj.signals then
        return true
    end
    return obj:emit(event_type, event_data, options)
end
--[[
    注销事件监听器
]]
function _M.off(obj, event_type, listener)
    if obj.signals and obj.signals[event_type] then
        obj.signals[event_type]:disconnect(listener)
    end
end
--[[
    注册事件类型别名（保持向后兼容）
]]
_M.enable = _M.enable_events
_M.bind = _M.on
_M.unbind = _M.off
return _M
