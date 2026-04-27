--[[
    GUI Theme Manager
    GUI 主题管理器

    Theme management system with smooth transition animations
    主题管理系统，支持平滑过渡动画
    Author: Microbiosis (明微)
]]
local _M = {}
-- 引入基础模块
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
--============================================
-- 主题定义
--============================================
-- 内置主题常量
_M.ThemeType = {
    LIGHT = "light",
    DARK = "dark",
    CUSTOM = "custom",
}
-- 过渡动画类型
_M.TransitionType = {
    NONE = "none",
    INSTANT = "instant",      -- 瞬间切换
    FADE = "fade",            -- 淡入淡出
    SLIDE = "slide",          -- 滑动
    ZOOM = "zoom",            -- 缩放
    CUSTOM = "custom",        -- 自定义
}
--============================================
-- 内置主题定义
--============================================
-- 浅色主题
_M.LightTheme = {
    name = "light",
    type = _M.ThemeType.LIGHT,
    displayName = "浅色主题",

    -- 基础颜色
    colors = {
        -- 背景色
        bg = Style.color(240, 240, 240),
        bgSecondary = Style.color(230, 230, 230),
        bgTertiary = Style.color(220, 220, 220),

        -- 前景色
        fg = Style.color(30, 30, 30),
        fgSecondary = Style.color(80, 80, 80),
        fgMuted = Style.color(120, 120, 120),

        -- 边框
        border = Style.color(200, 200, 200),
        borderFocused = Style.color(100, 100, 200),

        -- 主色调
        primary = Style.color(0, 100, 200),
        primaryHover = Style.color(0, 80, 180),
        primaryActive = Style.color(0, 60, 160),
        primaryText = Style.color(255, 255, 255),

        -- 成功
        success = Style.color(40, 160, 40),
        successBg = Style.color(220, 240, 220),

        -- 警告
        warning = Style.color(200, 160, 0),
        warningBg = Style.color(255, 250, 220),

        -- 错误
        error = Style.color(200, 50, 50),
        errorBg = Style.color(255, 220, 220),

        -- 信息
        info = Style.color(50, 120, 200),
        infoBg = Style.color(220, 235, 255),

        -- 悬停
        hover = Style.color(235, 235, 235),

        -- 选中
        selected = Style.color(200, 220, 255),

        -- 禁用
        disabled = Style.color(180, 180, 180),
        disabledBg = Style.color(240, 240, 240),
    },

    -- 阴影
    shadows = {
        small = {
            offsetX = 0,
            offsetY = 1,
            blur = 2,
            spread = 0,
            color = Style.color(0, 0, 0, 0.1),
        },
        medium = {
            offsetX = 0,
            offsetY = 2,
            blur = 8,
            spread = 0,
            color = Style.color(0, 0, 0, 0.15),
        },
        large = {
            offsetX = 0,
            offsetY = 4,
            blur = 16,
            spread = 0,
            color = Style.color(0, 0, 0, 0.2),
        },
    },

    -- 圆角
    borderRadius = {
        small = 2,
        medium = 4,
        large = 8,
        round = 9999,
    },

    -- 字体
    fonts = {
        family = "system",
        sizeSmall = 10,
        sizeNormal = 12,
        sizeLarge = 14,
        sizeXLarge = 16,
    },

    -- 间距
    spacing = {
        xs = 2,
        sm = 4,
        md = 8,
        lg = 16,
        xl = 24,
    },

    -- 动画配置
    animations = {
        duration = {
            fast = 150,
            normal = 250,
            slow = 400,
        },
        easing = "ease-in-out",
    },
}
-- 深色主题
_M.DarkTheme = {
    name = "dark",
    type = _M.ThemeType.DARK,
    displayName = "深色主题",

    colors = {
        bg = Style.color(25, 25, 25),
        bgSecondary = Style.color(35, 35, 35),
        bgTertiary = Style.color(45, 45, 45),

        fg = Style.color(240, 240, 240),
        fgSecondary = Style.color(180, 180, 180),
        fgMuted = Style.color(120, 120, 120),

        border = Style.color(60, 60, 60),
        borderFocused = Style.color(80, 120, 200),

        primary = Style.color(0, 120, 220),
        primaryHover = Style.color(40, 150, 255),
        primaryActive = Style.color(80, 180, 255),
        primaryText = Style.color(255, 255, 255),

        success = Style.color(60, 180, 60),
        successBg = Style.color(30, 50, 30),

        warning = Style.color(220, 180, 0),
        warningBg = Style.color(50, 45, 30),

        error = Style.color(220, 60, 60),
        errorBg = Style.color(50, 30, 30),

        info = Style.color(80, 150, 220),
        infoBg = Style.color(30, 40, 55),

        hover = Style.color(40, 40, 40),

        selected = Style.color(0, 60, 120),

        disabled = Style.color(80, 80, 80),
        disabledBg = Style.color(40, 40, 40),
    },

    shadows = {
        small = {
            offsetX = 0,
            offsetY = 1,
            blur = 2,
            spread = 0,
            color = Style.color(0, 0, 0, 0.3),
        },
        medium = {
            offsetX = 0,
            offsetY = 2,
            blur = 8,
            spread = 0,
            color = Style.color(0, 0, 0, 0.4),
        },
        large = {
            offsetX = 0,
            offsetY = 4,
            blur = 16,
            spread = 0,
            color = Style.color(0, 0, 0, 0.5),
        },
    },

    borderRadius = {
        small = 2,
        medium = 4,
        large = 8,
        round = 9999,
    },

    fonts = {
        family = "system",
        sizeSmall = 10,
        sizeNormal = 12,
        sizeLarge = 14,
        sizeXLarge = 16,
    },

    spacing = {
        xs = 2,
        sm = 4,
        md = 8,
        lg = 16,
        xl = 24,
    },

    animations = {
        duration = {
            fast = 150,
            normal = 250,
            slow = 400,
        },
        easing = "ease-in-out",
    },
}
--============================================
-- 主题管理器状态
--============================================
-- 主题存储
local themes = {}
local currentTheme = nil
local currentThemeName = nil
-- 过渡动画状态
local transitionState = {
    active = false,
    type = _M.TransitionType.NONE,
    duration = 0,
    startTime = 0,
    fromTheme = nil,
    toTheme = nil,
    progress = 0,
    easingFunc = nil,
}
-- 动画回调
local animationCallbacks = {}
-- 默认主题
local defaultTheme = "dark"
--============================================
-- 缓动函数
--============================================
local EasingFunctions = {
    -- 线性
    linear = function(t) return t end,

    -- 缓入
    ["ease-in"] = function(t) return t * t end,
    ["ease-in-quad"] = function(t) return t * t end,
    ["ease-in-cubic"] = function(t) return t * t * t end,
    ["ease-in-quart"] = function(t) return t * t * t * t end,
    ["ease-in-expo"] = function(t) return t == 0 and 0 or math.pow(2, 10 * t - 10) end,

    -- 缓出
    ["ease-out"] = function(t) return 1 - (1 - t) * (1 - t) end,
    ["ease-out-quad"] = function(t) return 1 - (1 - t) * (1 - t) end,
    ["ease-out-cubic"] = function(t) return 1 - math.pow(1 - t, 3) end,
    ["ease-out-quart"] = function(t) return 1 - math.pow(1 - t, 4) end,
    ["ease-out-expo"] = function(t) return t == 1 and 1 or 1 - math.pow(2, -10 * t) end,

    -- 缓入缓出
    ["ease-in-out"] = function(t)
        if t < 0.5 then
            return 2 * t * t
        else
            return 1 - math.pow(-2 * t + 2, 2) / 2
        end
    end,
    ["ease-in-out-quad"] = function(t)
        if t < 0.5 then
            return 2 * t * t
        else
            return 1 - math.pow(-2 * t + 2, 2) / 2
        end
    end,
    ["ease-in-out-cubic"] = function(t)
        if t < 0.5 then
            return 4 * t * t * t
        else
            return 1 - math.pow(-2 * t + 2, 3) / 2
        end
    end,

    -- 弹性
    elastic = function(t)
        local c4 = (2 * math.pi) / 3
        if t == 0 then return 0 end
        if t == 1 then return 1 end
        return math.pow(2, -10 * t) * math.sin((t * 10 - 0.75) * c4) + 1
    end,

    -- 弹跳
    bounce = function(t)
        local n1 = 7.5625
        local d1 = 2.75
        if t < 1 / d1 then
            return n1 * t * t
        elseif t < 2 / d1 then
            t = t - 1.5 / d1
            return n1 * t * t + 0.75
        elseif t < 2.5 / d1 then
            t = t - 2.25 / d1
            return n1 * t * t + 0.9375
        else
            t = t - 2.625 / d1
            return n1 * t * t + 0.984375
        end
    end,
}
--============================================
-- 主题注册与管理
--============================================
--[[
    注册主题
    @param theme table 主题定义
    @param name string 主题名称（可选，默认使用 theme.name）
]]
function _M.registerTheme(theme, name)
    local themeName = name or theme.name
    themes[themeName] = theme
