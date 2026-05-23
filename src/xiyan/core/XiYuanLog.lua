--[[
XiYuanLog.lua - XiYuan Mailbox 日志系统（薄封装层）

V3.5.2: 委托给 Rust ext.log.* 实现，消除纯 Lua 文件 I/O 和日志轮转。
]]

local setmetatable = setmetatable
local type = type
local tostring = tostring
local select = select
local table = table
local string = string

local XiYuanLog = {}
XiYuanLog.__index = XiYuanLog

--- 日志级别常量
XiYuanLog.LEVEL = {
    TRACE = 0,
    DEBUG = 1,
    INFO  = 2,
    WARN  = 3,
    ERROR = 4,
    FATAL = 5,
}

--- 创建日志实例
function XiYuanLog.new(options)
    local self = setmetatable({}, XiYuanLog)
    options = options or {}

    -- 初始化 Rust 日志系统
    ext.log.init({
        level = options.level or XiYuanLog.LEVEL.INFO,
        file = options.file,
        max_size = options.max_size,
        max_files = options.max_files,
        color = options.color,
        format = options.format,
    })

    self._level = options.level or XiYuanLog.LEVEL.INFO
    return self
end

--- 记录日志
function XiYuanLog:log(level, message, ...)
    -- 格式化参数
    local args = {}
    local n = select("#", ...)
    for i = 1, n do
        local v = select(i, ...)
        if type(v) == "table" then
            -- 简单表序列化
            local parts = {}
            for k, val in pairs(v) do
                table.insert(parts, tostring(k) .. "=" .. tostring(val))
            end
            args[i] = "{" .. table.concat(parts, ", ") .. "}"
        else
            args[i] = tostring(v)
        end
    end

    local formatted = message
    if #args > 0 then
        formatted = string.format(message, table.unpack(args))
    end

    ext.log.log(level, formatted)
end

--- TRACE 日志
function XiYuanLog:trace(message, ...)
    self:log(XiYuanLog.LEVEL.TRACE, message, ...)
end

--- DEBUG 日志
function XiYuanLog:debug(message, ...)
    self:log(XiYuanLog.LEVEL.DEBUG, message, ...)
end

--- INFO 日志
function XiYuanLog:info(message, ...)
    self:log(XiYuanLog.LEVEL.INFO, message, ...)
end

--- WARN 日志
function XiYuanLog:warn(message, ...)
    self:log(XiYuanLog.LEVEL.WARN, message, ...)
end

--- ERROR 日志
function XiYuanLog:error(message, ...)
    self:log(XiYuanLog.LEVEL.ERROR, message, ...)
end

--- FATAL 日志
function XiYuanLog:fatal(message, ...)
    self:log(XiYuanLog.LEVEL.FATAL, message, ...)
end

--- 设置日志级别
function XiYuanLog:set_level(level)
    if type(level) == "string" then
        level = XiYuanLog.LEVEL[string.upper(level)] or XiYuanLog.LEVEL.INFO
    end
    self._level = level
    ext.log.set_level(level)
end

--- 获取日志级别
function XiYuanLog:get_level()
    return ext.log.get_level()
end

--- 关闭日志
function XiYuanLog:close()
    ext.log.close()
end

return XiYuanLog
