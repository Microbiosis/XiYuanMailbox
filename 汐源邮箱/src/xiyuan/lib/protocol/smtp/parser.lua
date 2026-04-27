--[[
    SMTP Parser Module
    SMTP解析器模块

    Parses and constructs SMTP messages
    解析和构造SMTP消息

    @module xiyuan.lib.protocol.smtp.parser
]]
local _M = {}
--============================================
-- MIME Types
--============================================
_M.ContentType = {
    TEXT_PLAIN = "text/plain",
    TEXT_HTML = "text/html",
    MULTIPART_MIXED = "multipart/mixed",
    MULTIPART_ALTERNATIVE = "multipart/alternative",
    MULTIPART_RELATED = "multipart/related",
    MESSAGE_RFC822 = "message/rfc822",
    APPLICATION_OCTET = "application/octet-stream"
}
_M.Encoding = {
    SEVEN_BIT = "7bit",
    EIGHT_BIT = "8bit",
    BINARY = "binary",
    QUOTED_PRINTABLE = "quoted-printable",
    BASE64 = "base64"
}
--============================================
-- Header Parsing
--============================================
--- Parse email headers
---@param headers string Raw headers
---@return table Parsed headers table
function _M.parse_headers(headers)
    local result = {}
    local current_key = nil
    local current_value = ""

    for line in headers:gmatch("[^\r\n]+") do
        -- Check for continuation
        if line:match("^[ \t]") and current_key then
            current_value = current_value .. " " .. line:match("^%s+(.*)")
        else
            -- Save previous
            if current_key then
                result[current_key:lower()] = current_value
            end

            -- Parse new header
            local key, value = line:match("^([^:]+):%s*(.*)")
            if key then
                current_key = key
                current_value = value
            end
        end
    end

    -- Save last header
    if current_key then
        result[current_key:lower()] = current_value
    end

    return result
end
--- Get header value case-insensitively
---@param headers table Parsed headers
---@param name string Header name
---@return string|nil Header value
function _M.get_header(headers, name)
    return headers[name:lower()]
end
--============================================
-- Address Parsing
--============================================
--- Parse email address
---@param address string Raw address (may include display name)
---@return string, string Email and display name
function _M.parse_address(address)
    if not address then
        return nil, nil
    end

    -- Remove comments
    address = address:gsub("%b()", "")
    address = address:gsub("%b<>", function(s) return s end)

    -- Check for display name
    local display_name, email = address:match('^"([^"]+)"%s*<(.+)>$')
    if not display_name then
        display_name, email = address:match("^(.+)%s*<(.+)>$")
    end

    if not email then
        email = address:match("^%s*(.+)%s*$")
    end

    return email and email:gsub("[<>%s]", ""), display_name
end
--- Parse address list
---@param list string Comma-separated address list
---@return table Array of {email, name} tables
function _M.parse_address_list(list)
    local result = {}

    -- Split by comma, respecting quoted strings
    local current = ""
    local in_quotes = false

    for i = 1, #list do
        local c = list:sub(i, i)

        if c == '"' then
            in_quotes = not in_quotes
            current = current .. c
        elseif c == "," and not in_quotes then
            local email, name = _M.parse_address(current)
            if email then
                table.insert(result, { email = email, name = name })
            end
            current = ""
        else
            current = current .. c
        end
    end

    -- Don't forget last address
    if current ~= "" then
        local email, name = _M.parse_address(current)
        if email then
            table.insert(result, { email = email, name = name })
        end
    end

    return result
end
--============================================
-- Message Parsing
--============================================
--- Parse email message
---@param content string Raw email content
---@return table, string Parsed message and raw body
function _M.parse_message(content)
    -- Split headers and body
    local header_end = content:find("\r\n\r\n") or content:find("\n\n")
    if not header_end then
        return nil, "Invalid message format"
    end

    local headers_raw = content:sub(1, header_end - 1)
    local body = content:sub(header_end + 2)

    local headers = _M.parse_headers(headers_raw)

    local message = {
        headers = headers,
        from = _M.parse_address(headers.from),
        to = _M.parse_address_list(headers.to or ""),
        cc = _M.parse_address_list(headers.cc or ""),
        subject = headers.subject,
        date = headers.date,
        message_id = headers["message-id"],
        in_reply_to = headers["in-reply-to"],
        references = headers.references and headers.references:gmatch("%S+")() or {},
        content_type = headers["content-type"] or _M.ContentType.TEXT_PLAIN,
        content_transfer_encoding = headers["content-transfer-encoding"] or _M.Encoding.SEVEN_BIT
    }

    -- Parse body based on content type
    if message.content_type:find("multipart/") then
        local boundary = message.content_type:match('boundary="([^"]+)"') or
                        message.content_type:match("boundary=([^%s;]+)")
        if boundary then
            message.parts = _M.parse_multipart(body, boundary)
        end
    else
        message.body = body
    end

    return message, body
