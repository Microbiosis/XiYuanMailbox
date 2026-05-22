--[[
XiYuanLog.lua - XiYuan Mailbox 日志系统模块

汐源邮箱 - 潮汐之源，连接无限
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanLog 日志类
-- @type XiYuanLog
local setmetatable = setmetatable
local XiYuanLog = {}
XiYuanLog.__index = XiYuanLog

------------------------------------------------------------------------------
-- 依赖模块
------------------------------------------------------------------------------

local type = type
local pairs = pairs
local ipairs = ipairs
local tostring = tostring
local io = io
local os = os
local string = string
local table = table

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 日志级别
XiYuanLog.LEVEL = {
    TRACE = 0,
    DEBUG = 1,
    INFO  = 2,
    WARN  = 3,
    ERROR = 4,
    FATAL = 5,
}

--- 日志级别名称
local LEVEL_NAMES = {
    [0] = "TRACE",
    [1] = "DEBUG",
    [2] = "INFO",
    [3] = "WARN",
    [4] = "ERROR",
    [5] = "FATAL",
}

--- 默认配置
local DEFAULTS = {
    level = XiYuanLog.LEVEL.INFO,
    file = nil,           -- nil 表示仅输出到控制台
    max_size = 10 * 1024 * 1024,  -- 10MB
    max_files = 5,
    format = "[%timestamp%] [%level%] %message%",
    color = true,
}

--- ANSI 颜色代码
local COLORS = {
    reset  = "\27[0m",
    bold   = "\27[1m",
    dim    = "\27[2m",

    black  = "\27[30m",
    red    = "\27[31m",
    green  = "\27[32m",
    yellow = "\27[33m",
    blue   = "\27[34m",
    magenta = "\27[35m",
    cyan   = "\27[36m",
    white  = "\27[37m",

    -- 明亮颜色 (用于背景)
    bg_red    = "\27[41m",
    bg_green  = "\27[42m",
    bg_yellow = "\27[43m",
    bg_blue   = "\27[44m",
}

--- 级别颜色映射
local LEVEL_COLORS = {
    [0] = COLORS.dim,      -- TRACE
    [1] = COLORS.white,    -- DEBUG
    [2] = COLORS.green,    -- INFO
    [3] = COLORS.yellow,   -- WARN
    [4] = COLORS.red,      -- ERROR
    [5] = COLORS.magenta,  -- FATAL
}

------------------------------------------------------------------------------
-- 辅助函数
------------------------------------------------------------------------------

--- 获取当前时间戳
-- @local
-- @treturn string 格式化的时间戳
local function get_timestamp()
    local now = os.date("*t")
    return string.format(
        "%04d-%02d-%02d %02d:%02d:%02d",
        now.year, now.month, now.day,
        now.hour, now.min, now.sec
    )
end

--- 获取短时间戳 (用于日志文件名)
-- @local
-- @treturn string 短时间戳
local function get_short_timestamp()
    local now = os.date("*t")
    return string.format(
        "%04d%02d%02d",
        now.year, now.month, now.day
    )
end

--- 格式化消息
-- @local
-- @tparam string fmt 格式字符串
-- @tparam table vars 变量表
-- @treturn string 格式化后的消息
local function format_message(fmt, vars)
    if not vars or not next(vars) then
        return fmt
    end

    local result = fmt
    for k, v in pairs(vars) do
        local pattern = "%%" .. k .. "%%"
        result = string.gsub(result, pattern, tostring(v))
    end

    return result
end

--- 序列化值为字符串 @en Serialize
-- @local @en Serialize
-- @tparam mixed value 值 @en Serialize
-- @treturn string 字符串表示 @en Serialize
local function serialize(value)
    if value == nil then
        return "nil"
    elseif type(value) == "string" then
        return value
    elseif type(value) == "number" then
        return tostring(value)
    elseif type(value) == "boolean" then
        return value and "true" or "false"
    elseif type(value) == "table" then
        local parts = {}
        for k, v in pairs(value) do
            table.insert(parts, tostring(k) .. "=" .. serialize(v))
        end
        return "{" .. table.concat(parts, ", ") .. "}"
    else
        return tostring(value)
    end
end

--- 检查并轮转日志文件
-- @local
-- @tparam XiYuanLog self 日志实例
local function rotate_file(self)
    if not self._file_path then
        return
    end

    -- 检查文件大小
    local file = io.open(self._file_path, "r")
    if file then
        local size = file:seek("end")
        file:close()

        if size < self._max_size then
            return
        end
    end

    -- 轮转日志文件
    for i = self._max_files - 1, 1, -1 do
        local old_path = self._file_path .. "." .. i
        local new_path = self._file_path .. "." .. (i + 1)

        -- 删除最老的文件
        if i == self._max_files - 1 then
            os.remove(old_path)
        end

        -- 重命名文件
        local old_file = io.open(old_path, "r")
        if old_file then
            old_file:close()
            os.rename(old_path, new_path)
        end
    end

    -- 重命名当前文件
    os.rename(self._file_path, self._file_path .. ".1")
end

------------------------------------------------------------------------------
-- XiYuanLog 方法
------------------------------------------------------------------------------

--- 创建日志实例 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanLog 日志实例 @en Create new instance
--- 初始化日志 @en Initialize logger
function XiYuanLog.new(options)
    local self = setmetatable({}, XiYuanLog)

    -- 合并配置
    options = options or {}
    self._level = options.level or DEFAULTS.level
    self._file_path = options.file or DEFAULTS.file
    self._format = options.format or DEFAULTS.format
    self._color = options.color
    self._max_size = options.max_size or DEFAULTS.max_size
    self._max_files = options.max_files or DEFAULTS.max_files

    -- 打开日志文件
    if self._file_path then
        -- 确保目录存在
        local dir = string.match(self._file_path, "^(.+)/[^/]+$")
        if dir then
            if _G.ext and _G.ext.platform and _G.ext.platform.fs then
                _G.ext.platform.fs.mkdir(dir)
            else
                os.execute('mkdir "' .. dir .. '" 2>nul')
            end
        end

        self._file = io.open(self._file_path, "a")
    end

    return self
end

--- 记录日志 @en Log message
-- @function log @en Log message
-- @tparam number level 日志级别 @en Write log
-- @tparam string message 消息 @en Log message
-- @tparam[opt] table vars 变量 @en Log message
--- 记录日志 @en Log message
function XiYuanLog:log(level, message, vars)
    -- 检查日志级别
    if level < self._level then
        return
    end

    -- 序列化参数
    local args = {}
    for i = 3, 10 do
        local arg = select(i, level, message, vars)
        if arg == nil then
            break
        end
        args[i - 2] = serialize(arg)
    end

    -- 格式化消息
    if #args > 0 then
        message = string.format(message, table.unpack(args))
    end

    -- 构造日志行
    local vars = {
        timestamp = get_timestamp(),
        level = LEVEL_NAMES[level] or "UNKNOWN",
        message = message,
    }

    local line = format_message(self._format, vars)

    -- 输出到控制台
    if self._color then
        local color = LEVEL_COLORS[level] or ""
        print(color .. line .. COLORS.reset)
    else
        print(line)
    end

    -- 输出到文件
    if self._file then
        rotate_file(self)
        self._file:write(line .. "\n")
        self._file:flush()
    end
end

--- 记录 TRACE 级别日志
-- @function trace @en Log trace
-- @tparam string message 消息
-- @param ... 可选参数
--- 跟踪日志 @en Trace log
function XiYuanLog:trace(message, ...)
    self:log(XiYuanLog.LEVEL.TRACE, message, {...})
end

--- 记录 DEBUG 级别日志 @en Log debug
-- @function debug @en Log debug message
-- @tparam string message 消息 @en Log debug
-- @param ... 可选参数 @en Log debug
--- 调试日志 @en Debug log
function XiYuanLog:debug(message, ...)
    self:log(XiYuanLog.LEVEL.DEBUG, message, {...})
end

--- 记录 INFO 级别日志 @en Log info
-- @function info @en Log info message
-- @tparam string message 消息 @en Log info
-- @param ... 可选参数 @en Log info
--- 信息日志 @en Info log
function XiYuanLog:info(message, ...)
    self:log(XiYuanLog.LEVEL.INFO, message, {...})
end

--- 记录 WARN 级别日志 @en Log warning
-- @function warn @en Log warning message
-- @tparam string message 消息 @en Log warning
-- @param ... 可选参数 @en Log warning
--- 警告日志 @en Warn log
function XiYuanLog:warn(message, ...)
    self:log(XiYuanLog.LEVEL.WARN, message, {...})
end

--- 记录 ERROR 级别日志 @en Log error
-- @function error @en Log error message
-- @tparam string message 消息 @en Log error
-- @param ... 可选参数 @en Log error
--- 错误日志 @en Error log
function XiYuanLog:error(message, ...)
    self:log(XiYuanLog.LEVEL.ERROR, message, {...})
end

--- 记录 FATAL 级别日志
-- @function fatal @en Log fatal error
-- @tparam string message 消息
-- @param ... 可选参数
--- 致命日志 @en Fatal log
function XiYuanLog:fatal(message, ...)
    self:log(XiYuanLog.LEVEL.FATAL, message, {...})
end

--- 设置日志级别 @en Set log level
-- @function set_level
-- @tparam number|string level 日志级别
--- 设置日志级别 @en Set log level
function XiYuanLog:set_level(level)
    if type(level) == "string" then
        level = XiYuanLog.LEVEL[string.upper(level)] or XiYuanLog.LEVEL.INFO
    end
    self._level = level
end

--- 获取日志级别 @en Get log level
-- @function get_level
-- @treturn number 日志级别
--- 获取日志级别 @en Get log level
function XiYuanLog:get_level()
    return self._level
end

--- 关闭日志系统 @en Close
-- @function close @en Close
--- 关闭日志 @en Close logger
function XiYuanLog:close()
    if self._file then
        self._file:close()
        self._file = nil
    end
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanLog
