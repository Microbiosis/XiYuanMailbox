--[[
  xiyuan_net/encode.lua - 网络编码工具

  提供各种网络相关的编码和解码工具
]]

local Encode = {}
Encode.__index = Encode

-- URL 编码
function Encode.url_encode(str)
    local Url = require("src.xiyuan.xiyuan_net.url")
    return Url.encode(str)
end

-- URL 解码
function Encode.url_decode(str)
    local Url = require("src.xiyuan.xiyuan_net.url")
    return Url.decode(str)
end

-- HTML 实体编码
function Encode.html_encode(str)
    if not str then
        return ""
    end

    local entities = {
        ["&"] = "&amp;",
        ["<"] = "&lt;",
        [">"] = "&gt;",
        ['"'] = "&quot;",
        ["'"] = "&#39;",
    }

    return str:gsub("[&<>\"']", entities)
end

-- HTML 实体解码
function Encode.html_decode(str)
    if not str then
        return ""
    end

    local entities = {
        ["&amp;"] = "&",
        ["&lt;"] = "<",
        ["&gt;"] = ">",
        ["&quot;"] = '"',
        ["&#39;"] = "'",
        ["&nbsp;"] = " ",
    }

    -- 先处理命名的实体
    local result = str
    for entity, char in pairs(entities) do
        result = result:gsub(entity, char)
    end

    -- 处理数字实体
    result = result:gsub("&#(%d+);", function(num)
        return string.char(tonumber(num))
    end)

    result = result:gsub("&#x([%da-fA-F]+);", function(hex)
        return string.char(tonumber(hex, 16))
    end)

    return result
end

-- JSON 字符串编码（简单实现）
function Encode.json_encode(value)
    if type(value) == "nil" then
        return "null"
    elseif type(value) == "boolean" then
        return tostring(value)
    elseif type(value) == "number" then
        return tostring(value)
    elseif type(value) == "string" then
        return Encode.json_quote_string(value)
    elseif type(value) == "table" then
        return Encode.json_encode_table(value)
    else
        return "null"
    end
end

function Encode.json_quote_string(str)
    local result = {}

    table.insert(result, '"')

    for i = 1, #str do
        local char = str:sub(i, i)
        local byte = str:byte(i)

        if char == '"' then
            table.insert(result, '\\"')
        elseif char == "\\" then
            table.insert(result, "\\\\")
        elseif char == "/" then
            table.insert(result, "\\/")
        elseif char == "\n" then
            table.insert(result, "\\n")
        elseif char == "\r" then
            table.insert(result, "\\r")
        elseif char == "\t" then
            table.insert(result, "\\t")
        elseif byte < 32 then
            table.insert(result, string.format("\\u%04x", byte))
        else
            table.insert(result, char)
        end
    end

    table.insert(result, '"')
    return table.concat(result)
end

function Encode.json_encode_table(t)
    -- 检查是否是数组
    local is_array = true
    local max_index = 0

    for k, v in pairs(t) do
        if type(k) == "number" then
            max_index = math.max(max_index, k)
        else
            is_array = false
            break
        end
    end

    if is_array then
        local items = {}
        for i = 1, max_index do
            table.insert(items, Encode.json_encode(t[i]))
        end
        return "[" .. table.concat(items, ",") .. "]"
    else
        local items = {}
        for k, v in pairs(t) do
            if type(k) == "string" then
                table.insert(items, Encode.json_quote_string(k) .. ":" .. Encode.json_encode(v))
            end
        end
        return "{" .. table.concat(items, ",") .. "}"
    end
end

-- IP 地址转换
function Encode.ip_to_string(ip)
    if type(ip) == "string" then
        return ip
    end

    -- 假设是 4 字节数字
    local b1 = (ip >> 24) & 0xFF
    local b2 = (ip >> 16) & 0xFF
    local b3 = (ip >> 8) & 0xFF
    local b4 = ip & 0xFF

    return string.format("%d.%d.%d.%d", b4, b3, b2, b1)
end

function Encode.string_to_ip(str)
    local parts = {}

    for part in str:gmatch("%d+") do
        table.insert(parts, tonumber(part))
    end

    if #parts ~= 4 then
        return nil
    end

    return (parts[1] << 24) | (parts[2] << 16) | (parts[3] << 8) | parts[4]
end

