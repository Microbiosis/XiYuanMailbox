---
--- SMTP 协议模块
--- 汐源邮箱协议服务层 - SMTP 协议入口
---

local xiyuan_smtp_client = require("protocol.xiyuan_smtp.client")
local xiyuan_utils = require("xiyuan.xiyuan_utils")
local xiyuan_string = require("xiyuan.xiyuan_utils").string

local xiyuan_smtp = {
    -- 版本
    version = "2.0.0",

    -- 客户端类
    Client = xiyuan_smtp_client,

    -- 响应码
    RESPONSE_CODES = xiyuan_smtp_client.RESPONSE_CODES,
    RESPONSE = {
        OK = 250,
        READY = 220,
        AUTH_REQUIRED = 530,
        AUTH_SUCCESS = 235,
        AUTH_CONTINUE = 334,
    },

    -- 认证类型
    AUTH = {
        PLAIN = "plain",
        LOGIN = "login",
        CRAM_MD5 = "cram_md5",
        XOAUTH2 = "xoauth2",
    },

    -- 状态常量
    STATE = xiyuan_smtp_client.STATE,
}

--- 创建 SMTP 客户端
function xiyuan_smtp.create_client(config)
    return xiyuan_smtp_client.new(config)
end

--- 快捷连接并发送
function xiyuan_smtp.quick_send(config, from, to, message)
    local client = xiyuan_smtp_client.new(config)

    -- 连接
    local ok, err = client:connect()
    if not ok then
        return false, err
    end

    -- 认证
    if config.username and config.password then
        ok, err = client:auth(config.username, config.password)
        if not ok then
            client:disconnect()
            return false, err
        end
    elseif config.token then
        ok, err = client:auth(config.username, config.token)
        if not ok then
            client:disconnect()
            return false, err
        end
    end

    -- 发送邮件
    ok, err = client:send(from, to, message)
    if not ok then
        client:disconnect()
        return false, err
    end

    -- 断开
    client:disconnect()

    return true
end

-- ============================================
-- MIME 邮件构建
-- ============================================

local mime_builder = {}

--- 构建简单文本邮件
function mime_builder.text_message(text, charset)
    charset = charset or "UTF-8"
    return {
        headers = {
            ["Content-Type"] = "text/plain; charset=" .. charset,
            ["Content-Transfer-Encoding"] = "quoted-printable",
        },
        body = xiyuan_string.quoted_printable_encode(text),
    }
end

--- 构建 HTML 邮件
function mime_builder.html_message(html, charset)
    charset = charset or "UTF-8"
    return {
        headers = {
            ["Content-Type"] = "text/html; charset=" .. charset,
            ["Content-Transfer-Encoding"] = "quoted-printable",
        },
        body = xiyuan_string.quoted_printable_encode(html),
    }
end

--- 构建多部分邮件
function mime_builder.multipart_message(parts, boundary)
    boundary = boundary or xiyuan_string.random_string(32)
    local headers = {
        ["Content-Type"] = "multipart/alternative; boundary=\"" .. boundary .. "\"",
    }
    local body_lines = {}

    for _, part in ipairs(parts) do
        table.insert(body_lines, "--" .. boundary)
        for k, v in pairs(part.headers or {}) do
            table.insert(body_lines, k .. ": " .. v)
        end
        table.insert(body_lines, "")
        table.insert(body_lines, part.body or "")
    end

    table.insert(body_lines, "--" .. boundary .. "--")

    return {
        headers = headers,
        body = table.concat(body_lines, "\r\n"),
        boundary = boundary,
    }
end

--- 添加附件
function mime_builder.add_attachment(message, attachment, boundary)
    boundary = boundary or xiyuan_string.random_string(32)

    -- 更新 Content-Type
    message.headers["Content-Type"] = "multipart/mixed; boundary=\"" .. boundary .. "\""

    -- 添加附件
    local attachment_lines = {
        "",
        "--" .. boundary,
        "Content-Type: " .. (attachment.content_type or "application/octet-stream") ..
            "; name=\"" .. (attachment.filename or "attachment") .. "\"",
        "Content-Transfer-Encoding: base64",
        "Content-Disposition: attachment; filename=\"" .. (attachment.filename or "attachment") .. "\"",
    }

    if attachment.content_id then
        table.insert(attachment_lines, "Content-ID: <" .. attachment.content_id .. ">")
    end

    table.insert(attachment_lines, "")
    table.insert(attachment_lines, xiyuan_string.base64_encode(attachment.data))

    message.body = message.body .. table.concat(attachment_lines, "\r\n") .. "\r\n--" .. boundary .. "--\r\n"

    return message
end

--- 构建完整邮件
function mime_builder.build_message(options)
    options = xiyuan_utils.table.merge({
        from = nil,
        to = nil,
        cc = nil,
        bcc = nil,
        subject = nil,
        date = nil,
        message_id = nil,
        in_reply_to = nil,
        references = nil,
        text = nil,
        html = nil,
        attachments = {},
        headers = {},
    }, options)

    local parts = {}

    -- 内容部分
    if options.text and options.html then
        -- 多部分替代
        table.insert(parts, mime_builder.text_message(options.text))
        table.insert(parts, mime_builder.html_message(options.html))
    elseif options.text then
        table.insert(parts, mime_builder.text_message(options.text))
    elseif options.html then
        table.insert(parts, mime_builder.html_message(options.html))
    end

    local message
    if #parts > 1 then
        message = mime_builder.multipart_message(parts)
    elseif #parts == 1 then
        message = parts[1]
    else
        message = { headers = {}, body = "" }
    end

    -- 添加通用头
    local headers = {
        ["From"] = options.from,
        ["To"] = options.to,
    }

    if options.cc then
        headers["Cc"] = options.cc
    end

    if options.subject then
        -- Subject 需要使用 quoted-printable 编码
        headers["Subject"] = xiyuan_string.quoted_printable_encode(options.subject)
    end

    if options.date then
        headers["Date"] = options.date
    else
        headers["Date"] = os.date("!%a, %d %b %Y %H:%M:%S +0000")
    end

    if options.message_id then
        headers["Message-ID"] = "<" .. options.message_id .. ">"
    else
        headers["Message-ID"] = "<" .. xiyuan_string.random_string(32) .. "@xiyuan-mail>"
    end

    if options.in_reply_to then
        headers["In-Reply-To"] = "<" .. options.in_reply_to .. ">"
    end

    if options.references then
        headers["References"] = options.references
    end

    -- 合并头
    for k, v in pairs(options.headers) do
        headers[k] = v
    end

    -- 合并到消息
    for k, v in pairs(headers) do
        message.headers[k] = v
    end

    -- 添加附件
    if #options.attachments > 0 then
        message = mime_builder.add_attachment(message, options.attachments[1])
        for i = 2, #options.attachments do
            message = mime_builder.add_attachment(message, options.attachments[i])
        end
    end

    return message
end

--- 邮件转字符串
function mime_builder.message_to_string(message)
    local lines = {}

    -- 添加头
    for k, v in pairs(message.headers) do
        table.insert(lines, k .. ": " .. v)
    end

    table.insert(lines, "")
    table.insert(lines, message.body)

    return table.concat(lines, "\r\n")
end

xiyuan_smtp.mime = mime_builder

-- ============================================
-- 导出
-- ============================================

return xiyuan_smtp
