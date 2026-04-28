--[[
    网络协议模块入口 / Network Protocol Module

    统一的网络协议接口
    Unified network protocol interface

    @module xiyuan.lib.net
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 子模块
--------------------------------------------------------------------------------

_M.smtp = require("xiyuan.lib.net.smtp")
_M.imap = require("xiyuan.lib.net.imap")
_M.pop3 = require("xiyuan.lib.net.pop3")

--------------------------------------------------------------------------------
-- 导出
--------------------------------------------------------------------------------

return _M
