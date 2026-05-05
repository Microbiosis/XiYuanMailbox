--[[
  xiyuan_logger/logger.lua - 日志实现

  支持多种日志级别和输出格式
]]

local XiyuanLogger = {}
XiyuanLogger.__index = XiyuanLogger

-- 日志级别
XiyuanLogger.LEVEL = {
    DEBUG = 1,
    INFO = 2,
    WARN = 3,
    ERROR = 4,
    FATAL = 5,
}

-- 日志级别名称
XiyuanLogger.LEVEL_NAME = {
    [1] = "DEBUG",
    [2] = "INFO",
    [3] = "WARN",
    [4] = "ERROR",
    [5] = "FATAL",
}

-- 创建日志实例
function XiyuanLogger.new(config)
    local self = setmetatable({}, XiyuanLogger)

    config = config or {}

    local raw_level = config.level or XiyuanLogger.LEVEL.INFO
    if type(raw_level) == "string" then
        local name_map = { debug = 1, info = 2, warn = 3, error = 4, fatal = 5 }
        self.level = name_map[raw_level:lower()] or XiyuanLogger.LEVEL.INFO
    else
        self.level = raw_level
    end
    self.prefix = config.prefix or ""
    self.format = config.format or "[%s] %s: %s"
    self.output = config.output or io.stdout

    return self
end

-- 设置日志级别
function XiyuanLogger:set_level(level)
    self.level = level
end

-- 输出日志
function XiyuanLogger:log(level, ...)
    if level < self.level then
        return
    end

    local args = {...}
    local parts = {}
    for _, v in ipairs(args) do
        table.insert(parts, tostring(v))
    end
    local message = table.concat(parts, " ")

    local level_name = XiyuanLogger.LEVEL_NAME[level] or "UNKNOWN"
    local line = string.format(self.format, level_name, self.prefix, message)

    if self.output then
        self.output:write(line .. "\n")
    end
end

-- 调试日志
function XiyuanLogger:debug(...)
    self:log(XiyuanLogger.LEVEL.DEBUG, ...)
end

-- 信息日志
function XiyuanLogger:info(...)
    self:log(XiyuanLogger.LEVEL.INFO, ...)
end

-- 警告日志
function XiyuanLogger:warn(...)
    self:log(XiyuanLogger.LEVEL.WARN, ...)
end

-- 错误日志
function XiyuanLogger:error(...)
    self:log(XiyuanLogger.LEVEL.ERROR, ...)
end

-- 致命错误日志
function XiyuanLogger:fatal(...)
    self:log(XiyuanLogger.LEVEL.FATAL, ...)
end

return XiyuanLogger
