---
--- 汐源邮箱 MIME 解析器
--- 解析邮件 MIME 结构
---

local xiyuan_mime_parser = {}

-- ============================================
-- MIME 类型常量
-- ============================================

local CONTENT_TYPES = {
    TEXT_PLAIN = "text/plain",
    TEXT_HTML = "text/html",
    MULTIPART_MIXED = "multipart/mixed",
    MULTIPART_ALTERNATIVE = "multipart/alternative",
    MULTIPART_RELATED = "multipart/related",
    MULTIPART_DIGEST = "multipart/digest",
    MESSAGE_RFC822 = "message/rfc822",
    APPLICATION_OCTET_STREAM = "application/octet-stream",
}

xiyuan_mime_parser.CONTENT_TYPES = CONTENT_TYPES

local TRANSFER_ENCODINGS = {
    QUOTED_PRINTABLE = "quoted-printable",
    BASE64 = "base64",
    SEVEN_BIT = "7bit",
    EIGHT_BIT = "8bit",
    BINARY = "binary",
}

xiyuan_mime_parser.TRANSFER_ENCODINGS = TRANSFER_ENCODINGS

-- ============================================
-- 工具函数
-- ============================================

local xiyuan_string = require("xiyuan.xiyuan_utils").string

--- 解析 Content-Type 头
local function parse_content_type(header)
    local content_type = {
        type = CONTENT_TYPES.TEXT_PLAIN,
        subtype = "plain",
        params = {},
    }

    if not header or header == "" then
        return content_type
    end

    -- 解析类型/子类型
    local main_type, rest = header:match("^([^;/]+)%s*;?%s*(.*)$")
    if main_type then
        main_type = main_type:lower():gsub("%s+", "")
        local parts = {}
        for part in main_type:gmatch("[^/]+") do
            table.insert(parts, part)
        end
        if #parts >= 1 then
            content_type.type = parts[1]
            if #parts >= 2 then
                content_type.subtype = parts[2]
            end
        end
    end

    -- 解析参数
    local params_str = rest
    for key, value in params_str:gmatch(';%s*([^=]+)=[""]?([^""]*)[""]?') do
        key = key:lower():gsub("%s+", "")
        content_type.params[key] = value
    end

    return content_type
end

--- 解析 Content-Disposition 头
local function parse_content_disposition(header)
    local disposition = {
        type = "inline",
        params = {},
    }

    if not header or header == "" then
        return disposition
    end

    local dis_type, params_str = header:match("^([^;]+)%s*;%s*(.*)$")
    if dis_type then
        disposition.type = dis_type:lower():gsub("%s+", "")
    end

    for key, value in params_str:gmatch(';%s*([^=]+)=[""]?([^""]*)[""]?') do
        key = key:lower():gsub("%s+", "")
        disposition.params[key] = value
    end

    return disposition
end

--- 解码 Transfer-Encoding
local function decode_content(data, encoding)
    encoding = encoding and encoding:lower() or "7bit"

    if encoding == TRANSFER_ENCODINGS.BASE64 then
        return xiyuan_string.base64_decode(data)
    elseif encoding == TRANSFER_ENCODINGS.QUOTED_PRINTABLE then
        return xiyuan_string.quoted_printable_decode(data)
    else
        return data
    end
end

--- 规范化行尾
local function normalize_line_endings(data)
    return data:gsub("\r\n", "\n"):gsub("\r", "\n")
end

-- ============================================
-- MIME 解析器
-- ============================================

local mime_parser = {}
mime_parser.__index = mime_parser

function mime_parser.new(options)
    local self = setmetatable({}, mime_parser)

    options = options or {}

    self.options = {
        decode_content = options.decode_content ~= false,
        normalize_lines = options.normalize_lines ~= false,
        max_depth = options.max_depth or 10,
    }

    self.current_depth = 0

    return self
end

--- 解析 MIME 消息
function mime_parser:parse(raw_message)
    self.current_depth = 0

    -- 规范化行尾
    local message = raw_message
    if self.options.normalize_lines then
        message = normalize_line_endings(message)
    end

    -- 分离头部和正文
    local headers, body = self:split_headers_body(message)

    -- 解析头部
    local parsed_headers = self:parse_headers(headers)

    -- 解析 MIME 部分
    local parts = self:parse_body(body, parsed_headers)

    return {
        headers = parsed_headers,
        body = parts.body,
        parts = parts.parts,
        raw_body = body,
        raw_message = raw_message,
    }
