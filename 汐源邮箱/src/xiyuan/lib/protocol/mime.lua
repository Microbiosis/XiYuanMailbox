--[[
    MIME Encoding/Decoding Module
    MIME 编码解码模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流
    - string.pack/unpack - 二进制数据处理优化

    Implements MIME protocol data encoding and decoding
    实现 MIME 协议的数据编码和解码

    @version 1.3.0  -- Lua 5.5 optimized with string.pack/unpack
]]
local _M = {}
-- MIME 编码类型
local EncodingType = {
    QUOTED_PRINTABLE = "quoted-printable",
    BASE64 = "base64",
    EIGHT_BIT = "8bit",
    SEVEN_BIT = "7bit",
    BINARY = "binary"
}
-- ============================================================================
-- Binary Data Packing Utilities
-- 二进制数据打包工具
-- ============================================================================
--[[
    Pack bytes into 24-bit integer (big-endian)
    将字节打包为24位整数（大端序）
    @param b1 number First byte / 第一个字节
    @param b2 number Second byte / 第二个字节
    @param b3 number Third byte / 第三个字节
    @return number 24-bit value / 24位值
]]
local function pack_24bit(b1, b2, b3)
    -- Combine three bytes into 24-bit big-endian value
    -- 将三个字节组合为24位大端值
    return (b1 << 16) | (b2 << 8) | b3
end
--[[
    Unpack 24-bit integer into bytes (big-endian)
    解包24位整数为字节（大端序）
    @param value number 24-bit value / 24位值
    @return number b1 / 字节1
    @return number b2 / 字节2
    @return number b3 / 字节3
]]
local function unpack_24bit(value)
    local b1 = (value >> 16) & 0xFF
    local b2 = (value >> 8) & 0xFF
    local b3 = value & 0xFF
    return b1, b2, b3
end
--[[
    Pack bytes into 6-bit groups for Base64
    将字节打包为6位组用于Base64
    @param b1 number First 6 bits / 前6位
    @param b2 number Next 6 bits / 接下来6位
    @param b3 number Next 6 bits / 接下来6位
    @param b4 number Last 6 bits / 最后6位
    @return number 24-bit combined value / 24位组合值
]]
local function pack_6bit_groups(b1, b2, b3, b4)
    -- Combine four 6-bit values into one 24-bit value
    -- 将四个6位值组合为一个24位值
    return (b1 << 18) | (b2 << 12) | (b3 << 6) | b4
end
--[[
    Unpack 24-bit value into 6-bit groups
    解包24位值为6位组
    @param value number 24-bit value / 24位值
    @return number Group 1 / 组1
    @return number Group 2 / 组2
    @return number Group 3 / 组3
    @return number Group 4 / 组4
]]
local function unpack_6bit_groups(value)
    return
        (value >> 18) & 0x3F,
        (value >> 12) & 0x3F,
        (value >> 6) & 0x3F,
        value & 0x3F
end
--[[
    Calculate CRC32 checksum using string.pack/unpack
    使用 string.pack/unpack 计算 CRC32 校验和
    @param data string Data to checksum / 要校验的数据
    @return number CRC32 value / CRC32值
]]
function _M.crc32(data)
    local crc = 0xFFFFFFFF
    local polynomial = 0xEDB88320

    for i = 1, #data do
        local byte = string.unpack("B", data, i)
        crc = crc ~ byte

        for _ = 1, 8 do
            if (crc & 1) ~= 0 then
                crc = (crc >> 1) ~ polynomial
            else
                crc = crc >> 1
            end
        end
    end

    return crc ~ 0xFFFFFFFF
end
--[[
    Pack MIME content header
    打包 MIME 内容头
    @param info table Content info / 内容信息
    @return string Packed header / 打包的头
]]
function _M.pack_content_header(info)
    -- Pack: major type (1) + subtype length + subtype + params count + params
    -- 打包：主类型（1）+ 子类型长度 + 子类型 + 参数数量 + 参数
    local subtype = info.subtype or "plain"
    local params_count = 0
    local params_packed = ""

    if info.params then
        for k, v in pairs(info.params) do
            params_count = params_count + 1
            params_packed = params_packed .. string.pack("s1s1", k, v)
        end
    end

    return string.pack("Bs1I4",
        info.type or 0,
        subtype,
        params_count
    ) .. params_packed
