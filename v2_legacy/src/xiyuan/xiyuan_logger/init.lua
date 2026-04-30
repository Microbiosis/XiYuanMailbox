--[[
  xiyuan_logger/init.lua - 日志模块

  提供统一的日志接口
]]

local Logger = require("xiyuan_logger.logger")
local XiyuanLogger = Logger

return {
    Logger = XiyuanLogger,
    new = function(config)
        return XiyuanLogger.new(config)
    end,
}
