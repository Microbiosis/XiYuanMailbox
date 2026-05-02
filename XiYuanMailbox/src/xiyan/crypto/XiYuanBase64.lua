--[[
XiYuanBase64 - XiYuan Mailbox Base64 编解码

汐源邮箱 - 潮汐之源，连接无限

提供标准 Base64、Base64URL、Base32、Base16 编解码。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanBase64 = {}
XiYuanBase64.__index = XiYuanBase64

------------------------------------------------------------------------------
-- 字符表
------------------------------------------------------------------------------

--- 标准 Base64 字符表
local CHARSET_B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

--- Base64URL 字符表 (URL 安全)
local CHARSET_B64URL = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

--- Base32 字符表
local CHARSET_B32 = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"

--- Base16 字符表
local CHARSET_B16 = "0123456789ABCDEF"

------------------------------------------------------------------------------
-- 编码表
------------------------------------------------------------------------------

--- Base64 编码表
local B64_ENCODE = {}
for i = 0, 255 do
    B64_ENCODE[i] = string.char(i)
end
B64_ENCODE = table.concat(B64_ENCODE)

--- Base64 解码表
local B64_DECODE = {}
for i = 0, 255 do
    B64_DECODE[i] = 0x80
end
for i = 1, #CHARSET_B64 do
    B64_DECODE[string.byte(CHARSET_B64, i)] = i - 1
end

--- Base64URL 解码表
local B64URL_DECODE = {}
for i = 0, 255 do
    B64URL_DECODE[i] = 0x80
end
for i = 1, #CHARSET_B64URL do
    B64URL_DECODE[string.byte(CHARSET_B64URL, i)] = i - 1
end

--- Base32 解码表
local B32_DECODE = {}
for i = 0, 255 do
    B32_DECODE[i] = 0x80
end
for i = 1, #CHARSET_B32 do
    B32_DECODE[string.byte(CHARSET_B32, i)] = i - 1
end

--- Base16 解码表
local B16_DECODE = {}
for i = 0, 255 do
    B16_DECODE[i] = 0x80
end
for i = 1, #CHARSET_B16 do
    B16_DECODE[string.byte(CHARSET_B16, i)] = i - 1
end

------------------------------------------------------------------------------
-- Base64
------------------------------------------------------------------------------

--- Base64 编码
-- @function encode @en Encode
-- @tparam string data 输入数据 @en Encode
-- @tparam[opt] boolean url_safe URL 安全模式 @en Encode
-- @tparam[opt] boolean no_padding 不添加填充 @en Encode
-- @treturn string 编码结果 @en Encode
--- Base64 编码 @en Base64 encode
--- Base64 编码 @en Base64 encode data
-- @tparam string data 数据 @en Data
-- @tparam[opt] boolean url_safe URL 安全模式 @en URL safe mode
-- @tparam[opt] boolean no_padding 无填充模式 @en No padding mode
-- @treturn string Base64 编码结果 @en Base64 encoded string
function XiYuanBase64.encode(data, url_safe, no_padding)
    if not data or data == "" then
        return ""
    end

    local charset = url_safe and CHARSET_B64URL or CHARSET_B64
    local result = {}

    local len = #data
    local i = 1

    while i <= len do
        local b1 = string.byte(data, i)
        local b2 = i + 1 <= len and string.byte(data, i + 1) or 0
        local b3 = i + 2 <= len and string.byte(data, i + 2) or 0

        -- 提取 6 位
        local c1 = (b1 >> 2) & 0x3F
        local c2 = ((b1 & 0x03) << 4) | ((b2 >> 4) & 0x0F)
        local c3 = ((b2 & 0x0F) << 2) | ((b3 >> 6) & 0x03)
        local c4 = b3 & 0x3F

        table.insert(result, string.sub(charset, c1 + 1, c1 + 1))
        table.insert(result, string.sub(charset, c2 + 1, c2 + 1))

        -- 检查是否需要填充
        local has_b2 = i + 1 <= len
        local has_b3 = i + 2 <= len

        if has_b3 then
            table.insert(result, string.sub(charset, c3 + 1, c3 + 1))
            table.insert(result, string.sub(charset, c4 + 1, c4 + 1))
        elseif has_b2 then
            table.insert(result, string.sub(charset, c3 + 1, c3 + 1))
            if not no_padding then
                table.insert(result, "=")
            end
        else
            if not no_padding then
                table.insert(result, "=")
                table.insert(result, "=")
            end
        end

        i = i + 3
    end

    return table.concat(result)
end

--- Base64 解码
-- @function decode @en Decode
-- @tparam string data 编码数据 @en Decode
-- @tparam[opt] boolean url_safe URL 安全模式 @en Decode
-- @treturn string|nil 解码结果 @en Decode
-- @treturn string|nil 错误信息 @en Decode
--- Base64 解码 @en Base64 decode
--- Base64 解码 @en Base64 decode string
-- @tparam string data Base64 数据 @en Base64 string
-- @tparam[opt] boolean url_safe URL 安全模式 @en URL safe mode
-- @treturn string 解码结果 @en Decoded string
function XiYuanBase64.decode(data, url_safe)
    if not data or data == "" then
        return ""
    end

    -- 移除空白和无效字符
    data = data:gsub("%s", "")
    data = data:gsub("[^A-Za-z0-9+/=_-]", "")

    -- 恢复填充
    local pad_len = (#data % 4)
    if pad_len > 0 then
        data = data .. string.rep("=", 4 - pad_len)
    end

    local decode_table = url_safe and B64URL_DECODE or B64_DECODE
    local result = {}
    local len = #data

    local i = 1
    while i <= len do
        local c1, c2, c3, c4

        -- 解码字符，跳过无效字符
        local b1 = string.byte(data, i)
        c1 = decode_table[b1]
        if c1 == 0x80 then
            i = i + 1
        else
            i = i + 1

            local b2 = string.byte(data, i)
            c2 = decode_table[b2]
            if c2 ~= 0x80 then
                i = i + 1

                local b3 = string.byte(data, i)
                c3 = b3 == 61 and 0 or decode_table[b3]
                if b3 ~= 61 and c3 == 0x80 then
                    c3 = 0
                end
                i = i + 1

                local b4 = string.byte(data, i)
                c4 = b4 == 61 and 0 or decode_table[b4]
                if b4 ~= 61 and c4 == 0x80 then
                    c4 = 0
                end
                i = i + 1

                -- 重建字节
                local byte1 = (c1 << 2) | ((c2 >> 4) & 0x03)
                table.insert(result, string.char(byte1))

                if b3 ~= 61 then
                    local byte2 = ((c2 & 0x0F) << 4) | ((c3 >> 2) & 0x0F)
                    table.insert(result, string.char(byte2))
                end

                if b4 ~= 61 then
                    local byte3 = ((c3 & 0x03) << 6) | c4
                    table.insert(result, string.char(byte3))
                end
            end
        end
    end

    return table.concat(result)
end

------------------------------------------------------------------------------
-- Base64URL
------------------------------------------------------------------------------

--- Base64URL 编码 (标准别名)
-- @function url_encode
-- @tparam string data 输入数据
-- @tparam[opt] boolean no_padding 不添加填充
-- @treturn string 编码结果
--- URL 安全编码 @en URL safe encode
--- URL Safe Base64 编码 @en URL-safe Base64 encode
-- @tparam string data 数据 @en Data
-- @tparam[opt] boolean no_padding 无填充模式 @en No padding mode
-- @treturn string Base64 URL 编码结果 @en Base64 URL encoded string
function XiYuanBase64.url_encode(data, no_padding)
    return XiYuanBase64.encode(data, true, no_padding)
end

--- Base64URL 解码 (标准别名)
-- @function url_decode
-- @tparam string data 编码数据
-- @treturn string|nil 解码结果
-- @treturn string|nil 错误信息
--- URL 安全解码 @en URL safe decode
--- URL Safe Base64 解码 @en URL-safe Base64 decode
-- @tparam string data Base64 URL 数据 @en Base64 URL string
-- @treturn string 解码结果 @en Decoded string
function XiYuanBase64.url_decode(data)
    return XiYuanBase64.decode(data, true)
end

------------------------------------------------------------------------------
-- Base32
------------------------------------------------------------------------------

--- Base32 编码
-- @function encode32
-- @tparam string data 输入数据
-- @tparam[opt] boolean no_padding 不添加填充
-- @treturn string 编码结果
--- Base32 编码 @en Base32 encode
--- Base32 编码 @en Base32 encode data
-- @tparam string data 数据 @en Data
-- @tparam[opt] boolean no_padding 无填充模式 @en No padding mode
-- @treturn string Base32 编码结果 @en Base32 encoded string
function XiYuanBase64.encode32(data, no_padding)
    if not data or data == "" then
        return ""
    end

    local result = {}
    local len = #data
    local i = 1

    while i <= len do
        local b1 = string.byte(data, i)
        local b2 = i + 1 <= len and string.byte(data, i + 1) or 0
        local b3 = i + 2 <= len and string.byte(data, i + 2) or 0
        local b4 = i + 3 <= len and string.byte(data, i + 3) or 0
        local b5 = i + 4 <= len and string.byte(data, i + 4) or 0

        -- 提取 5 位
        local c1 = (b1 >> 3) & 0x1F
        local c2 = ((b1 & 0x07) << 2) | ((b2 >> 6) & 0x03)
        local c3 = (b2 >> 1) & 0x1F
        local c4 = ((b2 & 0x01) << 4) | ((b3 >> 4) & 0x0F)
        local c5 = ((b3 & 0x0F) << 1) | ((b4 >> 7) & 0x01)
        local c6 = (b4 >> 2) & 0x1F
        local c7 = ((b4 & 0x03) << 3) | ((b5 >> 5) & 0x07)
        local c8 = b5 & 0x1F

        table.insert(result, string.sub(CHARSET_B32, c1 + 1, c1 + 1))
        table.insert(result, string.sub(CHARSET_B32, c2 + 1, c2 + 1))
        table.insert(result, string.sub(CHARSET_B32, c3 + 1, c3 + 1))
        table.insert(result, string.sub(CHARSET_B32, c4 + 1, c4 + 1))
        table.insert(result, string.sub(CHARSET_B32, c5 + 1, c5 + 1))
        table.insert(result, string.sub(CHARSET_B32, c6 + 1, c6 + 1))
        table.insert(result, string.sub(CHARSET_B32, c7 + 1, c7 + 1))
        table.insert(result, string.sub(CHARSET_B32, c8 + 1, c8 + 1))

        i = i + 5
    end

    local encoded = table.concat(result)

    -- 调整填充
    if not no_padding then
        local remainder = len % 5
        if remainder == 1 then
            encoded = encoded:sub(1, -6) .. "======"
        elseif remainder == 2 then
            encoded = encoded:sub(1, -4) .. "===="
        elseif remainder == 3 then
            encoded = encoded:sub(1, -3) .. "==="
        elseif remainder == 4 then
            encoded = encoded:sub(1, -1) .. "="
        end
    else
        encoded = encoded:gsub("=+$", "")
    end

    return encoded
end

--- Base32 解码
-- @function decode32
-- @tparam string data 编码数据
-- @treturn string|nil 解码结果
-- @treturn string|nil 错误信息
--- Base32 解码 @en Base32 decode
--- Base32 解码 @en Base32 decode string
-- @tparam string data Base32 数据 @en Base32 string
-- @treturn string 解码结果 @en Decoded string
function XiYuanBase64.decode32(data)
    if not data or data == "" then
        return ""
    end

    -- 移除空白和填充
    data = data:gsub("%s", ""):gsub("=+$", "")

    local result = {}
    local len = #data

    local i = 1
    while i <= len do
        -- 解码字符
        local c = {}
        for j = 1, 8 do
            if i <= len then
                local b = string.byte(data, i)
                if b >= 65 and b <= 90 then
                    c[j] = b - 65
                elseif b >= 97 and b <= 122 then
                    c[j] = b - 97
                elseif b >= 50 and b <= 55 then
                    c[j] = b - 24
                else
                    return nil, "invalid character at position " .. i
                end
            else
                c[j] = 0
            end
            i = i + 1
        end

        -- 重建字节
        local byte1 = (c[1] << 3) | ((c[2] >> 2) & 0x07)
        table.insert(result, string.char(byte1))

        local byte2 = ((c[2] & 0x03) << 6) | ((c[3] << 1) & 0x3E) | ((c[4] >> 4) & 0x01)
        if c[4] ~= 0 or string.sub(data, len - 7, len - 7) ~= "=" then
            table.insert(result, string.char(byte2))
        end

        local byte3 = ((c[4] & 0x0F) << 4) | ((c[5] >> 1) & 0x0F)
        if c[5] ~= 0 or string.sub(data, len - 5, len - 5) ~= "=" then
            table.insert(result, string.char(byte3))
        end

        local byte4 = ((c[5] & 0x01) << 7) | ((c[6] << 2) & 0x7C) | ((c[7] >> 3) & 0x03)
        if c[6] ~= 0 or string.sub(data, len - 3, len - 3) ~= "=" then
            table.insert(result, string.char(byte4))
        end

        local byte5 = ((c[7] & 0x07) << 5) | c[8]
        if c[7] ~= 0 or string.sub(data, len - 1, len - 1) ~= "=" then
            table.insert(result, string.char(byte5))
        end
    end

    return table.concat(result)
end

------------------------------------------------------------------------------
-- Base16 (Hex)
------------------------------------------------------------------------------

--- Base16 编码
-- @function encode16
-- @tparam string data 输入数据
-- @tparam[opt] boolean upper 大写
-- @treturn string 编码结果
--- Base16 编码 @en Base16 encode
--- Base16 编码 @en Base16 (Hex) encode data
-- @tparam string data 数据 @en Data
-- @tparam[opt] boolean upper 大写模式 @en Uppercase mode
-- @treturn string Base16 编码结果 @en Base16 encoded string
function XiYuanBase64.encode16(data, upper)
    if not data or data == "" then
        return ""
    end

    local charset = upper and CHARSET_B16 or CHARSET_B16:lower()
    local result = {}

    for i = 1, #data do
        local b = string.byte(data, i)
        local hi = (b >> 4) & 0x0F
        local lo = b & 0x0F

        table.insert(result, string.sub(charset, hi + 1, hi + 1))
        table.insert(result, string.sub(charset, lo + 1, lo + 1))
    end

    return table.concat(result)
end

--- Base16 解码
-- @function decode16
-- @tparam string data 编码数据
-- @treturn string|nil 解码结果
-- @treturn string|nil 错误信息
--- Base16 解码 @en Base16 decode
--- Base16 解码 @en Base16 (Hex) decode string
-- @tparam string data Base16 数据 @en Base16 string
-- @treturn string 解码结果 @en Decoded string
function XiYuanBase64.decode16(data)
    if not data or data == "" then
        return ""
    end

    -- 移除空白
    data = data:gsub("%s", "")

    if #data % 2 ~= 0 then
        return nil, "invalid length"
    end

    local result = {}
    local len = #data

    for i = 1, len, 2 do
        local b1 = string.byte(data, i)
        local b2 = string.byte(data, i + 1)

        local hi, lo

        -- 高位
        if b1 >= 48 and b1 <= 57 then
            hi = b1 - 48
        elseif b1 >= 65 and b1 <= 70 then
            hi = b1 - 55
        elseif b1 >= 97 and b1 <= 102 then
            hi = b1 - 87
        else
            return nil, "invalid character at position " .. i
        end

        -- 低位
        if b2 >= 48 and b2 <= 57 then
            lo = b2 - 48
        elseif b2 >= 65 and b2 <= 70 then
            lo = b2 - 55
        elseif b2 >= 97 and b2 <= 102 then
            lo = b2 - 87
        else
            return nil, "invalid character at position " .. (i + 1)
        end

        table.insert(result, string.char((hi << 4) | lo))
    end

    return table.concat(result)
end

------------------------------------------------------------------------------
-- 工具函数
------------------------------------------------------------------------------

--- 检测数据类型
-- @function detect
-- @tparam string data 数据
-- @treturn string|nil 数据类型 ("base64", "base64url", "base32", "base16", "binary", nil)
--- 检测编码类型 @en Detect encoding type
--- 检测编码类型 @en Detect encoding type
-- @tparam string data 数据 @en Data
-- @treturn string|nil 编码类型 @en Encoding type
function XiYuanBase64.detect(data)
    if not data or data == "" then
        return "binary"
    end

    -- 检查 Base16/Hex (必须是偶数长度且只包含 0-9, A-F, a-f，且没有小写字母)
    if data:match("^[A-Fa-f0-9]+$") and #data % 2 == 0 then
        return "base16"
    end

    -- 检查 Base32 (只有大写字母和 2-7，没有小写字母)
    if data:match("^[A-Z2-7]+=*$") then
        return "base32"
    end

    -- 检查 Base64
    if data:match("^[A-Za-z0-9+/]+=*$") then
        return "base64"
    end

    -- 检查 Base64URL (包含下划线或连字符)
    if data:match("^[A-Za-z0-9_-]+=*$") then
        return "base64url"
    end

    -- 检查二进制 (只包含可打印字符)
    local is_binary = false
    for i = 1, math.min(#data, 100) do
        local b = string.byte(data, i)
        if b < 32 or b > 126 then
            is_binary = true
            break
        end
    end

    return is_binary and "binary" or "text"
end

--- 验证 Base64
-- @function is_valid_b64
-- @tparam string data 数据
-- @tparam[opt] boolean url_safe URL 安全模式
-- @treturn boolean 是否有效
--- 验证 Base64 @en Validate Base64
--- 验证 Base64 格式 @en Validate Base64 string
-- @tparam string data 数据 @en Data
-- @tparam[opt] boolean url_safe URL 安全模式 @en URL safe mode
-- @treturn boolean 是否有效 @en Is valid
function XiYuanBase64.is_valid_b64(data, url_safe)
    if not data or data == "" then
        return false
    end

    local pattern = url_safe and "^[A-Za-z0-9_-]+=*$" or "^[A-Za-z0-9+/]+=*$"
    if not data:match(pattern) then
        return false
    end

    -- 检查填充
    local padding = data:match("=+$") or ""
    return #padding <= 2
end

--- 获取编码大小 (估算)
-- @function encoded_size
-- @tparam number input_size 输入大小
-- @tparam string encoding 编码类型 ("base64", "base32", "base16")
-- @treturn number 编码后大小
--- 计算编码后大小 @en Calculate encoded size
--- 计算编码后大小 @en Calculate encoded size
-- @tparam number input_size 输入大小 @en Input size
-- @tparam[opt] string encoding 编码类型 @en Encoding type
-- @treturn number 编码后大小 @en Encoded size
function XiYuanBase64.encoded_size(input_size, encoding)
    encoding = encoding or "base64"

    if encoding == "base64" then
        return math.ceil(input_size / 3) * 4
    elseif encoding == "base32" then
        return math.ceil(input_size / 5) * 8
    elseif encoding == "base16" then
        return input_size * 2
    end

    return input_size
end

--- 获取解码大小 (最大)
-- @function decoded_size
-- @tparam number input_size 输入大小
-- @tparam string encoding 编码类型
-- @treturn number 解码后最大大小
--- 计算解码后大小 @en Calculate decoded size
--- 计算解码后大小 @en Calculate decoded size
-- @tparam number input_size 输入大小 @en Input size
-- @tparam[opt] string encoding 编码类型 @en Encoding type
-- @treturn number 解码后大小 @en Decoded size
function XiYuanBase64.decoded_size(input_size, encoding)
    encoding = encoding or "base64"

    if encoding == "base64" then
        -- 考虑填充：4 字符 -> 3 字节，但只有 3 字符也会解码为 1-2 字节
        return math.floor(input_size / 4) * 3 + math.max(0, (input_size % 4) - 1)
    elseif encoding == "base32" then
        return math.floor(input_size / 8) * 5 + math.max(0, (input_size % 8) - 1)
    elseif encoding == "base16" then
        return input_size / 2
    end

    return input_size
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    -- Base64
    encode = XiYuanBase64.encode,
    decode = XiYuanBase64.decode,

    -- Base64URL
    url_encode = XiYuanBase64.url_encode,
    url_decode = XiYuanBase64.url_decode,

    -- Base32
    encode32 = XiYuanBase64.encode32,
    decode32 = XiYuanBase64.decode32,

    -- Base16
    encode16 = XiYuanBase64.encode16,
    decode16 = XiYuanBase64.decode16,

    -- 工具
    detect = XiYuanBase64.detect,
    is_valid_b64 = XiYuanBase64.is_valid_b64,
    encoded_size = XiYuanBase64.encoded_size,
    decoded_size = XiYuanBase64.decoded_size,

    -- 常量
    CHARSET_B64 = CHARSET_B64,
    CHARSET_B64URL = CHARSET_B64URL,
    CHARSET_B32 = CHARSET_B32,
    CHARSET_B16 = CHARSET_B16,
}
