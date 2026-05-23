--[[
    XiYuanLocale.lua - 本地化工具（薄封装层）
    -- @module XiYuanLocale

    V3.5.2: 格式化逻辑迁移到 Flutter (AppLocalizations) 和 Rust (ext.platform)。
    保留 OOP API 和地区配置常量供 Lua 侧兼容调用。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local string = string
local math = math
local os = os

local XiYuanLocale = {}
XiYuanLocale.__index = XiYuanLocale
XiYuanLocale.__name = "XiYuanLocale"

------------------------------------------------------------------------------
-- 地区配置常量
------------------------------------------------------------------------------

XiYuanLocale.REGION = {
    CN = "CN", TW = "TW", HK = "HK",
    US = "US", GB = "GB", JP = "JP", KR = "KR",
    DE = "DE", FR = "FR", ES = "ES", RU = "RU", BR = "BR",
}

XiYuanLocale.REGION_CONFIG = {
    CN = { decimal_sep = ".", thousands_sep = ",", currency_symbol = "¥",
           currency_code = "CNY", date_format = "%Y年%m月%d日",
           time_format = "%H:%M:%S", first_weekday = 1 },
    TW = { decimal_sep = ".", thousands_sep = ",", currency_symbol = "NT$",
           currency_code = "TWD", date_format = "%Y年%m月%d日",
           time_format = "%H:%M:%S", first_weekday = 1 },
    HK = { decimal_sep = ".", thousands_sep = ",", currency_symbol = "HK$",
           currency_code = "HKD", date_format = "%Y年%m月%d日",
           time_format = "%H:%M:%S", first_weekday = 1 },
    US = { decimal_sep = ".", thousands_sep = ",", currency_symbol = "$",
           currency_code = "USD", date_format = "%m/%d/%Y",
           time_format = "%I:%M %p", first_weekday = 0 },
    GB = { decimal_sep = ".", thousands_sep = ",", currency_symbol = "£",
           currency_code = "GBP", date_format = "%d/%m/%Y",
           time_format = "%H:%M", first_weekday = 1 },
    JP = { decimal_sep = ".", thousands_sep = ",", currency_symbol = "¥",
           currency_code = "JPY", date_format = "%Y年%m月%d日",
           time_format = "%H:%M:%S", first_weekday = 0 },
    KR = { decimal_sep = ".", thousands_sep = ",", currency_symbol = "₩",
           currency_code = "KRW", date_format = "%Y년 %m월 %d일",
           time_format = "%H:%M:%S", first_weekday = 0 },
    DE = { decimal_sep = ",", thousands_sep = ".", currency_symbol = "€",
           currency_code = "EUR", currency_position = "after",
           date_format = "%d.%m.%Y", time_format = "%H:%M:%S", first_weekday = 1 },
    FR = { decimal_sep = ",", thousands_sep = " ", currency_symbol = "€",
           currency_code = "EUR", date_format = "%d/%m/%Y",
           time_format = "%H:%M:%S", first_weekday = 1 },
    ES = { decimal_sep = ",", thousands_sep = ".", currency_symbol = "€",
           currency_code = "EUR", date_format = "%d/%m/%Y",
           time_format = "%H:%M:%S", first_weekday = 1 },
    RU = { decimal_sep = ",", thousands_sep = " ", currency_symbol = "₽",
           currency_code = "RUB", date_format = "%d.%m.%Y",
           time_format = "%H:%M:%S", first_weekday = 1 },
    BR = { decimal_sep = ",", thousands_sep = ".", currency_symbol = "R$",
           currency_code = "BRL", date_format = "%d/%m/%Y",
           time_format = "%H:%M:%S", first_weekday = 0 },
}

XiYuanLocale.LANG_TO_REGION = {
    zh_CN = "CN", zh_TW = "TW", zh_HK = "HK", zh_MO = "HK",
    en_US = "US", en_GB = "GB",
    ja_JP = "JP", ko_KR = "KR",
    de_DE = "DE", fr_FR = "FR", es_ES = "ES",
    ru_RU = "RU", pt_BR = "BR",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

function XiYuanLocale.new(options)
    local self = setmetatable({}, XiYuanLocale)
    options = options or {}

    local region = options.region
        or XiYuanLocale.LANG_TO_REGION[options.lang]
        or XiYuanLocale.REGION.US
    local config = XiYuanLocale.REGION_CONFIG[region]
        or XiYuanLocale.REGION_CONFIG[XiYuanLocale.REGION.US]

    self._options = {
        region           = region,
        lang             = options.lang,
        decimal_sep      = options.decimal_sep      or config.decimal_sep,
        thousands_sep    = options.thousands_sep     or config.thousands_sep,
        currency_symbol  = options.currency_symbol   or config.currency_symbol,
        currency_code    = options.currency_code     or config.currency_code,
        currency_position = options.currency_position or config.currency_position,
        date_format      = options.date_format       or config.date_format,
        time_format      = options.time_format       or config.time_format,
        first_weekday    = options.first_weekday     or config.first_weekday,
    }
    return self
end

function XiYuanLocale.from_lang(lang)   return XiYuanLocale.new({ lang = lang }) end
function XiYuanLocale.from_region(r)    return XiYuanLocale.new({ region = r }) end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

function XiYuanLocale:get_region() return self._options.region end

function XiYuanLocale:get_config()
    local c = {}; for k, v in pairs(self._options) do c[k] = v end; return c
end

function XiYuanLocale:set_config(opts)
    for k, v in pairs(opts) do
        if self._options[k] ~= nil then self._options[k] = v end
    end
end

------------------------------------------------------------------------------
-- 数字格式化
------------------------------------------------------------------------------

function XiYuanLocale:format_number(num, decimals)
    decimals = decimals or 2
    local ds = self._options.decimal_sep or "."
    local ts = self._options.thousands_sep or ","

    local formatted = string.format("%." .. decimals .. "f", num)
    local integer, fraction = formatted:match("^(%-?%d+)(%.%d+)")
    if not integer then return formatted end

    local sign = ""
    if integer:sub(1, 1) == "-" then sign = "-"; integer = integer:sub(2) end
    local result = ""
    while #integer > 3 do
        result = ts .. integer:sub(-3) .. result
        integer = integer:sub(1, -4)
    end
    return sign .. integer .. result .. (fraction and (ds .. fraction:sub(2)) or "")
end

function XiYuanLocale:parse_number(str)
    if not str then return nil end
    local ds = self._options.decimal_sep or "."
    local ts = self._options.thousands_sep or ","
    ts = ts:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1")
    ds = ds:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1")
    str = str:gsub(ts, ""):gsub(ds, ".")
    return tonumber(str)
end

function XiYuanLocale:format_integer(num) return self:format_number(num, 0) end

function XiYuanLocale:format_percent(value, decimals)
    if value > 1 then value = value / 100 end
    return self:format_number(value * 100, decimals or 1) .. "%"
end

function XiYuanLocale:format_scientific(num, decimals)
    return string.format("%." .. (decimals or 6) .. "e", num)
end

------------------------------------------------------------------------------
-- 货币格式化
------------------------------------------------------------------------------

function XiYuanLocale:format_currency(amount, options)
    options = options or {}
    local symbol  = options.symbol  or self._options.currency_symbol
    local code    = options.code    or self._options.currency_code
    local pos     = options.position or self._options.currency_position or "before"
    local dec     = options.decimals
    local formatted = self:format_number(amount, dec)
    local result
    if pos == "after" then result = formatted .. " " .. symbol
    else result = symbol .. formatted end
    if options.show_code then result = result .. " " .. code end
    return result
end

function XiYuanLocale:parse_currency(str)
    if not str then return nil end
    str = str:gsub("[¥$€£₩₽R$]", ""):gsub(self._options.currency_code, "")
    str = str:gsub("%s+", " "):match("^%s*(.-)%s*$")
    return self:parse_number(str)
end

------------------------------------------------------------------------------
-- 日期时间格式化
------------------------------------------------------------------------------

function XiYuanLocale:format_date(ts, format)
    format = format or self._options.date_format
    local date = type(ts) == "number" and os.date("*t", ts)
        or (type(ts) == "table" and ts or os.date("*t"))
    return (format:gsub("%%(.)", function(c)
        if c == "Y" then return string.format("%04d", date.year)
        elseif c == "m" then return string.format("%02d", date.month)
        elseif c == "d" then return string.format("%02d", date.day)
        elseif c == "H" then return string.format("%02d", date.hour)
        elseif c == "M" then return string.format("%02d", date.min)
        elseif c == "S" then return string.format("%02d", date.sec)
        end
        return "%" .. c
    end))
end

function XiYuanLocale:format_time(ts, format)
    format = format or self._options.time_format
    local date = type(ts) == "number" and os.date("*t", ts)
        or (type(ts) == "table" and ts or os.date("*t"))
    local h, mi, s = date.hour, date.min, date.sec
    local hour12 = h; local ampm = "AM"
    if format:find("%p", 1, true) then
        if h == 0 then hour12 = 12
        elseif h > 12 then hour12 = h - 12; ampm = "PM"
        elseif h == 12 then ampm = "PM" end
    end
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

function XiYuanLocale:format_datetime(ts, format)
    format = format or (self._options.date_format .. " " .. self._options.time_format)
    return self:format_date(ts, format)
end

function XiYuanLocale:parse_date(str)
    if not str then return nil end
    local year, month, day = str:match("(%d+)[/-](%d+)[/-](%d+)")
    if year and month and day then
        if #year == 2 then year = (tonumber(year) > 50 and "19" or "20") .. year end
        return os.time({ year = tonumber(year), month = tonumber(month), day = tonumber(day) })
    end
    return nil
end

function XiYuanLocale:format_relative(ts)
    local diff = os.time() - ts
    if diff < 60       then return "just now" end
    if diff < 3600     then return math.floor(diff / 60) .. " minutes ago" end
    if diff < 86400    then return math.floor(diff / 3600) .. " hours ago" end
    if diff < 604800   then return math.floor(diff / 86400) .. " days ago" end
    if diff < 2592000  then return math.floor(diff / 604800) .. " weeks ago" end
    if diff < 31536000 then return math.floor(diff / 2592000) .. " months ago" end
    return math.floor(diff / 31536000) .. " years ago"
end

------------------------------------------------------------------------------
-- 姓名 / 地址 / 电话
------------------------------------------------------------------------------

function XiYuanLocale:format_name(family_name, given_name, order)
    order = order or "family_given"
    if order == "family_given" then
        return (family_name or "") .. (given_name or "")
    else
        return (given_name or "") .. (family_name or "")
    end
end

function XiYuanLocale:parse_name(name)
    if not name then return { family_name = "", given_name = "" } end
    local parts = {}; for p in name:gmatch("%S+") do parts[#parts + 1] = p end
    if #parts == 0 then return { family_name = "", given_name = "" }
    elseif #parts == 1 then return { family_name = "", given_name = parts[1] }
    else return { family_name = parts[#parts],
                  given_name = table.concat(parts, " ", 1, #parts - 1) }
    end
end

function XiYuanLocale:format_address(address)
    if not address then return "" end
    local parts = {}
    if address.street then parts[#parts + 1] = address.street end
    local city_line = ""
    if address.city then city_line = address.city end
    if address.state then city_line = city_line .. ", " .. address.state end
    if address.postal_code then city_line = city_line .. " " .. address.postal_code end
    if city_line ~= "" then parts[#parts + 1] = city_line end
    if address.country then parts[#parts + 1] = address.country end
    return table.concat(parts, "\n")
end

function XiYuanLocale:format_phone(number)
    if not number then return "" end
    number = number:gsub("%D", "")
    local region = self._options.region
    if region == "US" then
        if #number == 10 then
            return string.format("(%s) %s-%s", number:sub(1,3), number:sub(4,6), number:sub(7,10))
        elseif #number == 11 and number:sub(1,1) == "1" then
            return string.format("+1 (%s) %s-%s", number:sub(2,4), number:sub(5,7), number:sub(8,11))
        end
    elseif region == "CN" then
        if #number == 11 then
            return string.format("%s %s %s", number:sub(1,3), number:sub(4,7), number:sub(8,11))
        end
    end
    return number:gsub("(%d%d%d)", "%1-"):sub(1, -2)
end

------------------------------------------------------------------------------
-- 单位格式化
------------------------------------------------------------------------------

function XiYuanLocale:format_bytes(bytes, style)
    style = style or "iec"
    local units, base
    if style == "si" then units = {"B","KB","MB","GB","TB","PB"}; base = 1000
    else units = {"B","KiB","MiB","GiB","TiB","PiB"}; base = 1024 end
    local i, value = 1, bytes
    while value >= base and i < #units do value = value / base; i = i + 1 end
    if i == 1 then return string.format("%d %s", value, units[i])
    else return string.format("%.2f %s", value, units[i]) end
end

function XiYuanLocale:parse_bytes(str)
    if not str then return nil end
    local units = {
        B=1, KB=1024, MB=1024^2, GB=1024^3, TB=1024^4,
        KiB=1024, MiB=1024^2, GiB=1024^3, TiB=1024^4,
    }
    local num = tonumber(str:match("%d+%.?%d*"))
    local unit = str:match("[KMGT]?i?B")
    if num and unit and units[unit] then return num * units[unit] end
    return nil
end

function XiYuanLocale:format_length(value, unit, system)
    system = system or "metric"
    if system == "metric" then
        if unit == "mm" or unit == "millimeter" then value = value / 1000; unit = "m"
        elseif unit == "cm" or unit == "centimeter" then value = value / 100; unit = "m"
        elseif unit == "km" or unit == "kilometer" then value = value * 1000; unit = "m"
        elseif unit == "in" or unit == "inch" then value = value * 0.0254; unit = "m"
        elseif unit == "ft" or unit == "foot" then value = value * 0.3048; unit = "m" end
    else
        if unit == "m" or unit == "meter" then value = value / 0.0254; unit = "in"
        elseif unit == "cm" or unit == "centimeter" then value = value / 2.54; unit = "in"
        elseif unit == "km" or unit == "kilometer" then value = value * 39370.1; unit = "in" end
    end
    return string.format("%.2f %s", value, unit)
end

function XiYuanLocale:format_weight(value, unit, system)
    system = system or "metric"
    if system == "metric" then
        if unit == "g" or unit == "gram" then value = value / 1000; unit = "kg"
        elseif unit == "lb" or unit == "pound" then value = value * 0.453592; unit = "kg"
        elseif unit == "oz" or unit == "ounce" then value = value * 0.0283495; unit = "kg" end
    else
        if unit == "kg" or unit == "kilogram" then value = value * 2.20462; unit = "lb"
        elseif unit == "g" or unit == "gram" then value = value * 0.035274; unit = "oz" end
    end
    return string.format("%.2f %s", value, unit)
end

return XiYuanLocale
