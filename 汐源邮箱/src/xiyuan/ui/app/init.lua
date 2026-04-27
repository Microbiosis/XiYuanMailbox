--[[
    App Module - Unified Entry Point
    App 模块 - 统一入口

    新架构: 所有子模块通过此入口导出，不再引用旧 API。

    Usage:
        local app = require("xiyuan.ui.app")
        local cli = app.cli
        local tui = app.tui
]]
local _M = {}
-- 懒加载子模块
local _cli = nil
local _tui = nil
local _config_loader = nil
local _lifecycle = nil
--- 获取 cli 模块
---@return table cli 模块
function _M.cli()
    if not _cli then
        _cli = require("xiyuan.ui.app.cli")
    end
    return _cli
end
--- 获取 tui 模块
---@return table tui 模块
function _M.tui()
    if not _tui then
        _tui = require("xiyuan.ui.app.tui")
    end
    return _tui
end
--- 获取 config_loader 模块
---@return table config_loader 模块
function _M.config_loader()
    if not _config_loader then
        _config_loader = require("xiyuan.ui.app.config_loader")
    end
    return _config_loader
end
--- 获取 lifecycle 模块
---@return table lifecycle 模块
function _M.lifecycle()
    if not _lifecycle then
        _lifecycle = require("xiyuan.ui.app.lifecycle")
    end
    return _lifecycle
end
-- 预加载模块
local _preloaded = {
    cli = require("xiyuan.ui.app.cli"),
    tui = require("xiyuan.ui.app.tui"),
    config_loader = require("xiyuan.ui.app.config_loader"),
    lifecycle = require("xiyuan.ui.app.lifecycle"),
}
_M.cli = _preloaded.cli
_M.tui = _preloaded.tui
_M.config_loader = _preloaded.config_loader
_M.lifecycle = _preloaded.lifecycle
-- UI 组件
local Base = require("xiyuan.ui.core.base")
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
local Layout = require("xiyuan.ui.core.layout")
-- UI 组件
local Window = require("xiyuan.ui.widgets.window")
local Panel = require("xiyuan.ui.widgets.panel")
local Button = require("xiyuan.ui.widgets.button")
local Label = require("xiyuan.ui.widgets.label")
local Input = require("xiyuan.ui.widgets.input")
local List = require("xiyuan.ui.widgets.list")
local Mailbox = require("xiyuan.ui.widgets.mailbox")
-- 屏幕
local InboxScreen = require("xiyuan.ui.screens.inbox")
local ComposeScreen = require("xiyuan.ui.screens.compose")
local SettingsScreen = require("xiyuan.ui.screens.settings")
-- 主题
local DefaultTheme = require("xiyuan.ui.themes.default")
local DarkTheme = require("xiyuan.ui.themes.dark")
-- 重新导出 UI 组件
_M.Base = Base
_M.Event = Event
_M.Style = Style
_M.Layout = Layout
_M.Window = Window
_M.Panel = Panel
_M.Button = Button
_M.Label = Label
_M.Input = Input
_M.List = List
_M.Mailbox = Mailbox
_M.InboxScreen = InboxScreen
_M.ComposeScreen = ComposeScreen
_M.SettingsScreen = SettingsScreen
_M.DefaultTheme = DefaultTheme
_M.DarkTheme = DarkTheme
-- 屏幕类型
_M.ScreenType = {
    INBOX = "inbox",
    COMPOSE = "compose",
    SETTINGS = "settings"
}
-- App 类
local App = {}
App.__index = App
_M.App = App
-- 版本
local version = require("xiyuan.version")
--- 创建 GUI 应用
---@param options table 配置选项
---@return App 应用实例
function _M.new(options)
    local app = setmetatable({}, App)

    app.options = options or {}
    app.screenWidth = app.options.width or 120
    app.screenHeight = app.options.height or 40
    app.themeName = app.options.theme or "dark"
    app.title = app.options.title or (version.NAME_CN .. " " .. version.VERSION)

    app.running = false
    app.paused = false
    app.currentScreen = _M.ScreenType.INBOX
    app.theme = nil
    app.window = nil
    app.screen = nil
    app.screens = {}
    app.renderer = nil
    app.screenBuffer = nil
    app.lastTime = 0
    app.deltaTime = 0
    app.fps = 0
    app.frameCount = 0
    app.fpsUpdateTime = 0
    app.mails = {}
    app.drafts = {}
    app.accounts = {}
    app.currentAccount = nil
    app.inputState = {
        mouseX = 0,
        mouseY = 0,
        mouseButtons = {},
        keys = {}
    }
    app.focusedWidget = nil
    app.hoveredWidget = nil
    app.needsRender = true

    app.lifecycle = _preloaded.lifecycle.setup_standard_hooks(app)

    return app
end
-- 委托生命周期方法
App.init = function(self) return self.lifecycle:init() end
App.run = function(self) return self.lifecycle:run() end
App.pause = function(self) return self.lifecycle:pause() end
App.resume = function(self) return self.lifecycle:resume() end
App.shutdown = function(self) return self.lifecycle:stop() end
-- 版本信息
_M._VERSION = "1.0.0"
return _M
