---
--- 汐源邮箱 MIME 构建器
--- 构建 MIME 邮件
---

local xiyuan_mime_builder = {}

-- ============================================
-- MIME 类型
-- ============================================

xiyuan_mime_builder.CONTENT_TYPES = require("xiyuan.xiyuan_mime.parser").CONTENT_TYPES

-- ============================================
-- 工具函数
-- ============================================

local xiyuan_string = require("xiyuan.xiyuan_utils").string

--- 生成边界
local function generate_boundary()
    return xiyuan_string.random_string(32)
end

--- 编码内容
local function encode_content(data, encoding)
    encoding = encoding or "quoted-printable"

    if encoding == "base64" then
        return xiyuan_string.base64_encode(data)
    elseif encoding == "quoted-printable" then
        return xiyuan_string.quoted_printable_encode(data)
    else
        return data
    end
end

--- 包装行（RFC 2045）
local function wrap_lines(text, max_length)
    max_length = max_length or 76
    local lines = {}
    local current_line = ""

    for word in text:gmatch("%S+%s*") do
        if #current_line + #word > max_length then
            if #current_line > 0 then
                table.insert(lines, current_line)
                current_line = ""
            end
        end
        current_line = current_line .. word
    end

    if #current_line > 0 then
        table.insert(lines, current_line)
    end

    return table.concat(lines, "\r\n")
end

--- 编码头部值
local function encode_header(value, charset)
    charset = charset or "UTF-8"

    -- 检查是否需要编码
    if value:match("[^\x00-\x7F]") then
        local encoded = xiyuan_string.base64_encode(value)
        return "=?=" .. charset .. "?B?" .. encoded .. "?="
    end

    return value
end

-- ============================================
-- MIME 部分构建
-- ============================================

local mime_part = {}
mime_part.__index = mime_part

function mime_part.new(options)
    local self = setmetatable({}, mime_part)

    options = options or {}

    self.content_type = options.content_type or "text/plain"
    self.content_subtype = options.content_subtype or "plain"
    self.charset = options.charset or "UTF-8"
    self.transfer_encoding = options.transfer_encoding or "quoted-printable"
    self.content_id = options.content_id
    self.content_disposition = options.content_disposition or "inline"
    self.filename = options.filename
    self.headers = options.headers or {}
    self.body = options.body or ""

    return self
end

function mime_part:set_content_type(main_type, sub_type)
    self.content_type = main_type
    self.content_subtype = sub_type
    return self
end

function mime_part:set_charset(charset)
    self.charset = charset
    return self
end

function mime_part:set_body(body, encoding)
    encoding = encoding or self.transfer_encoding
    self.body = encode_content(body, encoding)
    return self
end

function mime_part:set_filename(filename)
    self.filename = filename
    return self
end

function mime_part:add_header(key, value)
    self.headers[key] = value
    return self
end

function mime_part:to_string()
    local lines = {}

    -- Content-Type
    local content_type = self.content_type .. "/" .. self.content_subtype
    if self.charset then
        content_type = content_type .. "; charset=" .. self.charset
    end
    table.insert(lines, "Content-Type: " .. content_type)

    -- Content-Transfer-Encoding
    table.insert(lines, "Content-Transfer-Encoding: " .. self.transfer_encoding)

    -- Content-ID
    if self.content_id then
        table.insert(lines, "Content-ID: <" .. self.content_id .. ">")
    end

    -- Content-Disposition
    if self.content_disposition then
        local disposition = self.content_disposition
        if self.filename then
            disposition = disposition .. "; filename=\"" .. self.filename .. "\""
        end
        table.insert(lines, "Content-Disposition: " .. disposition)
    end

    -- 自定义头部
    for key, value in pairs(self.headers) do
        table.insert(lines, key .. ": " .. value)
    end

    -- 空行分隔
    table.insert(lines, "")

    -- 正文
    table.insert(lines, self.body)

    return table.concat(lines, "\r\n")
end

-- ============================================
-- 多部分构建
-- ============================================

local multipart = {}
multipart.__index = multipart

function multipart.new(boundary)
    local self = setmetatable({}, multipart)

    self.boundary = boundary or generate_boundary()
    self.parts = {}
    self.content_type = "multipart/mixed"

    return self
end

function multipart:add_part(part)
    table.insert(self.parts, part)
    return self
end

function multipart:add_text(text, options)
    options = options or {}

    local part = mime_part.new({
        content_type = "text",
        content_subtype = options.subtype or "plain",
        charset = options.charset or "UTF-8",
        transfer_encoding = options.encoding or "quoted-printable",
        body = text,
    })

    return self:add_part(part)
end

function multipart:add_html(html, options)
    options = options or {}
    options.subtype = "html"
    return self:add_text(html, options)
end

