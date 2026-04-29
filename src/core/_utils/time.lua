--[[
    XYuan Core - 时间工具模块
    提供跨平台的时间处理功能
]]

local _M = {
    _VERSION = "2.0.0",
}

--------------------------------------------------------------------------------
-- 常量定义
--------------------------------------------------------------------------------

local SECONDS_PER_MINUTE = 60
local SECONDS_PER_HOUR = 3600
local SECONDS_PER_DAY = 86400
local SECONDS_PER_WEEK = 604800

_M.SECONDS_PER_MINUTE = SECONDS_PER_MINUTE
_M.SECONDS_PER_HOUR = SECONDS_PER_HOUR
_M.SECONDS_PER_DAY = SECONDS_PER_DAY
_M.SECONDS_PER_WEEK = SECONDS_PER_WEEK

--------------------------------------------------------------------------------
-- 时间常量
--------------------------------------------------------------------------------

_M.MONDAY    = 1
_M.TUESDAY   = 2
_M.WEDNESDAY = 3
_M.THURSDAY  = 4
_M.FRIDAY    = 5
_M.SATURDAY  = 6
_M.SUNDAY    = 7

_M.JAN = 1;  _M.FEB = 2;  _M.MAR = 3;  _M.APR = 4
_M.MAY = 5;  _M.JUN = 6;  _M.JUL = 7;  _M.AUG = 8
_M.SEP = 9;  _M.OCT = 10; _M.NOV = 11; _M.DEC = 12

--------------------------------------------------------------------------------
-- 内部变量
--------------------------------------------------------------------------------

local os_date = os.date
local os_time = os.time
local os_clock = os.clock
local os_difftime = os.difftime
local math_floor = math.floor
local math_ceil = math.ceil
local math_mod = math.fmod or math.mod
local string_format = string.format
local table_concat = table.concat
local table_insert = table.insert
local table_unpack = table.unpack or unpack

--------------------------------------------------------------------------------
-- 私有函数
--------------------------------------------------------------------------------

-- 检查是否为闰年
local function is_leap_year(year)
    return (year % 4 == 0 and year % 100 ~= 0) or (year % 400 == 0)
end

-- 获取某月的天数
local function days_in_month(year, month)
    local days = {31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31}
    if month == 2 and is_leap_year(year) then
        return 29
    end
    return days[month]
end

-- 将时间戳转换为日期表
local function timestamp_to_table(ts)
    return os_date("*t", ts)
end

-- 将日期表转换为时间戳
local function table_to_timestamp(t)
    return os_time(t)
end

--------------------------------------------------------------------------------
-- 时间戳操作
--------------------------------------------------------------------------------

--[[
    获取当前时间戳（秒）
    @return number
]]
function _M.now()
    return math_floor(os_time())
end

--[[
    获取当前时间戳（毫秒）
    @return number
]]
function _M.now_ms()
    return math_ceil(os_clock() * 1000)
end

--[[
    获取当前时间戳（微秒）
    @return number
]]
function _M.now_us()
    return math_ceil(os_clock() * 1000000)
end

--[[
    将时间戳转换为日期表
    @param ts number 时间戳（秒）
    @return table {year, month, day, hour, min, sec, wday, yday, isdst}
]]
function _M.to_table(ts)
    if not ts then
        ts = _M.now()
    end
    return timestamp_to_table(ts)
end

--[[
    将日期表转换为时间戳
    @param t table 日期表
    @return number 时间戳
]]
function _M.from_table(t)
    return table_to_timestamp(t)
end

--[[
    获取当前 UTC 时间戳
    @return number
]]
function _M.utc_now()
    return math_floor(os_time(os_date("!*t")))
end

--[[
    获取 UTC 日期表
    @param ts number 时间戳（可选）
    @return table
]]
function _M.utc_to_table(ts)
    return os_date("!*t", ts)
end

--------------------------------------------------------------------------------
-- 时间格式化
--------------------------------------------------------------------------------

--[[
    格式化时间为字符串
    @param format string 格式字符串（与 os.date 兼容）
    @param ts number 时间戳（可选，默认当前时间）
    @return string
]]
function _M.format(format, ts)
    return os_date(format, ts)
end

--[[
    格式化为 ISO 8601 字符串
    @param ts number 时间戳（可选）
    @return string 如 "2024-01-15T10:30:00Z"
]]
function _M.iso(ts)
    ts = ts or _M.now()
    return os_date("!%Y-%m-%dT%H:%M:%SZ", ts)
