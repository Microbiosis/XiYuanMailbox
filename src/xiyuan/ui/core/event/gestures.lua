--[[
    Gesture Recognizers
    手势识别器模块

    Provides tap, long press, swipe, pinch, and rotate gesture recognition

    @version 1.1.0
]]
local _M = {}
--============================================
-- 手势类型 / Gesture Types
--============================================
_M.GestureType = {
    TAP = "tap",                 -- 点击
    LONG_PRESS = "long_press",   -- 长按
    SWIPE_UP = "swipe_up",       -- 上滑
    SWIPE_DOWN = "swipe_down",   -- 下滑
    SWIPE_LEFT = "swipe_left",   -- 左滑
    SWIPE_RIGHT = "swipe_right", -- 右滑
    PINCH_IN = "pinch_in",       -- 双指捏合缩小
    PINCH_OUT = "pinch_out",     -- 双指捏合放大
    ROTATE_CW = "rotate_cw",     -- 顺时针旋转
    ROTATE_CCW = "rotate_ccw",  -- 逆时针旋转
    PAN = "pan",                 -- 平移/拖拽
}
--============================================
-- 触摸状态 / Touch State
--============================================
_M.TouchState = {
    TOUCH_STATE_BEGAN = "began",      -- 触摸开始
    TOUCH_STATE_MOVED = "moved",      -- 触摸移动
    TOUCH_STATE_STATIONARY = "stationary", -- 触摸保持不动
    TOUCH_STATE_ENDED = "ended",      -- 触摸结束
    TOUCH_STATE_CANCELLED = "cancelled", -- 触摸取消
}
--============================================
-- 手势识别器配置 / Gesture Recognizer Config
--============================================
_M.GestureConfig = {
    -- 点击配置 / Tap config
    tapMaxDuration = 250,          -- 最大点击持续时间（毫秒）/ Max tap duration (ms)
    tapMaxDistance = 10,           -- 最大点击移动距离 / Max tap movement distance
    tapRequiredCount = 1,          -- 要求的点击次数 / Required tap count

    -- 长按配置 / Long press config
    longPressMinDuration = 500,    -- 最小长按时间（毫秒）/ Min long press duration (ms)
    longPressMaxDistance = 10,     -- 长按时允许的最大移动距离 / Max movement during long press

    -- 滑动配置 / Swipe config
    swipeMinVelocity = 0.5,        -- 最小滑动速度（单位/秒）/ Min swipe velocity
    swipeMinDistance = 30,         -- 最小滑动距离 / Min swipe distance

    -- 缩放配置 / Pinch config
    pinchMinDistance = 20,         -- 缩放最小距离 / Min pinch distance

    -- 旋转配置 / Rotate config
    rotateMinAngle = 5,            -- 最小旋转角度 / Min rotation angle
}
--============================================
-- 触摸点管理 / Touch Point Management
--============================================
local activeTouches = {}  -- touchId -> touch info
--[[
    获取所有活动触摸点
]]
function _M.getActiveTouches()
    return activeTouches
end
--[[
    获取触摸点数量
]]
function _M.getTouchCount()
    local count = 0
    for _ in pairs(activeTouches) do
        count = count + 1
    end
    return count
