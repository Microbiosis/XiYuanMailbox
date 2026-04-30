--[[
  xiyuan_mime/encoding.lua - MIME 编码转换

  提供各种 MIME 编码的解析和转换
]]

local Encoding = {}
Encoding.__index = Encoding

-- 编码类型
local ENCODING = {
    QUOTED_PRINTABLE = "quoted-printable",
    BASE64 = "base64",
    SEVEN_BIT = "7bit",
    EIGHT_BIT = "8bit",
    BINARY = "binary",
}

-- Transfer Encoding 解码
function Encoding.decode_content(encoded_text, encoding_type)
    if not encoded_text then
        return nil
    end

    encoding_type = (encoding_type or "7bit"):lower()

    if encoding_type == "quoted-printable" then
        return Encoding.decode_quoted_printable(encoded_text)
    elseif encoding_type == "base64" then
        return Encoding.decode_base64(encoded_text)
    elseif encoding_type == "7bit" or encoding_type == "8bit" or encoding_type == "binary" then
        return encoded_text
    else
        return encoded_text
    end
end

-- Quoted-Printable 解码
function Encoding.decode_quoted_printable(text)
    local result = {}

    local i = 1
    local len = #text

    while i <= len do
        local char = text:sub(i, i)

        if char == "=" then
            -- 检查是否是软换行
            if i + 1 <= len and text:sub(i + 1, i + 1) == "\n" then
                -- 软换行，跳过
                i = i + 2
            elseif i + 1 <= len and text:sub(i + 1, i + 1) == "\r" and i + 2 <= len and text:sub(i + 2, i + 2) == "\n" then
                -- 软换行（CRLF），跳过
                i = i + 3
            elseif i + 2 <= len then
                -- Hex 编码
                local hex = text:sub(i + 1, i + 2)
                local code = tonumber(hex, 16)

                if code then
                    table.insert(result, string.char(code))
                else
                    table.insert(result, char)
                end

                i = i + 3
            else
                -- 无效的 =，保留
                table.insert(result, char)
                i = i + 1
            end
        elseif char == "_" then
            -- Underscore 是空格
            table.insert(result, " ")
            i = i + 1
        else
            table.insert(result, char)
            i = i + 1
        end
    end

    return table.concat(result)
end

-- Base64 解码
function Encoding.decode_base64(text)
    local Crypto = require("src.xiyuan.xiyuan_crypto")

    -- 移除所有空白字符
    text = text:gsub("%s+", "")

    return Crypto.Base64.decode(text)
end

-- Transfer Encoding 编码
function Encoding.encode_content(text, encoding_type)
    if not text then
        return nil
    end

    encoding_type = (encoding_type or "quoted-printable"):lower()

    if encoding_type == "quoted-printable" then
        return Encoding.encode_quoted_printable(text)
    elseif encoding_type == "base64" then
        return Encoding.encode_base64(text)
    elseif encoding_type == "7bit" then
        return Encoding.to_7bit(text)
    elseif encoding_type == "8bit" then
        return text
    else
        return text
    end
end

-- Quoted-Printable 编码
function Encoding.encode_quoted_printable(text, charset)
    local result = {}
    local line_len = 0
    local max_len = 76

    for i = 1, #text do
        local byte = text:byte(i)
        local char = text:sub(i, i)

        -- 检查是否需要编码
        local needs_encode = false

        if byte < 33 or byte > 126 then
            needs_encode = true
        elseif char == "=" then
            needs_encode = true
        elseif char == "_" then
            -- 根据 RFC，underscore 可以不编码，但在某些实现中是可选的
            needs_encode = true
        end

        if needs_encode then
            table.insert(result, string.format("=%02X", byte))
            line_len = line_len + 3
        else
            table.insert(result, char)
            line_len = line_len + 1
        end

        -- 检查行长度，处理软换行
        if line_len >= max_len - 3 then
            table.insert(result, "=\n")
            line_len = 0
        end
    end

    return table.concat(result)
end

-- Base64 编码
function Encoding.encode_base64(text)
    local Crypto = require("src.xiyuan.xiyuan_crypto")
    return Crypto.Base64.encode(text)
end

