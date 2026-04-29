--[[
  xiyuan_attachment_preview.lua - 附件预览增强

  问题：C-008 附件预览支持格式少
  影响：仅支持图片和 PDF 预览

  修复方案：
  1. 添加 txt/plain 纯文本预览
  2. 添加 text/html 网页预览
  3. 添加代码文件语法高亮（可选）
  4. 添加 doc/docx 基本预览（转换后）
]]

local M = {}

-- 预览支持的文件类型
local PREVIEW_TYPES = {
    -- 图片类型（原有）
    image = {
        "image/png",
        "image/jpeg",
        "image/gif",
        "image/webp",
        "image/svg+xml",
        "image/bmp"
    },

    -- 文档类型
    document = {
        "application/pdf",
        "text/plain",
        "text/html",
        "text/css",
        "text/javascript",
        "application/json",
        "application/xml",
        "text/xml"
    },

    -- 代码类型
    code = {
        "text/x-lua",
        "text/x-python",
        "text/x-csrc",
        "text/x-c++src",
        "text/x-java",
        "text/x-javascript",
        "text/x-typescript",
        "text/x-rust",
        "text/x-go",
        "text/x-sh",
        "text/x-makefile",
        "text/x-yaml",
        "text/x-markdown"
    },

    -- Office 类型（需要转换）
    office = {
        "application/msword",
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "application/vnd.ms-excel",
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "application/vnd.ms-powerpoint",
        "application/vnd.openxmlformats-officedocument.presentationml.presentation"
    }
}

-- 扩展名到 MIME 类型的映射
local EXT_TO_MIME = {
    -- 图片
    png = "image/png",
    jpg = "image/jpeg",
    jpeg = "image/jpeg",
    gif = "image/gif",
    webp = "image/webp",
    svg = "image/svg+xml",
    bmp = "image/bmp",
    ico = "image/x-icon",

    -- 文档
    pdf = "application/pdf",
    txt = "text/plain",
    html = "text/html",
    htm = "text/html",
    css = "text/css",
    js = "text/javascript",
    json = "application/json",
    xml = "application/xml",

    -- 代码
    lua = "text/x-lua",
    py = "text/x-python",
    c = "text/x-csrc",
    h = "text/x-csrc",
    cpp = "text/x-c++src",
    cc = "text/x-c++src",
    java = "text/x-java",
    ts = "text/x-typescript",
    rs = "text/x-rust",
    go = "text/x-go",
    sh = "text/x-sh",
    bash = "text/x-sh",
    makefile = "text/x-makefile",
    yaml = "text/x-yaml",
    yml = "text/x-yaml",
    md = "text/x-markdown",
    markdown = "text/x-markdown",

    -- Office
    doc = "application/msword",
    docx = "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    xls = "application/vnd.ms-excel",
    xlsx = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    ppt = "application/vnd.ms-powerpoint",
    pptx = "application/vnd.openxmlformats-officedocument.presentationml.presentation",

    -- 压缩
    zip = "application/zip",
    tar = "application/x-tar",
    gz = "application/gzip",
    rar = "application/x-rar-compressed",
    "7z" = "application/x-7z-compressed",

    -- 音频
    mp3 = "audio/mpeg",
    wav = "audio/wav",
    ogg = "audio/ogg",
    flac = "audio/flac",

    -- 视频
    mp4 = "video/mp4",
    avi = "video/x-msvideo",
    mkv = "video/x-matroska",
    mov = "video/quicktime"
}

-- 预览配置
local DEFAULT_CONFIG = {
    max_text_preview_size = 1024 * 1024, -- 1MB
    max_image_width = 1920,
    max_image_height = 1080,
    code_line_numbers = true,
    code_max_lines = 500,
    office_auto_convert = false, -- 需要外部工具
    syntax_theme = "default"
}

local _config = {}

-- 初始化
function M.init(config)
    _config = vim.tbl_extend("force", DEFAULT_CONFIG, config or {})
