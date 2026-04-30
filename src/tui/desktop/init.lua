--[[
  xiyuan_ui/desktop - 汐源邮箱桌面界面模块

  提供原生桌面 GUI 支持
]]

local M = {}

-- 模块信息
M._VERSION = "1.0.0"
M._NAME = "xiyuan_desktop"
M._DESCRIPTION = "XiYuan Mailbox Desktop Interface"

-- 子模块
M.Desktop = require("xiyuan_desktop")

-- 初始化
function M.init(options)
    options = options or {}
    return M.Desktop.init(options)
end

-- 创建应用
function M.create_application(options)
    return M.Desktop.create_application(options)
end

return M