end
--[[
    注销主题
    @param name string 主题名称
    @return boolean 是否成功
]]
function _M.unregisterTheme(name)
    if name == currentThemeName then
        return false  -- 不能注销当前使用的主题
    end
    themes[name] = nil
    return true
end
--[[
    获取主题
    @param name string 主题名称（可选，返回当前主题）
    @return table|nil
]]
function _M.getTheme(name)
    if not name then
        return currentTheme
    end
    return themes[name]
end
--[[
    获取所有已注册的主题名称
    @return table
]]
function _M.getThemeNames()
    local names = {}
    for name, _ in pairs(themes) do
        table.insert(names, name)
    end
    return names
end
--============================================
-- 主题切换
--============================================
--[[
    设置当前主题（无动画）
    @param name string 主题名称
    @return boolean 是否成功
]]
function _M.setTheme(name)
    local theme = themes[name]
    if not theme then
        return false
    end

    local oldTheme = currentTheme
    local oldThemeName = currentThemeName

    currentTheme = theme
    currentThemeName = name

    -- 触发主题变更事件
    Event.emit(nil, Event.EventType.CUSTOM .. "_theme_changed", {
        oldTheme = oldTheme,
        oldThemeName = oldThemeName,
        newTheme = theme,
        newThemeName = name,
    })

    return true
end
--[[
    获取当前主题名称
    @return string
]]
function _M.getCurrentThemeName()
    return currentThemeName
end
--[[
    获取当前主题
    @return table
]]
function _M.getCurrentTheme()
    return currentTheme
end
--============================================
-- 主题过渡动画
--============================================
--[[
    使用过渡动画切换主题
    @param name string 目标主题名称
    @param options table 过渡选项
        - type: 过渡类型
        - duration: 过渡时长（毫秒）
        - easing: 缓动函数名称
        - onStart: 开始回调
        - onUpdate: 更新回调 (progress)
        - onComplete: 完成回调
]]
function _M.transitionTo(name, options)
    options = options or {}

    local theme = themes[name]
    if not theme then
        return false
    end

    -- 如果当前正在过渡，先取消
    if transitionState.active then
        _M.cancelTransition()
    end

    -- 设置过渡状态
    transitionState.active = true
    transitionState.type = options.type or _M.TransitionType.FADE
    transitionState.duration = options.duration or currentTheme.animations.duration.normal
    transitionState.startTime = os.time() * 1000  -- Lua 5.4+ 支持 ms
    transitionState.fromTheme = currentTheme
    transitionState.toTheme = theme

    -- 缓动函数
    local easingName = options.easing or currentTheme.animations.easing or "ease-in-out"
    transitionState.easingFunc = EasingFunctions[easingName] or EasingFunctions.linear

    -- 回调
    animationCallbacks.onStart = options.onStart
    animationCallbacks.onUpdate = options.onUpdate
    animationCallbacks.onComplete = options.onComplete

    -- 触发开始事件
    if animationCallbacks.onStart then
        animationCallbacks.onStart()
    end

    Event.emit(nil, Event.EventType.CUSTOM .. "_theme_transition_start", {
        fromTheme = transitionState.fromTheme,
        toTheme = theme,
        duration = transitionState.duration,
        type = transitionState.type,
    })

    return true
end
--[[
    取消过渡动画
]]
function _M.cancelTransition()
    if not transitionState.active then return end

    transitionState.active = false

    if animationCallbacks.onComplete then
        animationCallbacks.onComplete()
    end

    Event.emit(nil, Event.EventType.CUSTOM .. "_theme_transition_cancel", {})

    -- 清理回调
    animationCallbacks = {}
end
--[[
    获取过渡进度
    @return number 进度（0-1）
]]
function _M.getTransitionProgress()
    if not transitionState.active then
        return transitionState.progress
    end

    local elapsed = os.time() * 1000 - transitionState.startTime
    local progress = math.min(1, elapsed / transitionState.duration)

    -- 应用缓动函数
    transitionState.progress = transitionState.easingFunc(progress)

    return transitionState.progress
end
--[[
    检查过渡是否在进行
    @return boolean
]]
function _M.isTransitionActive()
    return transitionState.active
