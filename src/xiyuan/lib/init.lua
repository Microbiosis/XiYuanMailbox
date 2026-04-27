--[[
    xiyuan.lib - Utility Library Module Entry
    xiyuan.lib - 工具库模块入口

    This is the main entry point for all library modules.
    这是所有库模块的主入口点。
]]
local _M = {}
-- 认证模块
_M.DKIM = require("xiyuan.lib.auth.dkim")
_M.DMARC = require("xiyuan.lib.auth.dmarc")
_M.OAuth2 = require("xiyuan.lib.auth.oauth2")
_M.SPF = require("xiyuan.lib.auth.spf")
-- 存储模块
_M.Maildir = require("xiyuan.lib.storage.maildir")
_M.Pool = require("xiyuan.lib.storage.pool")
_M.Search = require("xiyuan.lib.storage.search")
_M.MultiTenant = require("xiyuan.lib.storage.multi_tenant")
-- 安全模块
_M.Crypto = require("xiyuan.lib.crypto")
_M.Password = require("xiyuan.lib.security.password")
-- 工具模块
_M.Logger = require("xiyuan.core.logger")
_M.I18n = require("xiyuan.lib.utils.i18n")
_M.Platform = require("xiyuan.lib.utils.platform")
_M.Plugin = require("xiyuan.lib.utils.plugin")
_M.Queue = require("xiyuan.lib.utils.queue")
_M.RestAPI = require("xiyuan.lib.utils.rest_api")
_M.Class = require("xiyuan.lib.utils.class")
_M.Mixin = require("xiyuan.lib.utils.mixin")
-- 协议模块
_M.Mime = require("xiyuan.lib.protocol.mime")
_M.Mail = require("xiyuan.lib.protocol.mail")
_M.MailTemplate = require("xiyuan.lib.protocol.mail_template")
_M.Attachment = require("xiyuan.lib.protocol.attachment")
_M.HTML = require("xiyuan.lib.protocol.html")
_M.ImapIdle = require("xiyuan.lib.protocol.imap_idle")
return _M
