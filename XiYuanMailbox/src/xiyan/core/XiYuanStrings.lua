--[[
XiYuanStrings.lua - XiYuan Mailbox 字符串处理模块

汐源邮箱 - 潮汐之源，连接无限

本模块提供完整的字符串处理功能，包括：
- 字符编码转换
- 模式匹配
- 格式化
- 模板替换
- MIME 编解码辅助
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanStrings 字符串处理类
-- @type XiYuanStrings
local XiYuanStrings = {}
XiYuanStrings.__index = XiYuanStrings

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 空字符映射表
local EMPTY_CHARS = {
    [""] = true,
    [" "] = true,
    ["\t"] = true,
    ["\n"] = true,
    ["\r"] = true,
}

------------------------------------------------------------------------------
-- 基础操作
------------------------------------------------------------------------------

--- 检查字符串是否为空或仅包含空白
-- @function is_empty
-- @tparam string str 字符串
-- @tparam[opt] boolean trim 是否先去除空白
-- @treturn boolean 是否为空
function XiYuanStrings.is_empty(str, trim)
    if str == nil then
        return true
    end
    if trim then
        str = XiYuanStrings.trim(str)
    end
    return str == ""
end

--- 检查字符串是否不为空
-- @function is_not_empty
-- @tparam string str 字符串
-- @tparam[opt] boolean trim 是否先去除空白
-- @treturn boolean 是否不为空
function XiYuanStrings.is_not_empty(str, trim)
    return not XiYuanStrings.is_empty(str, trim)
end

--- 检查字符串是否为空白
-- @function is_blank
-- @tparam string str 字符串
-- @treturn boolean 是否为空白
function XiYuanStrings.is_blank(str)
    return XiYuanStrings.is_empty(str, true)
end

--- 检查字符串是否不为空白
-- @function is_not_blank
-- @tparam string str 字符串
-- @treturn boolean 是否不为空白
function XiYuanStrings.is_not_blank(str)
    return not XiYuanStrings.is_blank(str)
end

------------------------------------------------------------------------------
-- 空白处理
------------------------------------------------------------------------------

--- 去除首尾空白字符
-- @function trim
-- @tparam string str 字符串
-- @tparam[opt] string charset 自定义字符集
-- @treturn string 处理后的字符串
function XiYuanStrings.trim(str, charset)
    if str == nil or str == "" then
        return ""
    end

    charset = charset or "%s"

    -- 去除开头和结尾，使用非贪婪匹配
    return string.match(str, "^" .. charset .. "*(.-)" .. charset .. "*$") or ""
end

--- 去除开头空白
-- @function ltrim
-- @tparam string str 字符串
-- @tparam[opt] string charset 自定义字符集
-- @treturn string 处理后的字符串
function XiYuanStrings.ltrim(str, charset)
    if str == nil or str == "" then
        return ""
    end
    charset = charset or "%s"
    return string.match(str, "^" .. charset .. "*(.*)") or ""
end

--- 去除结尾空白
-- @function rtrim
-- @tparam string str 字符串
-- @tparam[opt] string charset 自定义字符集
-- @treturn string 处理后的字符串
function XiYuanStrings.rtrim(str, charset)
    if str == nil or str == "" then
        return ""
    end
    charset = charset or "%s"
    return string.match(str, "(.*[^" .. charset .. "])" .. charset .. "*$") or
           string.match(str, "^" .. charset .. "+$") or
           str
end

--- 去除所有空白
-- @function remove_whitespace
-- @tparam string str 字符串
-- @treturn string 处理后的字符串
function XiYuanStrings.remove_whitespace(str)
    if str == nil then
        return ""
    end
    return string.gsub(str, "%s+", "")
end

--- 压缩连续空白
-- @function collapse_whitespace
-- @tparam string str 字符串
-- @treturn string 处理后的字符串
function XiYuanStrings.collapse_whitespace(str)
    if str == nil then
        return ""
    end
    return string.gsub(str, "%s+", " ")
end

------------------------------------------------------------------------------
-- 大小写转换
------------------------------------------------------------------------------

--- 转为小写
-- @function lower
-- @tparam string str 字符串
-- @treturn string 小写字符串
function XiYuanStrings.lower(str)
    if str == nil then
        return ""
    end
    return string.lower(str)
end

--- 转为大写
-- @function upper
-- @tparam string str 字符串
-- @treturn string 大写字符串
function XiYuanStrings.upper(str)
    if str == nil then
        return ""
    end
    return string.upper(str)
end

--- 首字母大写
-- @function capitalize
-- @tparam string str 字符串
-- @tparam[opt] boolean first_only 仅首字母
-- @treturn string 首字母大写的字符串
function XiYuanStrings.capitalize(str, first_only)
    if str == nil or str == "" then
        return ""
    end

    if first_only then
        return string.upper(string.sub(str, 1, 1)) .. string.lower(string.sub(str, 2))
    else
        return string.gsub(str, "(%a)([%w_']*)", function(first, rest)
            return string.upper(first) .. string.lower(rest)
        end)
    end
end

--- 转为驼峰命名
-- @function camel_case
-- @tparam string str 字符串
-- @tparam[opt] boolean lower_first 首字母小写
-- @treturn string 驼峰命名字符串
function XiYuanStrings.camel_case(str, lower_first)
    if str == nil or str == "" then
        return ""
    end

    -- 分割单词
    local words = XiYuanStrings.split(str, "[%s_-]+")
    local result = {}

    for i, word in ipairs(words) do
        if i == 1 and lower_first then
            result[i] = XiYuanStrings.lower(word)
        else
            result[i] = XiYuanStrings.capitalize(word, true)
        end
    end

    return table.concat(result)
end

--- 转为蛇形命名
-- @function snake_case
-- @tparam string str 字符串
-- @tparam[opt] string sep 分隔符
-- @treturn string 蛇形命名字符串
function XiYuanStrings.snake_case(str, sep)
    if str == nil or str == "" then
        return ""
    end

    sep = sep or "_"

    -- 在大写字母前插入分隔符
    str = string.gsub(str, "(%u)", sep .. "%1")

    -- 转小写
    str = string.lower(str)

    -- 将非字母数字转为分隔符
    str = string.gsub(str, "[^%w]", sep)

    -- 去除连续分隔符
    str = string.gsub(str, sep .. "+", sep)

    -- 去除首尾分隔符
    str = string.match(str, "^" .. sep .. "*(.*)" .. sep .. "*$") or ""

    return str
end

--- 转为短横线命名
-- @function kebab_case
-- @tparam string str 字符串
-- @treturn string 短横线命名字符串
function XiYuanStrings.kebab_case(str)
    return XiYuanStrings.snake_case(str, "-")
end

------------------------------------------------------------------------------
-- 字符串分割与连接
------------------------------------------------------------------------------

--- 分割字符串
-- @function split
-- @tparam string str 字符串
-- @tparam[opt] string delim 分隔符 (支持正则)
-- @tparam[opt] boolean keep_empty 保留空部分
-- @tparam[opt] number limit 最大分割数
-- @treturn table 分割后的数组
function XiYuanStrings.split(str, delim, keep_empty, limit)
    if str == nil then
        return {}
    end

    delim = delim or "%s+"

    if str == "" then
        return keep_empty and {""} or {}
    end

    local result = {}
    local count = 0
    local pos = 1

    while pos <= #str do
        local match_pos, match_end = string.find(str, delim, pos)

        if match_pos then
            local segment = string.sub(str, pos, match_pos - 1)

            if segment ~= "" or keep_empty then
                count = count + 1

                if limit and count >= limit then
                    table.insert(result, string.sub(str, pos))
                    break
                else
                    table.insert(result, segment)
                end
            end

            pos = match_end + 1
        else
            table.insert(result, string.sub(str, pos))
            break
        end
    end

    return result
end

--- 连接字符串数组
-- @function join
-- @tparam table arr 字符串数组
-- @tparam[opt] string sep 分隔符
-- @tparam[opt] number start_idx 起始索引
-- @tparam[opt] number end_idx 结束索引
-- @treturn string 连接后的字符串
function XiYuanStrings.join(arr, sep, start_idx, end_idx)
    if arr == nil or #arr == 0 then
        return ""
    end

    sep = sep or ""
    start_idx = start_idx or 1
    end_idx = end_idx or #arr

    local parts = {}
    for i = start_idx, end_idx do
        if arr[i] ~= nil then
            table.insert(parts, tostring(arr[i]))
        end
    end

    return table.concat(parts, sep)
end

--- 重复字符串
-- @function repeat_str
-- @tparam string str 字符串
-- @tparam number count 重复次数
-- @tparam[opt] string sep 分隔符
-- @treturn string 重复后的字符串
function XiYuanStrings.repeat_str(str, count, sep)
    if str == nil or count <= 0 then
        return ""
    end

    sep = sep or ""
    local parts = {}
    for i = 1, count do
        parts[i] = str
    end

    return table.concat(parts, sep)
end

--- 反转字符串
-- @function reverse
-- @tparam string str 字符串
-- @treturn string 反转后的字符串
function XiYuanStrings.reverse(str)
    if str == nil or str == "" then
        return ""
    end

    local result = {}
    for i = #str, 1, -1 do
        table.insert(result, string.sub(str, i, i))
    end

    return table.concat(result)
end

------------------------------------------------------------------------------
-- 子字符串操作
------------------------------------------------------------------------------

--- 获取子字符串
-- @function substr
-- @tparam string str 字符串
-- @tparam number start_pos 起始位置 (1-based)
-- @tparam[opt] number length 长度
-- @treturn string 子字符串
function XiYuanStrings.substr(str, start_pos, length)
    if str == nil or str == "" then
        return ""
    end

    start_pos = start_pos or 1

    -- Lua 索引从 1 开始，转换为 0 开始
    local start = start_pos > 0 and start_pos or #str + start_pos + 1

    if length then
        return string.sub(str, start, start + length - 1)
    else
        return string.sub(str, start)
    end
end

--- 获取字符串左侧
-- @function left
-- @tparam string str 字符串
-- @tparam number length 长度
-- @treturn string 左侧字符串
function XiYuanStrings.left(str, length)
    if str == nil or length <= 0 then
        return ""
    end
    return string.sub(str, 1, length)
end

--- 获取字符串右侧
-- @function right
-- @tparam string str 字符串
-- @tparam number length 长度
-- @treturn string 右侧字符串
function XiYuanStrings.right(str, length)
    if str == nil or length <= 0 then
        return ""
    end
    return string.sub(str, -length)
end

--- 截断字符串
-- @function truncate
-- @tparam string str 字符串
-- @tparam number max_length 最大长度
-- @tparam[opt] string suffix 截断后缀
-- @treturn string 截断后的字符串
function XiYuanStrings.truncate(str, max_length, suffix)
    if str == nil then
        return ""
    end

    suffix = suffix or "..."

    if #str <= max_length then
        return str
    end

    local cut_length = max_length - #suffix
    if cut_length <= 0 then
        return XiYuanStrings.left(suffix, max_length)
    end

    return string.sub(str, 1, cut_length) .. suffix
end

--- 填充左侧
-- @function pad_left
-- @tparam string str 字符串
-- @tparam number length 目标长度
-- @tparam[opt] string pad_char 填充字符
-- @treturn string 填充后的字符串
function XiYuanStrings.pad_left(str, length, pad_char)
    if str == nil then
        str = ""
    end
    pad_char = pad_char or " "

    if #str >= length then
        return str
    end

    return string.rep(pad_char, length - #str) .. str
end

--- 填充右侧
-- @function pad_right
-- @tparam string str 字符串
-- @tparam number length 目标长度
-- @tparam[opt] string pad_char 填充字符
-- @treturn string 填充后的字符串
function XiYuanStrings.pad_right(str, length, pad_char)
    if str == nil then
        str = ""
    end
    pad_char = pad_char or " "

    if #str >= length then
        return str
    end

    return str .. string.rep(pad_char, length - #str)
end

------------------------------------------------------------------------------
-- 查找与替换
------------------------------------------------------------------------------

--- 检查是否包含子字符串
-- @function contains
-- @tparam string str 主字符串
-- @tparam string substring 子字符串
-- @tparam[opt] boolean plain 纯文本匹配
-- @treturn boolean 是否包含
function XiYuanStrings.contains(str, substring, plain)
    if str == nil or substring == nil then
        return false
    end

    if plain then
        return string.find(str, substring, 1, true) ~= nil
    else
        return string.find(str, substring, 1, false) ~= nil
    end
end

--- 检查是否以指定字符串开头
-- @function starts_with
-- @tparam string str 字符串
-- @tparam string prefix 前缀
-- @tparam[opt] boolean ignore_case 忽略大小写
-- @treturn boolean 是否以指定字符串开头
function XiYuanStrings.starts_with(str, prefix, ignore_case)
    if str == nil or prefix == nil then
        return false
    end

    if #prefix > #str then
        return false
    end

    local start = string.sub(str, 1, #prefix)

    if ignore_case then
        return string.lower(start) == string.lower(prefix)
    else
        return start == prefix
    end
end

--- 检查是否以指定字符串结尾
-- @function ends_with
-- @tparam string str 字符串
-- @tparam string suffix 后缀
-- @tparam[opt] boolean ignore_case 忽略大小写
-- @treturn boolean 是否以指定字符串结尾
function XiYuanStrings.ends_with(str, suffix, ignore_case)
    if str == nil or suffix == nil then
        return false
    end

    if #suffix > #str then
        return false
    end

    local ending = string.sub(str, -#suffix)

    if ignore_case then
        return string.lower(ending) == string.lower(suffix)
    else
        return ending == suffix
    end
end

--- 查找子字符串位置
-- @function index_of
-- @tparam string str 主字符串
-- @tparam string substring 子字符串
-- @tparam[opt] number start_pos 起始位置
-- @tparam[opt] boolean plain 纯文本匹配
-- @treturn number 位置 (1-based)，未找到返回 0
function XiYuanStrings.index_of(str, substring, start_pos, plain)
    if str == nil or substring == nil then
        return 0
    end

    local pos = string.find(str, substring, start_pos or 1, plain ~= false)

    return pos or 0
end

--- 从右侧查找子字符串位置
-- @function last_index_of
-- @tparam string str 主字符串
-- @tparam string substring 子字符串
-- @tparam[opt] boolean plain 纯文本匹配
-- @treturn number 位置 (1-based)，未找到返回 0
function XiYuanStrings.last_index_of(str, substring, plain)
    if str == nil or substring == nil then
        return 0
    end

    local pos = 0
    local current = 1

    while true do
        local found = string.find(str, substring, current, plain ~= false)
        if found then
            pos = found
            current = found + 1
        else
            break
        end
    end

    return pos
end

--- 替换第一个匹配
-- @function replace
-- @tparam string str 主字符串
-- @tparam string pattern 模式
-- @tparam string replacement 替换内容
-- @tparam[opt] boolean plain 纯文本替换
-- @treturn string 替换后的字符串
function XiYuanStrings.replace(str, pattern, replacement, plain)
    if str == nil then
        return ""
    end

    if plain then
        return (string.gsub(str, string.gsub(pattern, "[%(%)%.%+%-%*%?%[%]%^%$%%]", "%%%1"), replacement))
    else
        return (string.gsub(str, pattern, replacement, 1))
    end
end

--- 替换所有匹配
-- @function replace_all
-- @tparam string str 主字符串
-- @tparam string pattern 模式
-- @tparam string replacement 替换内容
-- @tparam[opt] boolean plain 纯文本替换
-- @treturn string 替换后的字符串
function XiYuanStrings.replace_all(str, pattern, replacement, plain)
    if str == nil then
        return ""
    end

    if plain then
        return (string.gsub(str, string.gsub(pattern, "[%(%)%.%+%-%*%?%[%]%^%$%%]", "%%%1"), replacement))
    else
        return (string.gsub(str, pattern, replacement))
    end
end

------------------------------------------------------------------------------
-- 格式化
------------------------------------------------------------------------------

--- 字符串格式化
-- @function format
-- @tparam string fmt 格式字符串
-- @tparam mixed ... 参数
-- @treturn string 格式化后的字符串
function XiYuanStrings.format(fmt, ...)
    if fmt == nil then
        return ""
    end
    return string.format(fmt, ...)
end

--- 模板替换
-- @function template
-- @tparam string str 模板字符串
-- @tparam table data 数据表
-- @tparam[opt] string open_tag 开放标签
-- @tparam[opt] string close_tag 闭合标签
-- @treturn string 替换后的字符串
function XiYuanStrings.template(str, data, open_tag, close_tag)
    if str == nil then
        return ""
    end

    open_tag = open_tag or "${"
    close_tag = close_tag or "}"

    return string.gsub(str, open_tag .. "([%w_]+)" .. close_tag, function(key)
        if data[key] ~= nil then
            return tostring(data[key])
        else
            return open_tag .. key .. close_tag
        end
    end)
end

--- 字符串插值 (使用 ${var} 语法)
-- @function interpolate
-- @tparam string str 模板字符串
-- @tparam table data 数据表
-- @treturn string 插值后的字符串
function XiYuanStrings.interpolate(str, data)
    return XiYuanStrings.template(str, data, "${", "}")
end

------------------------------------------------------------------------------
-- 字符操作
------------------------------------------------------------------------------

--- 计算字符数
-- @function char_count
-- @tparam string str 字符串
-- @tparam[opt] string charset 字符集
-- @treturn number 字符数
function XiYuanStrings.char_count(str, charset)
    if str == nil or str == "" then
        return 0
    end

    if charset then
        local count = 0
        for char in string.gmatch(str, charset) do
            count = count + 1
        end
        return count
    else
        -- 简单按字节计算
        return #str
    end
end

--- 统计子字符串出现次数
-- @function count
-- @tparam string str 主字符串
-- @tparam string substring 子字符串
-- @tparam[opt] boolean plain 纯文本匹配
-- @treturn number 出现次数
function XiYuanStrings.count(str, substring, plain)
    if str == nil or substring == nil or substring == "" then
        return 0
    end

    local count = 0
    local pos = 1

    while true do
        local found = string.find(str, substring, pos, plain ~= false)
        if found then
            count = count + 1
            pos = found + 1
        else
            break
        end
    end

    return count
end

--- 获取字符类型
-- @function char_type
-- @tparam string char 单个字符
-- @treturn string 类型: digit, alpha, alnum, space, other
function XiYuanStrings.char_type(char)
    if char == nil then
        return "other"
    end

    if string.match(char, "%d") then
        return "digit"
    elseif string.match(char, "%a") then
        return "alpha"
    elseif string.match(char, "%w") then
        return "alnum"
    elseif string.match(char, "%s") then
        return "space"
    else
        return "other"
    end
end

--- 转义正则特殊字符
-- @function escape_pattern
-- @tparam string str 字符串
-- @treturn string 转义后的字符串
function XiYuanStrings.escape_pattern(str)
    if str == nil then
        return ""
    end
    return (string.gsub(str, "([%(%)%.%+%-%*%?%[%]%^%$%%])", "%%%1"))
end

--- 转义 Lua 字符串
-- @function escape_lua
-- @tparam string str 字符串
-- @treturn string 转义后的字符串
function XiYuanStrings.escape_lua(str)
    if str == nil then
        return ""
    end
    return (string.gsub(str, "(['\"\\])", "\\%1"))
end

------------------------------------------------------------------------------
-- 网络相关
------------------------------------------------------------------------------

--- URL 编码
-- @function url_encode
-- @tparam string str 字符串
-- @tparam[opt] boolean component 是否为 URL 组件
-- @treturn string URL 编码后的字符串
function XiYuanStrings.url_encode(str, component)
    if str == nil then
        return ""
    end

    -- 先编码为 percent-encoding
    str = string.gsub(str, "([^%w%-_.~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)

    if component then
        -- 组件模式: 空格编码为 %20
        str = string.gsub(str, " ", "%%20")
    else
        -- 普通模式: 空格编码为 +
        str = string.gsub(str, " ", "+")
    end

    return str
end

--- URL 解码
-- @function url_decode
-- @tparam string str 字符串
-- @tparam[opt] boolean component 是否为 URL 组件
-- @treturn string URL 解码后的字符串
function XiYuanStrings.url_decode(str, component)
    if str == nil then
        return ""
    end

    if component then
        str = string.gsub(str, "%%20", " ")
    else
        str = string.gsub(str, "+", " ")
    end

    return (string.gsub(str, "%%([0-9A-Fa-f][0-9A-Fa-f])", function(hex)
        return string.char(tonumber(hex, 16))
    end))
end

--- Base64 编码
-- @function base64_encode
-- @tparam string str 字符串
-- @treturn string Base64 编码后的字符串
function XiYuanStrings.base64_encode(str)
    if str == nil then
        return ""
    end

    local b64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    local result = {}
    local bytes = {}

    -- 转换为字节数组
    for i = 1, #str do
        bytes[i] = string.byte(str, i)
    end

    local i = 1
    while i <= #bytes do
        local b1 = bytes[i]
        local b2 = bytes[i + 1] or 0
        local b3 = bytes[i + 2] or 0

        local c1 = math.floor(b1 / 4)
        local c2 = (b1 % 4) * 16 + math.floor(b2 / 16)
        local c3 = (b2 % 16) * 4 + math.floor(b3 / 64)
        local c4 = b3 % 64

        table.insert(result, string.sub(b64_chars, c1 + 1, c1 + 1))
        table.insert(result, string.sub(b64_chars, c2 + 1, c2 + 1))
        table.insert(result, i + 1 <= #bytes and string.sub(b64_chars, c3 + 1, c3 + 1) or "=")
        table.insert(result, i + 2 <= #bytes and string.sub(b64_chars, c4 + 1, c4 + 1) or "=")

        i = i + 3
    end

    return table.concat(result)
end

--- Base64 解码
-- @function base64_decode
-- @tparam string str Base64 字符串
-- @treturn string 解码后的字符串
function XiYuanStrings.base64_decode(str)
    if str == nil or str == "" then
        return ""
    end

    local b64_chars = {}
    for i = 1, #"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/" do
        b64_chars[string.sub("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i, i)] = i - 1
    end

    local result = {}
    local i = 1

    str = string.gsub(str, "[^%w%+/%=]", "")

    while i <= #str do
        local c1 = b64_chars[string.sub(str, i, i)] or 0
        local c2 = b64_chars[string.sub(str, i + 1, i + 1)] or 0
        local c3 = b64_chars[string.sub(str, i + 2, i + 2)] or 0
        local c4 = b64_chars[string.sub(str, i + 3, i + 3)] or 0

        local b1 = c1 * 4 + math.floor(c2 / 16)
        local b2 = (c2 % 16) * 16 + math.floor(c3 / 4)
        local b3 = (c3 % 4) * 64 + c4

        table.insert(result, string.char(b1))

        if string.sub(str, i + 2, i + 2) ~= "=" then
            table.insert(result, string.char(b2))
        end

        if string.sub(str, i + 3, i + 3) ~= "=" then
            table.insert(result, string.char(b3))
        end

        i = i + 4
    end

    return table.concat(result)
end

------------------------------------------------------------------------------
-- HTML/XML 处理
------------------------------------------------------------------------------

--- HTML 转义
-- @function html_escape
-- @tparam string str 字符串
-- @treturn string HTML 转义后的字符串
function XiYuanStrings.html_escape(str)
    if str == nil then
        return ""
    end

    local replacements = {
        ["&"] = "&amp;",
        ["<"] = "&lt;",
        [">"] = "&gt;",
        ['"'] = "&quot;",
        ["'"] = "&#39;",
    }

    return string.gsub(str, "[&<>\"']", replacements)
end

--- HTML 反转义
-- @function html_unescape
-- @tparam string str 字符串
-- @treturn string HTML 反转义后的字符串
function XiYuanStrings.html_unescape(str)
    if str == nil then
        return ""
    end

    local replacements = {
        ["&amp;"] = "&",
        ["&lt;"] = "<",
        ["&gt;"] = ">",
        ["&quot;"] = '"',
        ["&#39;"] = "'",
        ["&apos;"] = "'",
    }

    return string.gsub(str, "&[%w#%;]+;", replacements)
end

--- 移除 HTML 标签
-- @function strip_tags
-- @tparam string str HTML 字符串
-- @treturn string 去除标签后的字符串
function XiYuanStrings.strip_tags(str)
    if str == nil then
        return ""
    end
    return string.gsub(str, "<[^>]+>", "")
end

------------------------------------------------------------------------------
-- 邮件相关
------------------------------------------------------------------------------

--- 邮箱地址验证
-- @function is_valid_email
-- @tparam string email 邮箱地址
-- @treturn boolean 是否有效
function XiYuanStrings.is_valid_email(email)
    if email == nil or email == "" then
        return false
    end

    -- 使用 Lua 5.5 兼容的模式（避免 {n,} 语法）
    local pattern = "^[a-zA-Z0-9._%+%-]+@[a-zA-Z0-9.-]+%.[a-zA-Z][a-zA-Z]+$"
    return string.match(email, pattern) ~= nil
end

--- 提取邮箱域名
-- @function extract_email_domain
-- @tparam string email 邮箱地址
-- @treturn string|nil 域名
function XiYuanStrings.extract_email_domain(email)
    if email == nil then
        return nil
    end

    local domain = string.match(email, "@(.+)$")
    return domain
end

--- 隐藏邮箱地址
-- @function mask_email
-- @tparam string email 邮箱地址
-- @tparam[opt] number visible_chars 显示字符数
-- @treturn string 隐藏后的邮箱
function XiYuanStrings.mask_email(email, visible_chars)
    if email == nil or not XiYuanStrings.is_valid_email(email) then
        return email
    end

    visible_chars = visible_chars or 3

    local local_part = string.match(email, "^(.-)@")
    local domain = string.match(email, "@(.+)$")

    if #local_part <= visible_chars then
        return string.rep("*", #local_part) .. "@" .. domain
    else
        return string.sub(local_part, 1, visible_chars) .. string.rep("*", #local_part - visible_chars) .. "@" .. domain
    end
end

--- 提取显示名称
-- @function extract_display_name
-- @tparam string address 邮件地址 (含显示名)
-- @treturn string 显示名称
-- @treturn string 邮箱地址
function XiYuanStrings.extract_display_name(address)
    if address == nil then
        return nil, nil
    end

    -- 检查是否在引号内
    local display_name, email = string.match(address, '^"([^"]+)"%s*<(.+)>$')
    if display_name then
        return display_name, email
    end

    -- 检查是否在括号内
    display_name, email = string.match(address, "^(.-)%s*<(.+)>$")
    if display_name then
        return XiYuanStrings.trim(display_name), email
    end

    -- 纯邮箱地址
    return nil, address
end

------------------------------------------------------------------------------
-- 杂项
------------------------------------------------------------------------------

--- 创建随机字符串
-- @function random
-- @tparam number length 长度
-- @tparam[opt] string charset 字符集
-- @treturn string 随机字符串
function XiYuanStrings.random(length, charset)
    length = length or 16
    charset = charset or "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"

    local result = {}
    for i = 1, length do
        local pos = math.random(1, #charset)
        table.insert(result, string.sub(charset, pos, pos))
    end

    return table.concat(result)
end

--- 字符串转换为布尔值
-- @function to_boolean
-- @tparam string str 字符串
-- @tparam[opt] boolean default 默认值
-- @treturn boolean 布尔值
function XiYuanStrings.to_boolean(str, default)
    if str == nil then
        return default or false
    end

    local lower = string.lower(str)
    if lower == "true" or lower == "yes" or lower == "1" or lower == "on" then
        return true
    elseif lower == "false" or lower == "no" or lower == "0" or lower == "off" then
        return false
    else
        return default or false
    end
end

--- 生成 UUID v4
-- @function uuid
-- @treturn string UUID 字符串
function XiYuanStrings.uuid()
    local template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"
    return string.gsub(template, "[xy]", function(c)
        local v = math.random(0, 15)
        if c == "x" then
            return string.format("%x", v)
        else
            -- y 位置需要是 8, 9, a, 或 b
            local y_val = (v % 4) + 8
            return string.format("%x", y_val)
        end
    end)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanStrings
