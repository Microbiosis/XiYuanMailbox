--[[
    GUI Theme Initialization
    GUI 主题初始化
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Exports theme modules
    导出主题模块
]]
local _M = {}
_M.Default = require("xiyuan.ui.themes.default")
_M.Dark = require("xiyuan.ui.themes.dark")
return _M
