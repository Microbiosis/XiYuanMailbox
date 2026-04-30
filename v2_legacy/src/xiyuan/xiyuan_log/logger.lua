--[[
    XYuan Core - 日志系统
    支持多级别、多输出、格式化输出
]]

local _M = {
    _VERSION = "2.0.0",
}

--------------------------------------------------------------------------------
-- 日志级别
--------------------------------------------------------------------------------

_M.LEVEL = {
    TRACE = 0,
    DEBUG = 1,
    INFO  = 2,
    WARN  = 3,
    ERROR = 4,
    FATAL = 5,
    NONE  = 6,
}

_M.LEVEL_NAMES = {
    [_M.LEVEL.TRACE] = "TRACE",
    [_M.LEVEL.DEBUG] = "DEBUG",
    [_M.LEVEL.INFO]  = "INFO",
    [_M.LEVEL.WARN]  = "WARN",
    [_M.LEVEL.ERROR] = "ERROR",
    [_M.LEVEL.FATAL] = "FATAL",
}

_M.LEVEL_COLORS = {
    [_M.LEVEL.TRACE] = "\27[90m",  -- 灰色
    [_M.LEVEL.DEBUG] = "\27[36m",  -- 青色
    [_M.LEVEL.INFO]  = "\27[32m",  -- 绿色
    [_M.LEVEL.WARN]  = "\27[33m",  -- 黄色
    [_M.LEVEL.ERROR] = "\27[31m",  -- 红色
    [_M.LEVEL.FATAL] = "\27[35m",  -- 紫色
}

_M.LEVEL_ABBR = {
    [_M.LEVEL.TRACE] = "TRC",
    [_M.LEVEL.DEBUG] = "DBG",
    [_M.LEVEL.INFO]  = "INF",
    [_M.LEVEL.WARN]  = "WRN",
    [_M.LEVEL.ERROR] = "ERR",
    [_M.LEVEL.FATAL] = "FTL",
}

local COLOR_RESET = "\27[0m"

--------------------------------------------------------------------------------
-- 内部状态
--------------------------------------------------------------------------------

local _level = _M.LEVEL.INFO
local _outputs = {}           -- 输出目标列表
local _formatters = {}        -- 格式化器列表
local _modules = {}           -- 模块级别覆盖
local _enable_colors = true
local _enable_timestamp = true
local _timestamp_format = "%H:%M:%S"
local _enable_file = false
local _log_file = nil
local _log_file_handle = nil
local _max_file_size = 10 * 1024 * 1024  -- 10MB
local _max_backup = 5
local _writers = {}

--------------------------------------------------------------------------------
-- 工具模块
--------------------------------------------------------------------------------

local ok_utils, utils = pcall(require, "xiyuan_utils.init")
if not ok_utils then
    utils = {
        time = {
            format = function(f) return os.date(f) end,
            now = function() return os.time() end,
        },
        path = {
            join = function(...) return table.concat({...}, "/") end,
            dirname = function(p) return p:match("^(.+)/[^/]+$") or "." end,
        },
    }
end

--------------------------------------------------------------------------------
-- Writer 实现
--------------------------------------------------------------------------------

-- 控制台 Writer
local console_writer = {
    write = function(self, level, message)
        local color = _enable_colors and _M.LEVEL_COLORS[level] or ""
        local reset = _enable_colors and COLOR_RESET or ""
        local name = _enable_colors and _M.LEVEL_NAMES[level] or _M.LEVEL_ABBR[level]

        io.write(string.format("%s[%s]%s %s\n", color, name, reset, message))
        io.flush()
    end,
}

-- 文件 Writer
local file_writer = {
    _handle = nil,

    open = function(self, path)
        self._handle = io.open(path, "a")
        if not self._handle then
            return false
        end
        return true
    end,

    close = function(self)
        if self._handle then
            self._handle:close()
            self._handle = nil
        end
    end,

    write = function(self, level, message)
        if not self._handle then return end
        self._handle:write(message .. "\n")
        self._handle:flush()
    end,
}

-- 内存 Writer（环形缓冲区）
local memory_writer = {
    _buffer = {},
    _max_size = 1000,

    write = function(self, level, message)
        table.insert(self._buffer, {
            level = level,
            message = message,
            time = utils.time.now(),
        })
        -- 超过最大大小时移除旧条目
        while #self._buffer > self._max_size do
            table.remove(self._buffer, 1)
        end
    end,

    get = function(self, min_level, max_count)
        min_level = min_level or _M.LEVEL.TRACE
        local result = {}
        local count = 0
        for i = #self._buffer, 1, -1 do
            if self._buffer[i].level >= min_level then
                table.insert(result, self._buffer[i])
                count = count + 1
                if max_count and count >= max_count then
                    break
                end
            end
        end
        return result
    end,

    clear = function(self)
        self._buffer = {}
    end,
}