end
--- Parse multipart message
---@param body string Multipart body
---@param boundary string Boundary string
---@return table Array of parts
function _M.parse_multipart(body, boundary)
    local parts = {}
    local delimiter = "--" .. boundary

    local sections = {}
    for section in body:gmatch(delimiter .. "([^" .. delimiter:gsub("%-", "%%-") .. "]+)") do
        table.insert(sections, section)
    end

    for _, section in ipairs(sections) do
        if section ~= "--" then
            local part, _ = _M.parse_message(section)
            if part then
                table.insert(parts, part)
            end
        end
    end

    return parts
end
--============================================
-- Message Construction
--============================================
--- Construct email headers
---@param options table Header options
---@return string Constructed headers
function _M.construct_headers(options)
    local headers = {}

    if options.from then
        if options.from_name then
            table.insert(headers, string.format('From: "%s" <%s>', options.from_name, options.from))
        else
            table.insert(headers, "From: " .. options.from)
        end
    end

    if options.to then
        local to_list = {}
        for _, addr in ipairs(options.to) do
            if type(addr) == "string" then
                table.insert(to_list, addr)
            else
                table.insert(to_list, string.format('"%s" <%s>', addr.name or "", addr.email))
            end
        end
        table.insert(headers, "To: " .. table.concat(to_list, ", "))
    end

    if options.cc then
        local cc_list = {}
        for _, addr in ipairs(options.cc) do
            if type(addr) == "string" then
                table.insert(cc_list, addr)
            else
                table.insert(cc_list, string.format('"%s" <%s>', addr.name or "", addr.email))
            end
        end
        table.insert(headers, "Cc: " .. table.concat(cc_list, ", "))
    end

    if options.subject then
        table.insert(headers, "Subject: " .. options.subject)
    end

    table.insert(headers, "Date: " .. os.date("!%a, %d %b %Y %H:%M:%S +0000"))

    if options.message_id then
        table.insert(headers, "Message-ID: " .. options.message_id)
    else
        -- 生成随机 Message-ID / Generate random Message-ID
        local random_ok, random = pcall(require, "xiyuan.lib.crypto.random")
        if not random_ok then
            table.insert(headers, "Message-ID: <" .. os.time() .. "@" .. (options.hostname or "localhost") .. ">")
        else
            table.insert(headers, "Message-ID: <" .. random.uuid() .. "@" .. (options.hostname or "localhost") .. ">")
        end
    end

    if options.in_reply_to then
        table.insert(headers, "In-Reply-To: " .. options.in_reply_to)
    end

    if options.references then
        table.insert(headers, "References: " .. table.concat(options.references, " "))
    end

    -- Content-Type
    if options.content_type then
        local ct = options.content_type
        if options.boundary then
            ct = ct .. "; boundary=\"" .. options.boundary .. "\""
        end
        table.insert(headers, "Content-Type: " .. ct)
    end

    if options.encoding then
        table.insert(headers, "Content-Transfer-Encoding: " .. options.encoding)
    end

    return table.concat(headers, "\r\n")
end
--- Encode content
---@param content string Content to encode
---@param encoding string Encoding type
---@return string Encoded content
function _M.encode_content(content, encoding)
    if encoding == _M.Encoding.BASE64 then
        local encoded = {}
        for i = 1, #content, 57 do
            table.insert(encoded, content:sub(i, i + 56))
        end

        -- Simple base64 encoding
        local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        local result = {}

        for _, chunk in ipairs(encoded) do
            local bytes = {}
            for j = 1, #chunk do
                bytes[j] = string.byte(chunk, j)
            end

            local b64 = {}
            table.insert(b64, b64chars:sub((bytes[1] >> 2) + 1, (bytes[1] >> 2) + 1))

            if bytes[2] then
                local nibble1 = ((bytes[1] & 3) << 4) | (bytes[2] >> 4)
                local nibble2 = ((bytes[2] & 15) << 2) | (bytes[3] >> 6)
                table.insert(b64, b64chars:sub(nibble1 + 1, nibble1 + 1))
                table.insert(b64, b64chars:sub(nibble2 + 1, nibble2 + 1))
            else
                table.insert(b64, b64chars:sub((bytes[1] & 3) << 4 + 1, (bytes[1] & 3) << 4 + 1))
                table.insert(b64, "==")
            end

            table.insert(result, table.concat(b64))
        end

        return table.concat(result, "\r\n")

    elseif encoding == _M.Encoding.QUOTED_PRINTABLE then
        return content:gsub("[^%w%s%-._]", function(c)
            return string.format("=%02X", string.byte(c))
        end)
    end

    return content
end
_M._VERSION = "1.0.0"
return _M
