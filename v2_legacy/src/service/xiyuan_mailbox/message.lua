---
--- 汐源邮箱邮箱服务 - 消息服务
--- 邮件解析、构建、附件处理等
---

local xiyuan_message_service = {}
local _M = xiyuan_message_service

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Message Service"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_mime = require("xiyuan.xiyuan_mime")
local xiyuan_crypto = require("xiyuan.xiyuan_crypto")
local xiyuan_time = require("xiyuan.xiyuan_utils").time
local xiyuan_string = require("xiyuan.xiyuan_utils").string
local xiyuan_path = require("xiyuan.xiyuan_utils").path

-- ============================================
-- 消息状态
-- ============================================

_M.MESSAGE_STATUS = {
    DRAFT = "draft",
    SENDING = "sending",
    SENT = "sent",
    DELIVERED = "delivered",
    FAILED = "failed",
    RECEIVED = "received",
    READ = "read",
}

-- ============================================
-- 消息类
-- ============================================

local Message = {}
Message.__index = Message

--- 创建消息
function Message.create(data)
    local self = setmetatable({}, Message)

    self.uid = data.uid
    self.message_id = data.message_id
    self.subject = data.subject or ""
    self.from = data.from
    self.to = data.to or {}
    self.cc = data.cc or {}
    self.bcc = data.bcc or {}
    self.date = data.date or os.time()
    self.flags = data.flags or {}

    -- 内容
    self.body_plain = data.body_plain
    self.body_html = data.body_html
    self.attachments = data.attachments or {}

    -- 元数据
    self.size = data.size or 0
    self.folder = data.folder
    self.account_id = data.account_id
    self.thread_id = data.thread_id
    self.in_reply_to = data.in_reply_to
    self.references = data.references or {}

    -- 优先级
    self.priority = data.priority or "normal"  -- low/normal/high

    return self
end

--- 获取纯文本正文
function Message:get_body_plain()
    if self.body_plain then
        return self.body_plain
    end

    if self.body_html then
        -- 简单的 HTML 转纯文本
        return self:_html_to_plain(self.body_html)
    end

    return ""
end

--- 获取 HTML 正文
function Message:get_body_html()
    return self.body_html
end

--- HTML 转纯文本
function Message:_html_to_plain(html)
    if not html then return "" end

    -- 移除脚本和样式
    html = html:gsub("<script[^>]*>.-</script>", "")
    html = html:gsub("<style[^>]*>.-</style>", "")

    -- 替换标签为空格
    html = html:gsub("<br%s*/?>", " ")
    html = html:gsub("</p>", " ")
    html = html:gsub("</div>", " ")
    html = html:gsub("<[^>]+>", "")

    -- 解码 HTML 实体
    html = html:gsub("&nbsp;", " ")
    html = html:gsub("&amp;", "&")
    html = html:gsub("&lt;", "<")
    html = html:gsub("&gt;", ">")
    html = html:gsub("&quot;", '"')

    -- 清理空白
    html = html:gsub("%s+", " ")
    html = xiyuan_string.trim(html)

    return html
end

--- 获取附件列表
function Message:get_attachments()
    return self.attachments or {}
end

--- 检查是否有附件
function Message:has_attachments()
    return self.attachments and #self.attachments > 0
end

--- 获取附件总大小
function Message:get_attachments_size()
    local total = 0
    for _, att in ipairs(self.attachments or {}) do
        total = total + (att.size or 0)
    end
    return total
end

--- 获取摘要
function Message:get_summary(length)
    length = length or 100
    local body = self:get_body_plain()
    if #body > length then
        return body:sub(1, length) .. "..."
    end
    return body
end

--- 是否已读
function Message:is_read()
    return self:_has_flag("\\Seen")
end

--- 是否旗帜
function Message:is_flagged()
    return self:_has_flag("\\Flagged")
end

--- 是否草稿
function Message:is_draft()
    return self:_has_flag("\\Draft")
end

--- 是否已删除
function Message:is_deleted()
    return self:_has_flag("\\Deleted")
end

function Message:_has_flag(flag)
    for _, f in ipairs(self.flags) do
        if f == flag then
            return true
        end
    end
    return false
end

-- ============================================
-- 消息解析
-- ============================================

local MessageParser = {}
MessageParser.__index = MessageParser

--- 创建解析器
function _M.create_parser()
    return setmetatable({}, MessageParser)
end

--- 解析原始邮件
function MessageParser:parse(raw_message, options)
    options = options or {}

    -- 使用 MIME 模块解析
    local parsed = xiyuan_mime.parse(raw_message)

    local message = Message.create({
        message_id = parsed.message_id,
        subject = parsed.subject,
        from = parsed.from,
        to = parsed.to,
        cc = parsed.cc,
        bcc = parsed.bcc,
        date = parsed.date,
        body_plain = parsed.body_plain,
        body_html = parsed.body_html,
        attachments = parsed.attachments,
        size = #raw_message,
        in_reply_to = parsed.in_reply_to,
        references = parsed.references,
    })

    -- 解析信封信息
    if parsed.envelope then
        message.envelope = parsed.envelope
    end

    return message
end

--- 解析邮件头
function MessageParser:parse_headers(raw_message)
    local headers = {}

    -- 提取头部
    local header_end = raw_message:find("\r?\n\r?\n")
    if not header_end then
        header_end = raw_message:find("\n\n")
    end

    if header_end then
        local header_section = raw_message:sub(1, header_end - 1)

        for line in header_section:gmatch("[^\r\n]+") do
            local key, value = line:match("^([^:]+):%s*(.+)$")
            if key then
                key = key:lower()
                -- 可能的折叠头
                if headers[key] then
                    headers[key] = headers[key] .. " " .. value
                else
                    headers[key] = value
                end
            end
        end
    end

    return headers
end

--- 提取地址列表
function MessageParser:parse_address_list(header_value)
    if not header_value then return {} end

    local addresses = {}

    -- 简单解析：Name <email@domain.com> 或 email@domain.com
    for addr in header_value:gmatch('[^,%s]+') do
        addr = xiyuan_string.trim(addr)
        if addr ~= "" then
            local display_name, email = addr:match('^"([^"]+)"%s*<(.+)>$')
            if not display_name then
                display_name, email = addr:match("^(.+)%s*<(.+)>$")
            end
            if not email then
                email = addr
            end

            table.insert(addresses, {
                display_name = display_name,
                email = email,
            })
        end
    end

    return addresses
end

-- ============================================
-- 消息构建
-- ============================================

local MessageBuilder = {}
MessageBuilder.__index = MessageBuilder

--- 创建构建器
function _M.create_builder()
    return setmetatable({}, MessageBuilder)
end

--- 构建消息
function MessageBuilder:build(params)
    params = params or {}

    local message = Message.create({
        subject = params.subject or "",
        from = params.from,
        to = params.to or {},
        cc = params.cc or {},
        bcc = params.bcc or {},
        body_plain = params.body_plain,
        body_html = params.body_html,
        attachments = params.attachments or {},
        priority = params.priority or "normal",
    })

    -- 生成 Message-ID
    if not message.message_id then
        message.message_id = self:_generate_message_id(params.from)
    end

    -- 设置日期
    if not message.date then
        message.date = os.time()
    end

    -- 引用处理
    if params.reply_to then
        message.in_reply_to = params.reply_to
        message.references = params.references or {}
        table.insert(message.references, params.reply_to)
    end

    return message
end

--- 生成 Message-ID
function MessageBuilder:_generate_message_id(from)
    local domain = "localhost"
    if from then
        if type(from) == "table" then
            domain = from.email:match("@(.+)$") or domain
        else
            domain = from:match("@(.+)$") or domain
        end
    end

    local unique = xiyuan_crypto.random_hex(16)
    return string.format("<%s.%s@%s>", os.time(), unique, domain)
end

--- 转换为 MIME
function MessageBuilder:to_mime(message)
    local mime_builder = xiyuan_mime.builder

    local params = {
        from = self:_format_address(message.from),
        to = self:_format_address_list(message.to),
        cc = self:_format_address_list(message.cc),
        subject = message.subject,
        message_id = message.message_id,
        in_reply_to = message.in_reply_to,
        references = message.references,
        date = message.date,
    }

    -- 设置优先级
    if message.priority == "high" then
        params.headers = {
            ["X-Priority"] = "1",
            ["X-MSMail-Priority"] = "High",
        }
    elseif message.priority == "low" then
        params.headers = {
            ["X-Priority"] = "5",
            ["X-MSMail-Priority"] = "Low",
        }
    end

    -- 添加附件
    if message.attachments and #message.attachments > 0 then
        local multipart = mime_builder.create_multipart("mixed")

        -- 正文
        if message.body_html and message.body_plain then
            -- multipart/alternative
            local alternative = mime_builder.create_multipart("alternative")
            alternative:add_text(message.body_plain)
            alternative:add_html(message.body_html)
            multipart:add_part(alternative)
        elseif message.body_html then
            multipart:add_html(message.body_html)
        elseif message.body_plain then
            multipart:add_text(message.body_plain)
        end

        -- 附件
        for _, att in ipairs(message.attachments) do
            multipart:add_attachment(att)
        end

        params.body = multipart
    else
        -- 无附件
        if message.body_html then
            params.body_html = message.body_html
            if message.body_plain then
                params.body_plain = message.body_plain
            end
        else
            params.body_text = message.body_plain or ""
        end
    end

    return mime_builder.build_message(params)
