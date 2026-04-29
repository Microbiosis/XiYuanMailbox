---
--- 汐源邮箱桌面层 - 主入口
---

local _M = {}

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Desktop"
_M._DESCRIPTION = "汐源邮箱桌面用户界面层"

-- ============================================
-- 子模块
-- ============================================

_M.Application = require("desktop.xiyuan_desktop.application")
_M.Window = require("desktop.xiyuan_desktop.window")

-- 布局
_M.Box = require("desktop.xiyuan_desktop.layout.box")
_M.HBox = require("desktop.xiyuan_desktop.layout.hbox")
_M.VBox = require("desktop.xiyuan_desktop.layout.vbox")
_M.Grid = require("desktop.xiyuan_desktop.layout.grid")
_M.ScrollView = require("desktop.xiyuan_desktop.layout.scroll_view")

-- 组件
_M.Widget = require("desktop.xiyuan_desktop.widget.widget")
_M.Button = require("desktop.xiyuan_desktop.widget.button")
_M.Label = require("desktop.xiyuan_desktop.widget.label")
_M.Input = require("desktop.xiyuan_desktop.widget.input")
_M.TextArea = require("desktop.xiyuan_desktop.widget.text_area")
_M.List = require("desktop.xiyuan_desktop.widget.list")
_M.Tree = require("desktop.xiyuan_desktop.widget.tree")
_M.MenuBar = require("desktop.xiyuan_desktop.widget.menu_bar")
_M.ToolBar = require("desktop.xiyuan_desktop.widget.tool_bar")
_M.StatusBar = require("desktop.xiyuan_desktop.widget.status_bar")

-- 主题
_M.Theme = require("desktop.xiyuan_desktop.theme.theme")

return _M
