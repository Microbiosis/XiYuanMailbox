--[[
    xiyuan.plugins - Plugin Module Entry
    xiyuan.plugins - 插件模块入口

    Entry point for all plugin modules
    所有插件模块的入口
]]
local _M = {}
-- 插件模块
_M.AutoReply = require("xiyuan.plugins.auto_reply")
_M.Calendar = require("xiyuan.plugins.calendar")
_M.Contacts = require("xiyuan.plugins.contacts")
-- 插件管理器
_M.PluginManager = require("xiyuan.lib.utils.plugin")
return _M
