--[[
  xiyuan_tui - 汐源邮箱 TUI 模块

  提供终端用户界面（Terminal UI）
]]

local M = {}

-- 模块信息
M._VERSION = "2.0.0"
M._NAME = "xiyuan_tui"
M._DESCRIPTION = "XiYuan Mailbox Terminal UI"

-- 子模块
M.TUI = require("tui.xiyuan_tui.tui")
M.Widget = require("tui.xiyuan_tui.widget")
M.Layout = require("tui.xiyuan_tui.layout")
M.Input = require("tui.xiyuan_tui.input")
M.Panel = require("tui.xiyuan_tui.panel")
M.Component = require("tui.xiyuan_tui.component")
M.Window = require("tui.xiyuan_tui.window")
M.Theme = require("tui.xiyuan_tui.theme")

-- 组件别名
M.MailList = require("tui.xiyuan_tui.component.maillist")
M.MailView = require("tui.xiyuan_tui.component.mailview")
M.FolderList = require("tui.xiyuan_tui.component.folderlist")

-- 初始化
function M.init(options)
    options = options or {}

    -- 初始化 TUI
    M.TUI.init(options)

    return M
end

-- 启动 TUI
function M.run()
    return M.TUI.run()
end

return M
