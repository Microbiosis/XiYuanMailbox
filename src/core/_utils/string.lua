--[[
    XYuan Core - 字符串工具模块
    提供常用的字符串操作函数
]]

local _M = {
    _VERSION = "2.0.0",
}

--------------------------------------------------------------------------------
-- 内部引用
--------------------------------------------------------------------------------

local type = type
local string_sub = string.sub
local string_len = string.len
local string_byte = string.byte
local string_char = string.char
local string_find = string.find
local string_match = string.match
local string_gmatch = string.gmatch
local string_gsub = string.gsub
local string_format = string.format
local string_rep = string.rep
local string_reverse = string.reverse
local string_lower = string.lower
local string_upper = string.upper
local string_format = string.format
local table_concat = table.concat
local table_insert = table.insert
local tonumber = tonumber
local tostring = tostring
local math_floor = math.floor
local math_ceil = math.ceil
local rawget = rawget

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

_M.EMPTY = ""
_M.SPACE = " "
_M.NEWLINE = "\n"
_M.TAB = "\t"

-- 空白字符
_M.WHITESPACE = "[ \t\r\n\v\f]"
_M.WHITESPACE_CHARS = " \t\r\n\v\f"

--------------------------------------------------------------------------------
-- 类型判断
--------------------------------------------------------------------------------

--[[
    检查是否是字符串
    @param v any 任意值
    @return boolean
]]
function _M.is_string(v)
    return type(v) == "string"
end

--[[
    检查是否是空字符串
    @param s string
    @return boolean
]]
function _M.is_empty(s)
    return type(s) ~= "string" or s == ""
end

--[[
    检查是否只包含空白字符
    @param s string
    @return boolean
]]
function _M.is_blank(s)
    return type(s) ~= "string" or s:match("^" .. _M.WHITESPACE .. "*$")
end

--------------------------------------------------------------------------------
-- 基础操作
--------------------------------------------------------------------------------

--[[
    安全转换为字符串
    @param v any 任意值
    @return string
]]
function _M.to_string(v)
    if v == nil then
        return ""
    elseif type(v) == "string" then
        return v
    elseif type(v) == "number" then
        return tostring(v)
    elseif type(v) == "boolean" then
        return v and "true" or "false"
    elseif type(v) == "table" then
        -- 尝试 __tostring 元方法
        local mt = getmetatable(v)
        if mt and mt.__tostring then
            return tostring(v)
        end
        return tostring(v)
    else
        return tostring(v)
    end
end

--[[
    安全转换为数字
    @param s string
    @param default number 默认值
    @return number
]]
function _M.to_number(s, default)
    local n = tonumber(s)
    if n then
        return n
    end
    return default
end

--[[
    重复字符串
    @param s string
    @param n number 重复次数
    @return string
]]
function _M.repeat(s, n)
    if type(s) ~= "string" or type(n) ~= "number" then
        return ""
    end
    return string_rep(s, n)
end

--[[
    连接字符串
    @param t table 字符串数组
    @param sep string 分隔符
    @return string
]]
function _M.join(t, sep)
    if type(t) ~= "table" then return "" end
    sep = sep or ""
    return table_concat(t, sep)
end

--[[
    分割字符串
    @param s string
    @param sep string 分隔符（支持模式）
    @param limit number 最大分割次数
    @return table
]]
function _M.split(s, sep, limit)
    if type(s) ~= "string" then return {} end
    sep = sep or " "
    limit = limit or -1

    if sep == "" then
        local result = {}
        for i = 1, #s do
            table_insert(result, string_sub(s, i, i))
        end
        return result
    end

    local result = {}
    local count = 0
    local pos = 1

    while count < limit or limit == -1 do
        local start, end_pos = string_find(s, sep, pos, true)
        if not start then
            break
        end
        table_insert(result, string_sub(s, pos, start - 1))
        pos = end_pos + 1
        count = count + 1
    end

    table_insert(result, string_sub(s, pos))
    return result
end

--------------------------------------------------------------------------------
-- 大小写转换
--------------------------------------------------------------------------------

--[[
    转小写
    @param s string
    @return string
]]
function _M.lower(s)
    if type(s) ~= "string" then return "" end
    return string_lower(s)
end

--[[
    转大写
    @param s string
    @return string
]]
function _M.upper(s)
    if type(s) ~= "string" then return "" end
    return string_upper(s)
end