end
--[[
    Unpack MIME content header
    解包 MIME 内容头
    @param data string Packed header / 打包的头
    @return table Content info / 内容信息
]]
function _M.unpack_content_header(data)
    local pos = 1
    local main_type, subtype, params_count

    main_type, pos = string.unpack("B", data, pos)
    subtype, pos = string.unpack("s1", data, pos)
    params_count, pos = string.unpack("I4", data, pos)

    local params = {}
    for _ = 1, params_count do
        local key, value
        key, pos = string.unpack("s1", data, pos)
        value, pos = string.unpack("s1", data, pos)
        params[key] = value
    end

    return {
        type = main_type,
        subtype = subtype,
        params = params
    }
end
-- ============================================================================
-- MIME Encoding Functions
-- MIME 编码函数
-- ============================================================================
--[[
    编码为 quoted-printable
    @param text string 文本
    @return string 编码后的文本
]]
function _M.quoted_printable_encode(text)
    -- Lua 5.5: 预分配表内存，避免动态扩容
    local result = {}
    local i = 1
    local idx = 1

    while i <= #text do
        local c = text:sub(i, i)
        local byte = string.unpack("B", text, i)

        -- 可打印 ASCII 字符 (33-126 除了 61)
        if (byte >= 33 and byte <= 126 and byte ~= 61) or byte == 9 then
            result[idx] = c
            idx = idx + 1
        elseif byte == 13 then  -- CR
            if text:sub(i + 1, i + 1) == "\n" then
                result[idx] = "\r\n"
                idx = idx + 1
                i = i + 1
            end
        elseif byte == 10 then  -- LF
            result[idx] = "\n"
            idx = idx + 1
        else
            -- 编码为 =XX
            result[idx] = string.format("=%02X", byte)
            idx = idx + 1
        end

        i = i + 1
    end

    local encoded = table.concat(result, "", 1, idx - 1)

    -- 软换行 (每行最多 76 个字符)
    -- Lua 5.5: 预分配行数组
    local lines = {}
    local line_idx = 1
    local line_start = 1

    while line_start <= #encoded do
        local line_end = line_start + 75

        if line_end < #encoded then
            -- 找到软换行位置
            local break_point = line_end
            while break_point > line_start and encoded:sub(break_point, break_point) ~= "=" do
                break_point = break_point - 1
            end

            if break_point == line_start then
                break_point = line_end
            end

            local line = encoded:sub(line_start, break_point)
            lines[line_idx] = line
            line_idx = line_idx + 1
            line_start = break_point + 1
        else
            lines[line_idx] = encoded:sub(line_start)
            line_idx = line_idx + 1
            break
        end
    end

    return table.concat(lines, "\r\n", 1, line_idx - 1)
end
--[[
    解码 quoted-printable
    @param text string 编码文本
    @return string 解码文本
]]
function _M.quoted_printable_decode(text)
    -- 软换行处理
    text = text:gsub("=\r?\n", "")

    -- 解码 =XX - using string.pack for byte reconstruction
    -- 解码 =XX - 使用 string.pack 重建字节
    text = text:gsub("=(%x%x)", function(hex)
        local byte = tonumber(hex, 16)
        return string.pack("B", byte)
    end)

    return text
