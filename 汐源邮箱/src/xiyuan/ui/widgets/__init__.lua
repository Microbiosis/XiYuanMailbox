--[[
    GUI Widget Layer Initialization
    GUI 控件层初始化

    Exports all widgets
    导出所有控件
]]
local _M = {}
-- 控件
_M.Window = require("xiyuan.ui.widgets.window")
_M.Button = require("xiyuan.ui.widgets.button")
_M.Input = require("xiyuan.ui.widgets.input")
_M.List = require("xiyuan.ui.widgets.list")
_M.Label = require("xiyuan.ui.widgets.label")
_M.Panel = require("xiyuan.ui.widgets.panel")
_M.Mailbox = require("xiyuan.ui.widgets.mailbox")
-- Mailbox 子模块
_M.MailList = _M.Mailbox.MailList
_M.MailPreview = _M.Mailbox.MailPreview
_M.MailboxSidebar = _M.Mailbox.MailboxSidebar
return _M