end

--- 分离头部和正文
function mime_parser:split_headers_body(message)
    local header_end = message:find("\n\n")
    if not header_end then
        return "", message
    end

    -- 处理 Unix 行尾
    if message:sub(header_end - 1, header_end - 1) ~= "\r" then
        return message:sub(1, header_end - 1), message:sub(header_end + 1)
    end

    return message:sub(1, header_end - 1), message:sub(header_end + 1)
end

--- 解析头部
function mime_parser:parse_headers(headers_str)
    local headers = {}
    local current_key = nil
    local current_value = ""

    for line in headers_str:gmatch("[^\n]+") do
        -- 续行
        if line:sub(1, 1) == " " or line:sub(1, 1) == "\t" then
            current_value = current_value .. " " .. line:gsub("^[ \t]+", "")
        else
            -- 保存前一个头部
            if current_key then
                headers[current_key:lower()] = current_value:gsub("%s+$", "")
            end

            -- 解析新头部
            local key, value = line:match("^([^:]+):%s*(.*)")
            if key then
                current_key = key
                current_value = value
            end
        end
    end

    -- 保存最后一个头部
    if current_key then
        headers[current_key:lower()] = current_value:gsub("%s+$", "")
    end

    return headers
end

--- 解析正文
function mime_parser:parse_body(body, headers)
    self.current_depth = self.current_depth + 1

    if self.current_depth > self.options.max_depth then
        return { body = body, parts = {} }
    end

    -- 检查 Content-Type
    local content_type_str = headers["content-type"] or ""
    local content_type = parse_content_type(content_type_str)

    -- 检查是否是 multipart
    if content_type.type:find("^multipart") then
        local boundary = content_type.params["boundary"]
        if not boundary then
            return { body = body, parts = {} }
        end

        return self:parse_multipart(body, boundary, content_type)
    end

    -- 检查消息/rfc822
    if content_type.type == "message" then
        -- 嵌套消息
        return {
            body = body,
            parts = {},
            nested_message = self:parse(body),
        }
    end

    -- 普通部分
    local encoding = headers["content-transfer-encoding"]
    local decoded_body = body

    if self.options.decode_content and encoding then
        decoded_body = decode_content(body, encoding)
    end

    return {
        body = decoded_body,
        parts = {},
    }
end

--- 解析多部分
function mime_parser:parse_multipart(body, boundary, content_type)
    local parts = {}

    -- 构建边界
    local start_boundary = "--" .. boundary
    local end_boundary = start_boundary .. "--"

    -- 分割部分
    local current_part = {}

    for line in body:gmatch("[^\n]*\n?") do
        if line:sub(1, #start_boundary) == start_boundary then
            -- 处理前一个部分
            if #current_part > 0 then
                local part_body = table.concat(current_part, "\n"):gsub("\n$", "")
                table.insert(parts, part_body)
                current_part = {}
            end

            -- 检查是否是结束边界
            if line:sub(#start_boundary + 1, #start_boundary + 2) == "--" then
                break
            end
        else
            table.insert(current_part, line)
        end
    end

    -- 处理最后一个部分
    if #current_part > 0 then
        local part_body = table.concat(current_part, "\n"):gsub("\n$", "")
        table.insert(parts, part_body)
    end

    -- 解析每个部分
    local parsed_parts = {}
    for i, part_body in ipairs(parts) do
        local part_headers, part_content = self:split_headers_body(part_body)
        local part_header_list = self:parse_headers(part_headers)
        local parsed = self:parse_body(part_content, part_header_list)

        table.insert(parsed_parts, {
            headers = part_header_list,
            body = parsed.body,
            content_type = parse_content_type(part_header_list["content-type"]),
            content_disposition = parse_content_disposition(part_header_list["content-disposition"]),
            parts = parsed.parts,
        })
    end

    return {
        body = nil,
        parts = parsed_parts,
        content_type = content_type,
    }
end

-- ============================================
-- 工厂函数
-- ============================================

function xiyuan_mime_parser.new(options)
    return mime_parser.new(options)
end

function xiyuan_mime_parser.parse(raw_message, options)
    local parser = mime_parser.new(options)
    return parser:parse(raw_message)
end

return xiyuan_mime_parser
