--[[
  xiyuan_crypto.base64 - Base64 编解码

  实现 RFC 4648 标准的 Base64、Base64URL 编码
]]

local M = {}

-- Base64 字符表
local BASE64_CHARS = {
    "A", "B", "C", "D", "E", "F", "G", "H",
    "I", "J", "K", "L", "M", "N", "O", "P",
    "Q", "R", "S", "T", "U", "V", "W", "X",
    "Y", "Z", "a", "b", "c", "d", "e", "f",
    "g", "h", "i", "j", "k", "l", "m", "n",
    "o", "p", "q", "r", "s", "t", "u", "v",
    "w", "x", "y", "z", "0", "1", "2", "3",
    "4", "5", "6", "7", "8", "9", "+", "/"
}

-- Base64URL 字符表（URL 安全）
local BASE64URL_CHARS = {
    "A", "B", "C", "D", "E", "F", "G", "H",
    "I", "J", "K", "L", "M", "N", "O", "P",
    "Q", "R", "S", "T", "U", "V", "W", "X",
    "Y", "Z", "a", "b", "c", "d", "e", "f",
    "g", "h", "i", "j", "k", "l", "m", "n",
    "o", "p", "q", "r", "s", "t", "u", "v",
    "w", "x", "y", "z", "0", "1", "2", "3",
    "4", "5", "6", "7", "8", "9", "-", "_"
}

-- 字符到索引映射
local BASE64_DECODE = {}
for i = 0, 255 do
    BASE64_DECODE[i] = -1
end
for i = 1, 64 do
    BASE64_DECODE[BASE64_CHARS[i]:byte()] = i - 1
end

-- Base64URL 解码映射
local BASE64URL_DECODE = {}
for i = 0, 255 do
    BASE64URL_DECODE[i] = -1
end
for i = 1, 64 do
    BASE64URL_DECODE[BASE64URL_CHARS[i]:byte()] = i - 1
end
-- 添加 '+' 和 '/' 的映射
BASE64URL_DECODE[43] = 62   -- '+'
BASE64URL_DECODE[47] = 63   -- '/'

-- 编码表查找
local function encode_chunk(chunk, chars)
    local b1, b2, b3 = chunk:byte(1, 3)

    local r1 = math.floor(b1 / 4)
    local r2 = (b1 % 4) * 16 + math.floor(b2 / 16)
    local r3 = (b2 % 16) * 4 + math.floor(b3 / 64)
    local r4 = b3 % 64

    return chars[r1 + 1] .. chars[r2 + 1] .. chars[r3 + 1] .. chars[r4 + 1]
end

-- 编码 Base64
function M.encode(data)
    local result = {}

    local len = #data
    local i = 1

    -- 处理 3 字节块
    while i + 2 <= len do
        local chunk = data:sub(i, i + 2)
        table.insert(result, encode_chunk(chunk, BASE64_CHARS))
        i = i + 3
    end

    -- 处理剩余字节
    local remaining = len - i + 1

    if remaining == 1 then
        local b = data:byte(i)
        local r1 = math.floor(b / 4)
        local r2 = (b % 4) * 16
        result[#result + 1] = BASE64_CHARS[r1 + 1] .. BASE64_CHARS[r2 + 1] .. "=="
    elseif remaining == 2 then
        local b1, b2 = data:byte(i, i + 1)
        local r1 = math.floor(b1 / 4)
        local r2 = (b1 % 4) * 16 + math.floor(b2 / 16)
        local r3 = (b2 % 16) * 4
        result[#result + 1] = BASE64_CHARS[r1 + 1] .. BASE64_CHARS[r2 + 1] .. BASE64_CHARS[r3 + 1] .. "="
    end

    return table.concat(result)
end

-- 解码 Base64
function M.decode(data)
    -- 移除空白字符
    data = data:gsub("%s+", "")

    -- 验证并移除填充
    data = data:gsub("=+$", "")

    local result = {}
    local len = #data
    local i = 1

    while i <= len do
        local c1, c2, c3, c4

        -- 获取字符索引
        repeat
            c1 = data:byte(i)
            i = i + 1
        until i > len or BASE64_DECODE[c1] >= 0

        if i > len then break end

        repeat
            c2 = data:byte(i)
            i = i + 1
        until i > len or BASE64_DECODE[c2] >= 0

        if i > len then break end

        repeat
            c3 = data:byte(i)
            i = i + 1
        until i > len or BASE64_DECODE[c3] >= 0

        repeat
            c4 = data:byte(i)
            i = i + 1
        until i > len or BASE64_DECODE[c4] >= 0

        if i > len then break end

        -- 解码
        local b1 = BASE64_DECODE[c1] * 4 + math.floor(BASE64_DECODE[c2] / 16)
        local b2 = (BASE64_DECODE[c2] % 16) * 16 + math.floor(BASE64_DECODE[c3] / 4)
        local b3 = (BASE64_DECODE[c3] % 4) * 64 + BASE64_DECODE[c4]

        result[#result + 1] = string.char(b1)

        if c3 ~= ("="):byte() then
            result[#result + 1] = string.char(b2)
        end

        if c4 ~= ("="):byte() then
            result[#result + 1] = string.char(b3)
        end
    end

    return table.concat(result)
end

-- Base64URL 编码（URL 安全）
function M.url_encode(data)
    -- 替换 Base64 特殊字符
    return M.encode(data)
        :gsub("%+", "-")
        :gsub("/", "_")
        :gsub("=+$", "")
end

-- Base64URL 解码
function M.url_decode(data)
    -- 还原 Base64 特殊字符
    data = data:gsub("-", "+")
              :gsub("_", "/")

    -- 补齐填充
    local pad = #data % 4
    if pad > 0 then
        data = data .. string.rep("=", 4 - pad)
    end

    return M.decode(data)
end

-- Base32 编码（RFC 4648）
local BASE32_CHARS = {
    "A", "B", "C", "D", "E", "F", "G", "H",
    "I", "J", "K", "L", "M", "N", "O", "P",
    "Q", "R", "S", "T", "U", "V", "W", "X",
    "Y", "Z", "2", "3", "4", "5", "6", "7"
}

function M.encode32(data)
    local result = {}

    local len = #data
    local i = 1
    local bits = 0
    local value = 0

    while i <= len or bits >= 5 do
        if bits < 5 and i <= len then
            value = value * 256 + data:byte(i)
            bits = bits + 8
            i = i + 1
        end

        if bits >= 5 then
            bits = bits - 5
            local index = math.floor(value / (2 ^ bits)) % 32 + 1
            result[#result + 1] = BASE32_CHARS[index]
            value = value % (2 ^ bits)
        end
    end

    -- 填充
    local pad = #result % 8
    if pad > 0 then
        for j = 1, 8 - pad do
            result[#result + 1] = "="
        end
    end

    return table.concat(result)
end

-- Base32 解码
function M.decode32(data)
    local BASE32_DECODE = {}
    for i = 0, 255 do
        BASE32_DECODE[i] = -1
    end
    for i = 1, 32 do
        BASE32_DECODE[BASE32_CHARS[i]:byte()] = i - 1
    end

    -- 移除空白和填充
    data = data:gsub("%s+", ""):gsub("=+$", "")

    local result = {}
    local len = #data
    local i = 1
    local bits = 0
    local value = 0

    while i <= len do
        local c = data:byte(i)
        local v = BASE32_DECODE[c]

        if v >= 0 then
            value = value * 32 + v
            bits = bits + 5

            if bits >= 8 then
                bits = bits - 8
                local b = math.floor(value / (2 ^ bits)) % 256
                result[#result + 1] = string.char(b)
                value = value % (2 ^ bits)
            end
        end

        i = i + 1
    end

    return table.concat(result)
end

-- Base16 (Hex) 编码
function M.encode16(data)
    local hex_chars = "0123456789ABCDEF"
    local result = {}

    for i = 1, #data do
        local b = data:byte(i)
        result[#result + 1] = hex_chars:sub(math.floor(b / 16) + 1, math.floor(b / 16) + 1)
        result[#result + 1] = hex_chars:sub(b % 16 + 1, b % 16 + 1)
    end

    return table.concat(result)
end

-- Base16 (Hex) 解码
function M.decode16(data)
    data = data:upper():gsub("[^0-9A-F]", "")

    local result = {}
    local hex_values = {
        ["0"] = 0, ["1"] = 1, ["2"] = 2, ["3"] = 3,
        ["4"] = 4, ["5"] = 5, ["6"] = 6, ["7"] = 7,
        ["8"] = 8, ["9"] = 9, ["A"] = 10, ["B"] = 11,
        ["C"] = 12, ["D"] = 13, ["E"] = 14, ["F"] = 15
    }

    for i = 1, #data, 2 do
        local h1, h2 = data:sub(i, i), data:sub(i + 1, i + 1)
        local v1 = hex_values[h1] or 0
        local v2 = hex_values[h2] or 0
        result[#result + 1] = string.char(v1 * 16 + v2)
    end

    return table.concat(result)
end

-- MIME Quoted-Printable 编码
function M.qp_encode(data)
    -- 简单实现
    return data
        :gsub("\r\n", "\r\n")
        :gsub("([^%w %-%_%.%~])", function(c)
            return string.format("=%02X", c:byte())
        end)
        :gsub(" $", function(c)
            return string.format("=%02X", c:byte())
        end)
        :gsub("\r\n([^%c])", "\r\n=%02X\r\n%1"):gsub("\r\n$", "=\r\n")
end

-- MIME Quoted-Printable 解码
function M.qp_decode(data)
    return data
        :gsub("=\r?\n", "")
        :gsub("=(%x%x)", function(hex)
            return string.char(tonumber(hex, 16))
        end)
end

-- UUEncode 编码（历史兼容）
function M.uuencode(data, name)
    name = name or "data"

    local result = {}
    result[#result + 1] = string.format("begin 644 %s", name)

    local len = #data
    local i = 1

    while i <= len do
        local chunk = data:sub(i, math.min(i + 2, len))
        local n = #chunk

        local value = 0
        for j = 1, n do
            value = value * 256 + chunk:byte(j)
        end

        -- 编码为 4 个字符
        local encoded = {}
        for j = 1, 4 do
            local v = value % 64
            if v == 0 then
                encoded[#encoded + 1] = "`"
            else
                encoded[#encoded + 1] = string.char(v + 32)
            end
            value = math.floor(value / 64)
        end

        result[#result + 1] = string.char(n + 32) .. table.concat(encoded)
        i = i + 3
    end

    result[#result + 1] = "`"
    result[#result + 1] = "end"

    return table.concat(result, "\n")
end

-- 判断是否为有效的 Base64
function M.is_valid(data)
    if #data == 0 then
        return true
    end

    -- 移除空白
    data = data:gsub("%s+", "")

    -- 必须能被 4 整除
    if #data % 4 ~= 0 then
        return false
    end

    -- 检查字符和填充
    return data:match("^[A-Za-z0-9%+/]*=*$") ~= nil
end

-- 获取模块信息
M._VERSION = "1.0.0"
M._NAME = "xiyuan_crypto.base64"
M._DESCRIPTION = "Base64 encoding and decoding"

return M