_Writers = {
    console = console_writer,
    file = file_writer,
    memory = memory_writer,
}

--------------------------------------------------------------------------------
-- Formatter 实现
--------------------------------------------------------------------------------

local default_formatter = {
    format = function(self, level, message, module, file, line)
        local parts = {}

        -- 时间戳
        if _enable_timestamp then
            table.insert(parts, utils.time.format(_timestamp_format))
        end

        -- 级别
        table.insert(parts, "[" .. _M.LEVEL_NAMES[level] .. "]")

        -- 模块
        if module then
            table.insert(parts, "[" .. module .. "]")
        end

        -- 消息
        table.insert(parts, message)

        return table.concat(parts, " ")
    end,
}

local json_formatter = {
    format = function(self, level, message, module, file, line)
        local record = {
            timestamp = utils.time.format("%Y-%m-%dT%H:%M:%S"),
            level = _M.LEVEL_NAMES[level],
            message = message,
        }
        if module then record.module = module end
        if file then record.file = file end
        if line then record.line = line end

        -- 简单 JSON 序列化
        local parts = {"{"}
        local first = true
        for k, v in pairs(record) do
            if not first then
                table.insert(parts, ",")
            end
            first = false
            table.insert(parts, string.format("%q=%q", k, tostring(v)))
        end
        table.insert(parts, "}")
        return table.concat(parts, "")
    end,
}

_M.FORMATTERS = {
    default = default_formatter,
    json = json_formatter,
}

--------------------------------------------------------------------------------
-- 内部函数
--------------------------------------------------------------------------------

local function get_level_by_module(module)
    if module and _modules[module] then
        return _modules[module]
    end
    return _level
end

local function should_log(level, module)
    return level >= get_level_by_module(module)
end

local function log_message(level, message, module, file, line)
    if not should_log(level, module) then
        return
    end

    -- 格式化消息
    local formatter = _formatters[1] or default_formatter
    local formatted = formatter:format(level, message, module, file, line)

    -- 输出到所有目标
    for _, output in ipairs(_outputs) do
        if output.writer then
            output.writer:write(level, formatted)
        end
    end
end

local function rotate_log_file()
    if not _log_file then return end

    -- 检查文件大小
    local handle = io.open(_log_file, "r")
    if handle then
        local size = handle:seek("end")
        handle:close()

        if size >= _max_file_size then
            -- 关闭当前文件
            if _log_file_handle then
                _log_file_handle:close()
                _log_file_handle = nil
            end

            -- 轮转备份
            for i = _max_backup - 1, 1, -1 do
                local old = _log_file .. "." .. i
                local new = _log_file .. "." .. (i + 1)
                os.rename(old, new)
            end

            -- 当前日志变为 .1
            os.rename(_log_file, _log_file .. ".1")
        end
    end
end

--------------------------------------------------------------------------------
-- 公共 API
--------------------------------------------------------------------------------

--[[
    设置日志级别
    @param level number|string 级别
]]
function _M.set_level(level)
    if type(level) == "string" then
        level = _M.LEVEL[level:upper()] or _M.LEVEL.INFO
    end
    _level = level
end

--[[
    获取当前日志级别
    @return number
]]
function _M.get_level()
    return _level
end

--[[
    设置模块级别
    @param module string 模块名
    @param level number|string 级别
]]
function _M.set_module_level(module, level)
    if type(level) == "string" then
        level = _M.LEVEL[level:upper()] or _M.LEVEL.INFO
    end
    _modules[module] = level
end

--[[
    添加输出目标
    @param target string|"console"|"file"|"memory" 目标
    @param options table 配置选项
]]
function _M.add_output(target, options)
    options = options or {}

    local writer
    if target == "console" then
        writer = console_writer
    elseif target == "file" then
        local path = options.path or "xiyuan.log"
        writer = {
            _handle = nil,
            _path = path,

            open = function(self)
                self._handle = io.open(self._path, "a")
                return self._handle ~= nil
            end,

            close = function(self)
                if self._handle then
                    self._handle:close()
                    self._handle = nil
                end
            end,

            write = function(self, level, message)
                if not self._handle then
                    self:open()
                end
                if self._handle then
                    self._handle:write(message .. "\n")
                    self._handle:flush()
                    rotate_log_file()
                end
            end,
        }
        writer:open()
        _log_file = path
        _log_file_handle = writer._handle

    elseif target == "memory" then
        writer = memory_writer
    else
        -- 自定义 writer
        if type(target) == "table" and target.write then
            writer = target
        end
    end

    if writer then
        table.insert(_outputs, {writer = writer, options = options})
    end
