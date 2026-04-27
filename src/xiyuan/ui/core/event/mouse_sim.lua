--[[
    Mouse Event to Touch Event Simulation Module
    鼠标事件转触摸事件模块

    在桌面环境中，将鼠标事件转换为触摸事件，
    实现触摸和手势的鼠标模拟支持。

    @version 1.1.0
]]
local _M = {}
-- 引用核心模块（延迟加载避免循环依赖）
local EventCore = nil
local GestureCore = nil
local function getEventCore()
    if not EventCore then
        EventCore = require("xiyuan.ui.core.event.core")
    end
    return EventCore
end
local function getGestureCore()
    if not GestureCore then
        GestureCore = require("xiyuan.ui.core.event.gestures")
    end
    return GestureCore
end
--============================================
-- 鼠标事件类型
-- Mouse Event Types
--============================================
_M.MouseEventType = {
    CLICK = "click",
    MOUSE_DOWN = "mouse_down",
    MOUSE_UP = "mouse_up",
    MOUSE_MOVE = "mouse_move",
    MOUSE_DRAG = "mouse_drag",
    MOUSE_WHEEL = "mouse_wheel",
    DOUBLE_CLICK = "double_click",
    RIGHT_CLICK = "right_click",
    RIGHT_MOUSE_DOWN = "right_mouse_down",
    RIGHT_MOUSE_UP = "right_mouse_up",
}
--============================================
-- 鼠标事件状态
-- Mouse Event State
--============================================
local mouseSimState = {
    enabled = false,
    isDragging = false,
    dragStartX = 0,
    dragStartY = 0,
    lastX = 0,
    lastY = 0,
    button = nil,
    clickTime = 0,
    clickCount = 0,
}
--============================================
-- 辅助函数
--============================================
local function getEventX(event)
    return event.x or (event.pos and event.pos.x) or 0
end
local function getEventY(event)
    return event.y or (event.pos and event.pos.y) or 0
end
local function determineTouchEventType(touchType)
    local gesture = getGestureCore()
    if touchType == "start" then
        return gesture.TouchState.TOUCH_STATE_BEGAN
    elseif touchType == "move" then
        return gesture.TouchState.TOUCH_STATE_MOVED
    elseif touchType == "end" then
        return gesture.TouchState.TOUCH_STATE_ENDED
    else
        return gesture.TouchState.TOUCH_STATE_CANCELLED
    end
end
--============================================
-- 鼠标事件转触摸事件
--============================================
function _M.mouseToTouchEvent(mouseEvent, touchType)
    local x = getEventX(mouseEvent)
    local y = getEventY(mouseEvent)
    local evtCore = getEventCore()

    local touch = {
        id = 1,
        x = x,
        y = y,
        startX = mouseEvent.startX or x,
        startY = mouseEvent.startY or y,
        prevX = mouseEvent.prevX or 0,
        prevY = mouseEvent.prevY or 0,
        pressure = 1.0,
        radius = 0,
        timestamp = os.time() * 1000,
    }

    touch.deltaX = touch.x - touch.prevX
    touch.deltaY = touch.y - touch.prevY

    local eventType = determineTouchEventType(touchType)

    local touchEvent = evtCore.new_event(eventType, mouseEvent.source, {
        target = mouseEvent.target,
    })

    -- 复制触摸属性
    for k, v in pairs(touch) do
        touchEvent[k] = v
    end

    touchEvent._fromMouse = true
    touchEvent._mouseButton = mouseEvent.button

    return touchEvent
end
--============================================
-- 鼠标按下处理
--============================================
function _M.onMouseDown(event)
    local now = os.time() * 1000

    mouseSimState.button = event.button or "left"
    mouseSimState.lastX = getEventX(event)
    mouseSimState.lastY = getEventY(event)

    if mouseSimState.clickCount > 0 and (now - mouseSimState.clickTime) < 300 then
        mouseSimState.clickCount = mouseSimState.clickCount + 1
    else
        mouseSimState.clickCount = 1
    end
    mouseSimState.clickTime = now

    if mouseSimState.button == "left" or mouseSimState.button == 1 then
        mouseSimState.isDragging = true
        mouseSimState.dragStartX = mouseSimState.lastX
        mouseSimState.dragStartY = mouseSimState.lastY
    end

    local touchEvent = _M.mouseToTouchEvent(event, "start")
    touchEvent.startX = mouseSimState.dragStartX
    touchEvent.startY = mouseSimState.dragStartY
    touchEvent.tapCount = mouseSimState.clickCount

    return touchEvent
end
--============================================
-- 鼠标移动处理
--============================================
function _M.onMouseMove(event)
    local x = getEventX(event)
    local y = getEventY(event)

    local dx = x - mouseSimState.lastX
    local dy = y - mouseSimState.lastY
    local distance = math.sqrt(dx * dx + dy * dy)

    event.prevX = mouseSimState.lastX
    event.prevY = mouseSimState.lastY
    mouseSimState.lastX = x
    mouseSimState.lastY = y

    if mouseSimState.isDragging and distance > 2 then
        return _M.mouseToTouchEvent(event, "move")
    end

    return nil
end
--============================================
-- 鼠标释放处理
--============================================
function _M.onMouseUp(event)
    local gesture = getGestureCore()
    local x = getEventX(event)
    local y = getEventY(event)

    local dx = x - mouseSimState.dragStartX
    local dy = y - mouseSimState.dragStartY
    local distance = math.sqrt(dx * dx + dy * dy)
    local duration = (os.time() * 1000) - mouseSimState.clickTime

    mouseSimState.isDragging = false

    event.prevX = mouseSimState.lastX
    event.prevY = mouseSimState.lastY
    local touchEndEvent = _M.mouseToTouchEvent(event, "end")

    local gestureEvent = nil

    local GestureConfig = gesture.GestureConfig

    if distance < GestureConfig.tapMaxDistance and duration < GestureConfig.tapMaxDuration then
        gestureEvent = getEventCore().new_event(gesture.TouchState.TOUCH_STATE_ENDED, event.source)
        gestureEvent.gestureType = gesture.GestureType.TAP
        gestureEvent.touches = {touchEndEvent}
        gestureEvent.tapCount = mouseSimState.clickCount
    elseif distance > GestureConfig.swipeMinDistance then
        local velocityX = dx / (duration / 1000)
        local velocityY = dy / (duration / 1000)

        local angle = math.atan(dy, dx) * 180 / math.pi
        local swipeType
        if angle >= -45 and angle < 45 then
            swipeType = gesture.GestureType.SWIPE_RIGHT
        elseif angle >= 45 and angle < 135 then
            swipeType = gesture.GestureType.SWIPE_DOWN
        elseif angle >= -135 and angle < -45 then
            swipeType = gesture.GestureType.SWIPE_UP
        else
            swipeType = gesture.GestureType.SWIPE_LEFT
        end

        gestureEvent = getEventCore().new_event(gesture.TouchState.TOUCH_STATE_ENDED, event.source)
        gestureEvent.gestureType = swipeType
        gestureEvent.touches = {touchEndEvent}
        gestureEvent.velocityX = velocityX
        gestureEvent.velocityY = velocityY
    end

    return {
        touchEvent = touchEndEvent,
        gestureEvent = gestureEvent,
    }
end
--============================================
-- 鼠标滚轮处理
--============================================
function _M.onMouseWheel(event)
    local gesture = getGestureCore()
    local evtCore = getEventCore()
    local delta = event.delta or event.deltaY or 0

    if math.abs(delta) < 10 then
        return nil
    end

    local x = getEventX(event)
    local y = getEventY(event)

    local pinchType = delta > 0 and gesture.GestureType.PINCH_OUT or gesture.GestureType.PINCH_IN
    local scale = 1 + (math.abs(delta) / 120) * 0.1

    local centerTouch = {
        id = 1,
        x = x,
        y = y,
        startX = x,
        startY = y,
        prevX = x,
        prevY = y,
        pressure = 1,
    }

    local secondTouch = {
        id = 2,
        x = x + 50,
        y = y,
        startX = x + 50,
        startY = y,
        prevX = x + 50,
        prevY = y,
        pressure = 1,
    }

    local gestureEvent = evtCore.new_event(gesture.TouchState.TOUCH_STATE_MOVED, event.source)
    gestureEvent.gestureType = pinchType
    gestureEvent.touches = {centerTouch, secondTouch}
    gestureEvent.scale = scale
    gestureEvent.velocity = math.abs(delta) / 120
    gestureEvent.centerX = x
    gestureEvent.centerY = y

    return gestureEvent
