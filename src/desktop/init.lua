---
--- 汐源邮箱桌面界面层入口
---

local _M = {}

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Desktop"
_M._DESCRIPTION = "汐源邮箱桌面用户界面"

-- ============================================
-- 子模块
-- ============================================

_M.Desktop = require("desktop.xiyuan_desktop.desktop")
_M.Application = require("desktop.xiyuan_desktop.application")
_M.Window = require("desktop.xiyuan_desktop.window")

-- 布局
_M.Box = require("desktop.xiyuan_desktop.layout.box")
_M.HBox = require("desktop.xiyuan_desktop.layout.hbox")
_M.VBox = require("desktop.xiyuan_desktop.layout.vbox")
_M.Grid = require("desktop.xiyuan_desktop.layout.grid")
_M.ScrollView = require("desktop.xiyuan_desktop.layout.scroll_view")

-- 组件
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

-- ============================================
-- 快捷方法
-- ============================================

--- 创建应用
function _M.create_app(options)
    return _M.Application.create(options)
end

--- 创建窗口
function _M.create_window(options)
    return _M.Window.create(options)
end

--- 创建按钮
function _M.create_button(options)
    return _M.Button.create(options)
end

--- 创建标签
function _M.create_label(options)
    return _M.Label.create(options)
end

--- 创建输入框
function _M.create_input(options)
    return _M.Input.create(options)
end

--- 创建列表
function _M.create_list(options)
    return _M.List.create(options)
end

--- 创建树形视图
function _M.create_tree(options)
    return _M.Tree.create(options)
end

--- 创建菜单栏
function _M.create_menu_bar(options)
    return _M.MenuBar.create(options)
end

--- 创建工具栏
function _M.create_tool_bar(options)
    return _M.ToolBar.create(options)
end

--- 创建状态栏
function _M.create_status_bar(options)
    return _M.StatusBar.create(options)
end

--- 创建水平布局
function _M.create_hbox(options)
    return _M.HBox.create(options)
end

--- 创建垂直布局
function _M.create_vbox(options)
    return _M.VBox.create(options)
end

--- 创建网格布局
function _M.create_grid(options)
    return _M.Grid.create(options)
end

--- 运行应用
function _M.run(options)
    local app = _M.create_app(options)
    return app:run()
end

return _M
