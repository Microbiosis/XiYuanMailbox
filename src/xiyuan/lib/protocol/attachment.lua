--[[
    Attachment Processing Module
    附件处理模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Handles email attachment encoding and decoding
    处理邮件附件的编码和解码
]]
local _M = {}
-- 路径分隔符
local sep = package.config:sub(1, 1)
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
-- Security utilities module / 安全工具模块
local common = require("xiyuan.lib.utils.common")
--[[
    Validate file path for attachment operations
    验证附件操作的文件路径
    @param filepath string File path / 文件路径
    @return boolean Is valid / 是否有效
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
local function validate_attachment_path(filepath)
    if not filepath or type(filepath) ~= "string" then
        return false, "Invalid filepath"
    end

    -- Check for path traversal attempts / 检查路径遍历尝试
    if filepath:match("%.%./") or filepath:match("^%.%.") then
        return false, "Path traversal detected"
    end

    -- Check for dangerous characters / 检查危险字符
    if filepath:match("[<>:\"|?*]") then
        return false, "Dangerous characters in path"
    end

    -- Validate with common module / 使用common模块验证
    local valid, err = common.validate_path(filepath)
    if not valid then
        return false, "Path validation failed: " .. (err or "unknown")
    end

    return true, nil
end
--[[
    Create new attachment / 创建新附件
    @param info table Attachment info / 附件信息
    @return table Attachment object / 附件对象
    Author: Microbiosis (明微)
]]
function Attachment.new(info)
    local instance = setmetatable({}, Attachment)
    instance.filename = info.filename or "unknown"
    instance.content_type = info.content_type or "application/octet-stream"
    instance.content = info.content or ""
    instance.size = #instance.content
    instance.checksum = nil
    instance.disposition = info.disposition or "attachment"
    instance.headers = info.headers or {}
    instance.cid = info.cid  -- Content-ID for inline images
    return instance
end
--[[
    Get safe filename / 获取安全文件名
    @return string Safe filename / 安全文件名
    Author: Microbiosis (明微)
]]
function Attachment.get_safe_filename(self)
    local filename = self.filename

    -- Remove path separators / 移除路径分隔符
    filename = filename:gsub("[" .. sep .. "/\\]", "")

    -- Remove dangerous characters / 移除危险字符
    filename = filename:gsub("[<>:\"|?*]", "_")

    -- Limit length / 限制长度
    if #filename > 200 then
        local ext = filename:match("%.%w+$") or ""
        local name = filename:match("^(.+)%.") or filename
        filename = name:sub(1, 200 - #ext) .. ext
    end

    return filename
end
--[[
    编码附件
    @param boundary string MIME 边界
    @return string 编码内容
]]
function Attachment.encode(self, boundary)
    local mime = require("xiyuan.lib.protocol.mime")

    local lines = {
        "--" .. boundary,
        "Content-Type: " .. self.content_type .. '; name="' .. self.filename .. '"',
        "Content-Transfer-Encoding: base64",
        "Content-Disposition: " .. self.disposition .. '; filename="' .. self.filename .. '"'
    }

    if self.cid then
        table.insert(lines, "Content-ID: <" .. self.cid .. ">")
    end

    table.insert(lines, "")

    -- Base64 编码
    local encoded = mime.base64_encode(self.content)

    -- 格式化 (每行最多 76 字符)
    local formatted = {}
    while #encoded > 0 do
        table.insert(formatted, encoded:sub(1, 76))
        encoded = encoded:sub(77)
    end

    table.insert(lines, table.concat(formatted, "\r\n"))

    return table.concat(lines, "\r\n")
end
--[[
    Create attachment from file / 从文件创建附件
    @param filepath string File path / 文件路径
    @param filename string Custom filename (optional) / 自定义文件名 (可选)
    @return table|nil Attachment object / 附件对象
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
function _M.from_file(filepath, filename)
    -- Validate path before operation / 操作前验证路径
    local valid, err = validate_attachment_path(filepath)
    if not valid then
        return nil, "Invalid filepath: " .. (err or "unknown")
    end

    -- Open file with pcall wrapper / 使用pcall包装打开文件
    local file, open_err = pcall(io.open, filepath, "rb")
    if not file then
        return nil, "Failed to open file: " .. (open_err or "unknown")
    end

    local content = file:read("*all")
    file:close()

    filename = filename or filepath:match("[^" .. sep .. "/\\]+$") or "attachment"

    -- Guess MIME type by extension / 根据扩展名猜测 MIME 类型
    local content_type = _M.guess_content_type(filename)

    return Attachment.new({
        filename = filename,
        content_type = content_type,
        content = content
    })
end
--[[
    从字符串创建附件
    @param filename string 文件名
    @param content string 内容
    @param content_type string MIME 类型 (可选)
    @return table 附件对象
]]
function _M.from_string(filename, content, content_type)
    content_type = content_type or _M.guess_content_type(filename)

    return Attachment.new({
        filename = filename,
        content_type = content_type,
        content = content
    })
end
--[[
    猜测 MIME 类型
    @param filename string 文件名
    @return string MIME 类型
]]
function _M.guess_content_type(filename)
    local ext = filename:lower():match("%.(%w+)$")

    local mime_types = {
        -- 文本
        ["txt"] = "text/plain",
        ["text"] = "text/plain",
        ["html"] = "text/html",
        ["htm"] = "text/html",
        ["css"] = "text/css",
        ["js"] = "application/javascript",
        ["json"] = "application/json",
        ["xml"] = "application/xml",

        -- 图片
        ["jpg"] = "image/jpeg",
        ["jpeg"] = "image/jpeg",
        ["png"] = "image/png",
        ["gif"] = "image/gif",
        ["bmp"] = "image/bmp",
        ["svg"] = "image/svg+xml",
        ["ico"] = "image/x-icon",

        -- 音频
        ["mp3"] = "audio/mpeg",
        ["wav"] = "audio/wav",
        ["ogg"] = "audio/ogg",
        ["m4a"] = "audio/mp4",

        -- 视频
        ["mp4"] = "video/mp4",
        ["avi"] = "video/x-msvideo",
        ["mov"] = "video/quicktime",
        ["wmv"] = "video/x-ms-wmv",
        ["webm"] = "video/webm",

        -- 文档
        ["pdf"] = "application/pdf",
        ["doc"] = "application/msword",
        ["docx"] = "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        ["xls"] = "application/vnd.ms-excel",
        ["xlsx"] = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        ["ppt"] = "application/vnd.ms-powerpoint",
        ["pptx"] = "application/vnd.openxmlformats-officedocument.presentationml.presentation",

        -- 压缩
        ["zip"] = "application/zip",
        ["rar"] = "application/vnd.rar",
        ["7z"] = "application/x-7z-compressed",
        ["tar"] = "application/x-tar",
        ["gz"] = "application/gzip",

        -- 其他
        ["exe"] = "application/x-msdownload",
        ["dll"] = "application/x-msdownload"
    }

    return mime_types[ext] or "application/octet-stream"
end
--[[
    计算 MD5 校验和
    @param content string 内容
    @return string MD5 校验和
]]
function _M.md5_checksum(content)
    local crypto = require("xiyuan.lib.crypto")
    return crypto.hash.md5(content)
end
--[[
    解析 Content-Disposition
    @param disposition string Content-Disposition 头
    @return table 解析结果
]]
function _M.parse_disposition(disposition)
    if not disposition then
        return {
            type = "attachment",
            params = {}
        }
    end

    local dis_type, params_str = disposition:match("^([^;]+)%s*;?(.*)")

    local params = {}
    for key, value in params_str:gmatch('([^=]+)="?([^";]+)"?') do
        params[key:lower()] = value
    end

    return {
        type = (dis_type or "attachment"):lower(),
        params = params
    }
end
--[[
    从 MIME 实体提取附件
    @param entity table MIME 实体
    @return table 附件对象
]]
function _M.from_entity(entity)
    local filename = nil
    local disposition = nil

    -- 从 Content-Disposition 获取文件名
    if entity.headers["content-disposition"] then
        disposition = _M.parse_disposition(entity.headers["content-disposition"])
        filename = disposition.params.filename
    end

    -- 从 Content-Type 获取文件名
    if not filename and entity.content_type and entity.content_type.params then
        filename = entity.content_type.params.name
    end

    -- 生成默认文件名
    if not filename then
        local subtype = entity.content_type and entity.content_type.subtype or "bin"
        filename = "attachment." .. subtype
    end

    -- 获取 Content-ID
    local cid = entity.headers["content-id"]
    if cid then
        cid = cid:match("<(.+)>") or cid
    end

    -- 确定处置方式
    local disp = disposition and disposition.type or "attachment"
    if entity.headers["content-id"] and disp == "attachment" then
        disp = "inline"
    end

    -- 获取解码后的内容
    local content = _M.decode_content(entity.body, entity.headers)

    return Attachment.new({
        filename = filename,
        content_type = _M.build_content_type(entity.content_type),
        content = content,
        disposition = disp,
        headers = entity.headers,
        cid = cid
    })
end
--[[
    解码实体内容
    @param body string 实体内容
    @param headers table 头部
    @return string 解码内容
]]
function _M.decode_content(body, headers)
    local encoding = headers["content-transfer-encoding"]

    if not encoding then
        return body
    end

    encoding = encoding:lower()

    if encoding == "base64" then
        local mime = require("xiyuan.lib.protocol.mime")
        return mime.base64_decode(body)
    elseif encoding == "quoted-printable" then
        local mime = require("xiyuan.lib.protocol.mime")
        return mime.quoted_printable_decode(body)
    else
        return body
    end
end
--[[
    构建 Content-Type 头
    @param ct table Content-Type 信息
    @return string Content-Type 字符串
]]
function _M.build_content_type(ct)
    if not ct then
        return "application/octet-stream"
    end

    local result = ct.type .. "/" .. ct.subtype

    local params = {}
    for key, value in pairs(ct.params or {}) do
        table.insert(params, key .. '="' .. value .. '"')
    end

    if #params > 0 then
        result = result .. "; " .. table.concat(params, "; ")
    end

    return result
end
--[[
    保存附件到文件
    @param attachment table 附件对象
    @param filepath string 保存路径
    @return boolean 是否成功
]]
function Attachment.save_to_file(self, filepath)
    local file, err = io.open(filepath, "wb")
    if not file then
        return false, err
    end

    file:write(self.content)
    file:close()

    return true
end
--[[
    获取文件大小描述
    @param size number 字节数
    @return string 大小描述
]]
function _M.format_size(size)
    local units = {"B", "KB", "MB", "GB", "TB"}
    local unit = 1

    while size >= 1024 and unit < #units do
        size = size / 1024
        unit = unit + 1
    end

    return string.format("%.2f %s", size, units[unit])
end
return _M
