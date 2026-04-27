--[[
    xiyuan.ui - UI Module Entry
    xiyuan.ui - UI模块入口

    Entry point for all UI modules
    所有UI模块的入口
    Author: Microbiosis (明微)
]]
local _M = {}
-- 加载核心模块
_M.Base = require("xiyuan.ui.core.base")
_M.Event = require("xiyuan.ui.core.event")
_M.Style = require("xiyuan.ui.core.style")
_M.Layout = require("xiyuan.ui.core.layout")
_M.Renderer = require("xiyuan.ui.core.renderer")
_M.Theme = require("xiyuan.ui.core.theme")
-- 平台
_M.TUI = require("xiyuan.ui.platform.tui")
_M.Web = require("xiyuan.ui.platform.web")
-- 控件
_M.Window = require("xiyuan.ui.widgets.window")
_M.Panel = require("xiyuan.ui.widgets.panel")
_M.Button = require("xiyuan.ui.widgets.button")
_M.Label = require("xiyuan.ui.widgets.label")
_M.Input = require("xiyuan.ui.widgets.input")
_M.List = require("xiyuan.ui.widgets.list")
_M.Mailbox = require("xiyuan.ui.widgets.mailbox")
-- 新增控件
_M.TreeView = require("xiyuan.ui.widgets.treeview")
_M.TableView = require("xiyuan.ui.widgets.tableview")
_M.TabControl = require("xiyuan.ui.widgets.tabcontrol")
-- 界面
_M.InboxScreen = require("xiyuan.ui.screens.inbox")
_M.ComposeScreen = require("xiyuan.ui.screens.compose")
_M.SettingsScreen = require("xiyuan.ui.screens.settings")
-- 主题
_M.DefaultTheme = require("xiyuan.ui.themes.default")
_M.DarkTheme = require("xiyuan.ui.themes.dark")
-- 插件系统 / Plugin System
_M.PluginManager = require("xiyuan.ui.plugin_manager")
-- 窗口管理器 / Window Manager
_M.WindowManager = require("xiyuan.ui.window_manager")
return _M
