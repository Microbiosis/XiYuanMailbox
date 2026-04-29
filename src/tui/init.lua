---
--- 汐源邮箱 TUI 模块入口
---

local _M = {}

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan TUI"
_M._DESCRIPTION = "汐源邮箱终端用户界面"

-- ============================================
-- 子模块
-- ============================================

_M.TUI = require("tui.xiyuan_tui.tui")
_M.Screen = require("tui.xiyuan_tui.screen")
_M.Window = require("tui.xiyuan_tui.window")
_M.Panel = require("tui.xiyuan_tui.panel.panel")
_M.Widget = require("tui.xiyuan_tui.widget")
_M.Style = require("tui.xiyuan_tui.style")
_M.Component = require("tui.xiyuan_tui.component")

-- ============================================
-- 快捷方法
-- ============================================

--- 创建 TUI 应用
function _M.create_app(options)
    return _M.TUI.create(options)
end

--- 创建窗口
function _M.create_window(options)
    return _M.Window.create(options)
end

--- 创建面板
function _M.create_panel(options)
    return _M.Panel.create(options)
end

--- 创建按钮
function _M.create_button(options)
    return _M.Component.create_button(options)
end

--- 创建标签
function _M.create_label(options)
    return _M.Component.create_label(options)
end

--- 创建列表
function _M.create_list(options)
    return _M.Component.create_list(options)
end

--- 创建输入框
function _M.create_input(options)
    return _M.Component.create_input(options)
end

--- 解析按键名称
function _M.parse_key(key)
    return _M.Widget.parse_key(key)
end

--- 获取键名
function _M.get_key_name(ch, mod)
    return _M.Widget.get_key_name(ch, mod)
end

return _M
