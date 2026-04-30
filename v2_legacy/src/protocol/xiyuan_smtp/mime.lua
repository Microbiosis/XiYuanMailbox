--[[
  xiyuan_smtp/mime.lua - SMTP MIME 消息构建

  简化版 MIME 消息构建（完整版在 xiyuan_mime/）
]]

local MIME = {}
MIME.__index = MIME

-- 创建 MIME 消息
function MIME.new()
    local self = setmetatable({}, MIME)

    self.headers = {}
    self.parts = {}
    self.boundary = nil
    self.content_type = "text/plain"
    self.transfer_encoding = "7bit"

    return self
end

-- 设置头部
function MIME:set_header(name, value)
    self.headers[name:lower()] = value
    return self
end

-- 获取头部
function MIME:get_header(name)
    return self.headers[name:lower()]
end

-- 设置发件人
function MIME:set_from(address)
    return self:set_header("From", address)
end

-- 设置收件人
function MIME:set_to(address)
    return self:set_header("To", address)
end

-- 设置抄送
function MIME:set_cc(address)
    return self:set_header("Cc", address)
end

-- 设置密送
function MIME:set_bcc(address)
    return self:set_header("Bcc", address)
end

-- 设置主题
function MIME:set_subject(subject)
    -- 检查是否需要编码
    local Encoder = require("src.xiyuan.xiyuan_net.encode")
    local charset = "UTF-8"

    local needs_encoding = false
    for i = 1, #subject do
        if subject:byte(i) > 127 then
            needs_encoding = true
            break
        end
    end

    if needs_encoding then
        subject = Encoder.mime_header_encode(subject, charset, "B")
    end

    return self:set_header("Subject", subject)
end

-- 设置日期
function MIME:set_date(time)
    time = time or os.time()
    local date_str = os.date("!%a, %d %b %Y %H:%M:%S +0000", time)
    return self:set_header("Date", date_str)
end

-- 设置消息 ID
function MIME:set_message_id(domain)
    domain = domain or "localhost"
    local id = string.format("<%d.%s@%s>", os.time(), math.random(1000000, 9999999), domain)
    return self:set_header("Message-ID", id)
end

-- 设置 Content-Type
function MIME:set_content_type(content_type)
    self.content_type = content_type
    return self
end

-- 设置传输编码
function MIME:set_encoding(encoding)
    self.transfer_encoding = encoding:lower()
    return self:set_header("Content-Transfer-Encoding", encoding)
end

-- 添加附件
function MIME:add_attachment(attachment)
    if not self.boundary then
        self.boundary = MIME.generate_boundary()
        self.content_type = "multipart/mixed; boundary=\"" .. self.boundary .. "\""
    end

    table.insert(self.parts, {
        type = "attachment",
        data = attachment,
    })

    return self
end

-- 添加文本部分
function MIME:add_text(text, content_type)
    if not self.boundary then
        self.boundary = MIME.generate_boundary()
    end

    table.insert(self.parts, {
        type = "text",
        content_type = content_type or "text/plain",
        data = text,
    })

    return self
end

-- 添加 HTML 部分
function MIME:add_html(html)
    return self:add_text(html, "text/html")
end

-- 生成 boundary
function MIME.generate_boundary()
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    local boundary = "----=_Part_"

    math.randomseed(os.time())

    for i = 1, 24 do
        boundary = boundary .. chars:sub(math.random(1, #chars), math.random(1, #chars))
    end

    return boundary
end

-- 构建消息
function MIME:build()
    local lines = {}

    -- 添加头部
    for name, value in pairs(self.headers) do
        table.insert(lines, name .. ": " .. value)
    end

    table.insert(lines, "MIME-Version: 1.0")

    -- 空行分隔头部和正文
    table.insert(lines, "")

    -- 如果没有 multipart，添加正文
    if not self.boundary then
        local body = self:_get_body()
        for line in body:gmatch("[^\r\n]+") do
            table.insert(lines, line)
        end
    else
        -- Multipart 消息
        for _, part in ipairs(self.parts) do
            -- Boundary
            table.insert(lines, "--" .. self.boundary)

            if part.type == "text" then
                -- 文本部分
                table.insert(lines, "Content-Type: " .. part.content_type)
                table.insert(lines, "Content-Transfer-Encoding: 7bit")
                table.insert(lines, "")
                for line in part.data:gmatch("[^\r\n]+") do
                    table.insert(lines, line)
                end
            elseif part.type == "attachment" then
                -- 附件部分
                local filename = part.data.filename or "attachment"
                table.insert(lines, "Content-Type: " .. (part.data.content_type or "application/octet-stream"))
                table.insert(lines, "; name=\"" .. filename .. "\"")
                table.insert(lines, "Content-Transfer-Encoding: base64")
                table.insert(lines, "Content-Disposition: attachment; filename=\"" .. filename .. "\"")
                table.insert(lines, "")
                table.insert(lines, part.data.content or "")
            end

            table.insert(lines, "")
        end

        -- 结束 boundary
        table.insert(lines, "--" .. self.boundary .. "--")
    end

    return table.concat(lines, "\r\n")
end

function MIME:_get_body()
    return self.body or ""
end

-- 编码附件
function MIME.encode_attachment(content, content_type)
    content_type = content_type or "application/octet-stream"

    local Crypto = require("src.xiyuan.xiyuan_crypto")
    local encoded = Crypto.Base64.encode(content)

    -- 每 76 字符换行
    local chunks = {}
    for i = 1, #encoded, 76 do
        table.insert(chunks, encoded:sub(i, i + 75))
    end

    return {
        content_type = content_type,
        content = table.concat(chunks, "\r\n"),
    }
end

-- 创建简单文本消息
function MIME.create_simple_message(from, to, subject, body)
    local message = MIME.new()

    message:set_from(from)
    message:set_to(to)
    message:set_subject(subject)
    message:set_date()
    message:set_message_id()
    message:set_content_type("text/plain; charset=UTF-8")
    message:set_encoding("7bit")

    message.body = body

    return message
end

-- 创建 HTML 消息
function MIME.create_html_message(from, to, subject, html, text_alternative)
    local message = MIME.new()

    message:set_from(from)
    message:set_to(to)
    message:set_subject(subject)
    message:set_date()
    message:set_message_id()

    -- Multipart/alternative
    local boundary = MIME.generate_boundary()
    message.content_type = "multipart/alternative; boundary=\"" .. boundary .. "\""

    -- 纯文本替代
    table.insert(message.parts, {
        type = "text",
        content_type = "text/plain; charset=UTF-8",
        data = text_alternative or "",
    })

    -- HTML
    table.insert(message.parts, {
        type = "text",
        content_type = "text/html; charset=UTF-8",
        data = html,
    })

    return message
end

return MIME