end
--[[
    更新过渡状态（每帧调用）
    @return boolean 是否仍在过渡中
]]
function _M.updateTransition()
    if not transitionState.active then
        return false
    end

    local progress = _M.getTransitionProgress()

    -- 触发更新回调
    if animationCallbacks.onUpdate then
        animationCallbacks.onUpdate(progress)
    end

    -- 检查是否完成
    if progress >= 1 then
        -- 应用最终主题
        currentTheme = transitionState.toTheme
        currentThemeName = transitionState.toTheme.name

        transitionState.active = false
        transitionState.progress = 0

        -- 触发完成回调
        if animationCallbacks.onComplete then
            animationCallbacks.onComplete()
        end

        Event.emit(nil, Event.EventType.CUSTOM .. "_theme_transition_end", {
            newTheme = currentTheme,
            newThemeName = currentThemeName,
        })

        -- 清理回调
        animationCallbacks = {}

        return false
    end

    return true
end
--============================================
-- 主题插值
--============================================
--[[
    在两个主题之间插值
    @param fromTheme table 起始主题
    @param toTheme table 目标主题
    @param progress number 进度（0-1）
    @return table 插值后的主题
]]
function _M.interpolateThemes(fromTheme, toTheme, progress)
    local result = {
        name = toTheme.name,
        type = toTheme.type,
        displayName = toTheme.displayName,
        colors = {},
        shadows = {},
        borderRadius = {},
        fonts = {},
        spacing = {},
        animations = toTheme.animations,
    }

    -- 插值颜色
    for key, fromColor in pairs(fromTheme.colors) do
        local toColor = toTheme.colors[key]
        if fromColor and toColor then
            result.colors[key] = {
                r = math.floor(fromColor.r + (toColor.r - fromColor.r) * progress + 0.5),
                g = math.floor(fromColor.g + (toColor.g - fromColor.g) * progress + 0.5),
                b = math.floor(fromColor.b + (toColor.b - fromColor.b) * progress + 0.5),
                a = fromColor.a + (toColor.a - fromColor.a) * progress,
                key = string.format("#%02X%02X%02X",
                    math.floor(fromColor.r + (toColor.r - fromColor.r) * progress + 0.5),
                    math.floor(fromColor.g + (toColor.g - fromColor.g) * progress + 0.5),
                    math.floor(fromColor.b + (toColor.b - fromColor.b) * progress + 0.5)
                ),
            }
        end
    end

    -- 复制其他属性（不做插值）
    for key, val in pairs(toTheme.shadows) do
        if type(val) == "table" then
            result.shadows[key] = {}
            for k, v in pairs(val) do
                if type(v) == "number" then
                    result.shadows[key][k] = fromTheme.shadows[key] and
                        fromTheme.shadows[key][k] or v
                    result.shadows[key][k] = result.shadows[key][k] +
                        (v - result.shadows[key][k]) * progress
                else
                    result.shadows[key][k] = v
                end
            end
        else
            result.shadows[key] = val
        end
    end

    result.borderRadius = toTheme.borderRadius
    result.fonts = toTheme.fonts
    result.spacing = toTheme.spacing

    return result
end
--[[
    获取当前插值主题（用于过渡中）
    @return table
]]
function _M.getInterpolatedTheme()
    if not transitionState.active then
        return currentTheme
    end

    return _M.interpolateThemes(
        transitionState.fromTheme,
        transitionState.toTheme,
        transitionState.progress
    )
end
--============================================
-- 主题颜色快捷访问
--============================================
--[[
    获取当前主题的颜色
    @param key string 颜色键
    @return table 颜色对象
]]
function _M.getColor(key)
    if not currentTheme then return Style.color(0, 0, 0) end
    return currentTheme.colors[key] or Style.color(0, 0, 0)
end
--[[
    获取多个颜色
    @param ... string 颜色键列表
    @return ... 颜色对象
]]
function _M.getColors(...)
    local colors = {}
    for _, key in ipairs({...}) do
        table.insert(colors, _M.getColor(key))
    end
    return table.unpack(colors)
end
--============================================
-- 自定义缓动函数
--============================================
--[[
    注册自定义缓动函数
    @param name string 函数名称
    @param func function 缓动函数 f(t) -> number
]]
function _M.registerEasingFunction(name, func)
    EasingFunctions[name] = func
end
--============================================
-- 初始化
--============================================
-- 注册内置主题
_M.registerTheme(_M.LightTheme)
_M.registerTheme(_M.DarkTheme)
-- 设置默认主题
_M.setTheme(defaultTheme)
return _M
