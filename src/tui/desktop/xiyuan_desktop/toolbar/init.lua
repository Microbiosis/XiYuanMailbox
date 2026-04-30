--[[
  xiyuan_desktop/toolbar/init.lua - 工具栏系统

  提供工具栏、工具按钮、分隔符等桌面工具栏组件
]]

local xiyuan_desktop_toolbar = {
    version = "2.0.0",
}

-- 加载子模块
local Toolbar = require("xiyuan_desktop.toolbar.toolbar")
local ToolButton = require("xiyuan_desktop.toolbar.tool_button")
local Separator = require("xiyuan_desktop.toolbar.separator")

xiyuan_desktop_toolbar.Toolbar = Toolbar
xiyuan_desktop_toolbar.ToolButton = ToolButton
xiyuan_desktop_toolbar.Separator = Separator

return xiyuan_desktop_toolbar