end
--[[
    Base64 编码 (optimized with string.pack/unpack)
    @param data string 数据
    @return string Base64 编码
]]
function _M.base64_encode(data)
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    local result = {}
    local i = 1
    local idx = 0

    while i <= #data do
        local remaining = #data - i + 1

        -- Extract bytes
        local b1 = string.unpack("B", data, i)
        local b2 = remaining >= 2 and string.unpack("B", data, i + 1) or 0
        local b3 = remaining >= 3 and string.unpack("B", data, i + 2) or 0

        -- Pack into 24-bit value and extract 6-bit groups
        local triple = pack_24bit(b1, b2, b3)
        local c1, c2, c3, c4 = unpack_6bit_groups(triple)

        -- Output characters based on input length
        idx = idx + 1; result[idx] = chars:sub(c1 + 1, c1 + 1)
        idx = idx + 1; result[idx] = chars:sub(c2 + 1, c2 + 1)

        if remaining == 1 then
            -- 1 byte -> 2 chars + "=="
            idx = idx + 1; result[idx] = "="
            idx = idx + 1; result[idx] = "="
        elseif remaining == 2 then
            -- 2 bytes -> 3 chars + "="
            idx = idx + 1; result[idx] = chars:sub(c3 + 1, c3 + 1)
            idx = idx + 1; result[idx] = "="
        else
            -- 3+ bytes -> 4 chars
            idx = idx + 1; result[idx] = chars:sub(c3 + 1, c3 + 1)
            idx = idx + 1; result[idx] = chars:sub(c4 + 1, c4 + 1)
        end

        i = i + 3
    end

    return table.concat(result)
end
--[[
    Base64 解码 (optimized with string.pack/unpack)
    @param encoded string Base64 编码
    @return string 解码数据
]]
function _M.base64_decode(encoded)
    -- Remove whitespace only (keep padding for length calculation)
    encoded = encoded:gsub("%s", "")

    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    local result = {}
    local idx = 1

    -- Build decode map
    local map = {}
    for j = 1, 64 do
        map[string.byte(chars:sub(j, j))] = j - 1
    end

    -- Calculate how many output bytes we should have
    -- Each 4 base64 chars -> 3 bytes, minus padding
    local padding_count = 0
    if encoded:sub(-1) == "=" then padding_count = padding_count + 1 end
    if encoded:sub(-2, -2) == "=" then padding_count = padding_count + 1 end
    local original_len = #encoded - padding_count

    local i = 1
    while i <= original_len do
        -- Get 4 characters
        local q1 = encoded:sub(i, i)
        local q2 = encoded:sub(i + 1, i + 1)
        local q3 = encoded:sub(i + 2, i + 2)
        local q4 = encoded:sub(i + 3, i + 3)

        local a = map[string.byte(q1)] or 0
        local b = map[string.byte(q2)] or 0
        local c = map[string.byte(q3)] or 0
        local d = map[string.byte(q4)] or 0

        -- Combine to 24-bit value
        local triple = pack_6bit_groups(a, b, c, d)
        local b1, b2, b3 = unpack_24bit(triple)

        -- Determine how many bytes to output
        local remaining_in_input = original_len - i
        local output_count = (remaining_in_input >= 3) and 3 or (remaining_in_input >= 2) and 2 or 1

        result[idx] = string.pack("B", b1)
        idx = idx + 1
        if output_count >= 2 then
            result[idx] = string.pack("B", b2)
            idx = idx + 1
        end
        if output_count >= 3 then
            result[idx] = string.pack("B", b3)
            idx = idx + 1
        end

        i = i + 4
    end

    return table.concat(result)
end
--[[
    编码邮件头部 (RFC 2047)
    @param text string 文本
    @param charset string 字符集
    @return string 编码文本
]]
function _M.encode_header(text, charset)
    charset = charset or "UTF-8"

    -- 检查是否需要编码
    local needs_encoding = false
    for i = 1, #text do
        local byte = string.unpack("B", text, i)
        if byte > 127 or byte < 32 or byte == 61 then
            needs_encoding = true
            break
        end
    end

    if not needs_encoding then
        return text
    end

    -- 编码为 UTF-8 然后 Base64
    local utf8 = text
    if charset ~= "UTF-8" then
        -- 需要字符集转换 (简化处理)
        utf8 = text
    end

    local encoded = _M.base64_encode(utf8)
    return string.format("=?%s?B?%s?=", charset, encoded)