-- Hex 编码
function Encode.hex_encode(str)
    if not str then
        return ""
    end

    local result = {}
    for i = 1, #str do
        table.insert(result, string.format("%02x", str:byte(i)))
    end
    return table.concat(result)
end

function Encode.hex_decode(hex)
    if not hex then
        return ""
    end

    hex = hex:gsub("%s+", "")

    return (hex:gsub("(%x%x)", function(byte)
        return string.char(tonumber(byte, 16))
    end))
end

-- Punycode 编码（简化实现，仅支持基本 ASCII）
function Encode.punycode_encode(domain)
    if not domain then
        return ""
    end

    -- 如果都是 ASCII，直接返回
    local is_ascii = true
    for i = 1, #domain do
        if domain:byte(i) > 127 then
            is_ascii = false
            break
        end
    end

    if is_ascii then
        return domain
    end

    -- 简化实现：返回原始域名的转义版本
    return "xn--" .. Encode.hex_encode(domain)
end

function Encode.punycode_decode(punycode)
    if not punycode then
        return ""
    end

    -- 如果不是 punycode，直接返回
    if not punycode:match("^xn--") then
        return punycode
    end

    -- 简化实现
    local hex = punycode:sub(5)
    return Encode.hex_decode(hex)
end

-- IMAP UTF-7 修改编码 (RFC 2060)
function Encode.imap_utf7_encode(str)
    if not str then
        return ""
    end

    -- 检查是否需要编码
    local needs_encode = false
    for i = 1, #str do
        local byte = str:byte(i)
        if byte > 127 or byte < 32 then
            needs_encode = true
            break
        end
    end

    if not needs_encode then
        return str
    end

    -- 简化实现：使用 Modified UTF-7 (UTF-7 variant)
    local result = {}
    local in_unicode = false
    local unicode_chars = {}

    for i = 1, #str do
        local byte = str:byte(i)

        if byte > 127 then
            if not in_unicode then
                table.insert(result, "&")
                in_unicode = true
            end
            table.insert(unicode_chars, byte)
        else
            if in_unicode then
                -- 结束 Unicode 块
                if #unicode_chars > 0 then
                    -- Base64 编码 Unicode 字符
                    local encoded = Encode.base64_modified_encode(table.concat(unicode_chars))
                    table.insert(result, encoded)
                end
                table.insert(result, "-")
                in_unicode = false
                unicode_chars = {}
            end

            if byte == 38 then  -- '&'
                table.insert(result, "&-")
            else
                table.insert(result, str:sub(i, i))
            end
        end
    end

    if in_unicode then
        if #unicode_chars > 0 then
            local encoded = Encode.base64_modified_encode(table.concat(unicode_chars))
            table.insert(result, encoded)
        end
        table.insert(result, "-")
    end

    return table.concat(result)
end

function Encode.base64_modified_encode(chars)
    -- 简化的 Modified Base64 实现
    local Crypto = require("src.xiyuan.xiyuan_crypto")
    local b64 = Crypto.Base64.encode(chars)
    -- 将标准 Base64 字符转换为 Modified UTF-7 字符集
    return b64:gsub("[+/]", {["+"] = ",", ["/"] = "."})
end

-- MIME 编码 (RFC 2047)
function Encode.mime_header_encode(str, charset, encoding)
    charset = charset or "UTF-8"
    encoding = encoding or "B"

    -- 如果都是 ASCII，不需要编码
    local is_ascii = true
    for i = 1, #str do
        if str:byte(i) > 127 then
            is_ascii = false
            break
        end
    end

    if is_ascii then
        return str
    end

    if encoding == "B" then
        local Crypto = require("src.xiyuan.xiyuan_crypto")
        local encoded = Crypto.Base64.encode(str)
        return string.format("=?%s?B?%s?=", charset, encoded)
    else
        local encoded = str:gsub("[^A-Za-z0-9 ]", function(c)
            return string.format("=%02X", c:byte())
        end)
        return string.format("=?%s?Q?%s?=", charset, encoded)
    end
end

-- 百分号编码 (URI)
function Encode.percent_encode(str, unreserved)
    unreserved = unreserved or "A-Za-z0-9%-_.~"
    return str:gsub("([^" .. unreserved .. "])", function(c)
        return string.format("%%%02X", c:byte())
    end)
end

function Encode.percent_decode(str)
    return str:gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end)
end

return Encode