function multipart:add_attachment(data, filename, content_type)
    content_type = content_type or "application/octet-stream"

    local part = mime_part.new({
        content_type = content_type:match("^([^/]+)") or "application",
        content_subtype = content_type:match("/(.+)$") or "octet-stream",
        transfer_encoding = "base64",
        content_disposition = "attachment",
        filename = filename,
        body = xiyuan_string.base64_encode(data),
    })

    return self:add_part(part)
end

function multipart:to_string()
    local lines = {}

    for _, part in ipairs(self.parts) do
        table.insert(lines, "--" .. self.boundary)
        table.insert(lines, part:to_string())
    end

    table.insert(lines, "--" .. self.boundary .. "--")

    return table.concat(lines, "\r\n")
end

function multipart:get_content_type()
    return self.content_type .. "; boundary=\"" .. self.boundary .. "\""
end

-- ============================================
-- MIME 消息构建
-- ============================================

local mime_message = {}
mime_message.__index = mime_message

function mime_message.new(options)
    local self = setmetatable({}, mime_message)

    options = options or {}

    self.from = options.from
    self.to = options.to
    self.cc = options.cc
    self.bcc = options.bcc
    self.subject = options.subject
    self.date = options.date or os.date("!%a, %d %b %Y %H:%M:%S %z")
    self.message_id = options.message_id or ("<" .. xiyuan_string.random_string(32) .. "@xiyuan>")
    self.in_reply_to = options.in_reply_to
    self.references = options.references
    self.headers = options.headers or {}
    self.body = options.body
    self.multipart = options.multipart

    return self
end

function mime_message:set_from(from)
    self.from = from
    return self
end

function mime_message:set_to(to)
    self.to = to
    return self
end

function mime_message:set_cc(cc)
    self.cc = cc
    return self
end

function mime_message:set_subject(subject)
    self.subject = subject
    return self
end

function mime_message:set_body(body)
    self.body = body
    return self
end

function mime_message:set_multipart(mp)
    self.multipart = mp
    return self
end

function mime_message:add_header(key, value)
    self.headers[key] = value
    return self
end

function mime_message:to_string()
    local lines = {}

    -- From
    if self.from then
        table.insert(lines, "From: " .. encode_header(self.from))
    end

    -- To
    if self.to then
        table.insert(lines, "To: " .. self.to)
    end

    -- Cc
    if self.cc then
        table.insert(lines, "Cc: " .. self.cc)
    end

    -- Bcc (通常不包含在正文中)
    -- if self.bcc then
    --     table.insert(lines, "Bcc: " .. self.bcc)
    -- end

    -- Subject
    if self.subject then
        table.insert(lines, "Subject: " .. encode_header(self.subject))
    end

    -- Date
    table.insert(lines, "Date: " .. self.date)

    -- Message-ID
    table.insert(lines, "Message-ID: " .. self.message_id)

    -- In-Reply-To
    if self.in_reply_to then
        table.insert(lines, "In-Reply-To: " .. self.in_reply_to)
    end

    -- References
    if self.references then
        table.insert(lines, "References: " .. self.references)
    end

    -- MIME-Version
    table.insert(lines, "MIME-Version: 1.0")

    -- 自定义头部
    for key, value in pairs(self.headers) do
        table.insert(lines, key .. ": " .. value)
    end

    -- 空行分隔
    table.insert(lines, "")

    -- 正文
    if self.multipart then
        -- Content-Type
        table.insert(lines, "Content-Type: " .. self.multipart:get_content_type())
        table.insert(lines, "")
        table.insert(lines, self.multipart:to_string())
    elseif self.body then
        table.insert(lines, self.body)
    end

    return table.concat(lines, "\r\n")
end

-- ============================================
-- 工厂函数
-- ============================================

function xiyuan_mime_builder.part(options)
    return mime_part.new(options)
end

function xiyuan_mime_builder.multipart(boundary)
    return multipart.new(boundary)
end

function xiyuan_mime_builder.message(options)
    return mime_message.new(options)
end

function xiyuan_mime_builder.text_part(text, options)
    options = options or {}
    return mime_part.new({
        content_type = "text",
        content_subtype = options.subtype or "plain",
        charset = options.charset or "UTF-8",
        transfer_encoding = options.encoding or "quoted-printable",
        body = text,
    })
end

function xiyuan_mime_builder.html_part(html, options)
    options = options or {}
    options.subtype = "html"
    return xiyuan_mime_builder.text_part(html, options)
end

function xiyuan_mime_builder.attachment(data, filename, content_type)
    content_type = content_type or "application/octet-stream"
    return mime_part.new({
        content_type = content_type:match("^([^/]+)") or "application",
        content_subtype = content_type:match("/(.+)$") or "octet-stream",
        transfer_encoding = "base64",
        content_disposition = "attachment",
        filename = filename,
        body = xiyuan_string.base64_encode(data),
    })
end

return xiyuan_mime_builder