end
--============================================
-- 鼠标模拟启用
--============================================
local function createMouseDownHandler(widget)
    return function(event)
        if not mouseSimState.enabled then
            return
        end

        local touchEvent = _M.onMouseDown(event)
        if touchEvent and widget.emit then
            widget:emit(getGestureCore().TouchState.TOUCH_STATE_BEGAN, touchEvent)
        end
    end
end
local function createMouseMoveHandler(widget)
    return function(event)
        if not mouseSimState.enabled then
            return
        end

        local touchEvent = _M.onMouseMove(event)
        if touchEvent and widget.emit then
            widget:emit(getGestureCore().TouchState.TOUCH_STATE_MOVED, touchEvent)
        end
    end
end
local function createMouseUpHandler(widget)
    return function(event)
        if not mouseSimState.enabled then
            return
        end

        local gesture = getGestureCore()
        local result = _M.onMouseUp(event)
        if not result or not widget.emit then
            return
        end

        widget:emit(gesture.TouchState.TOUCH_STATE_ENDED, result.touchEvent)

        if result.gestureEvent then
            widget:emit(result.gestureEvent.type, result.gestureEvent)
        end
    end
end
local function createMouseWheelHandler(widget, enablePinch)
    return function(event)
        if not mouseSimState.enabled or not enablePinch then
            return
        end

        local gestureEvent = _M.onMouseWheel(event)
        if gestureEvent and widget.emit then
            widget:emit(getGestureCore().TouchState.TOUCH_STATE_MOVED, gestureEvent)
        end
    end
end
function _M.enableMouseSimulation(widget, options)
    options = options or {}
    local opts = {
        enablePinch = options.enablePinch ~= false,
        enableDrag = options.enableDrag ~= false,
        enableTap = options.enableTap ~= false,
    }

    mouseSimState.enabled = true

    local handleMouseDown = createMouseDownHandler(widget)
    local handleMouseMove = createMouseMoveHandler(widget)
    local handleMouseUp = createMouseUpHandler(widget)
    local handleMouseWheel = createMouseWheelHandler(widget, opts.enablePinch)

    local handlers = {}
    if widget.on then
        widget:on(_M.MouseEventType.MOUSE_DOWN, handleMouseDown)
        widget:on(_M.MouseEventType.MOUSE_MOVE, handleMouseMove)
        widget:on(_M.MouseEventType.MOUSE_UP, handleMouseUp)

        if opts.enablePinch then
            widget:on(_M.MouseEventType.MOUSE_WHEEL, handleMouseWheel)
        end

        handlers = {
            {type = _M.MouseEventType.MOUSE_DOWN, handler = handleMouseDown},
            {type = _M.MouseEventType.MOUSE_MOVE, handler = handleMouseMove},
            {type = _M.MouseEventType.MOUSE_UP, handler = handleMouseUp},
            {type = _M.MouseEventType.MOUSE_WHEEL, handler = handleMouseWheel},
        }
    end

    return function()
        mouseSimState.enabled = false
        if widget.off and handlers then
            for _, h in ipairs(handlers) do
                widget:off(h.type, h.handler)
            end
        end
    end
end
function _M.disableMouseSimulation()
    mouseSimState.enabled = false
end
function _M.isMouseSimulationEnabled()
    return mouseSimState.enabled
end
function _M.getMouseSimState()
    return {
        isDragging = mouseSimState.isDragging,
        startX = mouseSimState.dragStartX,
        startY = mouseSimState.dragStartY,
        lastX = mouseSimState.lastX,
        lastY = mouseSimState.lastY,
        clickCount = mouseSimState.clickCount,
    }
end
return _M
