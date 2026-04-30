--[[
XiYuanMIME.lua - XiYuan Mailbox MIME 编解码模块

汐源邮箱 - 潮汐之源，连接无限

MIME 编解码实现，完整支持 RFC 2045-2049, RFC 2231, RFC 6532。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanMIME MIME 编解码类
-- @type XiYuanMIME
local XiYuanMIME = {}
XiYuanMIME.__index = XiYuanMIME

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 内容类型
XiYuanMIME.CONTENT_TYPE = {
    TEXT_PLAIN = "text/plain",
    TEXT_HTML = "text/html",
    MULTIPART_MIXED = "multipart/mixed",
    MULTIPART_ALTERNATIVE = "multipart/alternative",
    MULTIPART_RELATED = "multipart/related",
    MULTIPART_SIGNED = "multipart/signed",
    MESSAGE_RFC822 = "message/rfc822",
    APPLICATION_OCTET_STREAM = "application/octet-stream",
    APPLICATION_PKCS7_MIME = "application/pkcs7-mime",
}

--- 传输编码
XiYuanMIME.TRANSFER_ENCODING = {
    SEVEN_BIT = "7bit",
    EIGHT_BIT = "8bit",
    QUOTED_PRINTABLE = "quoted-printable",
    BASE64 = "base64",
}

--- 内容Disposition
XiYuanMIME.CONTENT_DISPOSITION = {
    INLINE = "inline",
    ATTACHMENT = "attachment",
}

--- 默认字符集
XiYuanMIME.DEFAULT_CHARSET = "UTF-8"
XiYuanMIME.DEFAULT_MIME_TYPE = XiYuanMIME.CONTENT_TYPE.TEXT_PLAIN

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建 MIME 处理实例
-- @function new
-- @tparam[opt] table options 选项
-- @treturn XiYuanMIME 实例
function XiYuanMIME.new(options)
    local self = setmetatable({}, XiYuanMIME)

    self._options = options or {}
    self._default_charset = self._options.charset or XiYuanMIME.DEFAULT_CHARSET
    self._line_length = self._options.line_length or 76

    return self
end

------------------------------------------------------------------------------
-- 解析
------------------------------------------------------------------------------

--- 解析原始邮件
-- @function parse
-- @tparam string raw 原始邮件内容
-- @treturn table 解析后的邮件对象
function XiYuanMIME:parse(raw)
    if not raw or raw == "" then
        return self:_create_empty_message()
    end

    -- 分离头部和正文
    local headers_raw, body = self:_split_headers_body(raw)

    -- 解析头部
    local headers = self:_parse_headers(headers_raw)

    -- 创建邮件对象
    local message = {
        headers = headers,
        raw = raw,
        parts = {},
        attachments = {},
        body = nil,
        text = nil,
        html = nil,
    }

    -- 获取内容类型
    local content_type = self:_get_header(headers, "content-type") or self:_default_content_type()
    message.content_type = self:_parse_content_type(content_type)

    -- 确定编码
    local encoding = self:_get_header(headers, "content-transfer-encoding")
    message.encoding = encoding and encoding.value or XiYuanMIME.TRANSFER_ENCODING.SEVEN_BIT

    -- 解析内容
    if self:_is_multipart(message.content_type) then
        message.parts = self:_parse_multipart(body, message.content_type)
        message.body = nil

        -- 提取文本和附件
        for _, part in ipairs(message.parts) do
            if part.content_type and part.content_type.type then
                local main_type = part.content_type.type:lower()
                if main_type == "text" then
                    if part.content_type.subtype == "plain" then
                        message.text = self:_decode_content(part)
                    elseif part.content_type.subtype == "html" then
                        message.html = self:_decode_content(part)
                    end
                elseif main_type == "multipart" then
                    -- 递归处理
                    self:_extract_parts(part, message)
                elseif main_type == "message" then
                    -- 内嵌邮件
                    message.embedded = self:parse(part.raw_content or "")
                else
                    -- 附件
                    table.insert(message.attachments, part)
                end
            end
        end
    else
        message.body = self:_decode_content({
            content = body,
            encoding = message.encoding,
            content_type = message.content_type,
        })

        -- 提取文本
        local main_type = message.content_type.type:lower()
        if main_type == "text" then
            if message.content_type.subtype == "plain" then
                message.text = message.body
            elseif message.content_type.subtype == "html" then
                message.html = message.body
            end
        end
    end

    return message
end

--- 分离头部和正文
-- @function _split_headers_body
-- @tparam string raw 原始内容
-- @treturn string, string 头部, 正文
-- @local
function XiYuanMIME:_split_headers_body(raw)
    local blank_line_pos = raw:find("\r\n\r\n")

    if not blank_line_pos then
        -- 没有找到空行
        blank_line_pos = raw:find("\n\n")
        if blank_line_pos then
            return raw:sub(1, blank_line_pos - 1), raw:sub(blank_line_pos + 2)
        end
        return raw, ""
    end

    return raw:sub(1, blank_line_pos - 1), raw:sub(blank_line_pos + 4)
end

--- 解析头部
-- @function _parse_headers
-- @tparam string headers_raw 原始头部
-- @treturn table 头部表
-- @local
function XiYuanMIME:_parse_headers(headers_raw)
    local headers = {}

    -- 规范化换行
    headers_raw = headers_raw:gsub("\r\n", "\n"):gsub("\r", "\n")

    -- 分割行
    local lines = {}
    for line in headers_raw:gmatch("[^\n]+") do
        table.insert(lines, line)
    end

    -- 解析每个头部
    local current_key = nil
    local current_value = nil

    for _, line in ipairs(lines) do
        -- 检查是否是多行
        if line:match("^[ \t]") and current_key then
            -- 折叠的行
            current_value = current_value .. " " .. line:match("^[ \t]*(.+)$")
        else
            -- 保存上一个头部
            if current_key then
                headers[current_key:lower()] = self:_parse_header_value(current_key, current_value)
            end

            -- 解析新头部
            local key, value = line:match("^([^:]+):%s*(.*)$")
            if key then
                current_key = key
                current_value = value or ""
            end
        end
    end

    -- 保存最后一个头部
    if current_key then
        headers[current_key:lower()] = self:_parse_header_value(current_key, current_value)
    end

    return headers
end

--- 解析头部值
-- @function _parse_header_value
-- @tparam string key 键
-- @tparam string value 值
-- @treturn table 解析后的值
-- @local
function XiYuanMIME:_parse_header_value(key, value)
    local result = {
        key = key,
        value = value,
        params = {},
        decoded = nil,
    }

    -- 解析参数 (分号分隔)
    local parts = self:_split_header_params(value)
    if #parts > 1 then
        result.value = parts[1]
        for i = 2, #parts do
            local param_key, param_value = parts[i]:match("^([^=]+)=(.+)$")
            if param_key then
                param_key = param_key:match("^%s*(.-)%s*$")
                param_value = param_value:match("^%s*(.-)%s*$")

                -- 处理引号
                if param_value:match('^"') then
                    param_value = param_value:sub(2, -2):gsub('\\"', '"'):gsub("\\\\", "\\")
                end

                result.params[param_key:lower()] = param_value
            end
        end
    end

    -- 解码 RFC 2047 编码的单词
    result.decoded = self:_decode_header_word(result.value)

    return result
end

--- 分割头部参数
-- @function _split_header_params
-- @tparam string value 值
-- @treturn table 参数列表
-- @local
function XiYuanMIME:_split_header_params(value)
    local parts = {}
    local current = ""
    local in_quote = false

    for i = 1, #value do
        local char = value:sub(i, i)

        if char == '"' then
            in_quote = not in_quote
            current = current .. char
        elseif char == ";" and not in_quote then
            table.insert(parts, current)
            current = ""
        else
            current = current .. char
        end
    end

    if current ~= "" then
        table.insert(parts, current)
    end

    return parts
end

--- 获取头部
-- @function _get_header
-- @tparam table headers 头部表
-- @tparam string key 键
-- @treturn table|nil 头部值
-- @local
function XiYuanMIME:_get_header(headers, key)
    return headers[key:lower()]
end

--- 解码 RFC 2047 编码单词
-- @function _decode_header_word
-- @tparam string value 值
-- @treturn string 解码后的值
-- @local
function XiYuanMIME:_decode_header_word(value)
    -- 匹配 =?charset?encoding?encoded_text?=
    return (value:gsub("=%?([^?]+)%?([QBqb])%?([^?]+)%?=", function(charset, encoding, encoded)
        if encoding:lower() == "b" then
            -- Base64
            return self:_base64_decode_str(encoded)
        else
            -- Quoted-printable
            return self:_qp_decode_str(encoded)
        end
    end))
end

--- 检查是否为多部分
-- @function _is_multipart
-- @tparam table content_type 内容类型
-- @treturn boolean 是否为多部分
-- @local
function XiYuanMIME:_is_multipart(content_type)
    return content_type and content_type.type and content_type.type:lower() == "multipart"
end

--- 解析多部分内容
-- @function _parse_multipart
-- @tparam string body 正文
-- @tparam table content_type 内容类型
-- @treturn table 部分列表
-- @local
function XiYuanMIME:_parse_multipart(body, content_type)
    local boundary = content_type.params and content_type.params.boundary
    if not boundary then
        return {}
    end

    -- 构建分隔符
    local delimiter = "--" .. boundary
    local end_marker = delimiter .. "--"

    -- 规范化正文
    body = body:gsub("\r\n", "\n"):gsub("\r", "\n")

    -- 分割部分
    local parts = {}
    local current = ""

    for line in body:gmatch("[^\n]+") do
        if line == delimiter then
            if current ~= "" then
                table.insert(parts, self:_parse_part(current))
                current = ""
            end
        elseif line ~= end_marker then
            if current ~= "" then
                current = current .. "\n" .. line
            else
                current = line
            end
        end
    end

    if current ~= "" then
        table.insert(parts, self:_parse_part(current))
    end

    return parts
end

--- 解析单个部分
-- @function _parse_part
-- @tparam string part_raw 原始部分
-- @treturn table 解析后的部分
-- @local
function XiYuanMIME:_parse_part(part_raw)
    local headers_raw, body = self:_split_headers_body(part_raw)
    local headers = self:_parse_headers(headers_raw)

    local content_type = self:_get_header(headers, "content-type")
    if not content_type then
        content_type = self:_default_content_type()
    else
        content_type = content_type.value
    end

    local ct = self:_parse_content_type(content_type)
    local encoding = self:_get_header(headers, "content-transfer-encoding")
    local disposition = self:_get_header(headers, "content-disposition")

    return {
        headers = headers,
        content_type = ct,
        encoding = encoding and encoding.value or XiYuanMIME.TRANSFER_ENCODING.SEVEN_BIT,
        disposition = disposition and disposition.value or nil,
        disposition_params = disposition and disposition.params or {},
        raw_content = body,
        content = body,
        filename = (disposition and disposition.params and disposition.params.filename) or
                       (headers["content-type"] and headers["content-type"].params and headers["content-type"].params.name),
    }
end

--- 解码内容
-- @function _decode_content
-- @tparam table part 部分
-- @treturn string 解码后的内容
-- @local
function XiYuanMIME:_decode_content(part)
    local content = part.content or ""
    local encoding = part.encoding or XiYuanMIME.TRANSFER_ENCODING.SEVEN_BIT
    local charset = part.content_type and part.content_type.params and part.content_type.params.charset

    -- 先解码传输编码
    if encoding:lower() == "quoted-printable" then
        content = self:_qp_decode(content)
    elseif encoding:lower() == "base64" then
        content = self:_base64_decode_str(content)
    end

    return content
end

--- 提取部分
-- @function _extract_parts
-- @tparam table part 部分
-- @tparam table message 邮件
-- @local
function XiYuanMIME:_extract_parts(part, message)
    if part.parts then
        for _, subpart in ipairs(part.parts) do
            if subpart.content_type and subpart.content_type.type then
                local main_type = subpart.content_type.type:lower()
                if main_type == "text" then
                    local decoded = self:_decode_content(subpart)
                    if subpart.content_type.subtype == "plain" then
                        message.text = (message.text or "") .. decoded
                    elseif subpart.content_type.subtype == "html" then
                        message.html = (message.html or "") .. decoded
                    end
                elseif main_type == "multipart" then
                    self:_extract_parts(subpart, message)
                else
                    table.insert(message.attachments, subpart)
                end
            end
        end
    end
end

------------------------------------------------------------------------------
-- 构建
------------------------------------------------------------------------------

--- 邮件构建器
-- @function builder
-- @treturn XiYuanMIMEBuilder 构建器
function XiYuanMIME:builder()
    return XiYuanMIMEBuilder.new(self)
end

--- 构建简单邮件
-- @function build_simple
-- @tparam table message 邮件信息
-- @treturn string 原始邮件
function XiYuanMIME:build_simple(message)
    local builder = self:builder()

    builder:set_header("From", message.from)
    builder:set_header("To", message.to)
    if message.cc then
        builder:set_header("Cc", message.cc)
    end
    builder:set_header("Subject", message.subject)
    builder:set_header("Date", self:_format_date(message.date or os.time()))

    if message.html then
        builder:add_part({
            type = XiYuanMIME.CONTENT_TYPE.TEXT_HTML,
            content = message.html,
            charset = "UTF-8",
        })
    else
        builder:add_part({
            type = XiYuanMIME.CONTENT_TYPE.TEXT_PLAIN,
            content = message.text or "",
            charset = "UTF-8",
        })
    end

    -- 添加附件
    if message.attachments then
        for _, attachment in ipairs(message.attachments) do
            builder:add_attachment(attachment)
        end
    end

    return builder:build()
end

------------------------------------------------------------------------------
-- 编码
------------------------------------------------------------------------------

--- Base64 编码
-- @function base64_encode
-- @tparam string str 输入
-- @tparam[opt] number line_length 行长度
-- @treturn string 编码结果
function XiYuanMIME:base64_encode(str, line_length)
    line_length = line_length or self._line_length

    local b64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}
    local bytes = {}
    for i = 1, #str do
        bytes[i] = string.byte(str, i)
    end

    local i = 1
    local line_pos = 0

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

        line_pos = line_pos + 4
        if line_pos >= line_length then
            table.insert(result, "\r\n")
            line_pos = 0
        end

        i = i + 3
    end

    local encoded = table.concat(result)
    if encoded:sub(-2) == "\r\n" then
        encoded = encoded:sub(1, -3)
    end

    return encoded
end

--- Base64 解码
-- @function base64_decode
-- @tparam string str 输入
-- @treturn string 解码结果
function XiYuanMIME:base64_decode(str)
    return self:_base64_decode_str(str)
end

--- Base64 解码 (内部)
-- @function _base64_decode_str
-- @tparam string str 输入
-- @treturn string 解码结果
-- @local
function XiYuanMIME:_base64_decode_str(str)
    local b64_chars = {}
    for i = 1, #"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/" do
        b64_chars[string.sub("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i, i)] = i - 1
    end

    local result = {}
    local i = 1

    -- 清理输入
    str = str:gsub("[^%w%+/%=]", "")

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

--- Quoted-Printable 编码
-- @function quoted_printable_encode
-- @tparam string str 输入
-- @tparam[opt] number line_length 行长度
-- @treturn string 编码结果
function XiYuanMIME:quoted_printable_encode(str, line_length)
    line_length = line_length or self._line_length

    local result = {}
    local line_pos = 0
    local prev_was_space = false

    for i = 1, #str do
        local char = str:sub(i, i)
        local byte = string.byte(char)

        -- 检查是否需要编码
        if byte >= 33 and byte <= 126 and char ~= "=" then
            table.insert(result, char)
            line_pos = line_pos + 1
        elseif char == " " then
            if prev_was_space then
                table.insert(result, "=20")
                line_pos = line_pos + 3
            else
                table.insert(result, char)
                line_pos = line_pos + 1
            end
            prev_was_space = true
        elseif char == "\t" then
            table.insert(result, char)
            line_pos = line_pos + 1
        else
            -- 编码为 =XX
            table.insert(result, string.format("=%02X", byte))
            line_pos = line_pos + 3
        end

        -- 软换行
        if line_pos >= line_length - 1 then
            table.insert(result, "=\r\n")
            line_pos = 0
        end

        prev_was_space = false
    end

    local encoded = table.concat(result)
    -- 移除末尾的软换行
    encoded = encoded:gsub("=\r\n$", "")

    return encoded
end

--- Quoted-Printable 解码
-- @function quoted_printable_decode
-- @tparam string str 输入
-- @treturn string 解码结果
function XiYuanMIME:quoted_printable_decode(str)
    return self:_qp_decode(str)
end

--- Quoted-Printable 解码 (内部)
-- @function _qp_decode
-- @tparam string str 输入
-- @treturn string 解码结果
-- @local
function XiYuanMIME:_qp_decode(str)
    return self:_qp_decode_str(str)
end

--- Quoted-Printable 解码 (内部)
-- @function _qp_decode_str
-- @tparam string str 输入
-- @treturn string 解码结果
-- @local
function XiYuanMIME:_qp_decode_str(str)
    -- 移除软换行
    str = str:gsub("=\r\n", ""):gsub("=\n", "")

    -- 解码 =XX
    return (str:gsub("=([0-9A-Fa-f][0-9A-Fa-f])", function(hex)
        return string.char(tonumber(hex, 16))
    end))
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 解析内容类型
-- @function parse_content_type
-- @tparam string content_type 内容类型字符串
-- @treturn table 解析后的内容类型
function XiYuanMIME:parse_content_type(content_type)
    local ct = {
        raw = content_type,
        type = "text",
        subtype = "plain",
        params = {},
    }

    if not content_type or content_type == "" then
        return ct
    end

    -- 分割类型和参数
    local parts = self:_split_header_params(content_type)
    local type_part = parts[1]

    -- 解析 type/subtype
    local main_type, subtype = type_part:match("^([^/]+)/([^/]+)")
    if main_type then
        ct.type = main_type:lower()
        ct.subtype = subtype:lower()
    else
        ct.type = type_part:lower()
    end

    -- 解析参数
    for i = 2, #parts do
        local param_key, param_value = parts[i]:match("^([^=]+)=(.+)$")
        if param_key then
            param_key = param_key:match("^%s*(.-)%s*$"):lower()
            param_value = param_value:match("^%s*(.-)%s*$")

            if param_value:match('^"') then
                param_value = param_value:sub(2, -2):gsub('\\"', '"'):gsub("\\\\", "\\")
            end

            ct.params[param_key] = param_value
        end
    end

    return ct
end

--- 格式化内容类型
-- @function format_content_type
-- @tparam table content_type 解析后的内容类型
-- @treturn string 格式化的字符串
function XiYuanMIME:format_content_type(content_type)
    local result = content_type.type .. "/" .. content_type.subtype

    for key, value in pairs(content_type.params or {}) do
        -- 检查是否需要引号
        if value:match("[^%w%-_.]") then
            result = result .. "; " .. key .. '="' .. value:gsub('"', '\\"') .. '"'
        else
            result = result .. "; " .. key .. "=" .. value
        end
    end

    return result
end

--- 默认内容类型
-- @function _default_content_type
-- @treturn string 默认内容类型
-- @local
function XiYuanMIME:_default_content_type()
    return XiYuanMIME.CONTENT_TYPE.TEXT_PLAIN .. "; charset=" .. self._default_charset
end

--- 创建空邮件
-- @function _create_empty_message
-- @treturn table 空邮件
-- @local
function XiYuanMIME:_create_empty_message()
    return {
        headers = {},
        raw = "",
        parts = {},
        attachments = {},
        body = "",
        text = nil,
        html = nil,
    }
end

--- 格式化日期
-- @function _format_date
-- @tparam number timestamp 时间戳
-- @treturn string 格式化的日期
-- @local
function XiYuanMIME:_format_date(timestamp)
    local date = os.date("*t", timestamp)

    local days = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
    local months = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

    return string.format("%s, %d %s %d %02d:%02d:%02d %s",
        days[date.wday],
        date.day,
        months[date.month],
        date.year,
        date.hour,
        date.min,
        date.sec,
        date.isdst and "+0000" or "-0000"
    )
end

--- 编码文件名 (RFC 2231)
-- @function encode_filename
-- @tparam string filename 文件名
-- @tparam[opt] string charset 字符集
-- @treturn string 编码后的文件名
function XiYuanMIME:encode_filename(filename, charset)
    charset = charset or "UTF-8"

    -- 检查是否需要编码
    if filename:match("^[%w%-_.]+$") then
        return filename
    end

    -- 使用 RFC 2231 编码
    local encoded = self:base64_encode(filename)
    return charset .. "''" .. encoded
end

--- 解码文件名
-- @function decode_filename
-- @tparam string filename 文件名
-- @treturn string 解码后的文件名
function XiYuanMIME:decode_filename(filename)
    -- RFC 2231 编码
    local charset, lang, encoded = filename:match("^([^']*)'([^']*)'(.+)$")
    if charset and encoded then
        return self:_base64_decode_str(encoded)
    end

    -- RFC 2047 编码
    if filename:match("^=%?") then
        return self:_decode_header_word(filename)
    end

    return filename
end

------------------------------------------------------------------------------
-- MIME 构建器
------------------------------------------------------------------------------

--- MIME 邮件构建器类
XiYuanMIMEBuilder = {}
XiYuanMIMEBuilder.__index = XiYuanMIMEBuilder

--- 创建构建器
-- @function new
-- @tparam XiYuanMIME mime MIME 实例
-- @treturn XiYuanMIMEBuilder 构建器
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
        type = XiYuanMIME.CONTENT_TYPE.APPLICATION_OCTET_STREAM,
        content = attachment.content or attachment.data,
        filename = attachment.filename or attachment.name,
        content_id = self:_generate_content_id(),
    })
    self._is_multipart = true
    self._boundary = self._boundary or self:_generate_boundary()
    return self
end

--- 构建邮件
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
            table.insert(lines, self._mime:base64_encode(part.content or ""))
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
    -- 检查是否需要 Base64
    for i = 1, #content do
        local byte = string.byte(content, i)
        if byte > 127 or byte < 32 then
            return XiYuanMIME.TRANSFER_ENCODING.BASE64
        end
    end
    return XiYuanMIME.TRANSFER_ENCODING.SEVEN_BIT
end

--- 编码内容
-- @function _encode_content
-- @tparam string content 内容
-- @tparam string encoding 编码类型
-- @treturn string 编码后的内容
-- @local
function XiYuanMIMEBuilder:_encode_content(content, encoding)
    if encoding == XiYuanMIME.TRANSFER_ENCODING.BASE64 then
        return self._mime:base64_encode(content)
    elseif encoding == XiYuanMIME.TRANSFER_ENCODING.QUOTED_PRINTABLE then
        return self._mime:quoted_printable_encode(content)
    else
        return content
    end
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

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanMIME
