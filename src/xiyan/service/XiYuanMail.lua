--[[
XiYuanMail - XiYuan Mailbox 邮件处理

汐源邮箱 - 潮汐之源，连接无限

提供邮件解析、构建、附件处理等功能。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanMail = {}
XiYuanMail.__index = XiYuanMail

-- XiYuanBase64 已删除，改用 ext.encoding 直调
local Base64 = {
    encode = function(data) return ext.encoding.base64_encode(data) end,
    decode = function(data) return ext.encoding.base64_decode(data) end,
}

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 邮件标志
local FLAG = {
    SEEN = "\\Seen",
    ANSWERED = "\\Answered",
    FLAGGED = "\\Flagged",
    DELETED = "\\Deleted",
    DRAFT = "\\Draft",
    RECENT = "\\Recent",
}

--- 内容类型
local CONTENT_TYPE = {
    TEXT_PLAIN = "text/plain",
    TEXT_HTML = "text/html",
    MULTIPART_MIXED = "multipart/mixed",
    MULTIPART_ALTERNATIVE = "multipart/alternative",
    MULTIPART_RELATED = "multipart/related",
    MESSAGE_RFC822 = "message/rfc822",
    APPLICATION_OCTET = "application/octet-stream",
}

--- 编码类型
local TRANSFER_ENCODING = {
    QUOTED_PRINTABLE = "quoted-printable",
    BASE64 = "base64",
    SEVEN_BIT = "7bit",
    EIGHT_BIT = "8bit",
    BINARY = "binary",
}

--- 默认配置
local DEFAULTS = {
    max_attachment_size = 50 * 1024 * 1024,  -- 50MB
    max_message_size = 100 * 1024 * 1024,     -- 100MB
    default_charset = "UTF-8",
    inline_images = true,
    strip_exe_attachments = false,
}

------------------------------------------------------------------------------
-- XiYuanMail 实现
------------------------------------------------------------------------------

--- 创建邮件处理实例 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanMail 邮件处理实例 @en Create new instance
--- 初始化邮件 @en Initialize mail
function XiYuanMail.new(options)
    local self = setmetatable({}, XiYuanMail)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- MIME 解析器
    self._mime = nil

    return self
end

------------------------------------------------------------------------------
-- 邮件解析
------------------------------------------------------------------------------

--- 解析邮件
-- @function parse @en Parse
-- @tparam string raw 原始邮件 @en Parse
-- @tparam[opt] table options 解析选项 @en Parse
-- @treturn table|nil 解析后的邮件对象 @en Parse
-- @treturn string|nil 错误信息 @en Parse
--- 解析原始邮件 @en Parse raw mail
function XiYuanMail:parse(raw, options)
    options = options or {}


    return ext.mime.parse(raw)
end

--- 解析头部
-- @function parse_headers
-- @tparam string raw 原始邮件
-- @treturn table 头部信息
--- 解析邮件头部 @en Parse mail headers
function XiYuanMail:parse_headers(raw)
    local headers = {}
    local last_key = nil

    for line in raw:gmatch("[^\r\n]+") do
        if line:match("^%s") then
            -- RFC 5322 §2.2.3: 续行以空白开头，附加到前一个头部字段的值
            if last_key and headers[last_key] then
                headers[last_key] = headers[last_key] .. " " .. line:gsub("^%s+", "")
            end
        else
            local key, value = line:match("^([^:]+):%s*(.+)")
            if key and value then
                key = key:lower()
                key = key:gsub("%s+", "-")
                key = key:gsub("(%l)(%w*)", function(a, b) return a:upper() .. b end)
                key = key:gsub("^%-", "")
                headers[key] = value
                last_key = key
            end
        end

        if line == "" then
            break
        end
    end

    return headers
end

--- 解析地址
-- @function parse_address
-- @tparam string address_str 地址字符串
-- @treturn table 地址对象 {name, email, raw}
--- 解析邮件地址 @en Parse mail address
function XiYuanMail:parse_address(address_str)
    if not address_str or address_str == "" then
        return nil
    end

    -- 格式: "Display Name <email@example.com>" 或 "email@example.com"
    local name, email = address_str:match("^\"([^\"]+)\"%s*<(.+)>$")
    if not name then
        name, email = address_str:match("^([^<]+)%s*<(.+)>$")
    end
    if not email then
        email = address_str:match("^%s*(.+)%s*$")
        name = nil
    end

    -- 清理
    if name then
        name = name:gsub("^%s+", ""):gsub("%s+$", "")
    end
    if email then
        email = email:gsub("^%s+", ""):gsub("%s+$", "")
    end

    return {
        name = name,
        email = email,
        raw = address_str,
    }
end

--- 解析地址列表
-- @function parse_address_list
-- @tparam string list_str 地址列表字符串
-- @treturn table 地址对象列表
--- 解析地址列表 @en Parse address list
function XiYuanMail:parse_address_list(list_str)
    if not list_str or list_str == "" then
        return {}
    end

    local addresses = {}

    -- 分割并解析
    local current = ""
    local in_quote = false

    for i = 1, #list_str do
        local char = list_str:sub(i, i)

        if char == '"' then
            in_quote = not in_quote
            current = current .. char
        elseif char == "," and not in_quote then
            local addr = self:parse_address(current)
            if addr then
                table.insert(addresses, addr)
            end
            current = ""
        else
            current = current .. char
        end
    end

    -- 最后一个
    if current ~= "" then
        local addr = self:parse_address(current)
        if addr then
            table.insert(addresses, addr)
        end
    end

    return addresses
end

------------------------------------------------------------------------------
-- 邮件构建
------------------------------------------------------------------------------

--- 构建邮件
-- @function build
-- @tparam table message 邮件对象
-- @tparam[opt] table options 构建选项
-- @treturn string 原始邮件
--- 构建邮件 @en Build mail message
function XiYuanMail:build(message, options)
    options = options or {}

    return ext.mime.build(message)
end

--- 构建简单邮件
-- @function build_simple
-- @tparam table params 邮件参数
-- @treturn string 原始邮件
--- 构建简单邮件 @en Build simple mail message
-- @tparam table params 邮件参数 @en Mail parameters
-- @treturn string 原始邮件 @en Raw mail message
function XiYuanMail:build_simple(params)
    local message = {
        from = params.from,
        to = params.to,
        cc = params.cc,
        bcc = params.bcc,
        subject = params.subject,
        date = params.date or os.time(),
        headers = params.headers or {},
        body = params.body,
        body_html = params.body_html,
        attachments = params.attachments,
    }

    return self:build(message)
end

--- 格式化地址
-- @function format_address
-- @tparam string email 邮箱
-- @tparam[opt] string name 显示名
-- @treturn string 格式化的地址
--- 格式化地址 @en Format email address
-- @tparam string email 邮箱 @en Email address
-- @tparam[opt] string name 显示名 @en Display name
-- @treturn string 格式化的地址 @en Formatted address
function XiYuanMail:format_address(email, name)
    if name and name ~= "" then
        -- 需要引号处理特殊字符
        name = name:gsub('"', '\\"')
        if name:match("[^%w%s%-_]") then
            return string.format("\"%s\" <%s>", name, email)
        end
        return string.format("%s <%s>", name, email)
    end
    return email
end

--- 格式化地址列表
-- @function format_address_list
-- @tparam table addresses 地址列表
-- @treturn string 格式化的地址列表
--- 格式化地址列表 @en Format address list
-- @tparam table addresses 地址列表 @en Address list
-- @treturn string 格式化的地址列表 @en Formatted address list
function XiYuanMail:format_address_list(addresses)
    local parts = {}
    for _, addr in ipairs(addresses) do
        local formatted
        if type(addr) == "string" then
            formatted = addr
        else
            formatted = self:format_address(addr.email, addr.name)
        end
        table.insert(parts, formatted)
    end
    return table.concat(parts, ", ")
end

------------------------------------------------------------------------------
-- 附件处理
------------------------------------------------------------------------------

--- 处理附件
-- @function add_attachment
-- @tparam table message 邮件对象
-- @tparam string filepath 文件路径
-- @tparam[opt] table options 选项
-- @treturn table 附件信息
--- 添加附件 @en Add attachment to mail
-- @tparam table message 邮件对象 @en Mail message
-- @tparam string filepath 文件路径 @en File path
-- @tparam[opt] table options 选项 @en Options
-- @treturn table 附件信息 @en Attachment info
function XiYuanMail:add_attachment(message, filepath, options)
    options = options or {}

    -- 读取文件
    local file = io.open(filepath, "rb")
    if not file then
        return nil, "cannot open file"
    end

    local content = file:read("*a")
    file:close()

    -- 获取文件名
    local filename = options.filename or filepath:match("[^/\\]+$") or "attachment"

    -- MIME 类型
    local mime_type = options.mime_type or self:_guess_mime_type(filename)

    -- 编码
    local encoding = options.encoding or TRANSFER_ENCODING.BASE64
    local encoded_content

    if encoding == TRANSFER_ENCODING.BASE64 then
        encoded_content = Base64.encode(content)
    else
        encoded_content = content
    end

    -- 创建附件
    local attachment = {
        filename = filename,
        content_type = mime_type,
        encoding = encoding,
        content = encoded_content,
        size = #content,
        checksum = self:_calculate_checksum(content),
    }

    -- 添加到邮件
    if not message.attachments then
        message.attachments = {}
    end
    table.insert(message.attachments, attachment)

    return attachment
end

--- 获取附件
-- @function get_attachment
-- @tparam table message 邮件对象
-- @tparam number index 附件索引
-- @treturn table|nil 附件信息
--- 获取附件 @en Get attachment
--- 获取附件 @en Get attachment by index
-- @tparam table message 邮件对象 @en Mail message
-- @tparam number index 索引 @en Attachment index
-- @treturn table|nil 附件信息 @en Attachment info
function XiYuanMail:get_attachment(message, index)
    if not message.attachments or not message.attachments[index] then
        return nil
    end

    local attachment = message.attachments[index]

    -- 解码内容
    if attachment.encoding == TRANSFER_ENCODING.BASE64 then
    
        attachment.decoded_content = Base64.decode(attachment.content)
    else
        attachment.decoded_content = attachment.content
    end

    return attachment
end

--- 提取附件
-- @function extract_attachments
-- @tparam table message 邮件对象
-- @tparam string dest_dir 目标目录
-- @treturn table 提取的附件列表
--- 提取附件 @en Extract attachments
--- 提取附件 @en Extract attachments to directory
-- @tparam table message 邮件对象 @en Mail message
-- @tparam string dest_dir 目标目录 @en Destination directory
-- @treturn table 提取的附件列表 @en Extracted attachments
function XiYuanMail:extract_attachments(message, dest_dir)
    local extracted = {}

    if not message.attachments then
        return extracted
    end

    for i, attachment in ipairs(message.attachments) do
        local filename = attachment.filename or ("attachment_" .. i)

        -- 解码内容
        local content = attachment.content
        if attachment.encoding == TRANSFER_ENCODING.BASE64 then
        
            content = Base64.decode(attachment.content)
        end

        -- 写入文件
        local filepath = dest_dir .. "/" .. filename
        local file = io.open(filepath, "wb")
        if file then
            file:write(content)
            file:close()
            table.insert(extracted, {
                index = i,
                filename = filename,
                filepath = filepath,
                size = #content,
            })
        end
    end

    return extracted
end

--- 获取附件总数
-- @function count_attachments
-- @tparam table message 邮件对象
-- @treturn number 附件数量
--- 统计附件数量 @en Count attachments
--- 统计附件数量 @en Count attachments
-- @tparam table message 邮件对象 @en Mail message
-- @treturn number 附件数量 @en Number of attachments
function XiYuanMail:count_attachments(message)
    return message.attachments and #message.attachments or 0
end

--- 计算附件总大小
-- @function attachments_size
-- @tparam table message 邮件对象
-- @treturn number 总大小 (字节)
--- 计算附件大小 @en Calculate attachments size
--- 计算附件总大小 @en Calculate attachments total size
-- @tparam table message 邮件对象 @en Mail message
-- @treturn number 总大小 @en Total size in bytes
function XiYuanMail:attachments_size(message)
    local total = 0
    for _, attachment in ipairs(message.attachments or {}) do
        total = total + (attachment.size or 0)
    end
    return total
end

------------------------------------------------------------------------------
-- 正文处理
------------------------------------------------------------------------------

--- 获取纯文本正文
-- @function get_text_body
-- @tparam table message 邮件对象
-- @treturn string|nil 纯文本正文
--- 获取纯文本正文 @en Get text body
--- 获取纯文本正文 @en Get plain text body
-- @tparam table message 邮件对象 @en Mail message
-- @treturn string|nil 纯文本正文 @en Plain text body
function XiYuanMail:get_text_body(message)
    if message.body then
        return message.body
    end

    if message.parts then
        for _, part in ipairs(message.parts) do
            if part.content_type == CONTENT_TYPE.TEXT_PLAIN then
                return self:_decode_content(part)
            end
        end
    end

    return nil
end

--- 获取 HTML 正文
-- @function get_html_body
-- @tparam table message 邮件对象
-- @treturn string|nil HTML 正文
--- 获取 HTML 正文 @en Get HTML body
--- 获取 HTML 正文 @en Get HTML body
-- @tparam table message 邮件对象 @en Mail message
-- @treturn string|nil HTML 正文 @en HTML body
function XiYuanMail:get_html_body(message)
    if message.body_html then
        return message.body_html
    end

    if message.parts then
        for _, part in ipairs(message.parts) do
            if part.content_type == CONTENT_TYPE.TEXT_HTML then
                return self:_decode_content(part)
            end
        end
    end

    return nil
end

--- 提取内嵌图片
-- @function extract_inline_images
-- @tparam table message 邮件对象
-- @treturn table 图片列表
--- 提取内嵌图片 @en Extract inline images
--- 提取内嵌图片 @en Extract inline images
-- @tparam table message 邮件对象 @en Mail message
-- @treturn table 内嵌图片列表 @en List of inline images
function XiYuanMail:extract_inline_images(message)
    local images = {}

    if message.parts then
        for _, part in ipairs(message.parts) do
            if part.content_type:match("^image/") then
                local content_id = part.headers["content-id"]
                if content_id then
                    content_id = content_id:gsub("<", ""):gsub(">", "")
                end

                -- 解码
                local content = self:_decode_content(part)

                table.insert(images, {
                    cid = content_id,
                    filename = part.filename or "inline_image",
                    content_type = part.content_type,
                    content = content,
                })
            end
        end
    end

    return images
end

--- 解码内容
-- @function _decode_content
-- @local
-- @tparam table part MIME 部分
-- @treturn string 解码后的内容
--- 解码内容 @en Decode content
--- 解码内容 @en Decode content
-- @tparam table part MIME 部件 @en MIME part
-- @treturn string 解码后的内容 @en Decoded content
function XiYuanMail:_decode_content(part)
    local content = part.content or ""

    if part.encoding == TRANSFER_ENCODING.BASE64 then
    
        content = Base64.decode(content)
    elseif part.encoding == TRANSFER_ENCODING.QUOTED_PRINTABLE then
    
        content = ext.mime.qp_decode(content)
    end

    return content
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 猜测 MIME 类型
-- @function _guess_mime_type
-- @local
-- @tparam string filename 文件名
-- @treturn string MIME 类型
--- 猜测 MIME 类型 @en Guess MIME type
--- 猜测 MIME 类型 @en Guess MIME type from filename
-- @tparam string filename 文件名 @en Filename
-- @treturn string MIME 类型 @en MIME type
function XiYuanMail:_guess_mime_type(filename)
    local ext = filename:match("%.([^.]+)$")
    if not ext then
        return CONTENT_TYPE.APPLICATION_OCTET
    end

    ext = ext:lower()

    local types = {
        txt = "text/plain",
        html = "text/html",
        htm = "text/html",
        css = "text/css",
        js = "application/javascript",
        json = "application/json",
        xml = "application/xml",
        pdf = "application/pdf",
        zip = "application/zip",
        gz = "application/gzip",
        tar = "application/x-tar",
        rar = "application/vnd.rar",
        doc = "application/msword",
        docx = "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        xls = "application/vnd.ms-excel",
        xlsx = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        ppt = "application/vnd.ms-powerpoint",
        pptx = "application/vnd.openxmlformats-officedocument.presentationml.presentation",
        jpg = "image/jpeg",
        jpeg = "image/jpeg",
        png = "image/png",
        gif = "image/gif",
        bmp = "image/bmp",
        svg = "image/svg+xml",
        webp = "image/webp",
        mp3 = "audio/mpeg",
        wav = "audio/wav",
        mp4 = "video/mp4",
        avi = "video/x-msvideo",
        mkv = "video/x-matroska",
    }

    return types[ext] or CONTENT_TYPE.APPLICATION_OCTET
end

--- 计算校验和
-- @function _calculate_checksum
-- @local
-- @tparam string content 内容
-- @treturn string 校验和 (MD5)
--- 计算校验和 @en Calculate checksum
--- 计算校验和 @en Calculate content checksum
-- @tparam string content 内容 @en Content
-- @treturn string 校验和 @en Checksum
function XiYuanMail:_calculate_checksum(content)
    -- 简化实现
    local hash = 0
    for i = 1, #content do
        hash = (hash * 31 + string.byte(content, i)) % 2147483647
    end
    return string.format("%08x", hash)
end

--- 验证邮件 @en Validate
-- @function validate @en Validate
-- @tparam table message 邮件对象 @en Validate
-- @treturn boolean,string|nil 是否有效和错误信息 @en Validate
--- 验证邮件 @en Validate mail message
-- @tparam table message 邮件对象 @en Mail message
-- @treturn boolean 是否有效 @en Is valid
function XiYuanMail:validate(message)
    if not message.from then
        return false, "from address is required"
    end

    if not message.to and not message.cc and not message.bcc then
        return false, "at least one recipient is required"
    end

    if not message.subject and not message.body and not message.body_html then
        return false, "subject or body is required"
    end

    return true
end

--- 生成邮件 ID
-- @function generate_message_id
-- @tparam[opt] string domain 域名
-- @treturn string 消息 ID
--- 生成消息 ID @en Generate message ID
-- @tparam[opt] string domain 域名 @en Domain name
-- @treturn string 消息 ID @en Message ID
function XiYuanMail:generate_message_id(domain)
    domain = domain or "localhost"
    local time = string.format("%08x", os.time())
    local random = string.format("%08x", math.random(0, 0xFFFFFFFF))
    return string.format("<%s.%s@%s>", time, random, domain)
end

--- 复制邮件
-- @function copy @en Copy mail
-- @tparam table message 邮件对象
-- @treturn table 邮件副本
--- 复制邮件 @en Copy mail message
-- @tparam table message 邮件对象 @en Mail message
-- @treturn table 复制的邮件 @en Copied message
function XiYuanMail:copy(message)
    local copy = {}
    for k, v in pairs(message) do
        if type(v) == "table" then
            copy[k] = self:copy(v)
        else
            copy[k] = v
        end
    end
    return copy
end

--- 回复邮件
-- @function reply
-- @tparam table message 原始邮件 @en Reply
-- @tparam table params 回复参数
-- @treturn table 回复邮件对象
--- 回复邮件 @en Reply to mail
-- @tparam table message 原邮件 @en Original message
-- @tparam table params 回复参数 @en Reply parameters
-- @treturn table 新邮件对象 @en New message
function XiYuanMail:reply(message, params)
    local reply = {}

    -- 设置收件人
    if message.from then
        reply.to = message.from
    end

    -- 设置主题
    local subject = message.subject or ""
    if not subject:match("^Re:") then
        reply.subject = "Re: " .. subject
    else
        reply.subject = subject
    end

    -- 设置引用头
    if params.in_reply_to then
        reply.headers = {
            ["In-Reply-To"] = message.message_id or params.in_reply_to,
            ["References"] = (message.references or "") .. " " .. (message.message_id or ""),
        }
    end

    -- 设置正文
    if params.body then
        reply.body = params.body
    end

    -- 引用原文
    if params.include_original ~= false then
        local original = self:_quote_original(message)
        if reply.body then
            reply.body = reply.body .. "\n\n" .. original
        else
            reply.body = original
        end
    end

    return reply
end

--- 转发邮件
-- @function forward
-- @tparam table message 原始邮件 @en Forward
-- @tparam table params 转发参数
-- @treturn table 转发邮件对象
--- 转发邮件 @en Forward mail
-- @tparam table message 原邮件 @en Original message
-- @tparam table params 转发参数 @en Forward parameters
-- @treturn table 新邮件对象 @en New message
function XiYuanMail:forward(message, params)
    local forward = {}

    -- 设置收件人
    forward.to = params.to

    -- 设置主题
    local subject = message.subject or ""
    if not subject:match("^Fwd:") then
        forward.subject = "Fwd: " .. subject
    else
        forward.subject = subject
    end

    -- 添加附件
    if params.include_attachments ~= false and message.attachments then
        forward.attachments = self:copy(message.attachments)
    end

    -- 转发头
    forward.headers = {
        ["In-Reply-To"] = message.message_id,
    }

    -- 添加原始邮件作为附件

    local raw = ext.mime.build(message)
    table.insert(forward.attachments or {}, {
        filename = "Forwarded_message.eml",
        content_type = CONTENT_TYPE.MESSAGE_RFC822,
        encoding = TRANSFER_ENCODING.BASE64,
        content = Base64.encode(raw),
    })

    return forward
end

--- 引用原文
-- @function _quote_original
-- @local
-- @tparam table message 原始邮件
-- @treturn string 引用格式的原文
--- 引用原文 @en Quote original message
-- @tparam table message 原邮件 @en Original message
-- @treturn string 引用文本 @en Quoted text
function XiYuanMail:_quote_original(message)
    local lines = {}

    -- 头部
    local from = message.from or "Unknown"
    local date = message.date
    if type(date) == "number" then
        date = os.date("%Y-%m-%d %H:%M:%S", date)
    end
    table.insert(lines, "On " .. tostring(date) .. ", " .. from .. " wrote:")

    -- 正文
    local body = self:get_text_body(message) or ""
    for line in body:gmatch("[^\r\n]+") do
        table.insert(lines, "> " .. line)
    end

    return table.concat(lines, "\n")
end

------------------------------------------------------------------------------
-- 邮件发送 (委托 Rust ext.mail)
------------------------------------------------------------------------------

--- 发送邮件 (委托 ext.mail)
-- @function send
-- @tparam table session_id 会话 ID
-- @tparam table envelope 邮件信封
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
function XiYuanMail:send(session_id, envelope)
    if not _G.ext or not _G.ext.mail then
        return false, "ext.mail not available"
    end
    return _G.ext.mail.send(session_id, envelope)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

XiYuanMail.FLAG = FLAG
XiYuanMail.CONTENT_TYPE = CONTENT_TYPE
XiYuanMail.TRANSFER_ENCODING = TRANSFER_ENCODING

return XiYuanMail
