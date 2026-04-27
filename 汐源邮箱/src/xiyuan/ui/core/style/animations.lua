--[[
    Animation and Transition System
    动画和过渡效果模块

    @version 1.1.0
]]
local _M = {}
--============================================
-- 缓动函数表 / Easing function table
--============================================
local EasingFunctions = {
    -- Linear / 线性
    linear = function(t) return t end,

    -- Ease In / 缓入
    ["ease-in"] = function(t) return t * t end,
    ["ease-in-quad"] = function(t) return t * t end,
    ["ease-in-cubic"] = function(t) return t * t * t end,
    ["ease-in-quart"] = function(t) return t * t * t * t end,
    ["ease-in-expo"] = function(t)
        if t == 0 then return 0 end
        return math.pow(2, 10 * t - 10)
    end,

    -- Ease Out / 缓出
    ["ease-out"] = function(t) return 1 - (1 - t) * (1 - t) end,
    ["ease-out-quad"] = function(t) return 1 - (1 - t) * (1 - t) end,
    ["ease-out-cubic"] = function(t) return 1 - math.pow(1 - t, 3) end,

    -- Ease In-Out / 缓入缓出
    ["ease-in-out"] = function(t)
        if t < 0.5 then return 2 * t * t end
        return 1 - math.pow(-2 * t + 2, 2) / 2
    end,
    ["ease-in-out-quad"] = function(t)
        if t < 0.5 then return 2 * t * t end
        return 1 - math.pow(-2 * t + 2, 2) / 2
    end,
    ["ease-in-out-cubic"] = function(t)
        if t < 0.5 then return 4 * t * t * t end
        return 1 - math.pow(-2 * t + 2, 3) / 2
    end,
}
--============================================
-- Bounce 缓动函数
--============================================
local function bounceEase(t)
    local n1 = 7.5625
    local d1 = 2.75

    if t < 1 / d1 then
        return n1 * t * t
    end

    if t < 2 / d1 then
        t = t - 1.5 / d1
        return n1 * t * t + 0.75
    end

    if t < 2.5 / d1 then
        t = t - 2.25 / d1
        return n1 * t * t + 0.9375
    end

    t = t - 2.625 / d1
    return n1 * t * t + 0.984375
end
--============================================
-- Elastic 缓动函数
--============================================
local function elasticEase(t)
    local c4 = (2 * math.pi) / 3

    if t == 0 then return 0 end
    if t == 1 then return 1 end

    return math.pow(2, -10 * t) * math.sin((t * 10 - 0.75) * c4) + 1
end
-- 注册特殊缓动函数
EasingFunctions.bounce = bounceEase
EasingFunctions.elastic = elasticEase
--============================================
-- 缓动函数注册与获取
--============================================
--[[
    注册自定义缓动函数
    @param name string 函数名称
    @param func function 缓动函数 f(t) -> number
]]
function _M.registerEasingFunction(name, func)
    EasingFunctions[name] = func
end
--[[
    获取缓动函数
    @param name string 函数名称
    @return function 缓动函数
]]
function _M.getEasingFunction(name)
    return EasingFunctions[name] or EasingFunctions.linear
end
_M.EasingFunctions = EasingFunctions
--============================================
-- 动画关键帧 / Animation Keyframes
--============================================
--[[
    创建关键帧
    @param percent number 百分比 (0-100)
    @param declarations table 属性声明
    @return table 关键帧
]]
function _M.keyframe(percent, declarations)
    return { percent = percent, declarations = declarations }
end
--[[
    创建关键帧动画
    @param name string 动画名称
    @param keyframes table 关键帧列表
    @param options table 动画选项
    @return table 动画定义
]]
function _M.keyframeAnimation(name, keyframes, options)
    options = options or {}
    return {
        name = name,
        keyframes = keyframes,
        duration = options.duration or 1000,
        easing = options.easing or "ease-in-out",
        delay = options.delay or 0,
        iterationCount = options.iterationCount or 1,
        direction = options.direction or "normal",
        fillMode = options.fillMode or "none",
    }
end
--============================================
-- 过渡效果 / Transition Effects
--============================================
--[[
    创建过渡效果
    @param properties table 属性列表
    @param duration number 持续时间（毫秒）
    @param easing string 缓动函数名称
    @param delay number 延迟时间（毫秒）
    @return table 过渡效果
]]
function _M.transition(properties, duration, easing, delay)
    duration = duration or 250
    easing = easing or "ease-in-out"
    delay = delay or 0

    if type(properties) == "string" then
        return { properties = { properties }, duration = duration, easing = easing, delay = delay }
    end

    return { properties = properties or {}, duration = duration, easing = easing, delay = delay }
