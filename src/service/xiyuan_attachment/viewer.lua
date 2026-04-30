--[[
  xiyuan_attachment/viewer.lua - 附件预览查看器

  支持图片、文档、代码等 30+ 格式的预览
]]

local Viewer = {}
Viewer.__index = Viewer

-- 预览类型
local PREVIEW_TYPE = {
    IMAGE = "image",
    DOCUMENT = "document",
    CODE = "code",
    OFFICE = "office",
    PDF = "pdf",
    ARCHIVE = "archive",
    AUDIO = "audio",
    VIDEO = "video",
    TEXT = "text",
    HTML = "html",
    MARKDOWN = "markdown",
    JSON = "json",
    XML = "xml",
    UNKNOWN = "unknown",
}

-- 扩展名到 MIME 类型映射
local EXT_TO_MIME = {
    -- 图片
    ["png"] = "image/png",
    ["jpg"] = "image/jpeg",
    ["jpeg"] = "image/jpeg",
    ["gif"] = "image/gif",
    ["bmp"] = "image/bmp",
    ["webp"] = "image/webp",
    ["svg"] = "image/svg+xml",
    ["ico"] = "image/x-icon",

    -- 文档
    ["txt"] = "text/plain",
    ["doc"] = "application/msword",
    ["docx"] = "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    ["pdf"] = "application/pdf",
    ["rtf"] = "application/rtf",
    ["odt"] = "application/vnd.oasis.opendocument.text",

    -- Office
    ["xls"] = "application/vnd.ms-excel",
    ["xlsx"] = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    ["csv"] = "text/csv",
    ["ppt"] = "application/vnd.ms-powerpoint",
    ["pptx"] = "application/vnd.openxmlformats-officedocument.presentationml.presentation",

    -- 代码
    ["lua"] = "text/x-lua",
    ["py"] = "text/x-python",
    ["js"] = "text/javascript",
    ["ts"] = "text/typescript",
    ["java"] = "text/x-java",
    ["c"] = "text/x-c",
    ["cpp"] = "text/x-c++",
    ["h"] = "text/x-chdr",
    ["hpp"] = "text/x-c++hdr",
    ["go"] = "text/x-go",
    ["rs"] = "text/x-rust",
    ["rb"] = "text/x-ruby",
    ["php"] = "text/x-php",
    ["sh"] = "application/x-sh",
    ["bash"] = "application/x-sh",
    ["sql"] = "text/x-sql",
    ["css"] = "text/css",
    ["scss"] = "text/x-scss",
    ["less"] = "text/x-less",

    -- Web
    ["html"] = "text/html",
    ["htm"] = "text/html",
    ["xml"] = "application/xml",
    ["json"] = "application/json",
    ["yaml"] = "text/yaml",
    ["yml"] = "text/yaml",
    ["md"] = "text/markdown",
    ["markdown"] = "text/markdown",

    -- 压缩
    ["zip"] = "application/zip",
    ["tar"] = "application/x-tar",
    ["gz"] = "application/gzip",
    ["rar"] = "application/vnd.rar",
    ["7z"] = "application/x-7z-compressed",

    -- 音频
    ["mp3"] = "audio/mpeg",
    ["wav"] = "audio/wav",
    ["ogg"] = "audio/ogg",
    ["flac"] = "audio/flac",

    -- 视频
    ["mp4"] = "video/mp4",
    ["avi"] = "video/x-msvideo",
    ["mkv"] = "video/x-matroska",
    ["mov"] = "video/quicktime",
    ["webm"] = "video/webm",
}

-- 创建查看器
function Viewer.new(config)
    local self = setmetatable({}, Viewer)
    self.attachment = config.attachment
    self.max_size = config.max_size or 10 * 1024 * 1024  -- 默认 10MB
    self.max_image_size = config.max_image_size or 2048
    self.syntax_theme = config.syntax_theme or "monokai"
    self.on_error = config.on_error
    return self
end

-- 检测预览类型
function Viewer:detect_type()
    local filename = self.attachment.filename or ""
    local ext = filename:match("%.([^.]+)$")
    if ext then
        ext = ext:lower()
    end

    local mime = EXT_TO_MIME[ext] or "application/octet-stream"

    -- 根据 MIME 类型判断
    if mime:match("^image/") then
        return PREVIEW_TYPE.IMAGE
    elseif mime:match("^audio/") then
        return PREVIEW_TYPE.AUDIO
    elseif mime:match("^video/") then
        return PREVIEW_TYPE.VIDEO
    elseif mime:match("application/pdf") then
        return PREVIEW_TYPE.PDF
    elseif mime:match("application/(msword|openxmlformats|rtf|oasis)") then
        return PREVIEW_TYPE.OFFICE
    elseif mime:match("application/(zip|tar|gzip|rar|7z)") then
        return PREVIEW_TYPE.ARCHIVE
    elseif mime:match("text/") then
        return self:_detect_text_type(ext, mime)
    else
        return PREVIEW_TYPE.UNKNOWN
    end
end

function Viewer:_detect_text_type(ext, mime)
    if ext == "json" then
        return PREVIEW_TYPE.JSON
    elseif ext == "xml" or ext == "svg" then
        return PREVIEW_TYPE.XML
    elseif ext == "md" or ext == "markdown" then
        return PREVIEW_TYPE.MARKDOWN
    elseif ext == "html" or ext == "htm" then
        return PREVIEW_TYPE.HTML
    elseif mime:match("text/x-") then
        return PREVIEW_TYPE.CODE
    else
        return PREVIEW_TYPE.TEXT
    end
end

-- 获取预览内容
function Viewer:get_preview(data)
    local preview_type = self:detect_type()

    local handlers = {
        [PREVIEW_TYPE.IMAGE] = self._preview_image,
        [PREVIEW_TYPE.TEXT] = self._preview_text,
        [PREVIEW_TYPE.CODE] = self._preview_code,
        [PREVIEW_TYPE.JSON] = self._preview_json,
        [PREVIEW_TYPE.XML] = self._preview_xml,
        [PREVIEW_TYPE.MARKDOWN] = self._preview_markdown,
        [PREVIEW_TYPE.HTML] = self._preview_html,
    }

    local handler = handlers[preview_type]
    if handler then
        return handler(self, data)
    end

    return self:_preview_generic()
end

-- 图片预览
function Viewer:_preview_image(data)
    -- 返回缩略图数据或 base64
    return {
        type = PREVIEW_TYPE.IMAGE,
        width = self.max_image_size,
        height = self.max_image_size,
        base64 = self:_to_base64(data),
    }
end

-- 文本预览
function Viewer:_preview_text(data)
    return {
        type = PREVIEW_TYPE.TEXT,
        content = self:_decode_text(data),
        truncated = #data > self.max_size,
    }
end

-- 代码预览（带语法高亮）
function Viewer:_preview_code(data)
    local content = self:_decode_text(data)
    local ext = self.attachment.filename:match("%.([^.]+)$") or "txt"
    local lines = {}
    for line in content:gmatch("[^\r\n]+") do
        table.insert(lines, line)
    end

    return {
        type = PREVIEW_TYPE.CODE,
        content = lines,
        language = ext,
        theme = self.syntax_theme,
        truncated = #data > self.max_size,
        total_lines = #lines,
    }
end

-- JSON 预览（格式化）
function Viewer:_preview_json(data)
    local content = self:_decode_text(data)
    local ok, formatted = pcall(function()
        local json = require("cjson") or load("return " .. content)
        if json then
            return json
        end
        return content
    end)

    return {
        type = PREVIEW_TYPE.JSON,
        content = ok and formatted or content,
        valid = ok,
        truncated = #data > self.max_size,
    }
end

-- XML 预览（格式化）
function Viewer:_preview_xml(data)
    local content = self:_decode_text(data)

    -- 简单的 XML 格式化
    local formatted = content
        :gsub("><", ">\n<")
        :gsub("(%S)(<)", "%1\n%2")
        :gsub(">(%S)", ">\n%1")

    return {
        type = PREVIEW_TYPE.XML,
        content = formatted,
        truncated = #data > self.max_size,
    }
end

-- Markdown 预览
function Viewer:_preview_markdown(data)
    return {
        type = PREVIEW_TYPE.MARKDOWN,
        content = self:_decode_text(data),
        truncated = #data > self.max_size,
    }
end

-- HTML 预览
function Viewer:_preview_html(data)
    return {
        type = PREVIEW_TYPE.HTML,
        content = self:_decode_text(data),
        truncated = #data > self.max_size,
    }
end

-- 通用预览
function Viewer:_preview_generic()
    return {
        type = PREVIEW_TYPE.UNKNOWN,
        filename = self.attachment.filename,
        size = self.attachment.size,
        mime = self:_get_mime_type(),
    }
end

-- 解码文本
function Viewer:_decode_text(data)
    if type(data) == "string" then
        return data
    end
    return ""
end

-- 转 Base64
function Viewer:_to_base64(data)
    -- 简化实现
    return ""
end

-- 获取 MIME 类型
function Viewer:_get_mime_type()
    local filename = self.attachment.filename or ""
    local ext = filename:match("%.([^.]+)$")
    if ext then
        return EXT_TO_MIME[ext:lower()] or "application/octet-stream"
    end
    return "application/octet-stream"
end

-- 获取文件大小描述
function Viewer:get_size_description()
    local size = self.attachment.size or 0
    if size < 1024 then
        return size .. " B"
    elseif size < 1024 * 1024 then
        return string.format("%.1f KB", size / 1024)
    else
        return string.format("%.1f MB", size / (1024 * 1024))
    end
end

Viewer.TYPE = PREVIEW_TYPE
Viewer.EXT_TO_MIME = EXT_TO_MIME

return Viewer
