--[[
    认证模块入口 / Authentication Module

    提供 SPF/DKIM/DMARC 验证和 OAuth2 支持
    SPF/DKIM/DMARC verification and OAuth2 support

    @module xiyuan.lib.auth
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 子模块
--------------------------------------------------------------------------------

_M.spf = require("xiyuan.lib.auth.spf")
_M.dkim = require("xiyuan.lib.auth.dkim")
_M.dmarc = require("xiyuan.lib.auth.dmarc")
_M.oauth2 = require("xiyuan.lib.auth.oauth2")

--------------------------------------------------------------------------------
-- 导出
--------------------------------------------------------------------------------

return _M