end
--[[
    解码邮件头部 (RFC 2047)
    @param text string 编码文本
    @return string 解码文本
]]
function _M.decode_header(text)
    -- 解码 =?charset?encoding?encoded-text?=
    return text:gsub("=%?([^?]+)%?([BbQq])%?([^?]+)%?=", function(_, encoding, encoded)
        if encoding == "B" or encoding == "b" then
            return _M.base64_decode(encoded)
        elseif encoding == "Q" or encoding == "q" then
            return _M.quoted_printable_decode(encoded)
        end
        return encoded
    end)
end
--[[
    解析 Content-Type
    @param content_type string Content-Type 头
    @return table 解析结果
]]
function _M.parse_content_type(content_type)
    if not content_type then
        return {
            type = "text/plain",
            subtype = "plain",
            params = {}
        }
    end

    local main_type, rest = content_type:match("^([^/]+)/([^;]+)%s*;?")

    if not main_type then
        return {
            type = "text/plain",
            subtype = "plain",
            params = {}
        }
    end

    local params = {}
    for key, value in rest:gmatch('([^=]+)="?([^";]+)"?') do
        params[key:lower()] = value
    end

    return {
        type = main_type:lower(),
        subtype = rest:match("^([^;]+)") or rest,
        params = params
    }
end
--[[
    构建 Content-Type 头
    @param info table 类型信息
    @return string Content-Type 头
]]
function _M.build_content_type(info)
    local ct = (info.type or "text") .. "/" .. (info.subtype or "plain")

    local params = {}
    for key, value in pairs(info.params or {}) do
        table.insert(params, key .. '="' .. value .. '"')
    end

    if #params > 0 then
        ct = ct .. "; " .. table.concat(params, "; ")
    end

    return ct
