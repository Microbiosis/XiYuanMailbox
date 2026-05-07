--[[
XiYuanLocale.lua - 本地化工具与格式转换器

汐源邮箱 - 潮汐之源，连接无限

提供日期、时间、数字、货币等本地化格式化功能。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local ipairs = ipairs
local table = table
local string = string
local math = math
local os = os

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanLocale - 本地化工具
-- @type XiYuanLocale
local XiYuanLocale = {}
XiYuanLocale.__index = XiYuanLocale
XiYuanLocale.__name = "XiYuanLocale"

------------------------------------------------------------------------------
-- 地区配置
------------------------------------------------------------------------------

XiYuanLocale.REGION = {
    CN = "CN",  -- 中国
    TW = "TW",  -- 台湾
    HK = "HK",  -- 香港
    US = "US",  -- 美国
    GB = "GB",  -- 英国
    JP = "JP",  -- 日本
    KR = "KR",  -- 韩国
    DE = "DE",  -- 德国
    FR = "FR",  -- 法国
    ES = "ES",  -- 西班牙
    RU = "RU",  -- 俄罗斯
    BR = "BR",  -- 巴西
}

XiYuanLocale.REGION_CONFIG = {
    [XiYuanLocale.REGION.CN] = {
        decimal_sep = ".",
        thousands_sep = ",",
        currency_symbol = "¥",
        currency_code = "CNY",
        date_format = "%Y年%m月%d日",
        time_format = "%H:%M:%S",
        first_weekday = 1, -- 周一
        calendar_system = "gregorian",
    },
    [XiYuanLocale.REGION.TW] = {
        decimal_sep = ".",
        thousands_sep = ",",
        currency_symbol = "NT$",
        currency_code = "TWD",
        date_format = "%Y年%m月%d日",
        time_format = "%H:%M:%S",
        first_weekday = 1,
        calendar_system = "gregorian",
    },
    [XiYuanLocale.REGION.HK] = {
        decimal_sep = ".",
        thousands_sep = ",",
        currency_symbol = "HK$",
        currency_code = "HKD",
        date_format = "%Y年%m月%d日",
        time_format = "%H:%M:%S",
        first_weekday = 1,
        calendar_system = "gregorian",
    },
    [XiYuanLocale.REGION.US] = {
        decimal_sep = ".",
        thousands_sep = ",",
        currency_symbol = "$",
        currency_code = "USD",
        date_format = "%m/%d/%Y",
        time_format = "%I:%M %p",
        first_weekday = 0, -- 周日
        calendar_system = "gregorian",
    },
    [XiYuanLocale.REGION.GB] = {
        decimal_sep = ".",
        thousands_sep = ",",
        currency_symbol = "£",
        currency_code = "GBP",
        date_format = "%d/%m/%Y",
        time_format = "%H:%M",
        first_weekday = 1,
        calendar_system = "gregorian",
    },
    [XiYuanLocale.REGION.JP] = {
        decimal_sep = ".",
        thousands_sep = ",",
        currency_symbol = "¥",
        currency_code = "JPY",
        date_format = "%Y年%m月%d日",
        time_format = "%H:%M:%S",
        first_weekday = 0,
        calendar_system = "gregorian",
    },
    [XiYuanLocale.REGION.KR] = {
        decimal_sep = ".",
        thousands_sep = ",",
        currency_symbol = "₩",
        currency_code = "KRW",
        date_format = "%Y년 %m월 %d일",
        time_format = "%H:%M:%S",
        first_weekday = 0,
        calendar_system = "gregorian",
    },
    [XiYuanLocale.REGION.DE] = {
        decimal_sep = ",",
        thousands_sep = ".",
        currency_symbol = "€",
        currency_code = "EUR",
        currency_position = "after",
        date_format = "%d.%m.%Y",
        time_format = "%H:%M:%S",
        first_weekday = 1,
        calendar_system = "gregorian",
    },
    [XiYuanLocale.REGION.FR] = {
        decimal_sep = ",",
        thousands_sep = " ",
        currency_symbol = "€",
        currency_code = "EUR",
        date_format = "%d/%m/%Y",
        time_format = "%H:%M:%S",
        first_weekday = 1,
        calendar_system = "gregorian",
    },
    [XiYuanLocale.REGION.ES] = {
        decimal_sep = ",",
        thousands_sep = ".",
        currency_symbol = "€",
        currency_code = "EUR",
        date_format = "%d/%m/%Y",
        time_format = "%H:%M:%S",
        first_weekday = 1,
        calendar_system = "gregorian",
    },
    [XiYuanLocale.REGION.RU] = {
        decimal_sep = ",",
        thousands_sep = " ",
        currency_symbol = "₽",
        currency_code = "RUB",
        date_format = "%d.%m.%Y",
        time_format = "%H:%M:%S",
        first_weekday = 1,
        calendar_system = "gregorian",
    },
    [XiYuanLocale.REGION.BR] = {
        decimal_sep = ",",
        thousands_sep = ".",
        currency_symbol = "R$",
        currency_code = "BRL",
        date_format = "%d/%m/%Y",
        time_format = "%H:%M:%S",
        first_weekday = 0,
        calendar_system = "gregorian",
    },
}

------------------------------------------------------------------------------
-- 语言到地区映射
------------------------------------------------------------------------------

XiYuanLocale.LANG_TO_REGION = {
    ["zh_CN"] = XiYuanLocale.REGION.CN,
    ["zh_TW"] = XiYuanLocale.REGION.TW,
    ["zh_HK"] = XiYuanLocale.REGION.HK,
    ["zh_MO"] = XiYuanLocale.REGION.HK,
    ["en_US"] = XiYuanLocale.REGION.US,
    ["en_GB"] = XiYuanLocale.REGION.GB,
    ["ja_JP"] = XiYuanLocale.REGION.JP,
    ["ko_KR"] = XiYuanLocale.REGION.KR,
    ["de_DE"] = XiYuanLocale.REGION.DE,
    ["fr_FR"] = XiYuanLocale.REGION.FR,
    ["es_ES"] = XiYuanLocale.REGION.ES,
    ["ru_RU"] = XiYuanLocale.REGION.RU,
    ["pt_BR"] = XiYuanLocale.REGION.BR,
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建本地化工具实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanLocale 本地化工具实例 @en Create new instance
function XiYuanLocale.new(options)
    local self = setmetatable({}, XiYuanLocale)

    options = options or {}

    -- 获取地区配置
    local region = options.region or XiYuanLocale.LANG_TO_REGION[options.lang] or XiYuanLocale.REGION.US
    local config = XiYuanLocale.REGION_CONFIG[region] or XiYuanLocale.REGION_CONFIG[XiYuanLocale.REGION.US]

    -- 配置
    self._options = {
        region = region,
        lang = options.lang,
        decimal_sep = options.decimal_sep or config.decimal_sep,
        thousands_sep = options.thousands_sep or config.thousands_sep,
        currency_symbol = options.currency_symbol or config.currency_symbol,
        currency_code = options.currency_code or config.currency_code,
        currency_position = options.currency_position or config.currency_position,
        date_format = options.date_format or config.date_format,
        time_format = options.time_format or config.time_format,
        first_weekday = options.first_weekday or config.first_weekday,
        calendar_system = options.calendar_system or config.calendar_system,
    }

    return self
end

--- 从语言代码创建
function XiYuanLocale.from_lang(lang)
    return XiYuanLocale.new({ lang = lang })
end

--- 从地区代码创建
function XiYuanLocale.from_region(region)
    return XiYuanLocale.new({ region = region })
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

--- 获取地区代码
function XiYuanLocale:get_region()
    return self._options.region
end

--- 获取配置
function XiYuanLocale:get_config()
    local config = {}
    for k, v in pairs(self._options) do
        config[k] = v
    end
    return config
end

--- 更新配置
function XiYuanLocale:set_config(options)
    for k, v in pairs(options) do
        if self._options[k] ~= nil then
            self._options[k] = v
        end
    end
end

------------------------------------------------------------------------------
-- 数字格式化
------------------------------------------------------------------------------

--- 格式化数字
-- @tparam number num 数字 @en Format number
-- @tparam number decimals 小数位数
-- @treturn string 格式化后的数字
function XiYuanLocale:format_number(num, decimals)
    decimals = decimals or 2

    -- 获取本地化分隔符
    local decimal_sep = self._options.decimal_sep or "."
    local thousands_sep = self._options.thousands_sep or ","

    -- 格式化小数
    local formatted = string.format("%." .. decimals .. "f", num)

    -- 分割整数和小数部分
    local integer, fraction = formatted:match("^(%-?%d+)(%.%d+)")
    if not integer then
        return formatted
    end

    -- 处理符号
    local sign = ""
    if integer:sub(1, 1) == "-" then
        sign = "-"
        integer = integer:sub(2)
    end

    -- 添加千位分隔符
    local result = ""
    while #integer > 3 do
        result = thousands_sep .. integer:sub(-3) .. result
        integer = integer:sub(1, -4)
    end
    result = integer .. result

    -- 替换小数分隔符
    if fraction then
        fraction = decimal_sep .. fraction:sub(2)
    end

    return sign .. result .. (fraction or "")
end

--- 解析数字字符串
-- @tparam string str 数字字符串
-- @treturn number|nil 数字
function XiYuanLocale:parse_number(str)
    if not str then
        return nil
    end

    -- 获取本地化分隔符
    local decimal_sep = self._options.decimal_sep or "."
    local thousands_sep = self._options.thousands_sep or ","

    -- 转义用于 Lua pattern
    thousands_sep = thousands_sep:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1")
    decimal_sep = decimal_sep:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1")

    -- 移除千位分隔符
    str = str:gsub(thousands_sep, "")

    -- 替换小数分隔符
    str = str:gsub(decimal_sep, ".")

    return tonumber(str)
end

--- 格式化整数
-- @tparam number num 数字
-- @treturn string 格式化后的数字
function XiYuanLocale:format_integer(num)
    return self:format_number(num, 0)
end

--- 格式化百分比
-- @tparam number value 值 (0-1 或 0-100)
-- @tparam number decimals 小数位数
-- @treturn string 百分比字符串
function XiYuanLocale:format_percent(value, decimals)
    -- 如果值大于1，假设它是百分比
    local as_percent = true
    if value > 1 then
        as_percent = false
    end

    if as_percent then
        value = value * 100
    end

    decimals = decimals or 1
    return self:format_number(value, decimals) .. "%"
end

--- 格式化科学计数法
-- @tparam number num 数字
-- @tparam number decimals 小数位数
-- @treturn string 科学计数法字符串
function XiYuanLocale:format_scientific(num, decimals)
    decimals = decimals or 6
    return string.format("%." .. decimals .. "e", num)
end

------------------------------------------------------------------------------
-- 货币格式化
------------------------------------------------------------------------------

--- 格式化货币
-- @tparam number amount 金额 @en Format currency
-- @tparam table options 选项
-- @treturn string 货币字符串
function XiYuanLocale:format_currency(amount, options)
    options = options or {}

    local symbol = options.symbol or self._options.currency_symbol
    local code = options.code or self._options.currency_code
    local position = options.position or self._options.currency_position or "before"
    local show_code = options.show_code or false
    local decimals = options.decimals

    -- 格式化数字
    local formatted = self:format_number(amount, decimals)

    -- 构建货币字符串
    local result
    if position == "after" then
        result = formatted .. " " .. symbol
    else
        result = symbol .. formatted
    end

    -- 添加货币代码
    if show_code then
        result = result .. " " .. code
    end

    return result
end

--- 解析货币字符串
-- @tparam string str 货币字符串
-- @treturn number|nil 金额
function XiYuanLocale:parse_currency(str)
    if not str then
        return nil
    end

    -- 移除货币符号和代码
    str = str:gsub("[¥$€£₩₽R$]", "")
    str = str:gsub(self._options.currency_code, "")
    str = str:gsub("%s+", " ")
    str = str:match("^%s*(.-)%s*$")

    return self:parse_number(str)
end

------------------------------------------------------------------------------
-- 日期时间格式化
------------------------------------------------------------------------------

--- 格式化日期
-- @tparam number|table ts 时间戳或日期表 @en Format date
-- @tparam string format 格式字符串
-- @treturn string 格式化后的日期
function XiYuanLocale:format_date(ts, format)
    format = format or self._options.date_format

    local date
    if type(ts) == "number" then
        date = os.date("*t", ts)
    elseif type(ts) == "table" then
        date = ts
    else
        date = os.date("*t")
    end

    -- 单次 gsub 替代 7 次链式调用，消除中间字符串
    local y, m, d, wday = date.year, date.month, date.day, date.wday
    local m_abbr = self:_get_month_abbrev(m)
    local m_name = self:_get_month_name(m)
    local w_abbr = self:_get_weekday_abbrev(wday)
    local w_name = self:_get_weekday_name(wday)

    return (format:gsub("%%(.)", function(c)
        if c == "Y" then return string.format("%04d", y)
        elseif c == "m" then return string.format("%02d", m)
        elseif c == "d" then return string.format("%02d", d)
        elseif c == "b" then return m_abbr
        elseif c == "B" then return m_name
        elseif c == "a" then return w_abbr
        elseif c == "A" then return w_name
        end
        return "%" .. c
    end))
end

--- 格式化时间
-- @tparam number|table ts 时间戳或日期表
-- @tparam string format 格式字符串
-- @treturn string 格式化后的时间
function XiYuanLocale:format_time(ts, format)
    format = format or self._options.time_format

    local date
    if type(ts) == "number" then
        date = os.date("*t", ts)
    elseif type(ts) == "table" then
        date = ts
    else
        date = os.date("*t")
    end

    local h, mi, s = date.hour, date.min, date.sec
    local hour12 = h
    local ampm = "AM"
    if format:find("%%p", 1, true) then
        if h == 0 then hour12 = 12
        elseif h > 12 then hour12 = h - 12; ampm = "PM"
        elseif h == 12 then ampm = "PM"
        end
    end

    -- 单次 gsub 替代 5 次链式调用
    return (format:gsub("%%(.)", function(c)
        if c == "H" then return string.format("%02d", h)
        elseif c == "M" then return string.format("%02d", mi)
        elseif c == "S" then return string.format("%02d", s)
        elseif c == "I" then return string.format("%02d", hour12)
        elseif c == "p" then return ampm
        end
        return "%" .. c
    end))
end

--- 格式化日期时间
-- @tparam number|table ts 时间戳或日期表
-- @tparam string format 格式字符串
-- @treturn string 格式化后的日期时间
function XiYuanLocale:format_datetime(ts, format)
    format = format or (self._options.date_format .. " " .. self._options.time_format)
    return self:format_date(ts, format)
end

--- 解析日期字符串
-- @tparam string str 日期字符串 @en Parse date
-- @tparam string format 格式字符串
-- @treturn number|nil 时间戳
function XiYuanLocale:parse_date(str, format)
    format = format or self._options.date_format

    -- 简化实现：解析常见格式
    -- YYYY-MM-DD
    local year, month, day = str:match("(%d+)[/-](%d+)[/-](%d+)")
    if year and month and day then
        -- 处理两位数年份
        if #year == 2 then
            year = (tonumber(year) > 50 and "19" or "20") .. year
        end
        return os.time({ year = tonumber(year), month = tonumber(month), day = tonumber(day) })
    end

    return nil
end

--- 获取相对时间
-- @tparam number ts 时间戳 @en Format relative time
-- @tparam table options 选项
-- @treturn string 相对时间字符串
function XiYuanLocale:format_relative(ts, options)
    options = options or {}
    local now = os.time()
    local diff = now - ts

    local function plural(n, singular, plural)
        if n == 1 then
            return singular
        else
            return plural
        end
    end

    if diff < 60 then
        return "just now"
    elseif diff < 3600 then
        local mins = math.floor(diff / 60)
        return mins .. " " .. plural(mins, "minute", "minutes") .. " ago"
    elseif diff < 86400 then
        local hours = math.floor(diff / 3600)
        return hours .. " " .. plural(hours, "hour", "hours") .. " ago"
    elseif diff < 604800 then
        local days = math.floor(diff / 86400)
        return days .. " " .. plural(days, "day", "days") .. " ago"
    elseif diff < 2592000 then
        local weeks = math.floor(diff / 604800)
        return weeks .. " " .. plural(weeks, "week", "weeks") .. " ago"
    elseif diff < 31536000 then
        local months = math.floor(diff / 2592000)
        return months .. " " .. plural(months, "month", "months") .. " ago"
    else
        local years = math.floor(diff / 31536000)
        return years .. " " .. plural(years, "year", "years") .. " ago"
    end
end

------------------------------------------------------------------------------
-- 姓名格式化
------------------------------------------------------------------------------

--- 格式化姓名
-- @tparam string family_name 姓
-- @tparam string given_name 名
-- @tparam string order 顺序 ("family_given" 或 "given_family")
-- @treturn string 格式化后的姓名
function XiYuanLocale:format_name(family_name, given_name, order)
    order = order or self._options.name_order or "family_given"

    if order == "family_given" then
        return (family_name or "") .. (given_name or "")
    else
        return (given_name or "") .. (family_name or "")
    end
end

--- 解析姓名
-- @tparam string name 全名
-- @treturn table 姓和名
function XiYuanLocale:parse_name(name)
    if not name then
        return { family_name = "", given_name = "" }
    end

    -- 简单实现：按空格分割
    local parts = {}
    for part in name:gmatch("%S+") do
        table.insert(parts, part)
    end

    if #parts == 0 then
        return { family_name = "", given_name = "" }
    elseif #parts == 1 then
        return { family_name = "", given_name = parts[1] }
    else
        -- 假设最后一个是姓
        return {
            family_name = parts[#parts],
            given_name = table.concat(parts, " ", 1, #parts - 1)
        }
    end
end

------------------------------------------------------------------------------
-- 地址格式化
------------------------------------------------------------------------------

--- 格式化地址
-- @tparam table address 地址表
-- @treturn string 格式化后的地址
function XiYuanLocale:format_address(address)
    if not address then
        return ""
    end

    local parts = {}

    -- 街道地址
    if address.street then
        table.insert(parts, address.street)
    end

    -- 城市、州、邮编
    local city_line = ""
    if address.city then
        city_line = address.city
    end
    if address.state then
        city_line = city_line .. ", " .. address.state
    end
    if address.postal_code then
        city_line = city_line .. " " .. address.postal_code
    end
    if city_line ~= "" then
        table.insert(parts, city_line)
    end

    -- 国家
    if address.country then
        table.insert(parts, address.country)
    end

    return table.concat(parts, "\n")
end

------------------------------------------------------------------------------
-- 电话号码格式化
------------------------------------------------------------------------------

--- 格式化电话号码
-- @tparam string number 电话号码
-- @treturn string 格式化后的电话号码
function XiYuanLocale:format_phone(number)
    if not number then
        return ""
    end

    -- 移除非数字字符
    number = number:gsub("%D", "")

    -- 根据地区格式化
    local region = self._options.region

    if region == XiYuanLocale.REGION.US then
        if #number == 10 then
            return string.format("(%s) %s-%s",
                number:sub(1, 3),
                number:sub(4, 6),
                number:sub(7, 10))
        elseif #number == 11 and number:sub(1, 1) == "1" then
            return string.format("+1 (%s) %s-%s",
                number:sub(2, 4),
                number:sub(5, 7),
                number:sub(8, 11))
        end
    elseif region == XiYuanLocale.REGION.CN then
        if #number == 11 then
            return string.format("%s %s %s",
                number:sub(1, 3),
                number:sub(4, 7),
                number:sub(8, 11))
        end
    end

    -- 默认：每3位分隔
    return number:gsub("(%d%d%d)", "%1-"):sub(1, -2)
end

------------------------------------------------------------------------------
-- 单位格式化
------------------------------------------------------------------------------

--- 格式化字节大小
-- @tparam number bytes 字节数
-- @tparam string style 格式风格 ("iec" 或 "si")
-- @treturn string 格式化后的大小
function XiYuanLocale:format_bytes(bytes, style)
    style = style or "iec"

    local units, base
    if style == "si" then
        units = { "B", "KB", "MB", "GB", "TB", "PB" }
        base = 1000
    else
        units = { "B", "KiB", "MiB", "GiB", "TiB", "PiB" }
        base = 1024
    end

    local i = 1
    local value = bytes

    while value >= base and i < #units do
        value = value / base
        i = i + 1
    end

    if i == 1 then
        return string.format("%d %s", value, units[i])
    else
        return string.format("%.2f %s", value, units[i])
    end
end

--- 解析字节大小字符串
-- @tparam string str 大小字符串
-- @treturn number|nil 字节数
function XiYuanLocale:parse_bytes(str)
    if not str then
        return nil
    end

    local units = {
        ["B"] = 1,
        ["KB"] = 1024,
        ["MB"] = 1024 * 1024,
        ["GB"] = 1024 * 1024 * 1024,
        ["TB"] = 1024 * 1024 * 1024 * 1024,
        ["KiB"] = 1024,
        ["MiB"] = 1024 * 1024,
        ["GiB"] = 1024 * 1024 * 1024,
        ["TiB"] = 1024 * 1024 * 1024 * 1024,
    }

    local number = tonumber(str:match("%d+%.?%d*"))
    local unit = str:match("[KMGT]?i?B")

    if number and unit and units[unit] then
        return number * units[unit]
    end

    return nil
end

------------------------------------------------------------------------------
-- 长度和重量格式化
------------------------------------------------------------------------------

--- 格式化长度
-- @tparam number value 值
-- @tparam string unit 单位 ("m", "cm", "mm", "in", "ft", "yd")
-- @tparam string system 单位系统 ("metric" 或 "imperial")
-- @treturn string 格式化后的长度
function XiYuanLocale:format_length(value, unit, system)
    system = system or self._options.measurement_system or "metric"

    -- 转换为常用单位
    if system == "metric" then
        if unit == "mm" or unit == "millimeter" then
            value = value / 1000
            unit = "m"
        elseif unit == "cm" or unit == "centimeter" then
            value = value / 100
            unit = "m"
        elseif unit == "km" or unit == "kilometer" then
            value = value * 1000
            unit = "m"
        elseif unit == "in" or unit == "inch" then
            value = value * 0.0254
            unit = "m"
        elseif unit == "ft" or unit == "foot" then
            value = value * 0.3048
            unit = "m"
        end
    else
        if unit == "m" or unit == "meter" then
            value = value / 0.0254
            unit = "in"
        elseif unit == "cm" or unit == "centimeter" then
            value = value / 2.54
            unit = "in"
        elseif unit == "km" or unit == "kilometer" then
            value = value * 39370.1
            unit = "in"
        end
    end

    return string.format("%.2f %s", value, unit)
end

--- 格式化重量
-- @tparam number value 值
-- @tparam string unit 单位 ("kg", "g", "lb", "oz")
-- @tparam string system 单位系统 ("metric" 或 "imperial")
-- @treturn string 格式化后的重量
function XiYuanLocale:format_weight(value, unit, system)
    system = system or self._options.measurement_system or "metric"

    -- 转换为常用单位
    if system == "metric" then
        if unit == "g" or unit == "gram" then
            value = value / 1000
            unit = "kg"
        elseif unit == "lb" or unit == "pound" then
            value = value * 0.453592
            unit = "kg"
        elseif unit == "oz" or unit == "ounce" then
            value = value * 0.0283495
            unit = "kg"
        end
    else
        if unit == "kg" or unit == "kilogram" then
            value = value * 2.20462
            unit = "lb"
        elseif unit == "g" or unit == "gram" then
            value = value * 0.035274
            unit = "oz"
        end
    end

    return string.format("%.2f %s", value, unit)
end

------------------------------------------------------------------------------
-- 私有方法
------------------------------------------------------------------------------

--- 获取月份名称
function XiYuanLocale:_get_month_name(month)
    local months = {
        [1] = "January", [2] = "February", [3] = "March",
        [4] = "April", [5] = "May", [6] = "June",
        [7] = "July", [8] = "August", [9] = "September",
        [10] = "October", [11] = "November", [12] = "December"
    }
    return months[month] or ""
end

--- 获取月份缩写
function XiYuanLocale:_get_month_abbrev(month)
    local months = {
        [1] = "Jan", [2] = "Feb", [3] = "Mar",
        [4] = "Apr", [5] = "May", [6] = "Jun",
        [7] = "Jul", [8] = "Aug", [9] = "Sep",
        [10] = "Oct", [11] = "Nov", [12] = "Dec"
    }
    return months[month] or ""
end

--- 获取星期名称
function XiYuanLocale:_get_weekday_name(wday)
    local weekdays = {
        [1] = "Monday", [2] = "Tuesday", [3] = "Wednesday",
        [4] = "Thursday", [5] = "Friday", [6] = "Saturday", [7] = "Sunday"
    }
    return weekdays[wday] or ""
end

--- 获取星期缩写
function XiYuanLocale:_get_weekday_abbrev(wday)
    local weekdays = {
        [1] = "Mon", [2] = "Tue", [3] = "Wed",
        [4] = "Thu", [5] = "Fri", [6] = "Sat", [7] = "Sun"
    }
    return weekdays[wday] or ""
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanLocale
