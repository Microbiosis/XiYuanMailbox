--[[
    GUI Style System
    GUI 样式系统主入口

    整合所有样式子模块，提供统一的样式系统接口

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符

    Inspired by tekUI and CSS cascading style system
    借鉴 tekUI 和 CSS 的样式级联系统
    Supports: Style rules, inheritance, computed styles
    支持：样式规则、继承、计算样式
    @version 1.1.0  -- Lua 5.5 optimized
]]
-- 加载子模块
local ColorModule = require("xiyuan.ui.core.style.colors")
local SelectorModule = require("xiyuan.ui.core.style.selectors")
local ThemeModule = require("xiyuan.ui.core.style.themes")
local AnimationModule = require("xiyuan.ui.core.style.animations")
-- 创建主模块表
local _M = {}
--============================================
-- 从颜色模块导出
--============================================
_M.color = ColorModule.color
_M.colorFromHex = ColorModule.colorFromHex
_M.blendColors = ColorModule.blendColors
_M.Colors = ColorModule.Colors
_M.resolveColor = ColorModule.resolveColor
_M.resolveBorderColor = ColorModule.resolveBorderColor
--============================================
-- 从选择器模块导出
--============================================
_M.FlexDirection = SelectorModule.FlexDirection
_M.FlexWrap = SelectorModule.FlexWrap
_M.JustifyContent = SelectorModule.JustifyContent
_M.AlignItems = SelectorModule.AlignItems
_M.TextAlign = SelectorModule.TextAlign
_M.Display = SelectorModule.Display
_M.Position = SelectorModule.Position
_M.rule = SelectorModule.rule
_M.compute_specificity = SelectorModule.compute_specificity
_M.new_stylesheet = SelectorModule.new_stylesheet
_M.Stylesheet = SelectorModule.Stylesheet
--============================================
-- 从主题模块导出
--============================================
_M.newTheme = ThemeModule.newTheme
_M.themeVariable = ThemeModule.themeVariable
_M.darkTheme = ThemeModule.darkTheme
_M.lightTheme = ThemeModule.lightTheme
--============================================
-- 从动画模块导出
--============================================
_M.registerEasingFunction = AnimationModule.registerEasingFunction
_M.getEasingFunction = AnimationModule.getEasingFunction
_M.EasingFunctions = AnimationModule.EasingFunctions
_M.keyframe = AnimationModule.keyframe
_M.keyframeAnimation = AnimationModule.keyframeAnimation
_M.transition = AnimationModule.transition
_M.startTransition = AnimationModule.startTransition
_M.updateTransitions = AnimationModule.updateTransitions
_M.cancelAllTransitions = AnimationModule.cancelAllTransitions
_M.interpolateValue = AnimationModule.interpolateValue
--============================================
-- 样式计算
--============================================
-- 可继承属性定义
local InheritableProps = {
    color = true,
    fontSize = true,
    fontFamily = true,
    fontWeight = true,
    textAlign = true,
    lineHeight = true,
}
-- 元素类型默认样式
local TypeDefaults = {
    Widget = {
        backgroundColor = _M.Colors.TRANSPARENT,
        color = _M.Colors.BLACK,
        fontSize = 14,
        padding = 0,
        margin = 0,
    },
    Button = {
        backgroundColor = _M.Colors.LIGHT_GRAY,
        color = _M.Colors.BLACK,
        padding = { top = 8, right = 16, bottom = 8, left = 16 },
        border = { width = 1, color = _M.Colors.GRAY },
    },
    Label = {
        color = _M.Colors.BLACK,
        fontSize = 14,
    },
    Input = {
        backgroundColor = _M.Colors.WHITE,
        color = _M.Colors.BLACK,
        border = { width = 1, color = _M.Colors.GRAY },
        padding = { top = 4, right = 8, bottom = 4, left = 8 },
    },
    List = {
        backgroundColor = _M.Colors.WHITE,
        border = { width = 1, color = _M.Colors.GRAY },
    },
}
--[[
    应用默认样式
    @param styles table 样式表
    @param element table 元素
]]
function _M.applyDefaultStyles(styles, element)
    local defaults = TypeDefaults[element.type] or TypeDefaults.Widget
    if defaults then
        for k, v in pairs(defaults) do
            styles[k] = v
        end
    end
end
--[[
    计算继承属性
    @param styles table 样式表
    @param element table 元素
]]
function _M.computeInherited(styles, element)
    if not element.parent or not element.parent.properties then return end

    for prop, _ in pairs(InheritableProps) do
        if styles[prop] == nil and element.parent.properties[prop] ~= nil then
            styles[prop] = element.parent.properties[prop]
        end
    end
end
--[[
    解析样式值
    @param styles table 样式表
]]
function _M.resolveStyleValues(styles)
    styles.color = ColorModule.resolveColor(styles.color)
    styles.backgroundColor = ColorModule.resolveColor(styles.backgroundColor)

    if styles.border then
        styles.border = ColorModule.resolveBorderColor(styles.border)
    end
end
--[[
    计算元素的最终样式
    @param element table 元素
    @param stylesheet table 样式表
    @return table 计算后的样式
]]
function _M.computeStyle(element, stylesheet)
    local styles = {}

    -- 1. 用户代理默认样式
    _M.applyDefaultStyles(styles, element)

    -- 2. 样式表规则（按优先级级联）
    if stylesheet then
        local matched = stylesheet:matchRules(element)
        for _, rule in ipairs(matched) do
            for k, v in pairs(rule.declarations) do
                styles[k] = v
            end
        end
    end

    -- 3. 元素内联样式
    if element.style then
        for k, v in pairs(element.style) do
            styles[k] = v
        end
    end

    -- 4. 计算继承属性
    _M.computeInherited(styles, element)

    -- 5. 解析值（如颜色引用、计算值）
    _M.resolveStyleValues(styles)

    return styles
end
--============================================
-- 子模块引用（用于直接访问）
--============================================
_M.colors = ColorModule
_M.selectors = SelectorModule
_M.themes = ThemeModule
_M.animations = AnimationModule
return _M