--[[
    首字母大写
    @param s string
    @return string
]]
function _M.capitalize(s)
    if type(s) ~= "string" or s == "" then return "" end
    return string_upper(string_sub(s, 1, 1)) .. string_lower(string_sub(s, 2))
end

--[[
    驼峰命名
    @param s string
    @param upper_first boolean 是否首字母大写
    @return string
]]
function _M.camel(s, upper_first)
    if type(s) ~= "string" then return "" end
    local parts = _M.split(_M.trim(s), "[_%-%s]+")
    local result = {}
    for i, part in ipairs(parts) do
        if i == 1 and not upper_first then
            table_insert(result, _M.lower(part))
        else
            table_insert(result, _M.capitalize(part))
        end
    end
    return table_concat(result)
end

--[[
    下划线命名
    @param s string
    @return string
]]
function _M.underscore(s)
    if type(s) ~= "string" then return "" end
    local result = s
    -- 插入下划线在大写字母前
    result = result:gsub("(%u)", "_%1")
    -- 转小写
    result = string_lower(result)
    -- 移除开头下划线
    result = result:gsub("^_", "")
    -- 空格和连字符替换为下划线
    result = result:gsub("[%s%-%s]+", "_")
    -- 多个下划线合并
    result = result:gsub("_+", "_")
    return result
end

--[[
    短横线命名（kebab-case）
    @param s string
    @return string
]]
function _M.kebab(s)
    if type(s) ~= "string" then return "" end
    return _M.underscore(s):gsub("_", "-")
end

--------------------------------------------------------------------------------
-- 修剪和填充
--------------------------------------------------------------------------------

--[[
    去除首尾空白
    @param s string
    @return string
]]
function _M.trim(s)
    if type(s) ~= "string" then return "" end
    return s:match("^%s*(.-)%s*$") or ""
end

--[[
    去除左侧空白
    @param s string
    @return string
]]
function _M.ltrim(s)
    if type(s) ~= "string" then return "" end
    return s:match("^%s*(.*)$") or ""
end

--[[
    去除右侧空白
    @param s string
    @return string
]]
function _M.rtrim(s)
    if type(s) ~= "string" then return "" end
    return s:match("^(.-)%s*$") or ""
end

--[[
    去除首尾指定字符
    @param s string
    @param chars string 要去除的字符集
    @return string
]]
function _M.trim_chars(s, chars)
    if type(s) ~= "string" then return "" end
    chars = chars or " "
    local pattern = "^[" .. chars .. "]*(.-)[" .. chars .. "]*$"
    return s:match(pattern) or ""
end

--[[
    左填充
    @param s string
    @param length number 目标长度
    @param char string 填充字符
    @return string
]]
function _M.lpad(s, length, char)
    if type(s) ~= "string" then s = "" end
    char = char or " "
    local pad_len = length - #s
    if pad_len <= 0 then
        return s
    end
    return string_rep(char, pad_len) .. s
end

--[[
    右填充
    @param s string
    @param length number 目标长度
    @param char string 填充字符
    @return string
]]
function _M.rpad(s, length, char)
    if type(s) ~= "string" then s = "" end
    char = char or " "
    local pad_len = length - #s
    if pad_len <= 0 then
        return s
    end
    return s .. string_rep(char, pad_len)
end

--[[
    两侧填充
    @param s string
    @param length number 目标长度
    @param char string 填充字符
    @return string
]]
function _M.pad(s, length, char)
    if type(s) ~= "string" then s = "" end
    char = char or " "
    local pad_len = length - #s
    if pad_len <= 0 then
        return s
    end
    local left = math_floor(pad_len / 2)
    local right = pad_len - left
    return string_rep(char, left) .. s .. string_rep(char, right)
end