end

--- 格式化地址
function MessageBuilder:_format_address(addr)
    if not addr then return "" end

    if type(addr) == "string" then
        return addr
    end

    if addr.display_name and addr.display_name ~= "" then
        return string.format("%q <%s>", addr.display_name, addr.email)
    end

    return addr.email
end

--- 格式化地址列表
function MessageBuilder:_format_address_list(addrs)
    if not addrs then return {} end

    local result = {}
    for _, addr in ipairs(addrs) do
        table.insert(result, self:_format_address(addr))
    end
    return result
end

-- ============================================
-- 附件处理
-- ============================================

--- 从文件创建附件
function _M.create_attachment_from_file(file_path)
    local name = xiyuan_path.filename(file_path)
    local content, err = xiyuan_path.read_file(file_path)
    if not content then
        return nil, err
    end

    local stat = xiyuan_path.stat(file_path)

    -- 检测 MIME 类型
    local content_type = _M.detect_content_type(name)

    return {
        name = name,
        content_type = content_type,
        data = content,
        size = stat and stat.size or #content,
        encoding = "base64",
    }
end

--- 检测内容类型
function _M.detect_content_type(filename)
    local ext = filename:match("%.([^.]+)$")
    if not ext then
        return "application/octet-stream"
    end

    ext = ext:lower()

    local types = {
        txt = "text/plain",
        text = "text/plain",
        html = "text/html",
        htm = "text/html",
        css = "text/css",
        js = "application/javascript",
        json = "application/json",
        xml = "application/xml",
        pdf = "application/pdf",
        zip = "application/zip",
        gzip = "application/gzip",
        gz = "application/gzip",
        tar = "application/x-tar",
        rar = "application/vnd.rar",
        ["7z"] = "application/x-7z-compressed",
        jpg = "image/jpeg",
        jpeg = "image/jpeg",
        png = "image/png",
        gif = "image/gif",
        bmp = "image/bmp",
        svg = "image/svg+xml",
        ico = "image/x-icon",
        mp3 = "audio/mpeg",
        wav = "audio/wav",
        mp4 = "video/mp4",
        avi = "video/x-msvideo",
        mov = "video/quicktime",
        doc = "application/msword",
        docx = "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        xls = "application/vnd.ms-excel",
        xlsx = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        ppt = "application/vnd.ms-powerpoint",
        pptx = "application/vnd.openxmlformats-officedocument.presentationml.presentation",
    }

    return types[ext] or "application/octet-stream"
end

-- ============================================
-- 会话处理
-- ============================================

--- 获取会话 ID
function _M.get_thread_id(message)
    -- 使用 References 或 In-Reply-To
    if message.references and #message.references > 0 then
        return message.references[1]
    end

    if message.in_reply_to then
        return message.in_reply_to
    end

    -- 生成基于主题的会话 ID
    if message.subject then
        local normalized = message.subject
            :gsub("^Re:%s*", "")
            :gsub("^Fwd:%s*", "")
            :lower()
        return xiyuan_crypto.sha256(normalized)
    end

    return message.message_id
end

--- 检查是否是回复
function _M.is_reply(message)
    return message.in_reply_to ~= nil
end

--- 检查是否是转发
function _M.is_forward(message)
    if not message.subject then
        return false
    end
    return message.subject:match("^Fwd:") ~= nil
end

--- 生成回复前缀
function _M.generate_reply_subject(subject)
    if not subject then
        return "Re: "
    end

    if subject:match("^Re:%s*") then
        return subject
    end

    return "Re: " .. subject
end

--- 生成转发前缀
function _M.generate_forward_subject(subject)
    if not subject then
        return "Fwd: "
    end

    if subject:match("^Fwd:%s*") then
        return subject
    end

    return "Fwd: " .. subject
end

return _M
