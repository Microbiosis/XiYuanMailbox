---
--- 汐源邮箱 MIME 模块入口
--- MIME 解析和构建
---

local xiyuan_mime = {}

-- 加载子模块
local parser = require("xiyuan.xiyuan_mime.parser")
local builder = require("xiyuan.xiyuan_mime.builder")

-- 导出子模块
xiyuan_mime.parser = parser
xiyuan_mime.builder = builder

-- ============================================
-- MIME 类型常量
-- ============================================

xiyuan_mime.CONTENT_TYPES = parser.CONTENT_TYPES
xiyuan_mime.TRANSFER_ENCODINGS = parser.TRANSFER_ENCODINGS

-- ============================================
-- 解析函数
-- ============================================

--- 解析 MIME 消息
function xiyuan_mime.parse(raw_message, options)
    return parser.parse(raw_message, options)
end

--- 创建解析器
function xiyuan_mime.create_parser(options)
    return parser.new(options)
end

--- 解析头部
function xiyuan_mime.parse_headers(headers_str)
    local p = parser.new()
    return p:parse_headers(headers_str)
end

--- 获取邮件文本部分
function xiyuan_mime.get_text_part(message)
    local parsed = type(message) == "string" and parser.parse(message) or message

    local function find_text(part)
        if not part then
            return nil
        end

        -- 检查是否是文本
        local ct = part.content_type
        if ct and ct.type == "text" and ct.subtype == "plain" then
            return part.body
        end

        -- 检查 multipart
        if part.parts then
            for _, subpart in ipairs(part.parts) do
                local text = find_text(subpart)
                if text then
                    return text
                end
            end
        end

        return nil
    end

    return find_text(parsed)
end

--- 获取邮件 HTML 部分
function xiyuan_mime.get_html_part(message)
    local parsed = type(message) == "string" and parser.parse(message) or message

    local function find_html(part)
        if not part then
            return nil
        end

        local ct = part.content_type
        if ct and ct.type == "text" and ct.subtype == "html" then
            return part.body
        end

        if part.parts then
            for _, subpart in ipairs(part.parts) do
                local html = find_html(subpart)
                if html then
                    return html
                end
            end
        end

        return nil
    end

    return find_html(parsed)
end

--- 获取附件列表
function xiyuan_mime.get_attachments(message)
    local parsed = type(message) == "string" and parser.parse(message) or message
    local attachments = {}

    local function find_attachments(part)
        if not part then
            return
        end

        local cd = part.content_disposition
        if cd and cd.type == "attachment" then
            table.insert(attachments, {
                filename = cd.params.filename or part.content_type.params.name,
                content_type = part.content_type.type .. "/" .. part.content_type.subtype,
                body = part.body,
                content_id = part.content_id,
            })
        end

        if part.parts then
            for _, subpart in ipairs(part.parts) do
                find_attachments(subpart)
            end
        end
    end

    find_attachments(parsed)
    return attachments
end

-- ============================================
-- 构建函数
-- ============================================

--- 创建 MIME 消息
function xiyuan_mime.create_message(options)
    return builder.message(options)
end

--- 创建多部分消息
function xiyuan_mime.create_multipart(boundary)
    return builder.multipart(boundary)
end

--- 创建文本部分
function xiyuan_mime.create_text_part(text, options)
    return builder.text_part(text, options)
end

--- 创建 HTML 部分
function xiyuan_mime.create_html_part(html, options)
    return builder.html_part(html, options)
end

--- 创建附件部分
function xiyuan_mime.create_attachment(data, filename, content_type)
    return builder.attachment(data, filename, content_type)
end

-- ============================================
-- 快捷方法
-- ============================================

--- 构建简单文本邮件
function xiyuan_mime.build_text_message(options)
    options = options or {}

    local part = builder.text_part(options.text or "", {
        charset = options.charset or "UTF-8",
        encoding = "quoted-printable",
    })

    local msg = builder.message({
        from = options.from,
        to = options.to,
        cc = options.cc,
        subject = options.subject,
        body = part:to_string(),
    })

    return msg:to_string()
end

--- 构建多部分邮件
function xiyuan_mime.build_multipart_message(options)
    options = options or {}

    local mp = builder.multipart()

    -- 添加文本
    if options.text then
        mp:add_text(options.text, {
            charset = options.charset or "UTF-8",
            encoding = "quoted-printable",
        })
    end

    -- 添加 HTML
    if options.html then
        mp:add_html(options.html, {
            charset = options.charset or "UTF-8",
            encoding = "quoted-printable",
        })
    end

    -- 添加附件
    if options.attachments then
        for _, att in ipairs(options.attachments) do
            mp:add_attachment(att.data, att.filename, att.content_type)
        end
    end

    local msg = builder.message({
        from = options.from,
        to = options.to,
        cc = options.cc,
        subject = options.subject,
        multipart = mp,
    })

    return msg:to_string()
end

-- ============================================
-- 工具函数
-- ============================================

--- 检测内容类型
function xiyuan_mime.detect_content_type(data, filename)
    -- 根据扩展名检测
    if filename then
        local ext = filename:match("%.(%w+)$")
        if ext then
            ext = ext:lower()
            local types = {
                txt = "text/plain",
                html = "text/html",
                htm = "text/html",
                xml = "text/xml",
                json = "application/json",
                pdf = "application/pdf",
                zip = "application/zip",
                png = "image/png",
                jpg = "image/jpeg",
                jpeg = "image/jpeg",
                gif = "image/gif",
                mp3 = "audio/mpeg",
                mp4 = "video/mp4",
            }
            if types[ext] then
                return types[ext]
            end
        end
    end

    -- 根据数据检测
    if type(data) == "string" then
        if data:match("^<!DOCTYPE html>") or data:match("^<html>") then
            return "text/html"
        end
        if data:match("^[%w%s%p]+$") then
            return "text/plain"
        end
    end

    return "application/octet-stream"
end

--- 生成 Content-ID
function xiyuan_mime.generate_content_id()
    local xiyuan_string = require("xiyuan.xiyuan_utils").string
    return xiyuan_string.random_string(32)
end

return xiyuan_mime
