--[[
  theme/init.lua - 主题模块入口

  导出主题相关的类和函数
]]

local ThemeManager = require("src.tui.desktop.xiyuan_desktop.theme.manager")

-- 加载内置主题
local light = require("src.tui.desktop.xiyuan_desktop.theme.light")
local dark = require("src.tui.desktop.xiyuan_desktop.theme.dark")

-- 导出
return {
    ThemeManager = ThemeManager,
    themes = {
        light = light,
        dark = dark,
    },
}
