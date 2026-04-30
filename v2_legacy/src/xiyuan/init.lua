--[[
  xiyuan/init.lua - 汐源核心模块入口

  提供核心工具和配置
]]

local Core = {
    Config = require("src.xiyuan.xiyuan_config"),
    Logger = require("src.xiyuan.xiyuan_logger"),
    Event = require("src.xiyuan.xiyuan_event"),
    Cache = require("src.xiyuan.xiyuan_cache"),
    Utils = require("src.xiyuan.xiyuan_utils"),
    Validator = require("src.xiyuan.xiyuan_validator"),
}

return Core
