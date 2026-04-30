--[[
index.lua - XiYuan Mailbox 主题层

汐源邮箱 - 潮汐之源，连接无限

主题层索引模块，统一导出所有主题相关模块。
]]

local XiYuanTheme = require("xiyan.theme.XiYuanTheme")
local XiYuanThemeEditor = require("xiyan.theme.XiYuanThemeEditor")

return {
    -- 核心类
    Theme = XiYuanTheme,
    ThemeEditor = XiYuanThemeEditor,

    -- 工厂函数
    new_theme_manager = function(options)
        return XiYuanTheme.new(options)
    end,

    new_theme_editor = function(options)
        return XiYuanThemeEditor.new(options)
    end,

    -- 主题类型
    TYPE = XiYuanTheme.TYPE,
}
