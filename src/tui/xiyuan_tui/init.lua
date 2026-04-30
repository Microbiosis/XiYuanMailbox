--[[
  xiyuan_tui - 汐源邮箱 TUI 模块

  提供终端用户界面（Terminal UI）
]]

local M = {}

-- 模块信息
M._VERSION = "1.0.0"
M._NAME = "xiyuan_tui"
M._DESCRIPTION = "XiYuan Mailbox Terminal UI"

-- 子模块
M.TUI = require("xiyuan_tui.tui")
M.Widget = require("xiyuan_tui.widget")
M.Layout = require("xiyuan_tui.layout")
M.Input = require("xiyuan_tui.input")
M.Panel = require("xiyuan_tui.panel")
M.Component = require("xiyuan_tui.component")
M.Window = require("xiyuan_tui.window")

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
