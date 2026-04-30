--[[
  xiyuan_ui - 汐源邮箱 UI 模块

  提供 GUI 组件层，包括 Widget 组件库和 Markdown 编辑器
]]

local M = {}

-- 版本信息
M._VERSION = "1.0.0"
M._NAME = "xiyuan_ui"
M._DESCRIPTION = "XiYuan Mailbox UI Components"

-- 子模块
M.Widget = require("xiyuan_widget")
M.Markdown = require("xiyuan_markdown")

-- 初始化
function M.init(options)
    options = options or {}

    -- 初始化 Widget
    M.Widget.init(options.widget)

    -- 初始化 Markdown
    M.Markdown.init(options.markdown)

    return M
end

-- 获取版本
function M.version()
    return M._VERSION
end

return M