end

--[[
    格式化为易读日期时间
    @param ts number 时间戳（可选）
    @return string 如 "2024-01-15 10:30:00"
]]
function _M.datetime(ts)
    ts = ts or _M.now()
    return os_date("%Y-%m-%d %H:%M:%S", ts)
end

--[[
    格式化为日期
    @param ts number 时间戳（可选）
    @return string 如 "2024-01-15"
]]
function _M.date(ts)
    ts = ts or _M.now()
    return os_date("%Y-%m-%d", ts)
end

--[[
    格式化为时间
    @param ts number 时间戳（可选）
    @return string 如 "10:30:00"
]]
function _M.time(ts)
    ts = ts or _M.now()
    return os_date("%H:%M:%S", ts)
end

--[[
    格式化为相对时间
    @param ts number 时间戳
    @return string 如 "刚刚"、"5分钟前"、"2小时前"
]]
function _M.relative(ts)
    local now = _M.now()
    local diff = now - ts

    if diff < 0 then
        return "未来"
    elseif diff < 60 then
        return "刚刚"
    elseif diff < 3600 then
        local m = math_floor(diff / 60)
        return m .. "分钟前"
    elseif diff < 86400 then
        local h = math_floor(diff / 3600)
        return h .. "小时前"
    elseif diff < 604800 then
        local d = math_floor(diff / 86400)
        return d .. "天前"
    else
        return _M.date(ts)
    end
end

--[[
    格式化为邮件日期格式（RFC 5322）
    @param ts number 时间戳
    @return string 如 "Mon, 15 Jan 2024 10:30:00 +0800"
]]
function _M.rfc5322(ts)
    ts = ts or _M.now()
    return os_date("%a, %d %b %Y %H:%M:%S", ts)
end

--------------------------------------------------------------------------------
-- 时间解析
--------------------------------------------------------------------------------

--[[
    解析 ISO 8601 字符串
    @param str string ISO 格式字符串
    @return number 时间戳
]]
function _M.parse_iso(str)
    local year, month, day, hour, min, sec = str:match("(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)")
    if year then
        return os_time({
            year = tonumber(year),
            month = tonumber(month),
            day = tonumber(day),
            hour = tonumber(hour),
            min = tonumber(min),
            sec = tonumber(sec),
            isdst = false
        })
    end
    return nil
end

--[[
    解析日期字符串
    @param str string 日期字符串
    @param fmt string 格式（可选，默认自动检测）
    @return number 时间戳
]]
function _M.parse(str, fmt)
    if not str then return nil end

    -- 尝试 ISO 格式
    if str:find("T") then
        return _M.parse_iso(str)
    end

    -- 尝试常见格式
    local year, month, day, hour, min, sec = str:match("(%d+)[/-](%d+)[/-](%d+)%s+(%d+):(%d+):(%d+)")
    if year then
        return os_time({
            year = tonumber(year),
            month = tonumber(month),
            day = tonumber(day),
            hour = tonumber(hour),
            min = tonumber(min),
            sec = tonumber(sec),
            isdst = false
        })
    end

    year, month, day = str:match("(%d+)[/-](%d+)[/-](%d+)")
    if year then
        return os_time({
            year = tonumber(year),
            month = tonumber(month),
            day = tonumber(day),
            hour = 0,
            min = 0,
            sec = 0,
            isdst = false
        })
    end

    return nil
end

--------------------------------------------------------------------------------
-- 时间计算
--------------------------------------------------------------------------------

--[[
    获取一天的开始时间戳
    @param ts number 时间戳（可选）
    @return number
]]
function _M.day_start(ts)
    ts = ts or _M.now()
    local t = timestamp_to_table(ts)
    return os_time({year = t.year, month = t.month, day = t.day, hour = 0, min = 0, sec = 0, isdst = false})
end

--[[
    获取一天的结束时间戳
    @param ts number 时间戳（可选）
    @return number
]]
function _M.day_end(ts)
    ts = ts or _M.now()
    local t = timestamp_to_table(ts)
    return os_time({year = t.year, month = t.month, day = t.day, hour = 23, min = 59, sec = 59, isdst = false})
end

--[[
    添加秒数
    @param ts number 时间戳
    @param seconds number 秒数（可为负）
    @return number
]]
function _M.add_seconds(ts, seconds)
    return ts + seconds