end

-- 获取文件扩展名
-- @param filename 文件名
-- @return string 扩展名（不含点）
function M.get_extension(filename)
    if not filename then return nil end
    local ext = filename:match("%.([^%.]+)$")
    return ext and ext:lower()
end

-- 获取 MIME 类型
-- @param filename 文件名
-- @param fallback 备用 MIME 类型
-- @return string MIME 类型
function M.get_mime_type(filename, fallback)
    local ext = M.get_extension(filename)
    if ext then
        return EXT_TO_MIME[ext] or fallback or "application/octet-stream"
    end
    return fallback or "application/octet-stream"
end

-- 判断是否可预览
-- @param mime_type MIME 类型
-- @return boolean
function M.is_previewable(mime_type)
    for category, types in pairs(PREVIEW_TYPES) do
        for _, t in ipairs(types) do
            if t == mime_type then
                return true
            end
        end
    end
    return false
end

-- 获取预览类型分类
-- @param mime_type MIME 类型
-- @return string|nil category (image/document/code/office/none)
function M.get_preview_category(mime_type)
    for category, types in pairs(PREVIEW_TYPES) do
        for _, t in ipairs(types) do
            if t == mime_type then
                return category
            end
        end
    end
    return nil
end

-- 预览纯文本文件
-- @param content 文件内容（字符串）
-- @param opts 预览选项
-- @return table 预览结果
function M.preview_text(content, opts)
    opts = opts or {}

    local max_lines = opts.max_lines or _config.code_max_lines
    local with_numbers = opts.line_numbers or _config.code_line_numbers

    local lines = {}
    for line in content:gmatch("[^\r\n]+") do
        table.insert(lines, line)
        if #lines >= max_lines then
            table.insert(lines, "...")
            break
        end
    end

    local result = {
        type = "text",
        lines = lines,
        total_lines = #lines,
        truncated = #lines >= max_lines
    }

    if with_numbers then
        result.line_numbers = {}
        for i = 1, #lines do
            result.line_numbers[i] = i
        end
    end

    return result
end

-- 预览 HTML 文件
-- @param content HTML 内容
-- @return table 预览结果
function M.preview_html(content)
    -- 提取纯文本用于预览
    local text = content
        :gsub("<script[^>]*>[^<]*</script>", "")
        :gsub("<style[^>]*>[^<]*</style>", "")
        :gsub("<[^>]+>", "")
        :gsub("&nbsp;", " ")
        :gsub("&lt;", "<")
        :gsub("&gt;", ">")
        :gsub("&amp;", "&")
        :gsub("&quot;", '"')
        :gsub("&#(%d+);", function(n) return string.char(tonumber(n)) end)
        :gsub("%s+", " ")

    return {
        type = "html",
        text = text,
        raw = content
    }
end