end
--============================================
-- 辅助函数
--============================================
--[[
    收集触摸列表
]]
local function collectTouches(touches)
    local touchList = {}
    for _, t in pairs(touches) do
        touchList[#touchList + 1] = t
    end
    return touchList
end
--[[
    计算两点间距离
]]
local function calculateDistance(p1, p2)
    local dx = p1.x - p2.x
    local dy = p1.y - p2.y
    return math.sqrt(dx * dx + dy * dy)
end
--[[
    确定滑动方向
]]
local function determineSwipeDirection(angle, GestureType)
    if angle >= -45 and angle < 45 then
        return GestureType.SWIPE_RIGHT
    elseif angle >= 45 and angle < 135 then
        return GestureType.SWIPE_DOWN
    elseif angle >= -135 and angle < -45 then
        return GestureType.SWIPE_UP
    else
        return GestureType.SWIPE_LEFT
    end
end
--============================================
-- 手势识别器类 / Gesture Recognizer Class
--============================================
local GestureRecognizer = {}
GestureRecognizer.__index = GestureRecognizer
function _M.newGestureRecognizer(target, config)
    local recognizer = {
        target = target,
        config = config or {},
        state = "possible",  -- possible, recognized, failed, cancelled
        touches = {},       -- 相关触摸点
        startTime = 0,
        startX = 0,
        startY = 0,
    }
    setmetatable(recognizer, GestureRecognizer)
    return recognizer
end
function GestureRecognizer:onTouchBegan(touch)
    self.touches[touch.id] = touch
    self.startTime = os.time() * 1000
    self.startX = touch.x
    self.startY = touch.y
end
function GestureRecognizer:onTouchMoved(touch)
    if self.touches[touch.id] then
        self.touches[touch.id] = touch
    end
end
function GestureRecognizer:onTouchEnded(touch)
    if self.touches[touch.id] then
        self.touches[touch.id] = nil
    end
    return nil
end
_M.GestureRecognizer = GestureRecognizer
--============================================
-- 点击手势识别器 / Tap Gesture Recognizer
--============================================
local TapGestureRecognizer = setmetatable({}, { __index = GestureRecognizer })
TapGestureRecognizer.__index = TapGestureRecognizer
function _M.newTapGestureRecognizer(target, config)
    local recognizer = _M.newGestureRecognizer(target, config)
    recognizer.tapCount = 0
    recognizer.tapStartTime = 0
    recognizer.lastTapX = 0
    recognizer.lastTapY = 0
    setmetatable(recognizer, TapGestureRecognizer)
    return recognizer
end
function TapGestureRecognizer:onTouchBegan(touch)
    self.tapStartTime = os.time() * 1000
    self.startX = touch.x
    self.startY = touch.y
end
function TapGestureRecognizer:onTouchMoved(touch)
    local cfg = self.config or _M.GestureConfig
    local dx = touch.x - self.startX
    local dy = touch.y - self.startY
    local distance = math.sqrt(dx * dx + dy * dy)

    if distance > cfg.tapMaxDistance then
        self.state = "failed"
    end
end
function TapGestureRecognizer:onTouchEnded(touch)
    local cfg = self.config or _M.GestureConfig
    local duration = (os.time() * 1000) - self.tapStartTime

    if duration > cfg.tapMaxDuration then
        self.state = "failed"
        return nil
    end

    local dx = touch.x - self.startX
    local dy = touch.y - self.startY
    local distance = math.sqrt(dx * dx + dy * dy)

    if distance <= cfg.tapMaxDistance then
        self.state = "recognized"
        self.tapCount = (self.tapCount or 0) + 1
        return _M.GestureType.TAP
    end

    self.state = "failed"
    return nil
end
_M.TapGestureRecognizer = TapGestureRecognizer
--============================================
-- 长按手势识别器 / Long Press Gesture Recognizer
--============================================
local LongPressGestureRecognizer = setmetatable({}, { __index = GestureRecognizer })
LongPressGestureRecognizer.__index = LongPressGestureRecognizer
function _M.newLongPressGestureRecognizer(target, config)
    local recognizer = _M.newGestureRecognizer(target, config)
    recognizer.timer = nil
    recognizer.triggered = false
    setmetatable(recognizer, LongPressGestureRecognizer)
    return recognizer
end
function LongPressGestureRecognizer:onTouchBegan(touch)
    GestureRecognizer.onTouchBegan(self, touch)
    self.startTime = os.time() * 1000
    self.triggered = false
    return true
end
function LongPressGestureRecognizer:checkLongPress(currentTime)
    local cfg = self.config or _M.GestureConfig
    local duration = currentTime - self.startTime

    if self.triggered or duration < cfg.longPressMinDuration then
        return false
    end

    local touch = next(self.touches)
    if not touch then
        return false
    end

    local dx = touch.x - self.startX
    local dy = touch.y - self.startY
    local distance = math.sqrt(dx * dx + dy * dy)

    if distance <= cfg.longPressMaxDistance then
        self.triggered = true
        self.state = "recognized"
        return true
    end
    return false
end
function LongPressGestureRecognizer:onTouchMoved(touch)
    local cfg = self.config or _M.GestureConfig

    if not self.touches[touch.id] then
        return
    end

    self.touches[touch.id] = touch

    local dx = touch.x - self.startX
    local dy = touch.y - self.startY
    local distance = math.sqrt(dx * dx + dy * dy)

    if distance > cfg.longPressMaxDistance then
        self.state = "failed"
    end
end
function LongPressGestureRecognizer:onTouchEnded(_)
    if self.triggered then
        self.state = "recognized"
        return _M.GestureType.LONG_PRESS
    end
    self.state = "failed"
    return nil
end
_M.LongPressGestureRecognizer = LongPressGestureRecognizer
--============================================
-- 滑动手势识别器 / Swipe Gesture Recognizer
--============================================
local SwipeGestureRecognizer = setmetatable({}, { __index = GestureRecognizer })
SwipeGestureRecognizer.__index = SwipeGestureRecognizer
function _M.newSwipeGestureRecognizer(target, config)
    local recognizer = _M.newGestureRecognizer(target, config)
    recognizer.minSwipeDistance = config and config.swipeMinDistance or _M.GestureConfig.swipeMinDistance
    setmetatable(recognizer, SwipeGestureRecognizer)
    return recognizer
end
function SwipeGestureRecognizer:onTouchEnded(touch)
    local cfg = self.config or _M.GestureConfig

    local dx = touch.x - self.startX
    local dy = touch.y - self.startY
    local distance = math.sqrt(dx * dx + dy * dy)
    local duration = (os.time() * 1000) - self.startTime

    if duration > 0 then
        local velocityX = dx / duration
        local velocityY = dy / duration
        local velocity = math.sqrt(velocityX * velocityX + velocityY * velocityY)
        if velocity < cfg.swipeMinVelocity then
            self.state = "failed"
            return nil
        end
    end

    if distance < self.minSwipeDistance then
        self.state = "failed"
        return nil
    end

    local angle = math.atan(dy, dx) * 180 / math.pi
    self.state = "recognized"

    return determineSwipeDirection(angle, _M.GestureType)
end
_M.SwipeGestureRecognizer = SwipeGestureRecognizer
--============================================
-- 缩放手势识别器 / Pinch Gesture Recognizer
--============================================
local PinchGestureRecognizer = setmetatable({}, { __index = GestureRecognizer })
PinchGestureRecognizer.__index = PinchGestureRecognizer
function _M.newPinchGestureRecognizer(target, config)
    local recognizer = _M.newGestureRecognizer(target, config)
    recognizer.initialDistance = 0
    recognizer.currentScale = 1
    recognizer.startScale = 1
    setmetatable(recognizer, PinchGestureRecognizer)
    return recognizer
end
local function updatePinchScale(recognizer, touchList)
    if #touchList < 2 then
        return
    end
    local currentDistance = calculateDistance(touchList[1], touchList[2])
    if recognizer.initialDistance > 0 then
        recognizer.currentScale = currentDistance / recognizer.initialDistance
    end
end
function PinchGestureRecognizer:onTouchBegan(touch)
    GestureRecognizer.onTouchBegan(self, touch)

    local touchList = collectTouches(self.touches)

    if #touchList < 1 then
        return
    end

    local t1 = touchList[1]
    local t2 = touch

    if t1 and t2 then
        self.initialDistance = calculateDistance(t1, t2)
        self.startScale = 1
    end
end
function PinchGestureRecognizer:onTouchMoved(touch)
    if not self.touches[touch.id] then
        return
    end

    self.touches[touch.id] = touch
    local touchList = collectTouches(self.touches)
    updatePinchScale(self, touchList)
end
function PinchGestureRecognizer:getScale()
    return self.currentScale
end
_M.PinchGestureRecognizer = PinchGestureRecognizer
--============================================
-- 旋转手势识别器 / Rotate Gesture Recognizer
--============================================
local RotateGestureRecognizer = setmetatable({}, { __index = GestureRecognizer })
RotateGestureRecognizer.__index = RotateGestureRecognizer
function _M.newRotateGestureRecognizer(target, config)
    local recognizer = _M.newGestureRecognizer(target, config)
    recognizer.initialAngle = 0
    recognizer.currentAngle = 0
    recognizer.rotation = 0
    setmetatable(recognizer, RotateGestureRecognizer)
    return recognizer
end
function RotateGestureRecognizer.calculateAngle(_, t1, t2)
    return math.atan(t2.y - t1.y, t2.x - t1.x)
end
function RotateGestureRecognizer:onTouchBegan(touch)
    GestureRecognizer.onTouchBegan(self, touch)

    local touchList = collectTouches(self.touches)

    if #touchList >= 2 then
        self.initialAngle = self:calculateAngle(touchList[1], touchList[2])
    end
end
function RotateGestureRecognizer:onTouchMoved(touch)
    if not self.touches[touch.id] then
        return
    end

    self.touches[touch.id] = touch
    local touchList = collectTouches(self.touches)

    if #touchList >= 2 then
        local currentAngle = self:calculateAngle(touchList[1], touchList[2])
        self.currentAngle = currentAngle
        self.rotation = currentAngle - self.initialAngle
    end
end
function RotateGestureRecognizer:getRotation()
    return self.rotation
end
_M.RotateGestureRecognizer = RotateGestureRecognizer
return _M