end

--[[
    添加分钟
    @param ts number 时间戳
    @param minutes number 分钟数
    @return number
]]
function _M.add_minutes(ts, minutes)
    return ts + minutes * SECONDS_PER_MINUTE
end

--[[
    添加小时
    @param ts number 时间戳
    @param hours number 小时数
    @return number
]]
function _M.add_hours(ts, hours)
    return ts + hours * SECONDS_PER_HOUR
end

--[[
    添加天数
    @param ts number 时间戳
    @param days number 天数
    @return number
]]
function _M.add_days(ts, days)
    return ts + days * SECONDS_PER_DAY
end

--[[
    添加周数
    @param ts number 时间戳
    @param weeks number 周数
    @return number
]]
function _M.add_weeks(ts, weeks)
    return ts + weeks * SECONDS_PER_WEEK
end

--[[
    添加月数
    @param ts number 时间戳
    @param months number 月数
    @return number
]]
function _M.add_months(ts, months)
    local t = timestamp_to_table(ts)
    local year = t.year
    local month = t.month + months

    while month > 12 do
        month = month - 12
        year = year + 1
    end
    while month < 1 do
        month = month + 12
        year = year - 1
    end

    local day = math_min(t.day, days_in_month(year, month))
    return os_time({year = year, month = month, day = day, hour = t.hour, min = t.min, sec = t.sec, isdst = false})
end

--[[
    添加年数
    @param ts number 时间戳
    @param years number 年数
    @return number
]]
function _M.add_years(ts, years)
    local t = timestamp_to_table(ts)
    local year = t.year + years
    local day = math_min(t.day, days_in_month(year, t.month))
    return os_time({year = year, month = t.month, day = day, hour = t.hour, min = t.min, sec = t.sec, isdst = false})
end

--------------------------------------------------------------------------------
-- 时间比较
--------------------------------------------------------------------------------

--[[
    计算两个时间戳的差值（秒）
    @param ts1 number 时间戳1
    @param ts2 number 时间戳2
    @return number 秒数
]]
function _M.diff(ts1, ts2)
    return os_difftime(ts1, ts2)
end

--[[
    检查是否是同一天
    @param ts1 number 时间戳1
    @param ts2 number 时间戳2
    @return boolean
]]
function _M.is_same_day(ts1, ts2)
    local t1 = timestamp_to_table(ts1)
    local t2 = timestamp_to_table(ts2)
    return t1.year == t2.year and t1.yday == t2.yday
end

--[[
    检查是否是今天
    @param ts number 时间戳
    @return boolean
]]
function _M.is_today(ts)
    return _M.is_same_day(ts, _M.now())
end

--[[
    检查是否是昨天
    @param ts number 时间戳
    @return boolean
]]
function _M.is_yesterday(ts)
    local yesterday = _M.add_days(_M.now(), -1)
    return _M.is_same_day(ts, yesterday)
end

--[[
    检查是否在本周
    @param ts number 时间戳
    @return boolean
]]
function _M.is_this_week(ts)
    local now = _M.now()
    local week_start = _M.day_start(now) - (timestamp_to_table(now).wday - 1) * SECONDS_PER_DAY
    local week_end = week_start + SECONDS_PER_WEEK
    return ts >= week_start and ts < week_end
end

--[[
    检查是否在本月
    @param ts number 时间戳
    @return boolean
]]
function _M.is_this_month(ts)
    local t = timestamp_to_table(ts)
    local now = _M.now()
    local n = timestamp_to_table(now)
    return t.year == n.year and t.month == n.month
end

--------------------------------------------------------------------------------
-- 时区操作
--------------------------------------------------------------------------------

--[[
    获取当前时区偏移（秒）
    @return number 如 28800 (UTC+8)
]]
function _M.timezone()
    local now = _M.now()
    local utc = _M.utc_now()
    return os_difftime(now, utc)
end

--[[
    获取当前时区名称
    @return string 如 "CST" 或 "+08:00"
]]
function _M.timezone_name()
    local offset = _M.timezone()
    local sign = offset >= 0 and "+" or "-"
    local hours = math_floor(math_abs(offset) / 3600)
    local mins = math_floor((math_abs(offset) % 3600) / 60)
    return string_format("%s%02d:%02d", sign, hours, mins)
end

