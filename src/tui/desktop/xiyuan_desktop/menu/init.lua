--[[
  xiyuan_desktop/menu/init.lua - 桌面菜单系统

  提供菜单栏、上下文菜单、弹出菜单等桌面菜单组件
]]

local xiyuan_desktop_menu = {
    version = "2.0.0",
}

-- 菜单项类型
local ITEM_TYPES = {
    ACTION = "action",       -- 普通动作
    CHECK = "check",         -- 复选菜单项
    RADIO = "radio",         -- 单选菜单项
    SEPARATOR = "separator", -- 分隔线
    SUBMENU = "submenu",     -- 子菜单
}

-- 加载子模块
local MenuBar = require("xiyuan_desktop.menu.menubar")
local ContextMenu = require("xiyuan_desktop.menu.context_menu")

xiyuan_desktop_menu.ITEM_TYPES = ITEM_TYPES
xiyuan_desktop_menu.MenuBar = MenuBar
xiyuan_desktop_menu.ContextMenu = ContextMenu

return xiyuan_desktop_menu
