--[[
  xiyuan_desktop - 汐源邮箱桌面界面模块

  提供原生桌面 GUI 支持
]]

local M = {}

-- 模块信息
M._VERSION = "1.0.0"
M._NAME = "xiyuan_desktop"
M._DESCRIPTION = "XiYuan Mailbox Desktop Interface"

-- 子模块
M.Application = require("xiyuan_desktop.application")
M.Window = require("xiyuan_desktop.window")
M.Layout = require("xiyuan_desktop.layout")
M.Widget = require("xiyuan_desktop.widget")
M.Menu = require("xiyuan_desktop.menu")
M.Toolbar = require("xiyuan_desktop.toolbar")
M.Shortcut = require("xiyuan_desktop.shortcut")
M.Theme = require("xiyuan_desktop.theme")
M.Storage = require("xiyuan_desktop.storage")
M.EventBus = require("xiyuan_desktop.event_bus")

-- 初始化
function M.init(options)
    options = options or {}

    -- 初始化主题
    M.Theme.init(options.theme)

    -- 初始化存储
    M.Storage.init(options.storage)

    -- 初始化事件总线
    M.EventBus.init()

    return M
end

-- 创建应用
function M.create_application(options)
    return M.Application.new(options)
end

return M