--[[
    UTC 时间转换为本地时间
    @param ts number UTC 时间戳
    @return number 本地时间戳
]]
function _M.utc_to_local(ts)
    return ts + _M.timezone()
end

--[[
    本地时间转换为 UTC 时间
    @param ts number 本地时间戳
    @return number UTC 时间戳
]]
function _M.local_to_utc(ts)
    return ts - _M.timezone()
end

--------------------------------------------------------------------------------
-- 计时器
--------------------------------------------------------------------------------

--[[
    创建一个计时器
    @return function 返回一个函数，调用返回自上次调用以来的毫秒数
]]
function _M.timer()
    local last = _M.now_ms()
    return function()
        local now = _M.now_ms()
        local diff = now - last
        last = now
        return diff
    end
end

--[[
    睡眠指定毫秒数
    @param ms number 毫秒数
]]
function _M.sleep(ms)
    local handle = io.popen("usleep " .. (ms * 1000))
    if handle then
        handle:close()
    end
end

--[[
    高精度睡眠（使用 Lua 实现）
    @param ms number 毫秒数
]]
function _M.sleep_lua(ms)
    local target = _M.now_ms() + ms
    repeat until _M.now_ms() >= target
end

--------------------------------------------------------------------------------
-- 周相关
--------------------------------------------------------------------------------

--[[
    获取一周开始的时间戳（周一）
    @param ts number 时间戳（可选）
    @return number
]]
function _M.week_start(ts)
    ts = ts or _M.now()
    local t = timestamp_to_table(ts)
    local days_since_monday = (t.wday - _M.MONDAY + 7) % 7
    return _M.day_start(ts) - days_since_monday * SECONDS_PER_DAY
end

--[[
    获取一周结束的时间戳（周日 23:59:59）
    @param ts number 时间戳（可选）
    @return number
]]
function _M.week_end(ts)
    return _M.week_start(ts) + SECONDS_PER_WEEK - 1
end

--[[
    获取周数（ISO 8601 标准）
    @param ts number 时间戳（可选）
    @return number
]]
function _M.iso_week(ts)
    ts = ts or _M.now()
    local t = timestamp_to_table(ts)
    local jan1 = os_time({year = t.year, month = 1, day = 1, hour = 0, min = 0, sec = 0})
    local week1_start = _M.week_start(jan1)
    if jan1 < week1_start then
        week1_start = week1_start - SECONDS_PER_WEEK
    end
    return math_ceil((ts - week1_start) / SECONDS_PER_WEEK) + 1
end

--[[
    获取星期几名称
    @param wday number 星期几（1-7）
    @param short boolean 是否缩写（可选，默认 false）
    @return string
]]
function _M.weekday_name(wday, short)
    local names = {"星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日"}
    local short_names = {"周一", "周二", "周三", "周四", "周五", "周六", "周日"}
    local idx = ((wday - 1) % 7) + 1
    if short then
        return short_names[idx]
    end
    return names[idx]
end

--[[
    获取月份名称
    @param month number 月份（1-12）
    @param short boolean 是否缩写（可选，默认 false）
    @return string
]]
function _M.month_name(month, short)
    local names = {"一月", "二月", "三月", "四月", "五月", "六月",
                   "七月", "八月", "九月", "十月", "十一月", "十二月"}
    local short_names = {"1月", "2月", "3月", "4月", "5月", "6月",
                         "7月", "8月", "9月", "10月", "11月", "12月"}
    local idx = ((month - 1) % 12) + 1
    if short then
        return short_names[idx]
    end
    return names[idx]
end

--------------------------------------------------------------------------------
-- 辅助函数
--------------------------------------------------------------------------------

local math_abs = math.abs
local math_min = math.min
local math_max = math.max

--[[
    获取时间戳的各个部分
    @param ts number 时间戳（可选）
    @return number year, month, day, hour, min, sec, wday
]]
function _M.parts(ts)
    ts = ts or _M.now()
    local t = timestamp_to_table(ts)
    return t.year, t.month, t.day, t.hour, t.min, t.sec, t.wday
end

--[[
    检查时间戳是否有效
    @param ts number 时间戳
    @return boolean
]]
function _M.is_valid(ts)
    if type(ts) ~= "number" then return false end
    if ts < 0 then return false end
    -- 检查是否在合理范围内（1970-2100）
    if ts < 0 or ts > 4102444800 then return false end
    return true
end

return _M
