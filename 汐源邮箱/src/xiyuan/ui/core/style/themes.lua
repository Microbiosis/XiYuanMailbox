--[[
    Theme Definitions
    主题定义模块

    @version 1.1.0
]]
local _M = {}
-- 延迟加载颜色模块
local ColorModule = nil
local function getColors()
    if not ColorModule then
        ColorModule = require("xiyuan.ui.core.style.colors")
    end
    return ColorModule
end
-- 延迟加载选择器模块
local SelectorModule = nil
local function getSelectors()
    if not SelectorModule then
        SelectorModule = require("xiyuan.ui.core.style.selectors")
    end
    return SelectorModule
end
--============================================
-- 主题
--============================================
--[[
    创建主题
    @param name string 主题名称
    @return table 主题对象
]]
function _M.newTheme(name)
    return {
        name = name,
        stylesheet = getSelectors().new_stylesheet(),
        variables = {},  -- CSS 变量
    }
end
--[[
    主题变量
    @param theme table 主题
    @param name string 变量名
    @param value any 值
]]
function _M.themeVariable(theme, name, value)
    theme.variables["--" .. name] = value
end
--============================================
-- 暗色主题
--============================================
--[[
    创建暗色主题
    @return table 主题
]]
function _M.darkTheme()
    local color = getColors().color

    local theme = _M.newTheme("dark")
    local ss = theme.stylesheet

    -- 基础样式
    ss:rule("Widget", {
        backgroundColor = color(30, 30, 30),
        color = color(255, 255, 255),
    })

    -- 按钮
    ss:rule("Button", {
        backgroundColor = color(60, 60, 60),
        color = color(255, 255, 255),
        borderColor = color(100, 100, 100),
    })

    ss:rule("Button:hover", {
        backgroundColor = color(80, 80, 80),
    })

    ss:rule("Button:disabled", {
        backgroundColor = color(40, 40, 40),
        color = color(100, 100, 100),
    })

    -- 输入框
    ss:rule("Input", {
        backgroundColor = color(20, 20, 20),
        color = color(255, 255, 255),
        borderColor = color(80, 80, 80),
    })

    -- 列表
    ss:rule("List", {
        backgroundColor = color(25, 25, 25),
        borderColor = color(60, 60, 60),
    })

    ss:rule("ListItem", {
        backgroundColor = color(30, 30, 30),
    })

    ss:rule("ListItem:hover", {
        backgroundColor = color(40, 40, 40),
    })

    ss:rule("ListItem:selected", {
        backgroundColor = color(0, 80, 150),
    })

    return theme
end
--============================================
-- 亮色主题
--============================================
--[[
    创建亮色主题
    @return table 主题
]]
function _M.lightTheme()
    local color = getColors().color

    local theme = _M.newTheme("light")
    local ss = theme.stylesheet

    -- 基础样式
    ss:rule("Widget", {
        backgroundColor = color(255, 255, 255),
        color = color(0, 0, 0),
    })

    -- 按钮
    ss:rule("Button", {
        backgroundColor = color(240, 240, 240),
        color = color(0, 0, 0),
        borderColor = color(200, 200, 200),
    })

    ss:rule("Button:hover", {
        backgroundColor = color(230, 230, 230),
    })

    -- 输入框
    ss:rule("Input", {
        backgroundColor = color(255, 255, 255),
        color = color(0, 0, 0),
        borderColor = color(200, 200, 200),
    })

    -- 列表
    ss:rule("List", {
        backgroundColor = color(255, 255, 255),
        borderColor = color(220, 220, 220),
    })

    return theme
end
return _M