--[[
    截断字符串
    @param s string
    @param length number 最大长度
    @param suffix string 后缀
    @return string
]]
function _M.truncate(s, length, suffix)
    if type(s) ~= "string" then return "" end
    suffix = suffix or "..."
    length = length or 30
    if #s <= length then
        return s
    end
    return string_sub(s, 1, length - #suffix) .. suffix
end

--------------------------------------------------------------------------------
-- 子字符串操作
--------------------------------------------------------------------------------

--[[
    获取子字符串
    @param s string
    @param start number 开始位置（1-based）
    @param stop number 结束位置（1-based，含）
    @return string
]]
function _M.substr(s, start, stop)
    if type(s) ~= "string" then return "" end
    start = start or 1
    if start < 0 then
        start = #s + start + 1
    end
    if stop then
        if stop < 0 then
            stop = #s + stop + 1
        end
        return string_sub(s, start, stop)
    else
        return string_sub(s, start)
    end
end

--[[
    获取左边 N 个字符
    @param s string
    @param n number
    @return string
]]
function _M.left(s, n)
    return _M.substr(s, 1, n)
end

--[[
    获取右边 N 个字符
    @param s string
    @param n number
    @return string
]]
function _M.right(s, n)
    return _M.substr(s, -n)
end

--[[
    检查是否以指定字符串开头
    @param s string
    @param prefix string 前缀
    @param ignore_case boolean 是否忽略大小写
    @return boolean
]]
function _M.starts_with(s, prefix, ignore_case)
    if type(s) ~= "string" or type(prefix) ~= "string" then
        return false
    end
    if #prefix > #s then
        return false
    end
    local start = string_sub(s, 1, #prefix)
    if ignore_case then
        return string_lower(start) == string_lower(prefix)
    end
    return start == prefix
end

--[[
    检查是否以指定字符串结尾
    @param s string
    @param suffix string 后缀
    @param ignore_case boolean 是否忽略大小写
    @return boolean
]]
function _M.ends_with(s, suffix, ignore_case)
    if type(s) ~= "string" or type(suffix) ~= "string" then
        return false
    end
    if #suffix > #s then
        return false
    end
    local end_str = string_sub(s, #s - #suffix + 1)
    if ignore_case then
        return string_lower(end_str) == string_lower(suffix)
    end
    return end_str == suffix
end

--------------------------------------------------------------------------------
-- 查找和替换
--------------------------------------------------------------------------------

--[[
    查找子字符串位置
    @param s string
    @param pattern string 模式或字面字符串
    @param start number 开始位置
    @param plain boolean 是否字面匹配
    @return number 位置（1-based），未找到返回 nil
]]
function _M.index_of(s, pattern, start, plain)
    if type(s) ~= "string" then return nil end
    start = start or 1
    if plain then
        local pos = string_find(s, pattern, start, true)
        return pos
    else
        local pos = string_find(s, pattern, start)
        return pos
    end
end

--[[
    查找最后一次出现的位置
    @param s string
    @param pattern string 模式或字面字符串
    @param plain boolean 是否字面匹配
    @return number 位置（1-based），未找到返回 nil
]]
function _M.last_index_of(s, pattern, plain)
    if type(s) ~= "string" then return nil end
    local pos
    local start = 1
    repeat
        local next_pos
        if plain then
            next_pos = string_find(s, pattern, start, true)
        else
            next_pos = string_find(s, pattern, start)
        end
        if next_pos then
            pos = next_pos
            start = next_pos + 1
        end
    until not pos or not start

    return pos
end

--[[
    替换第一次出现
    @param s string
    @param pattern string 要替换的内容
    @param replacement string 替换内容
    @return string
]]
function _M.replace(s, pattern, replacement)
    if type(s) ~= "string" then return "" end
    if string_find(s, pattern, 1, true) then
        return (s:gsub(pattern, replacement, 1))
    end
    return s
end

--[[
    替换所有出现
    @param s string
    @param pattern string 要替换的内容
    @param replacement string 替换内容
    @return string
]]
function _M.replace_all(s, pattern, replacement)
    if type(s) ~= "string" then return "" end
    return (s:gsub(pattern, replacement))
end

--[[
    计算出现次数
    @param s string
    @param pattern string 模式
    @return number
]]
function _M.count(s, pattern)
    if type(s) ~= "string" then return 0 end
    local count = 0
    for _ in s:gmatch(pattern) do
        count = count + 1
    end
    return count
end

--------------------------------------------------------------------------------
-- 模式匹配
--------------------------------------------------------------------------------

--[[
    检查是否包含
    @param s string
    @param pattern string 模式
    @param start number 开始位置
    @return boolean
]]
function _M.contains(s, pattern, start)
    if type(s) ~= "string" then return false end
    return string_find(s, pattern, start) ~= nil
end

--[[
    检查是否匹配模式
    @param s string
    @param pattern string 模式
    @return boolean
]]
function _M.match(s, pattern)
    if type(s) ~= "string" then return false end
    return string_match(s, pattern) ~= nil
end

--[[
    转义正则特殊字符
    @param s string
    @return string
]]
function _M.escape(s)
    if type(s) ~= "string" then return "" end
    return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1"))
end

--[[
    转义 Lua 模式特殊字符（用于字符串字面量）
    @param s string
    @return string
]]
function _M.escape_lua(s)
    if type(s) ~= "string" then return "" end
    return (s:gsub("[%\\%'%\"]", "\\%1"))
end

--[[
    捕获所有匹配
    @param s string
    @param pattern string 模式
    @return table
]]
function _M.capture(s, pattern)
    if type(s) ~= "string" then return {} end
    local result = {}
    for v in s:gmatch(pattern) do
        table_insert(result, v)
    end
    return result
end

--[[
    捕获所有匹配（多组）
    @param s string
    @param pattern string 模式
    @return table {{v1, v2, ...}, ...}
]]
function _M.captures(s, pattern)
    if type(s) ~= "string" then return {} end
    local result = {}
    for v1, v2, v3, v4, v5, v6 in s:gmatch(pattern) do
        local group = {v1, v2, v3, v4, v5, v6}
        -- 移除末尾 nil
        while #group > 0 and group[#group] == nil do
            table_remove(group)
        end
        table_insert(result, group)
    end
    return result
end

--------------------------------------------------------------------------------
-- 格式化
--------------------------------------------------------------------------------

--[[
    字符串格式化
    @param format string 格式字符串
    @param ... any 参数
    @return string
]]
function _M.format(format, ...)
    if type(format) ~= "string" then return "" end
    return string_format(format, ...)
end

--[[
    模板替换
    @param template string 模板字符串
    @param vars table 变量表
    @param pattern string 变量模式
    @return string
]]
function _M.template(template, vars, pattern)
    if type(template) ~= "string" then return "" end
    if type(vars) ~= "table" then return template end
    pattern = pattern or "%{%w+%}"

    return (template:gsub(pattern, function(match)
        local key = match:match("%{(%w+)%}")
        return vars[key] or match
    end))
end

--------------------------------------------------------------------------------
-- 数字格式化
--------------------------------------------------------------------------------

--[[
    格式化数字（添加千分位分隔符）
    @param n number
    @param decimals number 小数位数
    @return string
]]
function _M.number_format(n, decimals)
    if type(n) ~= "number" then return "0" end
    decimals = decimals or 0
    local formatted = string_format("%." .. decimals .. "f", n)
    local k
    while true do
        formatted, k = string_gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
        if k == 0 then break end
    end
    return formatted
end

--[[
    数字转中文
    @param n number
    @return string
]]
function _M.number_cn(n)
    if type(n) ~= "number" then return "" end
    local units = {"", "十", "百", "千", "万", "亿"}
    local digits = {"零", "一", "二", "三", "四", "五", "六", "七", "八", "九"}

    if n == 0 then return "零" end
    if n < 0 then return "负" .. _M.number_cn(-n) end

    local result = ""
    local unit_idx = 1

    while n > 0 do
        local digit = n % 10
        if digit ~= 0 then
            result = digits[digit + 1] .. units[unit_idx] .. result
        elseif #result > 0 and not result:match("^零") then
            result = "零" .. result
        end
        n = math_floor(n / 10)
        unit_idx = unit_idx + 1
    end

    -- 清理
    result = result:gsub("零+", "零")
    result = result:gsub("^零+", "")
    result = result:gsub("零$", "")

    -- 十的处理
    result = result:gsub("^一十", "十")

    return result
end

--------------------------------------------------------------------------------
-- 编码/解码
--------------------------------------------------------------------------------

--[[
    URL 编码
    @param s string
    @param space_as_plus boolean 空格是否编码为 +
    @return string
]]
function _M.url_encode(s, space_as_plus)
    if type(s) ~= "string" then return "" end
    local result = s:gsub("[^%w%-_%.%~]", function(c)
        return string_format("%%%02X", string_byte(c))
    end)
    if space_as_plus then
        result = result:gsub("%%20", "+")
    end
    return result
end

--[[
    URL 解码
    @param s string
    @param plus_as_space boolean + 是否解码为空格
    @return string
]]
function _M.url_decode(s, plus_as_space)
    if type(s) ~= "string" then return "" end
    if plus_as_space then
        s = s:gsub("+", " ")
    end
    return (s:gsub("%%([0-9A-Fa-f][0-9A-Fa-f])", function(hex)
        return string_char(tonumber(hex, 16))
    end))
end

--[[
    Base64 编码
    @param s string
    @return string
]]
function _M.base64_encode(s)
    if type(s) ~= "string" then return "" end
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}
    local i = 1

    while i <= #s do
        local b1 = string_byte(s, i)
        local b2 = i + 1 <= #s and string_byte(s, i + 1) or 0
        local b3 = i + 2 <= #s and string_byte(s, i + 2) or 0

        local triple = (b1 << 16) + (b2 << 8) + b3

        table_insert(result, string_sub(b64chars, (triple >> 18) + 1, (triple >> 18) + 1))
        table_insert(result, string_sub(b64chars, ((triple >> 12) & 63) + 1, ((triple >> 12) & 63) + 1))
        table_insert(result, i + 1 <= #s and string_sub(b64chars, ((triple >> 6) & 63) + 1, ((triple >> 6) & 63) + 1) or "=")
        table_insert(result, i + 2 <= #s and string_sub(b64chars, (triple & 63) + 1, (triple & 63) + 1) or "=")

        i = i + 3
    end

    return table_concat(result)
end

--[[
    Base64 解码
    @param s string
    @return string
]]
function _M.base64_decode(s)
    if type(s) ~= "string" then return "" end
    s = s:gsub("[^A-Za-z0-9%+/%=]", "")

    local b64_to_bin = {}
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    for i = 1, #b64chars do
        b64_to_bin[string_sub(b64chars, i, i)] = i - 1
    end

    local result = {}
    local i = 1

    while i <= #s do
        local padding = s:sub(-2) == "==" and 2 or s:sub(-1) == "=" and 1 or 0

        local b1 = b64_to_bin[string_sub(s, i, i)] or 0
        local b2 = b64_to_bin[string_sub(s, i + 1, i + 1)] or 0
        local b3 = b64_to_bin[string_sub(s, i + 2, i + 2)] or 0
        local b4 = b64_to_bin[string_sub(s, i + 3, i + 3)] or 0

        local triple = (b1 << 18) + (b2 << 12) + (b3 << 6) + b4

        table_insert(result, string_char((triple >> 16) & 0xFF))
        if padding < 2 then
            table_insert(result, string_char((triple >> 8) & 0xFF))
        end
        if padding < 1 then
            table_insert(result, string_char(triple & 0xFF))
        end

        i = i + 4
    end

    return table_concat(result)
end

--------------------------------------------------------------------------------
-- HTML/XML
--------------------------------------------------------------------------------

--[[
    HTML 转义
    @param s string
    @return string
]]
function _M.html_escape(s)
    if type(s) ~= "string" then return "" end
    return s
        :gsub("&", "&amp;")
        :gsub("<", "&lt;")
        :gsub(">", "&gt;")
        :gsub("\"", "&quot;")
        :gsub("'", "&#39;")
end

--[[
    HTML 反转义
    @param s string
    @return string
]]
function _M.html_unescape(s)
    if type(s) ~= "string" then return "" end
    return s
        :gsub("&amp;", "&")
        :gsub("&lt;", "<")
        :gsub("&gt;", ">")
        :gsub("&quot;", "\"")
        :gsub("&#39;", "'")
        :gsub("&nbsp;", " ")
end

--[[
    Strip HTML 标签
    @param s string
    @return string
]]
function _M.strip_tags(s)
    if type(s) ~= "string" then return "" end
    return (s:gsub("<[^>]+>", ""))
end

--------------------------------------------------------------------------------
-- Unicode
--------------------------------------------------------------------------------

--[[
    获取字符数
    @param s string
    @return number
]]
function _M.unicode_len(s)
    if type(s) ~= "string" then return 0 end
    local len = 0
    for _ in s:gmatch("[%z-\x7F\xC2-\xF4][\x80-\xBF]*") do
        len = len + 1
    end
    return len
end

--[[
    截断 Unicode 字符串
    @param s string
    @param length number 最大字符数
    @param suffix string 后缀
    @return string
]]
function _M.unicode_truncate(s, length, suffix)
    if type(s) ~= "string" then return "" end
    suffix = suffix or ""
    local result = {}
    local len = 0
    for char in s:gmatch("[%z-\x7F\xC2-\xF4][\x80-\xBF]*") do
        if len >= length then
            break
        end
        len = len + 1
        table_insert(result, char)
    end
    result = table_concat(result)
    if #s > len + #suffix then
        result = result .. suffix
    end
    return result
end

--------------------------------------------------------------------------------
-- 单词操作
--------------------------------------------------------------------------------

--[[
    转成单词数组
    @param s string
    @return table
]]
function _M.words(s)
    if type(s) ~= "string" then return {} end
    local result = {}
    for word in s:gmatch("%S+") do
        table_insert(result, word)
    end
    return result
end

--[[
    首字母大写每个单词
    @param s string
    @return string
]]
function _M.title_case(s)
    if type(s) ~= "string" then return "" end
    return (s:gsub("(%S)(%S*)", function(a, b)
        return string_upper(a) .. string_lower(b)
    end))
end

--[[
    单词数量
    @param s string
    @return number
]]
function _M.word_count(s)
    if type(s) ~= "string" then return 0 end
    local count = 0
    for _ in s:gmatch("%S+") do
        count = count + 1
    end
    return count
end

--------------------------------------------------------------------------------
-- 随机字符串
--------------------------------------------------------------------------------

--[[
    生成随机字符串
    @param length number 长度
    @param charset string 字符集
    @return string
]]
function _M.random(length, charset)
    if type(length) ~= "number" or length <= 0 then
        return ""
    end
    charset = charset or "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    local result = {}
    for i = 1, length do
        local idx = math_floor(math.random(1, #charset))
        table_insert(result, string_sub(charset, idx, idx))
    end
    return table_concat(result)
end

--[[
    生成随机字母数字字符串
    @param length number 长度
    @return string
]]
function _M.alphanumeric(length)
    return _M.random(length, "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")
end

--[[
    生成随机十六进制字符串
    @param length number 长度
    @return string
]]
function _M.hex(length)
    return _M.random(length, "0123456789ABCDEF")
end

--------------------------------------------------------------------------------
-- 压缩和折叠
--------------------------------------------------------------------------------

--[[
    折叠空白字符
    @param s string
    @return string
]]
function _M.collapse_whitespace(s)
    if type(s) ~= "string" then return "" end
    return (s:gsub(_M.WHITESPACE .. "+", " "))
end

--[[
    移除所有空白
    @param s string
    @return string
]]
function _M.remove_whitespace(s)
    if type(s) ~= "string" then return "" end
    return (s:gsub(_M.WHITESPACE, ""))
end

--[[
    规范化换行符
    @param s string
    @param newline string 目标换行符
    @return string
]]
function _M.normalize_newlines(s, newline)
    if type(s) ~= "string" then return "" end
    newline = newline or "\n"
    return (s:gsub("\r\n?", newline))
end

--------------------------------------------------------------------------------
-- 缩进
--------------------------------------------------------------------------------

--[[
    添加缩进
    @param s string
    @param indent string 缩进字符
    @return string
]]
function _M.indent(s, indent)
    if type(s) ~= "string" then return "" end
    indent = indent or "\t"
    return (s:gsub("\n", "\n" .. indent))
end

--[[
    移除缩进
    @param s string
    @param indent string 缩进字符
    @return string
]]
function _M.dedent(s, indent)
    if type(s) ~= "string" then return "" end
    indent = indent or "\t"
    local pattern = "\n" .. _M.escape(indent)
    return (s:gsub(pattern, "\n"))
end

--------------------------------------------------------------------------------
-- 多行文本
--------------------------------------------------------------------------------

--[[
    计算行数
    @param s string
    @return number
]]
function _M.line_count(s)
    if type(s) ~= "string" then return 0 end
    local count = 0
    for _ in s:gmatch("\n") do
        count = count + 1
    end
    return count + 1
end

--[[
    获取指定行
    @param s string
    @param line_number number 行号（1-based）
    @return string
]]
function _M.line(s, line_number)
    if type(s) ~= "string" then return "" end
    local count = 1
    for line in s:gmatch("[^\n]*\n?") do
        if count == line_number then
            return line:gsub("\n$", "")
        end
        count = count + 1
    end
    return ""
end

--[[
    截取到指定行数
    @param s string
    @param max_lines number 最大行数
    @param suffix string 后缀
    @return string
]]
function _M.truncate_lines(s, max_lines, suffix)
    if type(s) ~= "string" then return "" end
    suffix = suffix or "..."
    local count = 0
    local result = {}
    for line in s:gmatch("[^\n]*\n?") do
        count = count + 1
        if count > max_lines then
            break
        end
        table_insert(result, line)
    end
    result = table_concat(result)
    if s:match("\n") then
        result = result:gsub("\n$", "") .. suffix
    end
    return result
end

return _M
