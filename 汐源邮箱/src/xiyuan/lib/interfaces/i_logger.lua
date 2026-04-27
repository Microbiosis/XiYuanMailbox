--[[
    Logger Interface - 日志接口
    Author: Microbiosis
    Version: 1.0.0
]]
local _M = {}
_M.__index = ILogger
_M.Level = {
    DEBUG = 1,
    INFO = 2,
    WARN = 3,
    ERROR = 4,
    FATAL = 5,
}
_M.LevelName = {
    [1] = "DEBUG",
    [2] = "INFO",
    [3] = "WARN",
    [4] = "ERROR",
    [5] = "FATAL",
}
_M.debug = function(_, _, _)
    error("ILogger:debug must be implemented")
end
_M.info = function(_, _, _)
    error("ILogger:info must be implemented")
end
_M.warn = function(_, _, _)
    error("ILogger:warn must be implemented")
end
_M.error = function(_, _, _)
    error("ILogger:error must be implemented")
end
_M.fatal = function(_, _, _)
    error("ILogger:fatal must be implemented")
end
function ILogger:log(level, message, context)
    if level == self.Level.DEBUG then
        self:debug(message, context)
    elseif level == self.Level.INFO then
        self:info(message, context)
    elseif level == self.Level.WARN then
        self:warn(message, context)
    elseif level == self.Level.ERROR then
        self:error(message, context)
    elseif level == self.Level.FATAL then
        self:fatal(message, context)
    end
end
_M.set_level = function(_, _) end
function ILogger:get_level()
    return self.Level.INFO
end
function _M.is_valid_level(level)
    return _M.Level[level] ~= nil
end
return _M
