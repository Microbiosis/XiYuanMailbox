--[[
    GUI Core Module Initialization
    GUI 核心模块初始化

    Exports all core modules
    导出所有核心模块
]]
local _M = {}
-- 核心模块
_M.Base = require("xiyuan.ui.core.base")
_M.Event = require("xiyuan.ui.core.event")
_M.Style = require("xiyuan.ui.core.style")
_M.Layout = require("xiyuan.ui.core.layout")
_M.Renderer = require("xiyuan.ui.core.renderer")
-- 平台层
_M.TUI = require("xiyuan.ui.platform.tui")
_M.Web = require("xiyuan.ui.platform.web")
-- 工具
_M.Mixin = require("xiyuan.lib.utils.mixin")
return _M