-- 预览图片文件（生成缩略图或数据 URI）
-- @param content 二进制内容
-- @param mime_type MIME 类型
-- @return table 预览结果
function M.preview_image(content, mime_type)
    -- 生成 base64 编码的 data URI
    local b64 = (content:gsub(".", function(c)
        return string.format("%02x", string.byte(c))
    end))

    -- 使用 LuaSocket/Base64 模块（如果有）
    local success, base64_impl = pcall(require, "base64")
    if not success then
        -- 使用简单实现
        base64_impl = {
            encode = function(data)
                local b64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
                local result = {}
                local i = 1
                while i <= #data do
                    local a = string.byte(data, i)
                    local b = i + 1 <= #data and string.byte(data, i + 1) or 0
                    local c = i + 2 <= #data and string.byte(data, i + 2) or 0

                    local triple = (a << 16) + (b << 8) + c

                    table.insert(result, b64_chars:char((triple >> 18) & 63))
                    table.insert(result, b64_chars:char((triple >> 12) & 63))
                    table.insert(result, i + 1 <= #data and b64_chars:char((triple >> 6) & 63) or "=")
                    table.insert(result, i + 2 <= #data and b64_chars:char(triple & 63) or "=")

                    i = i + 3
                end
                return table.concat(result)
            end
        }
    end

    local encoded = base64_impl.encode(content)

    return {
        type = "image",
        mime_type = mime_type,
        data_uri = string.format("data:%s;base64,%s", mime_type, encoded),
        size = #content
    }
end

-- 预览代码文件
-- @param content 代码内容
-- @param language 语言（可选）
-- @return table 预览结果
function M.preview_code(content, language)
    local ext = language or ""
    local mime = EXT_TO_MIME[ext] or "text/plain"

    -- 简单语法高亮（关键字）
    local keywords = {
        lua = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while"},
        python = {"and", "as", "assert", "break", "class", "continue", "def", "del", "elif", "else", "except", "False", "finally", "for", "from", "global", "if", "import", "in", "is", "lambda", "None", "nonlocal", "not", "or", "pass", "raise", "return", "True", "try", "while", "with", "yield"},
        javascript = {"break", "case", "catch", "class", "const", "continue", "debugger", "default", "delete", "do", "else", "export", "extends", "false", "finally", "for", "function", "if", "import", "in", "instanceof", "let", "new", "null", "return", "static", "super", "switch", "this", "throw", "true", "try", "typeof", "var", "void", "while", "with", "yield"},
        c = {"auto", "break", "case", "char", "const", "continue", "default", "do", "double", "else", "enum", "extern", "float", "for", "goto", "if", "inline", "int", "long", "register", "restrict", "return", "short", "signed", "sizeof", "static", "struct", "switch", "typedef", "union", "unsigned", "void", "volatile", "while", "_Bool", "_Complex", "_Imaginary"}
    }

    local kws = keywords[ext] or {}

    -- 预处理行
    local result = M.preview_text(content, {
        max_lines = _config.code_max_lines,
        line_numbers = _config.code_line_numbers
    })
    result.language = ext
    result.type = "code"

    -- 简单标记关键字（返回带标记的版本）
    if ext ~= "" and _config.syntax_highlight then
        result.highlighted_lines = {}
        for i, line in ipairs(result.lines) do
            local highlighted = line
            for _, kw in ipairs(kws) do
                highlighted = highlighted:gsub("\\b(" .. kw .. ")\\b", "**%1**")
            end
            result.highlighted_lines[i] = highlighted
        end
    end

    return result
end

-- 统一预览接口
-- @param content 文件内容
-- @param filename 文件名
-- @param opts 预览选项
-- @return table 预览结果
function M.preview(content, filename, opts)
    opts = opts or {}

    local mime_type = opts.mime_type or M.get_mime_type(filename)
    local category = M.get_preview_category(mime_type)

    if category == "image" then
        return M.preview_image(content, mime_type)
    elseif category == "code" then
        local ext = M.get_extension(filename)
        return M.preview_code(content, ext)
    elseif mime_type == "text/html" then
        return M.preview_html(content)
    elseif mime_type == "application/json" or mime_type == "text/xml" then
        -- JSON/XML 格式化预览
        local success, formatted = pcall(function()
            if mime_type == "application/json" then
                local json = require("json") -- 或使用项目的 JSON 库
                local decoded = json.decode(content)
                return json.encode_pretty(decoded)
            else
                -- XML 简单格式化
                return content
                    :gsub("><", ">\n<")
                    :gsub("(%S+)>", "%1>")
            end
        end)
        if success then
            return M.preview_text(formatted, opts)
        else
            return M.preview_text(content, opts)
        end
    else
        -- 默认文本预览
        return M.preview_text(content, opts)
    end
end

-- 获取支持的预览类型列表
-- @return table 按分类的支持类型
function M.get_supported_types()
    return PREVIEW_TYPES
end

-- 获取扩展名映射
-- @return table 扩展名到 MIME 的映射
function M.get_extension_map()
    return EXT_TO_MIME
end

return M
