--[[
    时间工具模块 / Time Utilities Module

    提供跨平台的时间处理接口
    Cross-platform time utilities

    @module xiyuan.platform.time
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

-- 时间戳基准
_M.EPOCH = {
    UNIX = 0,        -- Unix 时间戳（秒）
    MS = 1,          -- 毫秒
    US = 2,          -- 微秒
    NS = 3           -- 纳秒
}

-- 常用格式化模板
_M.FORMAT = {
    ISO = "%Y-%m-%dT%H:%M:%S",
    ISO_DATE = "%Y-%m-%d",
    ISO_TIME = "%H:%M:%S",
    RFC822 = "%a, %d %b %Y %H:%M:%S %z",
    Chinese = "%Y年%m月%d日 %H:%M:%S",
    ChineseShort = "%Y-%m-%d %H:%M:%S",
    DateOnly = "%Y年%m月%d日",
    TimeOnly = "%H:%M:%S"
}

--------------------------------------------------------------------------------
-- 时间获取
--------------------------------------------------------------------------------

--[[
    获取当前 Unix 时间戳（秒）
    @return number 秒数
]]
function _M.now()
    return os.time()
end

--[[
    获取当前时间（秒，带小数）
    @return number 秒数
]]
function _M.now_float()
    local ok, time = pcall(require, "socket")  -- 如果有 socket 模块
    if ok and time then
        return time.gettime()
    end
    -- Fallback: 使用 os.time
    return os.time()
end

--[[
    获取高精度时间
    @return number 秒数（高精度）
]]
function _M.hires()
    -- Lua 5.5 支持 os.clock() 获取 CPU 时间
    -- 但我们需要墙钟时间，使用 socket 或系统命令
    local ok, socket = pcall(require, "socket")
    if ok and socket and socket.gettime then
        return socket.gettime()
    end
    -- Fallback: 使用 os.time（精度较低）
    return os.time()
end

--[[
    获取当前时间的 UTC 时间表
    @return table 时间表 {year, month, day, hour, min, sec, wday, yday, isdst}
]]
function _M.utc()
    return os.date("!*t")
end

--[[
    获取当前时间的本地时间表
    @return table 时间表
]]
function _M.localtime()
    return os.date("*t")
end

--------------------------------------------------------------------------------
-- 时间格式化
--------------------------------------------------------------------------------

--[[
    格式化时间
    @param timestamp number|nil 时间戳，默认当前时间
    @param format string|nil 格式字符串，默认 "%Y-%m-%d %H:%M:%S"
    @param utc boolean|nil 是否 UTC，默认 false
    @return string 格式化后的时间字符串
]]
function _M.format(timestamp, format, utc)
    timestamp = timestamp or os.time()
    format = format or _M.FORMAT.ChineseShort
    utc = utc or false

    local time_str
    if utc then
        time_str = os.date("!" .. format, timestamp)  -- UTC
    else
        time_str = os.date(format, timestamp)  -- 本地时间
    end

    return time_str
end

--[[
    格式化时间（快捷方法）
    @param timestamp number|nil 时间戳
    @return string 格式化后的时间
]]
function _M.str(timestamp)
    return _M.format(timestamp, _M.FORMAT.ChineseShort)
end

--[[
    获取相对时间描述
    @param timestamp number 时间戳
    @return string 相对描述
]]
function _M.relative(timestamp)
    local now = os.time()
    local diff = now - timestamp

    if diff < 0 then
        return "未来"
    elseif diff < 60 then
        return "刚刚"
    elseif diff < 3600 then
        local m = math.floor(diff / 60)
        return m .. "分钟前"
    elseif diff < 86400 then
        local h = math.floor(diff / 3600)
        return h .. "小时前"
    elseif diff < 604800 then
        local d = math.floor(diff / 86400)
        return d .. "天前"
    else
        return _M.format(timestamp, _M.FORMAT.ChineseShort)
    end
end

--------------------------------------------------------------------------------
-- 时间解析
--------------------------------------------------------------------------------

--[[
    解析时间字符串
    @param str string 时间字符串
    @param format string|nil 格式字符串
    @return number|nil 时间戳
]]
function _M.parse(str, format)
    if not str then return nil end

    -- 尝试直接解析时间戳
    local ts = tonumber(str)
    if ts then
        -- 判断是秒还是毫秒
        if ts > 1e11 then
            return math.floor(ts / 1000)
        end
        return ts
    end

    -- 解析格式化字符串
    format = format or _M.FORMAT.ChineseShort
    local time_table = os.date("!*t", os.time())

    -- 简单解析常见格式
    local year, month, day, hour, min, sec = str:match("(%d+)[^%d]+(%d+)[^%d]+(%d+)[^%d]+(%d+)[^%d]+(%d+)[^%d]+(%d+)")
    if year then
        time_table.year = tonumber(year)
        time_table.month = tonumber(month)
        time_table.day = tonumber(day)
        time_table.hour = tonumber(hour)
        time_table.min = tonumber(min)
        time_table.sec = tonumber(sec)
        return os.time(time_table)
    end

    -- ISO 格式解析
    year, month, day, hour, min, sec = str:match("(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)")
    if year then
        time_table.year = tonumber(year)
        time_table.month = tonumber(month)
        time_table.day = tonumber(day)
        time_table.hour = tonumber(hour)
        time_table.min = tonumber(min)
        time_table.sec = tonumber(sec)
        return os.time(time_table)
    end

    return nil
end

--------------------------------------------------------------------------------
-- 时间计算
--------------------------------------------------------------------------------

--[[
    添加时间
    @param timestamp number 起始时间戳
    @param amount number 数量
    @param unit string 单位 (second/minute/hour/day/week/month/year)
    @return number 新时间戳
]]
function _M.add(timestamp, amount, unit)
    local t = os.date("*t", timestamp)
    unit = (unit or "second"):lower()

    if unit == "second" then
        t.sec = t.sec + amount
    elseif unit == "minute" then
        t.min = t.min + amount
    elseif unit == "hour" then
        t.hour = t.hour + amount
    elseif unit == "day" then
        t.day = t.day + amount
    elseif unit == "week" then
        t.day = t.day + amount * 7
    elseif unit == "month" then
        t.month = t.month + amount
    elseif unit == "year" then
        t.year = t.year + amount
    end

    return os.time(t)
end

--[[
    获取一天的开始时间戳
    @param timestamp number|nil 时间戳，默认当前时间
    @return number 当天 00:00:00 的时间戳
]]
function _M.day_start(timestamp)
    timestamp = timestamp or os.time()
    local t = os.date("*t", timestamp)
    t.hour = 0
    t.min = 0
    t.sec = 0
    return os.time(t)
end

--[[
    获取一天的结束时间戳
    @param timestamp number|nil 时间戳，默认当前时间
    @return number 当天 23:59:59 的时间戳
]]
function _M.day_end(timestamp)
    timestamp = timestamp or os.time()
    local t = os.date("*t", timestamp)
    t.hour = 23
    t.min = 59
    t.sec = 59
    return os.time(t)
end

--[[
    计算两个时间戳的差
    @param t1 number 时间戳1
    @param t2 number 时间戳2
    @return table {days, hours, minutes, seconds, total_seconds}
]]
function _M.diff(t1, t2)
    local diff = math.abs(t2 - t1)
    return {
        days = math.floor(diff / 86400),
        hours = math.floor((diff % 86400) / 3600),
        minutes = math.floor((diff % 3600) / 60),
        seconds = diff % 60,
        total_seconds = diff
    }
end

--------------------------------------------------------------------------------
-- 计时器
--------------------------------------------------------------------------------

--[[
    创建计时器
    @return function 开始/检查函数
]]
function _M.timer()
    local start_time = _M.now_float()
    return function()
        return _M.now_float() - start_time
    end
end

return _M
