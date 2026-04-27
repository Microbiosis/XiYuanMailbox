--[[
    GUI Event System
    GUI 事件系统主入口

    整合所有事件子模块，提供统一的事件系统接口

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - utf8 库 - Unicode 支持

    Inspired by GTK signal mechanism and LÖVE event system
    借鉴 GTK 信号机制、LÖVE 事件系统
    New features: Event bubbling/capturing, delegation, one-time listeners
    新增：事件冒泡和捕获、事件委托、一次性监听器

    Touch and Gesture Support Added
    新增：触摸和手势支持
    @version 1.1.0  -- Lua 5.5 optimized
]]
-- 加载子模块
local EventCore = require("xiyuan.ui.core.event.core")
local GestureCore = require("xiyuan.ui.core.event.gestures")
local MouseSim = require("xiyuan.ui.core.event.mouse_sim")
-- 创建主模块表
local _M = {}
--============================================
-- 从核心模块导出事件类型和常量
--============================================
-- 事件类型
_M.EventType = EventCore.EventType
_M.EventPhase = EventCore.EventPhase
_M.EventFlag = EventCore.EventFlag
-- 事件对象
_M.Event = EventCore.Event
-- 事件发射器
_M.Emitter = EventCore.Emitter
-- 事件工厂
_M.new_event = EventCore.new_event
_M.new_emitter = EventCore.new_emitter
_M.new_signal = EventCore.new_signal
_M.new_listener = EventCore.new_listener
-- 事件启用函数
_M.enable_events = EventCore.enable_events
_M.enable = EventCore.enable
_M.bind = EventCore.bind
_M.on = EventCore.on
_M.once = EventCore.once
_M.emit = EventCore.emit
_M.off = EventCore.off
_M.unbind = EventCore.unbind
--============================================
-- 从手势模块导出
--============================================
_M.GestureType = GestureCore.GestureType
_M.TouchState = GestureCore.TouchState
_M.GestureConfig = GestureCore.GestureConfig
-- 手势识别器
_M.GestureRecognizer = GestureCore.GestureRecognizer
_M.TapGestureRecognizer = GestureCore.TapGestureRecognizer
_M.LongPressGestureRecognizer = GestureCore.LongPressGestureRecognizer
_M.SwipeGestureRecognizer = GestureCore.SwipeGestureRecognizer
_M.PinchGestureRecognizer = GestureCore.PinchGestureRecognizer
_M.RotateGestureRecognizer = GestureCore.RotateGestureRecognizer
-- 手势识别器工厂
_M.newGestureRecognizer = GestureCore.newGestureRecognizer
_M.newTapGestureRecognizer = GestureCore.newTapGestureRecognizer
_M.newLongPressGestureRecognizer = GestureCore.newLongPressGestureRecognizer
_M.newSwipeGestureRecognizer = GestureCore.newSwipeGestureRecognizer
_M.newPinchGestureRecognizer = GestureCore.newPinchGestureRecognizer
_M.newRotateGestureRecognizer = GestureCore.newRotateGestureRecognizer
-- 触摸点管理
_M.getActiveTouches = GestureCore.getActiveTouches
_M.getTouchCount = GestureCore.getTouchCount
-- 触摸事件创建
_M.newTouchEvent = function(eventType, touch, options)
    options = options or {}
    local event = EventCore.new_event(eventType, options.source or nil, options)
    event.touchId = touch.id
    event.x = touch.x
    event.y = touch.y
    event.startX = touch.startX
    event.startY = touch.startY
    event.prevX = touch.prevX
    event.prevY = touch.prevY
    event.deltaX = touch.x - touch.prevX
    event.deltaY = touch.y - touch.prevY
    event.pressure = touch.pressure
    event.radius = touch.radius
    event.tapCount = touch.tapCount
    event.timestamp = touch.lastUpdateTime
    return event
end
-- 手势事件创建
_M.newGestureEvent = function(gestureType, touches, options)
    options = options or {}
    local event = EventCore.new_event(options.eventType or _M.EventType.CUSTOM, options.source or nil, options)

    event.gestureType = gestureType
    event.touches = touches

    -- 计算中心点
    local centerX, centerY = 0, 0
    local count = 0
    for _, touch in pairs(touches) do
        centerX = centerX + touch.x
        centerY = centerY + touch.y
        count = count + 1
    end
    if count > 0 then
        centerX = centerX / count
        centerY = centerY / count
    end
    event.centerX = centerX
    event.centerY = centerY

    -- 滑动相关属性
    if gestureType:find("swipe") then
        local firstTouch = next(touches)
        if firstTouch then
            event.velocityX = firstTouch.velocityX
            event.velocityY = firstTouch.velocityY
            event.direction = gestureType:gsub("swipe_", "")
        end
    end

    -- 缩放相关属性
    if gestureType:find("pinch") then
        event.scale = options.scale or 1
        event.velocity = options.velocity or 0
    end

    -- 旋转相关属性
    if gestureType:find("rotate") then
        event.rotation = options.rotation or 0
        event.rotationVelocity = options.rotationVelocity or 0
    end

    return event
end
--============================================
-- 从鼠标模拟模块导出
--============================================
_M.MouseEventType = MouseSim.MouseEventType
_M.mouseToTouchEvent = MouseSim.mouseToTouchEvent
_M.onMouseDown = MouseSim.onMouseDown
_M.onMouseMove = MouseSim.onMouseMove
_M.onMouseUp = MouseSim.onMouseUp
_M.onMouseWheel = MouseSim.onMouseWheel
_M.enableMouseSimulation = MouseSim.enableMouseSimulation
_M.disableMouseSimulation = MouseSim.disableMouseSimulation
_M.isMouseSimulationEnabled = MouseSim.isMouseSimulationEnabled
_M.getMouseSimState = MouseSim.getMouseSimState
--============================================
-- 子模块引用（用于直接访问）
--============================================
_M.core = EventCore
_M.gestures = GestureCore
_M.mouse_sim = MouseSim
return _M
