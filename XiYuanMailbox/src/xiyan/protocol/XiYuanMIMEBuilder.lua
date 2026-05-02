--[[
    XiYuanMIMEBuilder.lua - MIME 邮件构建器
    -- @module XiYuanMIMEBuilder
    -- @release v3.3.0

    汐源邮箱 - 潮汐之源，连接无限

    提供 MIME 邮件构建功能
]]

local XiYuanMIMEBuilder = {}
XiYuanMIMEBuilder.__index = XiYuanMIMEBuilder

-- MIME 常量
local CONTENT_TYPE = {
    TEXT_PLAIN = "text/plain",
    TEXT_HTML = "text/html",
    APPLICATION_OCTET_STREAM = "application/octet-stream",
    MULTIPART_MIXED = "multipart/mixed",
    MULTIPART_ALTERNATIVE = "multipart/alternative",
}

local TRANSFER_ENCODING = {
    SEVEN_BIT = "7bit",
    EIGHT_BIT = "8bit",
    QUOTED_PRINTABLE = "quoted-printable",
    BASE64 = "base64",
}

--- 创建构建器 @en Create new instance
-- @function new @en Create new instance
-- @tparam table mime MIME 实例或编码函数 @en Create new instance
-- @treturn XiYuanMIMEBuilder 构建器 @en Create new instance
function XiYuanMIMEBuilder.new(mime)
    local self = setmetatable({}, XiYuanMIMEBuilder)
    self._mime = mime
    self._headers = {}
    self._parts = {}
    self._boundary = nil
    self._is_multipart = false
    return self
end

--- 设置头部
-- @function set_header
-- @tparam string key 键
-- @tparam string value 值
-- @treturn XiYuanMIMEBuilder self
function XiYuanMIMEBuilder:set_header(key, value)
    self._headers[key:lower()] = {
        key = key,
        value = value,
    }
    return self
end

--- 添加部分
-- @function add_part
-- @tparam table part 部分信息
-- @treturn XiYuanMIMEBuilder self
function XiYuanMIMEBuilder:add_part(part)
    table.insert(self._parts, part)
    if #self._parts > 1 then
        self._is_multipart = true
        self._boundary = self._boundary or self:_generate_boundary()
    end
    return self
end

--- 添加附件
-- @function add_attachment
-- @tparam table attachment 附件信息
-- @treturn XiYuanMIMEBuilder self
function XiYuanMIMEBuilder:add_attachment(attachment)
    table.insert(self._parts, {
        type = CONTENT_TYPE.APPLICATION_OCTET_STREAM,
        content = attachment.content or attachment.data,
        filename = attachment.filename or attachment.name,
        content_id = self:_generate_content_id(),
    })
    self._is_multipart = true
    self._boundary = self._boundary or self:_generate_boundary()
    return self
end

--- 构建邮件 @en Build MIME
-- @function build
-- @treturn string 原始邮件
function XiYuanMIMEBuilder:build()
    local lines = {}

    -- 构建头部
    for key, header in pairs(self._headers) do
        table.insert(lines, header.key .. ": " .. header.value)
    end

    -- 添加 Content-Type
    if self._is_multipart then
        table.insert(lines, "Content-Type: multipart/mixed; boundary=\"" .. self._boundary .. "\"")
    end

    table.insert(lines, "")
    table.insert(lines, "")

    -- 构建正文
    if self._is_multipart then
        for _, part in ipairs(self._parts) do
            table.insert(lines, "--" .. self._boundary)

            if part.content_type then
                local ct_line = "Content-Type: " .. part.type
                if part.charset then
                    ct_line = ct_line .. "; charset=" .. part.charset
                end
                table.insert(lines, ct_line)
            end

            if part.filename then
                table.insert(lines, "Content-Disposition: attachment; filename=\"" .. part.filename .. "\"")
            end

            if part.content_id then
                table.insert(lines, "Content-ID: <" .. part.content_id .. ">")
            end

            table.insert(lines, "Content-Transfer-Encoding: base64")
            table.insert(lines, "")
            table.insert(lines, self:_base64_encode(part.content or ""))
            table.insert(lines, "")
        end

        table.insert(lines, "--" .. self._boundary .. "--")
    else
        if #self._parts == 1 then
            local part = self._parts[1]
            local encoding = self:_detect_encoding(part.content or "")

            if part.charset then
                table.insert(lines, "Content-Type: " .. part.type .. "; charset=" .. part.charset)
            else
                table.insert(lines, "Content-Type: " .. part.type)
            end

            table.insert(lines, "Content-Transfer-Encoding: " .. encoding)
            table.insert(lines, "")
            table.insert(lines, self:_encode_content(part.content or "", encoding))
        end
    end

    return table.concat(lines, "\r\n")