-- 转换为 7bit (ASCII)
function Encoding.to_7bit(text)
    local result = {}

    for i = 1, #text do
        local byte = text:byte(i)

        if byte < 128 then
            table.insert(result, text:sub(i, i))
        else
            -- 将非 ASCII 字符替换为 ?
            table.insert(result, "?")
        end
    end

    return table.concat(result)
end

-- MIME Word 编码 (RFC 2047)
function Encoding.encode_mime_word(text, charset, encoding_type)
    charset = charset or "UTF-8"
    encoding_type = encoding_type or "B"  -- B for Base64, Q for Quoted-Printable

    if encoding_type == "B" then
        -- Base64 编码
        local Crypto = require("src.xiyuan.xiyuan_crypto")
        local encoded = Crypto.Base64.encode(text)
        return string.format("=?%s?B?%s?=", charset, encoded)
    else
        -- Quoted-Printable 编码
        local encoded = Encoding.encode_quoted_printable(text)
        return string.format("=?%s?Q?%s?=", charset, encoded)
    end
end

-- MIME Word 解码
function Encoding.decode_mime_word(encoded_word)
    if not encoded_word then
        return nil
    end

    -- 匹配 =?charset?encoding?encoded_text?=
    local charset, encoding, encoded_text = encoded_word:match("^%s*=%?([^?]+)%?([^?])%?([^?]+)%?=%s*$")

    if not charset or not encoding or not encoded_text then
        return encoded_word
    end

    charset = charset:upper()
    encoding = encoding:upper()

    if encoding == "B" then
        -- Base64
        local Crypto = require("src.xiyuan.xiyuan_crypto")
        local ok, decoded = pcall(Crypto.Base64.decode, encoded_text)
        if ok then
            return decoded
        end
    elseif encoding == "Q" then
        -- Quoted-Printable
        local ok, decoded = pcall(Encoding.decode_quoted_printable, encoded_text)
        if ok then
            return decoded
        end
    end

    return encoded_word
end

-- 解码 header 中的多个 MIME words
function Encoding.decode_header(header)
    if not header then
        return nil, {}
    end

    local decoded_parts = {}
    local raw_parts = {}
    local current = ""

    local i = 1
    local len = #header

    while i <= len do
        local remaining = header:sub(i)

        -- 检查是否是 MIME word
        if remaining:match("^=%?") then
            -- 保存之前的纯文本
            if #current > 0 then
                table.insert(decoded_parts, current)
                table.insert(raw_parts, current)
                current = ""
            end

            -- 提取完整的 MIME word
            local mime_end = remaining:find("%?=", 3, true)
            if mime_end then
                local mime_word = remaining:sub(1, mime_end + 1)
                local decoded = Encoding.decode_mime_word(mime_word)
                table.insert(decoded_parts, decoded)
                table.insert(raw_parts, mime_word)
                i = i + mime_end + 1
            else
                current = current .. remaining:sub(1, 5)
                break
            end
        else
            -- 提取到下一个 MIME word 之前的内容
            local next_mime = remaining:find("=%?", 2, true)
            if next_mime then
                current = current .. remaining:sub(1, next_mime - 1)
                i = i + next_mime - 1
            else
                current = current .. remaining
                break
            end
        end
    end

    -- 保存剩余内容
    if #current > 0 then
        table.insert(decoded_parts, current)
        table.insert(raw_parts, current)
    end

    return table.concat(decoded_parts), raw_parts
end

-- Subject 编码
function Encoding.encode_subject(subject, charset)
    charset = charset or "UTF-8"

    -- 如果都是 ASCII 字符，不需要编码
    local is_ascii = true
    for i = 1, #subject do
        if subject:byte(i) > 127 then
            is_ascii = false
            break
        end
    end

    if is_ascii then
        return subject
    end

    return Encoding.encode_mime_word(subject, charset, "B")
end

-- 从 Content-Transfer-Encoding header 获取编码类型
function Encoding.get_encoding_type(header)
    if not header then
        return ENCODING.SEVEN_BIT
    end

    header = header:lower():gsub("%s+", "")

    for enc_type in pairs(ENCODING) do
        if header:find(enc_type:gsub("-", ""), 1, true) then
            return ENCODING[enc_type]
        end
    end

    return ENCODING.SEVEN_BIT
end

Encoding.TYPE = ENCODING

return Encoding
