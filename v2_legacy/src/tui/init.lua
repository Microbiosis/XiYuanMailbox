--[[
  xiyuan_ui/tui - 汐源邮箱界面层

  提供 TUI 和 Desktop 双界面支持
]]

local M = {}

-- 模块信息
M._VERSION = "1.0.0"
M._NAME = "xiyuan_ui"
M._DESCRIPTION = "XiYuan Mailbox User Interface"

-- 子模块
M.TUI = require("xiyuan_tui")
M.Desktop = require("xiyuan_desktop")

-- 界面类型
M.UI_TTY = "tty"      -- 终端界面
M.UI_DESKTOP = "desktop" -- 桌面界面

-- 初始化
function M.init(options)
    options = options or {}

    -- 检测界面类型
    local ui_type = options.ui_type or M.detect_ui_type()

    if ui_type == M.UI_TTY then
        return M.TUI.init(options.tui)
    else
        return M.Desktop.init(options.desktop)
    end
end

-- 检测界面类型
function M.detect_ui_type()
    -- 检查是否在终端环境
    local term = os.getenv("TERM")
    if term and term ~= "" then
        return M.UI_TTY
    end

    -- 检查是否有 DISPLAY 环境变量（X11）
    local display = os.getenv("DISPLAY")
    if display and display ~= "" then
        return M.UI_DESKTOP
    end

    -- 检查是否有 WAYLAND_DISPLAY 环境变量
    local wayland = os.getenv("WAYLAND_DISPLAY")
    if wayland and wayland ~= "" then
        return M.UI_DESKTOP
    end

    -- 默认使用 TUI
    return M.UI_TTY
end

return M
