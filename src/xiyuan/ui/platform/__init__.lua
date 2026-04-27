--[[
    GUI Platform Layer Initialization
    GUI 平台层初始化

    Exports platform implementations
    导出平台实现
]]
local _M = {}
_M.TUI = require("xiyuan.ui.platform.tui")
_M.Web = require("xiyuan.ui.platform.web")
return _M