end

--- 检测编码
-- @function _detect_encoding
-- @tparam string content 内容
-- @treturn string 编码类型
-- @local
function XiYuanMIMEBuilder:_detect_encoding(content)
    for i = 1, #content do
        local byte = string.byte(content, i)
        if byte > 127 or byte < 32 then
            return TRANSFER_ENCODING.BASE64
        end
    end
    return TRANSFER_ENCODING.SEVEN_BIT
end

--- 编码内容
-- @function _encode_content
-- @tparam string content 内容
-- @tparam string encoding 编码类型
-- @treturn string 编码后的内容
-- @local
function XiYuanMIMEBuilder:_encode_content(content, encoding)
    if encoding == TRANSFER_ENCODING.BASE64 then
        return self:_base64_encode(content)
    elseif encoding == TRANSFER_ENCODING.QUOTED_PRINTABLE then
        return self:_quoted_printable_encode(content)
    else
        return content
    end
end

--- Base64 编码
function XiYuanMIMEBuilder:_base64_encode(str, line_length)
    line_length = line_length or 76
    if not str or str == "" then
        return ""
    end

    local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}

    for i = 1, #str, 3 do
        local b1 = string.byte(str, i)
        local b2 = i + 1 <= #str and string.byte(str, i + 1) or 0
        local b3 = i + 2 <= #str and string.byte(str, i + 2) or 0

        table.insert(result, string.sub(B64_CHARS, (b1 >> 2) + 1, (b1 >> 2) + 1))
        table.insert(result, string.sub(B64_CHARS, ((b1 & 3) << 4) | (b2 >> 4) + 1, ((b1 & 3) << 4) | (b2 >> 4) + 1))
        table.insert(result, i + 1 <= #str and string.sub(B64_CHARS, ((b2 & 15) << 2) | (b3 >> 6) + 1, ((b2 & 15) << 2) | (b3 >> 6) + 1) or "=")
        table.insert(result, i + 2 <= #str and string.sub(B64_CHARS, (b3 & 63) + 1, (b3 & 63) + 1) or "=")
    end

    local encoded = table.concat(result)
    -- 添加换行
    if line_length > 0 then
        encoded = encoded:gsub(("."):rep(line_length), "%1\r\n")
    end
    return encoded
end

--- Quoted-Printable 编码
function XiYuanMIMEBuilder:_quoted_printable_encode(str, line_length)
    line_length = line_length or 76
    if not str or str == "" then
        return ""
    end

    local result = {}
    local line_pos = 0

    for i = 1, #str do
        local byte = string.byte(str, i)
        local char = string.sub(str, i, i)

        if byte == 61 then  -- =
            table.insert(result, "=3D")
            line_pos = line_pos + 3
        elseif byte < 33 or byte > 126 or byte == 9 then
            table.insert(result, string.format("=%02X", byte))
            line_pos = line_pos + 3
        else
            table.insert(result, char)
            line_pos = line_pos + 1
        end

        if line_pos >= line_length - 3 and i < #str then
            table.insert(result, "=\r\n")
            line_pos = 0
        end
    end

    return table.concat(result)
end

--- 生成边界
-- @function _generate_boundary
-- @treturn string 边界
-- @local
function XiYuanMIMEBuilder:_generate_boundary()
    math.randomseed(os.time())
    return string.format("----=_Part_%08x%08x", math.random(0, 0xFFFFFFFF), math.random(0, 0xFFFFFFFF))
end

--- 生成 Content-ID
-- @function _generate_content_id
-- @treturn string Content-ID
-- @local
function XiYuanMIMEBuilder:_generate_content_id()
    math.randomseed(os.time())
    return string.format("%08x%08x@xiyuan", math.random(0, 0xFFFFFFFF), math.random(0, 0xFFFFFFFF))
end

return XiYuanMIMEBuilder