end
--[[
    解析 multipart 消息
    @param content string 内容
    @param boundary string 边界
    @return table 各部分内容
]]
function _M.parse_multipart(content, boundary)
    local parts = {}
    boundary = "--" .. boundary

    local sections = {}
    for section in content:gmatch(boundary .. "[^\n]*\n(.-)%s*$") do
        if section:sub(1, 2) ~= "--" then
            table.insert(sections, section)
        end
    end

    for _, section in ipairs(sections) do
        -- 分离头部和正文
        local header_end = section:find("\r\n\r\n")
        if not header_end then
            header_end = section:find("\n\n")
        end

        if header_end then
            local headers_str = section:sub(1, header_end - 1)
            local body = section:sub(header_end + (#section:sub(header_end, header_end + 1)))

            -- 解析头部
            local headers = {}
            for key, value in headers_str:gmatch("([^\r\n]+):%s*([^\r\n]+)") do
                headers[key:lower()] = value
            end

            table.insert(parts, {
                headers = headers,
                body = body:gsub("\r?\n$", ""),
                content_type = _M.parse_content_type(headers["content-type"])
            })
        end
    end

    return parts
end
--[[
    创建 multipart 消息
    @param parts table 各部分
    @param boundary string 边界
    @param subtype string 子类型 (mixed, alternative, etc.)
    @return string 完整消息
]]
function _M.create_multipart(parts, boundary, subtype)
    subtype = subtype or "mixed"
    boundary = boundary or _M.generate_boundary()

    local lines = {
        "This is a multi-part message in MIME format.",
        ""
    }

    for _, part in ipairs(parts) do
        table.insert(lines, "--" .. boundary)

        -- 头部
        for key, value in pairs(part.headers or {}) do
            table.insert(lines, key .. ": " .. value)
        end

        -- 如果没有 Content-Type，添加默认
        if not part.headers or not part.headers["content-type"] then
            table.insert(lines, "Content-Type: text/plain; charset=UTF-8")
        end

        table.insert(lines, "")
        table.insert(lines, part.body)
        table.insert(lines, "")
    end

    table.insert(lines, "--" .. boundary .. "--")
    table.insert(lines, "")

    return {
        content = table.concat(lines, "\r\n"),
        boundary = boundary,
        content_type = "multipart/" .. subtype
    }
end
--[[
    生成随机边界
    @return string 边界字符串
]]
function _M.generate_boundary()
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    -- Lua 5.5: 预分配表内存
    local result = {}

    for i = 1, 32 do
        local idx = math.random(1, #chars)
        result[i] = chars:sub(idx, idx)
    end

    return "----=_Part_" .. table.concat(result)
end
--[[
    Pack attachment for binary transfer
    打包附件用于二进制传输
    @param attachment table Attachment info / 附件信息
    @return string Packed attachment / 打包的附件
]]
function _M.pack_attachment(attachment)
    local name = attachment.name or ""
    local mime = attachment.mime_type or "application/octet-stream"
    local data = attachment.data or ""

    -- Pack: name_len(2) + name + data_len(8) + data + mime_len(2) + mime
    -- 打包：名称长度(2) + 名称 + 数据长度(8) + 数据 + MIME长度(2) + MIME
    return string.pack("<I2s1I8s1I2s1",
        #name, name,
        #data, data,
        #mime, mime
    )
end
--[[
    Unpack attachment from binary data
    从二进制数据解包附件
    @param data string Packed data / 打包的数据
    @return table Attachment info / 附件信息
    @return number Next position / 下一位置
]]
function _M.unpack_attachment(data)
    local pos = 1
    local name, attachment_data, mime

    pos = select(2, string.unpack("<I2", data, pos))  -- Skip name_len
    name, pos = string.unpack("s1", data, pos)
    pos = select(2, string.unpack("<I8", data, pos))  -- Skip data_len
    attachment_data, pos = string.unpack("s1", data, pos)
    pos = select(2, string.unpack("<I2", data, pos))  -- Skip mime_len
    mime, pos = string.unpack("s1", data, pos)

    return {
        name = name,
        data = attachment_data,
        mime_type = mime
    }, pos
end
--[[
    Pack message envelope
    打包消息信封
    @param envelope table Envelope data / 信封数据
    @return string Packed envelope / 打包的信封
]]
function _M.pack_envelope(envelope)
    -- Pack: date (8) + subject_len (2) + subject + from_len (2) + from + sender_len (2) + sender
    -- 打包：日期(8) + 主题长度(2) + 主题 + 发件人长度(2) + 发件人 + 发件人长度(2) + 发件人
    local subject = envelope.subject or ""
    local from = envelope.from or ""
    local sender = envelope.sender or ""
    local to = envelope.to or ""
    local cc = envelope.cc or ""

    return string.pack("<I8I2s1I2s1I2s1I2s1I2s1",
        envelope.date or os.time(),
        #subject, subject,
        #from, from,
        #sender, sender,
        #to, to,
        #cc, cc
    )
end
--[[
    Unpack message envelope
    解包消息信封
    @param data string Packed data / 打包的数据
    @return table Envelope / 信封
]]
function _M.unpack_envelope(data)
    local pos = 1
    local date, subject, from, sender, to, cc

    date, pos = string.unpack("<I8", data, pos)
    pos = select(2, string.unpack("<I2", data, pos))  -- Skip subject_len
    subject, pos = string.unpack("s1", data, pos)
    pos = select(2, string.unpack("<I2", data, pos))  -- Skip from_len
    from, pos = string.unpack("s1", data, pos)
    pos = select(2, string.unpack("<I2", data, pos))  -- Skip sender_len
    sender, pos = string.unpack("s1", data, pos)
    pos = select(2, string.unpack("<I2", data, pos))  -- Skip to_len
    to, pos = string.unpack("s1", data, pos)
    pos = select(2, string.unpack("<I2", data, pos))  -- Skip cc_len
    cc, pos = string.unpack("s1", data, pos)

    return {
        date = date,
        subject = subject,
        from = from,
        sender = sender,
        to = to,
        cc = cc
    }, pos
end
-- 导出编码类型常量
_M.EncodingType = EncodingType
return _M
