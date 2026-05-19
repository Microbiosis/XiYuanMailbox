--[[
XiYuanStrings.lua - XiYuan Mailbox 字符串处理模块

汐源邮箱 - 潮汐之源，连接无限

本模块提供完整的字符串处理功能，包括：
- 字符编码转换
- 模式匹配
- 格式化
- 模板替换 @en Template replacement
- MIME 编解码辅助
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanStrings 字符串处理类
-- @type XiYuanStrings
--[[
    XiYuanStrings - 核心字符串工具模块

    拆分说明:
    - 扩展功能（网络、HTML/XML、邮件、杂项）现已内置
]]

local XiYuanStrings = {}
XiYuanStrings.__index = XiYuanStrings

-- 初始化随机数种子（模块加载时执行一次）
math.randomseed(os.time())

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

--- 检查字符串是否为空 @en Check if string is empty
-- @function is_empty
-- @tparam string str 字符串
-- @tparam[opt] boolean trim 是否先去除空白
-- @treturn boolean 是否为空 @en whether string is empty
--- 检查是否为空 @en Check if string is empty
function XiYuanStrings.is_empty(str, trim)
    if str == nil then
        return true
    end
    if trim then
        str = XiYuanStrings.trim(str)
    end
    return str == ""
end

--- 检查字符串是否不为空 @en Check if string is not empty
-- @function is_not_empty
-- @tparam string str 字符串
-- @tparam[opt] boolean trim 是否先去除空白
-- @treturn boolean 是否不为空
--- 检查是否非空 @en Check if string is not empty
function XiYuanStrings.is_not_empty(str, trim)
    return not XiYuanStrings.is_empty(str, trim)
end

--- 检查字符串是否为空 @en Check if string is empty白
-- @function is_blank
-- @tparam string str 字符串
-- @treturn boolean 是否为空白
--- 检查是否空白 @en Check if string is blank
function XiYuanStrings.is_blank(str)
    return XiYuanStrings.is_empty(str, true)
end

--- 检查字符串是否不为空 @en Check if string is not empty白
-- @function is_not_blank
-- @tparam string str 字符串
-- @treturn boolean 是否不为空白
--- 检查是否非空白 @en Check if string is not blank
function XiYuanStrings.is_not_blank(str)
    return not XiYuanStrings.is_blank(str)
end

------------------------------------------------------------------------------
-- 空白处理
------------------------------------------------------------------------------

--- 去除首尾空白字符 @en Trim whitespace from both ends
-- @function trim @en Trim whitespace
-- @tparam string str 字符串 @en Trim whitespace
-- @tparam[opt] string charset 自定义字符集 @en Trim whitespace
-- @treturn string 处理后的字符串 @en Trim whitespace
--- 去除首尾空白 @en Trim whitespace
function XiYuanStrings.trim(str, charset)
    if str == nil or str == "" then
        return ""
    end

    charset = charset or "%s"

    -- 去除开头和结尾，使用非贪婪匹配
    return string.match(str, "^" .. charset .. "*(.-)" .. charset .. "*$") or ""
end

--- 去除开头空白 @en Trim leading whitespace
-- @function ltrim
-- @tparam string str 字符串
-- @tparam[opt] string charset 自定义字符集
-- @treturn string 处理后的字符串
--- 去除左侧空白 @en Trim left whitespace
function XiYuanStrings.ltrim(str, charset)
    if str == nil or str == "" then
        return ""
    end
    charset = charset or "%s"
    return string.match(str, "^" .. charset .. "*(.*)") or ""
end

--- 去除结尾空白 @en Trim trailing whitespace
-- @function rtrim
-- @tparam string str 字符串
-- @tparam[opt] string charset 自定义字符集
-- @treturn string 处理后的字符串
--- 去除右侧空白 @en Trim right whitespace
function XiYuanStrings.rtrim(str, charset)
    if str == nil or str == "" then
        return ""
    end
    charset = charset or "%s"
    return string.match(str, "(.*[^" .. charset .. "])" .. charset .. "*$") or
           string.match(str, "^" .. charset .. "+$") or
           str
end

--- 去除所有空白 @en Remove all whitespace
-- @function remove_whitespace
-- @tparam string str 字符串
-- @treturn string 处理后的字符串
--- 移除所有空白 @en Remove all whitespace
function XiYuanStrings.remove_whitespace(str)
    if str == nil then
        return ""
    end
    return string.gsub(str, "%s+", "")
end

--- 压缩连续空白 @en Collapse consecutive whitespace
-- @function collapse_whitespace
-- @tparam string str 字符串
-- @treturn string 处理后的字符串
--- 折叠空白 @en Collapse whitespace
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
--- 转为小写 @en Convert to lowercase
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
--- 转为大写 @en Convert to uppercase
function XiYuanStrings.upper(str)
    if str == nil then
        return ""
    end
    return string.upper(str)
end

--- 首字母大写 @en Capitalize first character
-- @function capitalize
-- @tparam string str 字符串
-- @tparam[opt] boolean first_only 仅首字母
-- @treturn string 首字母大写 @en Capitalize first character的字符串
--- 首字母大写 @en Capitalize first letter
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
--- 转为驼峰命名 @en Convert to camel case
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
--- 转为蛇形命名 @en Convert to snake case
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
--- 转为短横线命名 @en Convert to kebab case
function XiYuanStrings.kebab_case(str)
    return XiYuanStrings.snake_case(str, "-")
end

------------------------------------------------------------------------------
-- 字符串分割与连接
------------------------------------------------------------------------------

--- 分割字符串 @en Split string by delimiter
-- @function split
-- @tparam string str 字符串 @en Split
-- @tparam[opt] string delim 分隔符 (支持正则) @en Split
-- @tparam[opt] boolean keep_empty 保留空部分 @en Split
-- @tparam[opt] number limit 最大分割数 @en Split
-- @treturn table 分割后的数组 @en Split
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

--- 连接字符串数组 @en Join string array
-- @function join
-- @tparam table arr 字符串数组 @en Join path
-- @tparam[opt] string sep 分隔符 @en Join path
-- @tparam[opt] number start_idx 起始索引 @en Join thread
-- @tparam[opt] number end_idx 结束索引 @en Join path
-- @treturn string 连接后的字符串 @en Join path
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

--- 重复字符串 @en Repeat string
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

--- 反转字符串 @en Reverse string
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

--- 截断字符串 @en Truncate string to max length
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
--- 左侧填充 @en Pad left side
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
--- 右侧填充 @en Pad right side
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

--- 检查是否包含子字符串 @en Check if string contains substring
-- @function contains
-- @tparam string str 主字符串
-- @tparam string substring 子字符串
-- @tparam[opt] boolean plain 纯文本匹配
-- @treturn boolean 是否包含
--- 检查包含子串 @en Check if contains substring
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
--- 检查开头 @en Check if starts with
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
--- 检查结尾 @en Check if ends with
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
--- 查找子串位置 @en Find substring index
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
--- 查找最后位置 @en Find last index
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
--- 替换子串 @en Replace substring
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

--- 替换所有匹配 @en Replace all occurrences
-- @function replace_all
-- @tparam string str 主字符串
-- @tparam string pattern 模式
-- @tparam string replacement 替换内容
-- @tparam[opt] boolean plain 纯文本替换
-- @treturn string 替换后的字符串
--- 替换所有 @en Replace all occurrences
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

--- 字符串格式化 @en Format
-- @function format @en Format
-- @tparam string fmt 格式字符串 @en Format
-- @tparam mixed ... 参数 @en Format
-- @treturn string 格式化后的字符串 @en Format
--- 格式化字符串 @en Format string
function XiYuanStrings.format(fmt, ...)
    if fmt == nil then
        return ""
    end
    return string.format(fmt, ...)
end

--- 模板替换 @en Template replacement
-- @function template
-- @tparam string str 模板字符串
-- @tparam table data 数据表
-- @tparam[opt] string open_tag 开放标签
-- @tparam[opt] string close_tag 闭合标签
-- @treturn string 替换后的字符串
--- 模板替换 @en Template substitution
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

--- 字符串插值 @en String interpolation (使用 ${var} 语法)
-- @function interpolate
-- @tparam string str 模板字符串
-- @tparam table data 数据表
-- @treturn string 插值后的字符串
--- 字符串插值 @en String interpolation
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
--- 统计字符数 @en Count characters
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

--- 统计子字符串出现次数 @en Count occurrences of substring
-- @function count
-- @tparam string str 主字符串
-- @tparam string substring 子字符串
-- @tparam[opt] boolean plain 纯文本匹配
-- @treturn number 出现次数
--- 统计出现次数 @en Count occurrences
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

--- 获取字符类型 @en Get character type
-- @function char_type
-- @tparam string char 单个字符
-- @treturn string 类型: digit, alpha, alnum, space, other
--- 获取字符类型 @en Get character type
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
--- 转义正则模式 @en Escape regex pattern
function XiYuanStrings.escape_pattern(str)
    if str == nil then
        return ""
    end
    return (string.gsub(str, "([%(%)%.%+%-%*%?%[%]%^%$%%])", "%%%1"))
end

--- 转义 Lua 字符串 @en Escape Lua string
-- @function escape_lua
-- @tparam string str 字符串
-- @treturn string 转义后的字符串
--- 转义 Lua 字符串 @en Escape Lua string
function XiYuanStrings.escape_lua(str)
    if str == nil then
        return ""
    end
    return (string.gsub(str, "(['\"\\])", "\\%1"))
end


------------------------------------------------------------------------------
-- 网络相关
------------------------------------------------------------------------------

--- URL 编码 @en URL encode
-- @tparam string str 输入字符串
-- @tparam[opt] boolean component 是否作为 URL 组件
-- @treturn string 编码后的字符串
function XiYuanStrings.url_encode(str, component)
    if str == nil or str == "" then
        return ""
    end
    local s = string.gsub(str, "([^%w%-%.%~_])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
    if not component then
        s = s:gsub(" ", "+")
    end
    return s
end

--- URL 解码 @en URL decode
-- @tparam string str 编码字符串
-- @tparam[opt] boolean component 是否作为 URL 组件
-- @treturn string 解码后的字符串
function XiYuanStrings.url_decode(str, component)
    if str == nil or str == "" then
        return ""
    end
    local s = str:gsub("+", " ")
    s = s:gsub("%%(%x%x)", function(h)
        return string.char(tonumber(h, 16))
    end)
    return s
end

--- Base64 编码 @en Base64 encode
-- @tparam string str 输入字符串
-- @treturn string Base64 编码
function XiYuanStrings.base64_encode(str)
    if str == nil then
        return ""
    end
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}
    local i = 1
    while i <= #str do
        local b1 = string.byte(str, i)
        local b2 = i + 1 <= #str and string.byte(str, i + 1) or 0
        local b3 = i + 2 <= #str and string.byte(str, i + 2) or 0
        local t1 = math.floor(b1 / 4)
        local t2 = math.floor(b2 / 16) + (b1 % 4) * 16
        local t3 = math.floor(b3 / 64) + (b2 % 16) * 4
        local t4 = b3 % 64
        table.insert(result, string.sub(b64chars, t1 + 1, t1 + 1))
        table.insert(result, string.sub(b64chars, t2 + 1, t2 + 1))
        if i + 1 <= #str then
            table.insert(result, string.sub(b64chars, t3 + 1, t3 + 1))
        else
            table.insert(result, "=")
        end
        if i + 2 <= #str then
            table.insert(result, string.sub(b64chars, t4 + 1, t4 + 1))
        else
            table.insert(result, "=")
        end
        i = i + 3
    end
    return table.concat(result)
end

--- Base64 解码 @en Base64 decode
-- @tparam string str Base64 编码
-- @treturn string 解码字符串
function XiYuanStrings.base64_decode(str)
    if str == nil or str == "" then
        return ""
    end
    str = str:gsub("%s", ""):gsub("%z", "")
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}
    local i = 1
    while i <= #str do
        local t1, t2, t3, t4 = 0, 0, 0, 0
        local c1, c2, c3, c4 = string.sub(str, i, i), string.sub(str, i + 1, i + 1),
                                  string.sub(str, i + 2, i + 2), string.sub(str, i + 3, i + 3)
        if c1 == "=" then break end
        t1 = string.find(b64chars, c1) - 1
        if c2 and c2 ~= "=" then
            t2 = string.find(b64chars, c2) - 1
        end
        if c3 and c3 ~= "=" then
            t3 = string.find(b64chars, c3) - 1
        end
        if c4 and c4 ~= "=" then
            t4 = string.find(b64chars, c4) - 1
        end
        local b1 = t1 * 4 + math.floor(t2 / 16)
        local b2 = (t2 % 16) * 16 + math.floor(t3 / 4)
        local b3 = (t3 % 4) * 64 + t4
        table.insert(result, string.char(b1))
        if c3 and c3 ~= "=" then
            table.insert(result, string.char(b2))
        end
        if c4 and c4 ~= "=" then
            table.insert(result, string.char(b3))
        end
        i = i + 4
    end
    return table.concat(result)
end

--- HTML 转义 @en HTML escape
-- @tparam string str 输入字符串
-- @treturn string HTML 安全字符串
function XiYuanStrings.html_escape(str)
    if str == nil then
        return ""
    end
    return str
        :gsub("&", "&amp;")
        :gsub("<", "&lt;")
        :gsub(">", "&gt;")
        :gsub('"', "&quot;")
        :gsub("'", "&#39;")
end

--- HTML 反转义 @en HTML unescape
-- @tparam string str HTML 编码字符串
-- @treturn string 原始字符串
function XiYuanStrings.html_unescape(str)
    if str == nil then
        return ""
    end
    return str
        :gsub("&amp;", "&")
        :gsub("&lt;", "<")
        :gsub("&gt;", ">")
        :gsub("&quot;", '"')
        :gsub("&#39;", "'")
        :gsub("&#(%d+);", function(n)
            return string.char(tonumber(n))
        end)
        :gsub("&#x([%x]+);", function(h)
            return string.char(tonumber(h, 16))
        end)
end

--- 移除 HTML 标签 @en Strip HTML tags
-- @tparam string str HTML 字符串
-- @treturn string 纯文本
function XiYuanStrings.strip_tags(str)
    if str == nil then
        return ""
    end
    return str:gsub("<[^>]+>", ""):gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
end

--- 邮箱地址验证 @en Validate email format
-- @tparam string email 邮箱地址
-- @treturn boolean 是否有效
function XiYuanStrings.is_valid_email(email)
    if email == nil or email == "" then return false end
    local _, _, domain = email:find("^[%w._%%+-]+@(.+)$")
    if not domain then return false end
    return domain:find("%.") ~= nil
        and domain:match("%.[%a][%a]+$") ~= nil
        and not domain:find("^%.") and not domain:find("%.$")
        and not domain:find("%.%.")
end

--- 提取邮箱域名 @en Extract email domain
-- @tparam string email 邮箱地址
-- @treturn string|nil 域名
function XiYuanStrings.extract_email_domain(email)
    if email == nil then
        return nil
    end
    return email:match("@(.+)")
end

--- 掩码邮箱地址 @en Mask email address
-- @tparam string email 邮箱地址
-- @tparam[opt] number visible_chars 显示字符数
-- @treturn string 掩码后的邮箱
function XiYuanStrings.mask_email(email, visible_chars)
    visible_chars = visible_chars or 3
    if email == nil or email == "" then
        return ""
    end
    local user, domain = email:match("([^@]+)@(.+)")
    if not user or not domain then
        return email
    end
    if #user <= visible_chars then
        return string.rep("*", #user) .. "@" .. domain
    end
    return user:sub(1, visible_chars) .. string.rep("*", #user - visible_chars) .. "@" .. domain
end

--- 提取显示名称 @en Extract display name
-- @tparam string address 邮箱地址
-- @treturn string 显示名称
function XiYuanStrings.extract_display_name(address)
    if address == nil or address == "" then return nil end
    local name = address:match('^%s*"(.-)"%s*<') or address:match("^%s*'(.-)'%s*<")
    if name then return name end
    -- 无引号的 Name <email> 格式
    name = address:match("^%s*(.-)%s*<")
    if name then return name:match("^%s*(.-)%s*$") end
    if address:find("@") then return nil end
    return address:match("^%s*(.-)%s*$") or ""
end

--- 生成随机字符串 @en Generate random string
-- @tparam number length 长度
-- @tparam[opt] string charset 字符集
-- @treturn string 随机字符串
function XiYuanStrings.random(length, charset)
    length = length or 16
    charset = charset or "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local result = {}
    for i = 1, length do
        local idx = math.random(1, #charset)
        result[i] = charset:sub(idx, idx)
    end
    return table.concat(result)
end

--- 转为布尔值 @en Convert to boolean
-- @tparam string str 字符串
-- @tparam[opt] boolean default 默认值
-- @treturn boolean 布尔值
function XiYuanStrings.to_boolean(str, default)
    if str == nil then
        return default or false
    end
    local s = string.lower(tostring(str))
    if s == "true" or s == "yes" or s == "1" or s == "on" then
        return true
    end
    if s == "false" or s == "no" or s == "0" or s == "off" then
        return false
    end
    return default or false
end

--- 生成 UUID v4 @en Generate UUID v4
-- @treturn string UUID 字符串
function XiYuanStrings.uuid()
    math.randomseed((os.time() * 1000 + (os.clock() * 1000000) % 1000000))
    local template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"
    return template:gsub("[xy]", function(c)
        local v = (c == "x") and math.random(0, 15) or math.random(8, 11)
        return string.format("%x", v)
    end)
end

------------------------------------------------------------------------------
-- HTML/XML 处理
------------------------------------------------------------------------------

--- HTML 转义 @en HTML escape
-- @tparam string str 输入字符串
-- @treturn string HTML 安全字符串
function XiYuanStrings.html_escape(str)
    if str == nil then
        return ""
    end
    return str
        :gsub("&", "&amp;")
        :gsub("<", "&lt;")
        :gsub(">", "&gt;")
        :gsub('"', "&quot;")
        :gsub("'", "&#39;")
end

--- HTML 反转义 @en HTML unescape
-- @tparam string str HTML 编码字符串
-- @treturn string 原始字符串
function XiYuanStrings.html_unescape(str)
    if str == nil then
        return ""
    end
    return str
        :gsub("&amp;", "&")
        :gsub("&lt;", "<")
        :gsub("&gt;", ">")
        :gsub("&quot;", '"')
        :gsub("&#39;", "'")
        :gsub("&#(%d+);", function(n)
            return string.char(tonumber(n))
        end)
        :gsub("&#x([%x]+);", function(h)
            return string.char(tonumber(h, 16))
        end)
end

--- 移除 HTML 标签 @en Strip HTML tags
-- @tparam string str HTML 字符串
-- @treturn string 纯文本
function XiYuanStrings.strip_tags(str)
    if str == nil then
        return ""
    end
    return str:gsub("<[^>]+>", ""):gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
end

------------------------------------------------------------------------------
-- 邮件相关
------------------------------------------------------------------------------

--- 邮箱地址验证 @en Validate email format
-- @tparam string email 邮箱地址
-- @treturn boolean 是否有效
function XiYuanStrings.is_valid_email(email)
    if email == nil or email == "" then return false end
    local _, _, domain = email:find("^[%w._%%+-]+@(.+)$")
    if not domain then return false end
    return domain:find("%.") ~= nil
        and domain:match("%.[%a][%a]+$") ~= nil
        and not domain:find("^%.") and not domain:find("%.$")
        and not domain:find("%.%.")
end

--- 提取邮箱域名 @en Extract email domain
-- @tparam string email 邮箱地址
-- @treturn string|nil 域名
function XiYuanStrings.extract_email_domain(email)
    if email == nil then
        return nil
    end
    return email:match("@(.+)")
end

--- 掩码邮箱地址 @en Mask email address
-- @tparam string email 邮箱地址
-- @tparam[opt] number visible_chars 显示字符数
-- @treturn string 掩码后的邮箱
function XiYuanStrings.mask_email(email, visible_chars)
    visible_chars = visible_chars or 3
    if email == nil or email == "" then
        return ""
    end
    local user, domain = email:match("([^@]+)@(.+)")
    if not user or not domain then
        return email
    end
    if #user <= visible_chars then
        return string.rep("*", #user) .. "@" .. domain
    end
    return user:sub(1, visible_chars) .. string.rep("*", #user - visible_chars) .. "@" .. domain
end

--- 提取显示名称 @en Extract display name
-- @tparam string address 邮箱地址
-- @treturn string 显示名称
function XiYuanStrings.extract_display_name(address)
    if address == nil or address == "" then return nil end
    local name = address:match('^%s*"(.-)"%s*<') or address:match("^%s*'(.-)'%s*<")
    if name then return name end
    -- 无引号的 Name <email> 格式
    name = address:match("^%s*(.-)%s*<")
    if name then return name:match("^%s*(.-)%s*$") end
    if address:find("@") then return nil end
    return address:match("^%s*(.-)%s*$") or ""
end

------------------------------------------------------------------------------
-- 杂项
------------------------------------------------------------------------------

--- 生成随机字符串 @en Generate random string
-- @tparam number length 长度
-- @tparam[opt] string charset 字符集
-- @treturn string 随机字符串
function XiYuanStrings.random(length, charset)
    length = length or 16
    charset = charset or "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local result = {}
    for i = 1, length do
        local idx = math.random(1, #charset)
        result[i] = charset:sub(idx, idx)
    end
    return table.concat(result)
end

--- 转为布尔值 @en Convert to boolean
-- @tparam string str 字符串
-- @tparam[opt] boolean default 默认值
-- @treturn boolean 布尔值
function XiYuanStrings.to_boolean(str, default)
    if str == nil then
        return default or false
    end
    local s = string.lower(tostring(str))
    if s == "true" or s == "yes" or s == "1" or s == "on" then
        return true
    end
    if s == "false" or s == "no" or s == "0" or s == "off" then
        return false
    end
    return default or false
end

--- 生成 UUID v4 @en Generate UUID v4
-- @treturn string UUID 字符串
function XiYuanStrings.uuid()
    math.randomseed((os.time() * 1000 + (os.clock() * 1000000) % 1000000))
    local template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"
    return template:gsub("[xy]", function(c)
        local v = (c == "x") and math.random(0, 15) or math.random(8, 11)
        return string.format("%x", v)
    end)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanStrings
