--[[
  xiyuan_mime/content.lua - MIME 内容类型

  提供 MIME 内容类型解析和处理
]]

local Content = {}
Content.__index = Content

-- 标准 MIME 类型映射
local MIME_TYPES = {
    -- 文本类型
    ["text/plain"] = "txt",
    ["text/html"] = "html",
    ["text/css"] = "css",
    ["text/csv"] = "csv",
    ["text/xml"] = "xml",
    ["text/javascript"] = "js",

    -- 图像类型
    ["image/jpeg"] = "jpg",
    ["image/png"] = "png",
    ["image/gif"] = "gif",
    ["image/webp"] = "webp",
    ["image/svg+xml"] = "svg",
    ["image/bmp"] = "bmp",
    ["image/tiff"] = "tiff",

    -- 音频类型
    ["audio/mpeg"] = "mp3",
    ["audio/wav"] = "wav",
    ["audio/ogg"] = "ogg",
    ["audio/webm"] = "weba",
    ["audio/aac"] = "aac",

    -- 视频类型
    ["video/mp4"] = "mp4",
    ["video/webm"] = "webm",
    ["video/ogg"] = "ogv",
    ["video/x-msvideo"] = "avi",

    -- 应用类型
    ["application/json"] = "json",
    ["application/xml"] = "xml",
    ["application/pdf"] = "pdf",
    ["application/zip"] = "zip",
    ["application/gzip"] = "gz",
    ["application/x-tar"] = "tar",
    ["application/x-rar-compressed"] = "rar",
    ["application/octet-stream"] = "bin",

    -- Office 类型
    ["application/msword"] = "doc",
    ["application/vnd.openxmlformats-officedocument.wordprocessingml.document"] = "docx",
    ["application/vnd.ms-excel"] = "xls",
    ["application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"] = "xlsx",
    ["application/vnd.ms-powerpoint"] = "ppt",
    ["application/vnd.openxmlformats-officedocument.presentationml.presentation"] = "pptx",

    -- 邮件类型
    ["message/rfc822"] = "eml",
    ["message/global"] = "eml",
    ["message/global-delivery-status"] = "dsn",
    ["message/disposition-notification"] = "mdn",
}

-- 文本子类型
local TEXT_SUBTYPES = {
    "plain", "html", "css", "csv", "xml", "javascript",
    " Enriched", " richtext", "tab-separated-values",
}

-- 创建内容类型
function Content.new(headers)
    local self = setmetatable({}, Content)

    self.type = "text/plain"
    self.boundary = nil
    self.charset = "UTF-8"
    self.name = nil
    self.format = nil
    self.filename = nil
    self.creation_date = nil
    self.modification_date = nil
    self.read_date = nil
    self.size = nil

    -- 解析 headers
    if headers then
        self:_parse(headers)
    end

    return self
end

-- 解析 Content-Type header
function Content:_parse(content_type)
    if not content_type then
        return
    end

    -- 解析主类型和子类型
    local main_type, subtype = content_type:match("^%s*([^/]+)/%s*([^/;]+)")
    if main_type and subtype then
        self.type = main_type:lower() .. "/" .. subtype:lower()
    else
        self.type = content_type:lower()
    end

    -- 解析参数
    for key, value in content_type:gmatch(';%s*([^=]+)=[""]?([^""]*)[""]?') do
        key = key:lower():gsub("%s+", "")

        if key == "boundary" then
            self.boundary = value
        elseif key == "charset" then
            self.charset = value:upper()
        elseif key == "name" then
            self.name = value
        elseif key == "format" then
            self.format = value:lower()
        elseif key == "filename" then
            self.filename = self:_decode_rfc2231(value)
        elseif key == "creation-date" then
            self.creation_date = self:_parse_date(value)
        elseif key == "modification-date" then
            self.modification_date = self:_parse_date(value)
        elseif key == "read-date" then
            self.read_date = self:_parse_date(value)
        elseif key == "size" then
            self.size = tonumber(value)
        end
    end
end

-- 解码 RFC 2231 编码的值
function Content:_decode_rfc2231(value)
    -- 检查是否是 RFC 2231 编码
    local encoding, charset, language, encoded_value = value:match("^([^']*)'([^']*)'([^']*)$")

    if encoded_value then
        local encoded_str = encoded_value:gsub("%%(%x%x)", function(hex)
            return string.char(tonumber(hex, 16))
        end)

        if encoding:lower() == "utf-8" or encoding == "" then
            return encoded_str
        end

        -- 其他编码需要转换
        return encoded_str
    end

    return value
end

-- 解析日期
function Content:_parse_date(date_str)
    -- 简单的日期解析实现
    return date_str
end

-- 获取 MIME 类型
function Content:get_type()
    return self.type
end

-- 获取主类型
function Content:get_main_type()
    return self.type:match("^([^/]+)/")
end

-- 获取子类型
function Content:get_subtype()
    return self.type:match("/(.+)$")
end

-- 是否是文本类型
function Content:is_text()
    return self:get_main_type() == "text"
end

-- 是否是 multipart 类型
function Content:is_multipart()
    return self:get_main_type() == "multipart"
end

-- 是否是消息类型
function Content:is_message()
    return self:get_main_type() == "message"
end

-- 是否是 application 类型
function Content:is_application()
    return self:get_main_type() == "application"
end

-- 是否是二进制类型
function Content:is_binary()
    local main = self:get_main_type()
    return main == "image" or main == "audio" or main == "video"
end

-- 根据文件名推断 MIME 类型
function Content.guess_type(filename)
    if not filename then
        return "application/octet-stream"
    end

    local ext = filename:match("%.([^.]+)$")
    if not ext then
        return "application/octet-stream"
    end

    ext = ext:lower()

    -- 先在标准映射中查找
    for mime_type, mime_ext in pairs(MIME_TYPES) do
        if mime_ext == ext then
            return mime_type
        end
    end

    -- 常见扩展名直接映射
    local ext_map = {
        jpg = "image/jpeg",
        jpeg = "image/jpeg",
        png = "image/png",
        gif = "image/gif",
        bmp = "image/bmp",
        webp = "image/webp",
        svg = "image/svg+xml",
        ico = "image/x-icon",

        mp3 = "audio/mpeg",
        wav = "audio/wav",
        ogg = "audio/ogg",
        m4a = "audio/mp4",
        flac = "audio/flac",

        mp4 = "video/mp4",
        webm = "video/webm",
        avi = "video/x-msvideo",
        mkv = "video/x-matroska",
        mov = "video/quicktime",

        html = "text/html",
        htm = "text/html",
        css = "text/css",
        js = "text/javascript",
        json = "application/json",
        xml = "application/xml",
        txt = "text/plain",
        csv = "text/csv",
        md = "text/markdown",

        pdf = "application/pdf",
        zip = "application/zip",
        gz = "application/gzip",
        tar = "application/x-tar",
        rar = "application/x-rar-compressed",
        "7z" = "application/x-7z-compressed",

        doc = "application/msword",
        docx = "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        xls = "application/vnd.ms-excel",
        xlsx = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        ppt = "application/vnd.ms-powerpoint",
        pptx = "application/vnd.openxmlformats-officedocument.presentationml.presentation",

        eml = "message/rfc822",
        msg = "application/vnd.ms-outlook",
    }

    return ext_map[ext] or "application/octet-stream"
end

-- 根据 MIME 类型获取扩展名
function Content.guess_extension(mime_type)
    if not mime_type then
        return ".bin"
    end

    mime_type = mime_type:lower()

    -- 直接查找
    if MIME_TYPES[mime_type] then
        return "." .. MIME_TYPES[mime_type]
    end

    -- 模糊匹配
    for type, ext in pairs(MIME_TYPES) do
        if type:find(mime_type:gsub("%+xml$", ""), 1, true) then
            return "." .. ext
        end
    end

    -- 常见 MIME 类型
    local type_ext_map = {
        ["text/plain"] = ".txt",
        ["text/html"] = ".html",
        ["text/css"] = ".css",
        ["text/javascript"] = ".js",
        ["application/json"] = ".json",
        ["application/xml"] = ".xml",
        ["application/pdf"] = ".pdf",
        ["image/jpeg"] = ".jpg",
        ["image/png"] = ".png",
        ["image/gif"] = ".gif",
        ["audio/mpeg"] = ".mp3",
        ["video/mp4"] = ".mp4",
    }

    return type_ext_map[mime_type] or ".bin"
end

-- 从 Content-Type 构建 header 字符串
function Content:to_string()
    local parts = { self.type }

    if self.charset and self:is_text() then
        table.insert(parts, string.format("charset=%s", self.charset))
    end

    if self.boundary then
        table.insert(parts, string.format("boundary=\"%s\"", self.boundary))
    end

    if self.name then
        table.insert(parts, string.format("name=\"%s\"", self.name))
    end

    if self.filename then
        table.insert(parts, string.format("filename=\"%s\"", self.filename))
    end

    if self.format then
        table.insert(parts, string.format("format=%s", self.format))
    end

    if self.creation_date then
        table.insert(parts, string.format("creation-date=\"%s\"", self.creation_date))
    end

    return table.concat(parts, ";\n ")
end

-- 创建 multipart Content-Type
function Content.multipart(subtype, boundary)
    local content = Content.new()
    content.type = "multipart/" .. subtype
    content.boundary = boundary or Content.generate_boundary()
    return content
end

-- 生成 multipart boundary
function Content.generate_boundary()
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    local boundary = "----=_Part_"

    math.randomseed(os.time())

    for i = 1, 24 do
        boundary = boundary .. chars:sub(math.random(1, #chars), math.random(1, #chars))
    end

    return boundary
end

return Content