end
--============================================
-- 过渡动画辅助函数
--============================================
-- 生成唯一动画ID
local function generateAnimId(property)
    return property .. "_" .. tostring(os.time()) .. "_" .. tostring(math.random(1000))
end
-- 创建过渡状态
local function createTransitionState(animId, property, fromValue, toValue, duration, easingFunc, onUpdate, onComplete)
    return {
        id = animId,
        property = property,
        fromValue = fromValue,
        toValue = toValue,
        duration = duration,
        easing = easingFunc,
        startTime = os.time() * 1000,
        onUpdate = onUpdate,
        onComplete = onComplete,
        cancelled = false,
    }
end
--[[
    启动属性过渡动画
    @param element table 元素
    @param property string 属性名
    @param fromValue any 起始值
    @param toValue any 目标值
    @param duration number 持续时间（毫秒）
    @param easing string 缓动函数名称
    @param onUpdate function 更新回调
    @param onComplete function 完成回调
    @return string 动画ID
]]
function _M.startTransition(element, property, fromValue, toValue, duration, easing, onUpdate, onComplete)
    if not element._transitionState then element._transitionState = {} end

    local animId = generateAnimId(property)
    local easingFunc = _M.getEasingFunction(easing)

    element._transitionState[animId] = createTransitionState(
        animId, property, fromValue, toValue, duration, easingFunc, onUpdate, onComplete
    )

    return animId
end
--============================================
-- 过渡动画更新处理
--============================================
-- 处理已完成动画
local function handleCompletedAnimation(state, onUpdate, onComplete)
    if onUpdate then onUpdate(state.toValue) end
    if onComplete then onComplete() end
end
-- 处理进行中动画
local function handleInProgressAnimation(state, easedProgress,_)
    local value = _M.interpolateValue(state.fromValue, state.toValue, easedProgress)
    if state.onUpdate then state.onUpdate(value) end
    return value
end
-- 处理单个过渡动画
local function processSingleTransition(animId, state, currentTime, updated)
    if state.cancelled then
        return nil
    end

    local elapsed = currentTime - state.startTime
    local progress = math.min(1, elapsed / state.duration)

    if progress >= 1 then
        handleCompletedAnimation(state, state.onUpdate, state.onComplete)
        updated[state.property] = state.toValue
        return nil
    end

    local easedProgress = state.easing(progress)
    updated[state.property] = handleInProgressAnimation(state, easedProgress)
    return animId
end
--[[
    更新过渡动画
    @param element table 元素
    @param currentTime number 当前时间（毫秒）
    @return table 更新的属性列表
]]
function _M.updateTransitions(element, currentTime)
    if not element._transitionState then return {} end

    local updated = {}
    local activeTransitions = {}

    for animId, state in pairs(element._transitionState) do
        local remainingId = processSingleTransition(animId, state, currentTime, updated)
        if remainingId then
            activeTransitions[remainingId] = state
        end
    end

    element._transitionState = activeTransitions
    return updated
end
--[[
    取消所有过渡动画
    @param element table 元素
]]
function _M.cancelAllTransitions(element)
    if element._transitionState then element._transitionState = {} end
end
--============================================
-- 值插值 / Value Interpolation
--============================================
-- 颜色插值
local function interpolateColor(from, to, progress)
    local alpha = from.a and to.a and (from.a + (to.a - from.a) * progress) or 1
    return {
        r = math.floor(from.r + (to.r - from.r) * progress + 0.5),
        g = math.floor(from.g + (to.g - from.g) * progress + 0.5),
        b = math.floor(from.b + (to.b - from.b) * progress + 0.5),
        a = alpha
    }
end
-- 矩形插值
local function interpolateRect(from, to, progress)
    return {
        x = from.x + (to.x - from.x) * progress,
        y = from.y + (to.y - from.y) * progress,
        width = from.width + (to.width - from.width) * progress,
        height = from.height + (to.height - from.height) * progress,
    }
end
-- 检查是否为颜色类型
local function isColorType(value)
    return type(value) == "table" and value.r and value.g and value.b
end
-- 检查是否为矩形类型
local function isRectType(value)
    return type(value) == "table" and value.x ~= nil
end
--[[
    在两个值之间插值
    @param from any 起始值
    @param to any 目标值
    @param progress number 进度 (0-1)
    @return any 插值结果
]]
function _M.interpolateValue(from, to, progress)
    if isColorType(from) and isColorType(to) then
        return interpolateColor(from, to, progress)
    end

    if type(from) == "number" and type(to) == "number" then
        return from + (to - from) * progress
    end

    if isRectType(from) and isRectType(to) then
        return interpolateRect(from, to, progress)
    end

    return to
end
return _M
