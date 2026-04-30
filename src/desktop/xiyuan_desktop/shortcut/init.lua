--[[
  xiyuan_desktop/shortcut/init.lua - 快捷键系统

  提供快捷键管理、绑定和冲突检测等桌面快捷键组件
]]

local xiyuan_desktop_shortcut = {
    version = "2.0.0",
}

-- 加载子模块
local ShortcutManager = require("xiyuan_desktop.shortcut.shortcut_manager")
local KeyBinding = require("xiyuan_desktop.shortcut.key_binding")
local ShortcutRegistry = require("xiyuan_desktop.shortcut.shortcut_registry")

xiyuan_desktop_shortcut.ShortcutManager = ShortcutManager
xiyuan_desktop_shortcut.KeyBinding = KeyBinding
xiyuan_desktop_shortcut.ShortcutRegistry = ShortcutRegistry

return xiyuan_desktop_shortcut