end

--[[
    移除输出目标
    @param target string
]]
function _M.remove_output(target)
    for i = #_outputs, 1, -1 do
        local output = _outputs[i]
        if output.writer == _writers[target] then
            if output.writer.close then
                output.writer:close()
            end
            table.remove(_outputs, i)
        end
    end
end

--[[
    清空输出
]]
function _M.clear_outputs()
    for _, output in ipairs(_outputs) do
        if output.writer.close then
            output.writer:close()
        end
    end
    _outputs = {}
end

--[[
    设置格式化器
    @param formatter string|table
]]
function _M.set_formatter(formatter)
    if type(formatter) == "string" then
        formatter = _M.FORMATTERS[formatter] or default_formatter
    end
    _formatters = {formatter}
end

--[[
    添加格式化器
    @param formatter table
]]
function _M.add_formatter(formatter)
    if type(formatter) == "string" then
        formatter = _M.FORMATTERS[formatter] or default_formatter
    end
    table.insert(_formatters, formatter)
end

--[[
    设置是否使用颜色
    @param enable boolean
]]
function _M.enable_colors(enable)
    _enable_colors = enable
end

--[[
    设置时间戳格式
    @param format string
]]
function _M.set_timestamp(format)
    _timestamp_format = format or "%H:%M:%S"
end

--[[
    启用/禁用时间戳
    @param enable boolean
]]
function _M.enable_timestamp(enable)
    _enable_timestamp = enable
end

--[[
    设置日志文件轮转
    @param max_size number 最大大小（字节）
    @param max_backup number 最大备份数
]]
function _M.set_rotation(max_size, max_backup)
    _max_file_size = max_size or _max_file_size
    _max_backup = max_backup or _max_backup
end

--------------------------------------------------------------------------------
-- 日志输出函数
--------------------------------------------------------------------------------

--[[
    获取调用位置信息
]]
local function get_location()
    local info = debug.getinfo(3, "Sl")
    if info then
        local file = info.short_src:match("([^/\\]+)$") or info.short_src
        return file, info.currentline
    end
    return nil, nil
end

--[[
    创建日志函数
    @param level number 级别
    @return function
]]
local function make_log_func(level)
    return function(message, ...)
        if select("#", ...) > 0 then
            message = string.format(message, ...)
        end

        -- 获取模块名（从调用栈）
        local info = debug.getinfo(2, "n")
        local module = info and info.name or "main"

        log_message(level, message, module, get_location())
    end
end

_M.trace = make_log_func(_M.LEVEL.TRACE)
_M.debug = make_log_func(_M.LEVEL.DEBUG)
_M.info  = make_log_func(_M.LEVEL.INFO)
_M.warn  = make_log_func(_M.LEVEL.WARN)
_M.error = make_log_func(_M.LEVEL.ERROR)
_M.fatal = make_log_func(_M.LEVEL.FATAL)

-- 别名
_M.log = _M.info
_M.warning = _M.warn

--------------------------------------------------------------------------------
-- 便捷函数
--------------------------------------------------------------------------------

--[[
    记录异常
    @param err any 错误
    @param message string 额外消息
]]
function _M.exception(err, message)
    message = message or "Exception"
    local err_msg = type(err) == "string" and err or tostring(err)
    if message then
        log_message(_M.LEVEL.ERROR, message .. ": " .. err_msg, nil, get_location())
    else
        log_message(_M.LEVEL.ERROR, err_msg, nil, get_location())
    end
end

--[[
    获取内存中的日志
    @param min_level number 最低级别
    @param max_count number 最大条数
    @return table
]]
function _M.get_buffer(min_level, max_count)
    for _, output in ipairs(_outputs) do
        if output.writer == memory_writer then
            return output.writer:get(min_level, max_count)
        end
    end
    return {}
end

--[[
    清空内存缓冲区
]]
function _M.clear_buffer()
    for _, output in ipairs(_outputs) do
        if output.writer == memory_writer then
            output.writer:clear()
        end
    end
end

--------------------------------------------------------------------------------
-- 初始化
--------------------------------------------------------------------------------

-- 默认添加控制台输出
_M.add_output("console")

return _M
