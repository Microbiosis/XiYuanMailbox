--[[
    Interfaces Module - Module Export
    接口模块 - 模块导出

    @version 1.0.0
    @date 2025-01-27
]]
local _M = {
    IStorage = require("xiyuan.lib.interfaces.i_storage"),
    IMailer = require("xiyuan.lib.interfaces.i_mailer"),
    IConfig = require("xiyuan.lib.interfaces.i_config"),
    ILogger = require("xiyuan.lib.interfaces.i_logger"),
}

return _M