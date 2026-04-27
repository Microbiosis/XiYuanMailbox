--[[
    GUI Screen Module Initialization
    GUI 屏幕初始化
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Exports screen modules
    导出屏幕模块
]]
local _M = {}
_M.Inbox = require("xiyuan.ui.screens.inbox")
_M.Compose = require("xiyuan.ui.screens.compose")
_M.Settings = require("xiyuan.ui.screens.settings")
return _M
