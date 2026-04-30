--[[
  xiyuan_widget/init.lua - UI 组件库

  通用桌面 UI 组件库，提供各种可复用的 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")
local Button = require("src.ui.xiyuan_widget.button")
local Label = require("src.ui.xiyuan_widget.label")
local Input = require("src.ui.xiyuan_widget.input")
local List = require("src.ui.xiyuan_widget.list")
local Dialog = require("src.ui.xiyuan_widget.dialog")
local CheckBox = require("src.ui.xiyuan_widget.checkbox")
local ComboBox = require("src.ui.xiyuan_widget.combobox")
local Tree = require("src.ui.xiyuan_widget.tree")

local Widgets = {
    -- 版本
    VERSION = "1.0.0",

    -- 组件类
    Widget = Widget,
    Button = Button,
    Label = Label,
    Input = Input,
    List = List,
    Dialog = Dialog,
    CheckBox = CheckBox,
    ComboBox = ComboBox,
    Tree = Tree,
}

-- 工厂函数

function Widgets.button(options)
    return Button.new(options)
end

function Widgets.label(options)
    return Label.new(options)
end

function Widgets.input(options)
    return Input.new(options)
end

function Widgets.list(options)
    return List.new(options)
end

function Widgets.dialog(options)
    return Dialog.new(options)
end

function Widgets.checkbox(options)
    return CheckBox.new(options)
end

function Widgets.combobox(options)
    return ComboBox.new(options)
end

function Widgets.tree(options)
    return Tree.new(options)
end

-- 预设对话框

function Widgets.message(title, message, buttons)
    return Dialog.message({
        title = title,
        message = message,
        buttons = buttons,
    })
end

function Widgets.confirm(title, message)
    return Dialog.confirm({
        title = title,
        message = message,
    })
end

function Widgets.alert(title, message)
    return Dialog.alert({
        title = title,
        message = message,
    })
end

function Widgets.error(title, message)
    return Dialog.error({
        title = title,
        message = message,
    })
end

-- 容器类

-- 垂直布局
local BoxLayout = require("src.ui.xiyuan_widget.box_layout")
Widgets.VBox = BoxLayout.VBox
Widgets.HBox = BoxLayout.HBox
Widgets.vbox = BoxLayout.vbox
Widgets.hbox = BoxLayout.hbox

-- 网格布局
local GridLayout = require("src.ui.xiyuan_widget.grid_layout")
Widgets.GridLayout = GridLayout.GridLayout
Widgets.grid_layout = GridLayout.grid_layout

-- 滚动视图
local ScrollView = require("src.ui.xiyuan_widget.scroll_view")
Widgets.ScrollView = ScrollView.ScrollView
Widgets.scroll_view = ScrollView.scroll_view

-- 面板
local Panel = require("src.ui.xiyuan_widget.panel")
Widgets.Panel = Panel.Panel
Widgets.panel = Panel.panel

-- Tab 控件
local TabControl = require("src.ui.xiyuan_widget.tab_control")
Widgets.TabControl = TabControl.TabControl
Widgets.TabPage = TabControl.TabPage
Widgets.tab_control = TabControl.tab_control

-- 分割器
local Splitter = require("src.ui.xiyuan_widget.splitter")
Widgets.Splitter = Splitter.Splitter
Widgets.splitter = Splitter.splitter

-- 进度条
local ProgressBar = require("src.ui.xiyuan_widget.progress_bar")
Widgets.ProgressBar = ProgressBar.ProgressBar
Widgets.progress_bar = ProgressBar.progress_bar

-- 工具提示
local Tooltip = require("src.ui.xiyuan_widget.tooltip")
Widgets.Tooltip = Tooltip.Tooltip
Widgets.tooltip = Tooltip.tooltip

-- 菜单
local Menu = require("src.ui.xiyuan_widget.menu")
Widgets.Menu = Menu.Menu
Widgets.MenuItem = Menu.MenuItem
Widgets.MenuBar = Menu.MenuBar
Widgets.menu = Menu.menu
Widgets.menu_bar = Menu.menu_bar

return Widgets
