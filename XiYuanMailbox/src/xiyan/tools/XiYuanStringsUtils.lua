--[[
    XiYuanStringsUtils.lua - 扩展字符串工具
    -- @module XiYuanStringsUtils
    -- @release v3.3.0

    汐源邮箱 - 潮汐之源，连接无限

    包含：网络、HTML/XML、邮件、杂项功能
]]

local XiYuanStringsUtils = {}

------------------------------------------------------------------------------
-- 内部依赖
------------------------------------------------------------------------------

--- 去除首尾空白 @en Trim whitespace
-- @param str string 输入字符串 @en input string
-- @return string 去除空白后的字符串 @en trimmed string
-- @local @en Trim whitespace
local function trim(str)
    if str == nil then return "" end
    return string.match(str, "^%s*(.-)%s*$") or ""
end

------------------------------------------------------------------------------
-- URL 编解码
------------------------------------------------------------------------------

--- URL 编码
--- URL 编码 @en URL encode
function XiYuanStringsUtils.url_encode(str, component)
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
--- URL 解码 @en URL decode
function XiYuanStringsUtils.url_decode(str, component)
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

------------------------------------------------------------------------------
-- Base64 编解码
------------------------------------------------------------------------------

--- Base64 编码
--- Base64 编码 @en Base64 encode
function XiYuanStringsUtils.base64_encode(str)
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
--- Base64 解码 @en Base64 decode
function XiYuanStringsUtils.base64_decode(str)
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
function XiYuanStringsUtils.html_escape(str)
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
function XiYuanStringsUtils.html_unescape(str)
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
function XiYuanStringsUtils.strip_tags(str)
    if str == nil then
        return ""
    end
    return string.gsub(str, "<[^>]+>", "")
end

------------------------------------------------------------------------------
-- 邮件相关
------------------------------------------------------------------------------

--- 邮箱地址验证
function XiYuanStringsUtils.is_valid_email(email)
    if email == nil or email == "" then
        return false
    end

    -- 使用 Lua 5.5 兼容的模式（避免 {n,} 语法）
    local pattern = "^[a-zA-Z0-9._%+%-]+@[a-zA-Z0-9.-]+%.[a-zA-Z][a-zA-Z]+$"
    return string.match(email, pattern) ~= nil
end

--- 提取邮箱域名
function XiYuanStringsUtils.extract_email_domain(email)
    if email == nil then
        return nil
    end

    local domain = string.match(email, "@(.+)$")
    return domain
end

--- 隐藏邮箱地址
function XiYuanStringsUtils.mask_email(email, visible_chars)
    if email == nil or not XiYuanStringsUtils.is_valid_email(email) then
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
function XiYuanStringsUtils.extract_display_name(address)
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
        return trim(display_name), email
    end

    -- 纯邮箱地址
    return nil, address
end

------------------------------------------------------------------------------
-- 杂项
------------------------------------------------------------------------------

--- 创建随机字符串
function XiYuanStringsUtils.random(length, charset)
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
function XiYuanStringsUtils.to_boolean(str, default)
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
function XiYuanStringsUtils.uuid()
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

return XiYuanStringsUtils
