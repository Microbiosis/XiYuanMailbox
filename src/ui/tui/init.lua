--[[
  xiyuan_tui - 汐源邮箱终端用户界面

  TUI 模块提供基于文本终端的用户界面，
  支持键盘导航、颜色输出和鼠标交互。
]]

local M = {}

-- 模块信息
M._VERSION = "1.0.0"
M._NAME = "xiyuan_tui"
M._DESCRIPTION = "XiYuan Mailbox Terminal UI"

-- 子模块
M.Screen = require("xiyuan_tui.screen")
M.Window = require("xiyuan_tui.window")
M.Widget = require("xiyuan_tui.widget")
M.Input = require("xiyuan_tui.input")
M.Draw = require("xiyuan_tui.draw")
M.Color = require("xiyuan_tui.color")
M.Box = require("xiyuan_tui.box")

-- 初始化 TUI
function M.init(options)
    options = options or {}

    -- 初始化屏幕
    M.Screen.init({
        enable_mouse = options.mouse ~= false,
        enable_alt_screen = options.alt_screen ~= false,
        enable_bracketed_paste = options.bracketed_paste ~= false,
    })

    -- 设置颜色模式
    if options.color == "256" then
        M.Color.set_mode(256)
    elseif options.color == "16" then
        M.Color.set_mode(16)
    else
        M.Color.auto_detect()
    end

    return M
end

-- 清理 TUI
function M.cleanup()
    M.Screen.cleanup()
end

return M
