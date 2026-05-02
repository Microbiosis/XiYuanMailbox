--- XiYuanEMLParser.lua - EML 单邮件格式解析器
-- 解析 RFC 5322 EML 格式单封邮件
-- @module XiYuanEMLParser
-- @release v3.2.0

local XiYuanStrings = require("xiyan.core.XiYuanStrings")

local XiYuanEMLParser = {}
XiYuanEMLParser.__index = XiYuanEMLParser

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- EML 格式常量
XiYuanEMLParser.HEADER_END = "\r\n\r\n"
XiYuanEMLParser.HEADER_END_LF = "\n\n"

--- 解析状态
XiYuanEMLParser.STATE = {
    READY = "ready",
    PARSING_HEADERS = "parsing_headers",
    PARSING_BODY = "parsing_body",
    FINISHED = "finished",
    ERROR = "error",
}

--- 错误类型
XiYuanEMLParser.ERROR = {
    INVALID_FORMAT = "invalid_format",
    MISSING_HEADER = "missing_header",
    TRUNCATED = "truncated",
    IO_ERROR = "io_error",
    ENCODING_ERROR = "encoding_error",
}

--- MIME 类型
XiYuanEMLParser.MIME_TYPE = {
    TEXT_PLAIN = "text/plain",
    TEXT_HTML = "text/html",
    MULTIPART_MIXED = "multipart/mixed",
    MULTIPART_ALTERNATIVE = "multipart/alternative",
    MULTIPART_RELATED = "multipart/related",
    MESSAGE_RFC822 = "message/rfc822",
    APPLICATION_OCTET = "application/octet-stream",
}

--- 内容传输编码
XiYuanEMLParser.CONTENT_TRANSFER_ENCODING = {
    SEVEN_BIT = "7bit",
    EIGHT_BIT = "8bit",
    QUOTED_PRINTABLE = "quoted-printable",
    BASE64 = "base64",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建 EML 解析器 @en Create new instance
---@param options table|nil 配置选项 @en Create new instance
---@return table @en Create new instance
--- 初始化 EML 解析器 @en Initialize EML parser
--- 创建 EML 解析器 @en Create EML parser
-- @tparam[opt] table options 配置选项 @en Options
-- @treturn XiYuanEMLParser EML 解析器 @en EML parser
function XiYuanEMLParser.new(options)
    local self = setmetatable({}, XiYuanEMLParser)

    self._options = options or {}
    self._content = nil
    self._position = 0
    self._length = 0
    self._state = self.STATE.READY

    -- 解析结果
    self._headers = {}
    self._body = nil
    self._parts = {}
    self._attachments = {}
    self._last_error = nil

    -- 配置
    self._max_body_size = self._options.max_body_size or 50 * 1024 * 1024 -- 50MB
    self._decode_content = self._options.decode_content ~= false

    return self
end

------------------------------------------------------------------------------
-- 解析入口
------------------------------------------------------------------------------

--- 从字符串解析 EML
---@param content string EML 内容
---@return boolean, string|nil
--- 解析字符串 @en Parse string content
--- 解析字符串 @en Parse EML string
-- @tparam string content EML 内容 @en EML content
-- @treturn table 解析结果 @en Parse result
function XiYuanEMLParser:parse_string(content)
    if not content then
        self._last_error = "内容为空"
        return false, self._last_error
    end

    self._content = content
    self._length = #content
    self._position = 0

    return self:_parse()
end

--- 从文件解析 EML
---@param filepath string 文件路径
---@return boolean, string|nil
--- 解析文件 @en Parse file
--- 解析文件 @en Parse EML file
-- @tparam string filepath 文件路径 @en File path
-- @treturn table 解析结果 @en Parse result
function XiYuanEMLParser:parse_file(filepath)
    local file, err = io.open(filepath, "rb")
    if not file then
        self._last_error = "无法打开文件: " .. tostring(err)
        return false, self._last_error
    end

    local content = file:read("*a")
    file:close()

    if not content then
        self._last_error = "无法读取文件"
        return false, self._last_error
    end

    self._filepath = filepath
    return self:parse_string(content)
end

------------------------------------------------------------------------------
-- 内部解析逻辑
------------------------------------------------------------------------------

--- 执行解析
---@return boolean, string|nil
--- 解析 EML 内容 @en Parse EML content
function XiYuanEMLParser:_parse()
    self._state = self.STATE.PARSING_HEADERS

    -- 查找头部与正文分隔
    local header_end = self._content:find(self.HEADER_END)
    local header_end_lf = self._content:find(self.HEADER_END_LF)

    if not header_end and not header_end_lf then
        self._last_error = "无效的 EML 格式：缺少头部与正文分隔"
        return false, self._last_error
    end

    local actual_end
    if header_end and header_end_lf then
        actual_end = math.min(header_end, header_end_lf)
    else
        actual_end = header_end or header_end_lf
    end

    -- 解析头部
    local header_str = self._content:sub(1, actual_end - 1)
    self._headers = self:_parse_headers(header_str)

    self._state = self.STATE.PARSING_BODY

    -- 解析正文
    local body_start = actual_end + (#self.HEADER_END - 1)
    if header_end_lf and (not header_end or header_end_lf < header_end) then
        body_start = actual_end + (#self.HEADER_END_LF - 1)
    end

    local body_str = self._content:sub(body_start)
    self._body = self:_parse_body(body_str)

    self._state = self.STATE.FINISHED

    return true
end

--- 解析邮件头
---@param header_str string
---@return table
--- 解析头部 @en Parse headers
function XiYuanEMLParser:_parse_headers(header_str)
    local headers = {}
    local lines = {}

    -- 分割行
    for line in header_str:gmatch("[^\r\n]+") do
        table.insert(lines, line)
    end

    -- 合并折叠行
    local current_key = nil
    for i, line in ipairs(lines) do
        if line:match("^[%s\t]") then
            -- 折叠行
            if current_key then
                headers[current_key] = headers[current_key] .. " " .. line:match("^%s+(.*)")
            end
        else
            local key, value = line:match("^([^:]+):%s*(.*)")
            if key and value then
                local normalized_key = self:_normalize_header_key(key)
                headers[normalized_key] = value
                current_key = normalized_key
            end
        end
    end

    return headers
end

--- 规范化头部键名
---@param key string
---@return string
--- 规范化头部键 @en Normalize header key
function XiYuanEMLParser:_normalize_header_key(key)
    return key:gsub("%s+", "-"):lower()
end

--- 解析邮件正文
---@param body_str string
---@return table
--- 解析正文 @en Parse body
function XiYuanEMLParser:_parse_body(body_str)
    local content_type = self._headers["content-type"] or ""
    local boundary = self:_extract_boundary(content_type)

    if boundary then
        return self:_parse_multipart(body_str, boundary)
    else
        return self:_parse_simple_body(body_str)
    end
end

--- 提取 MIME boundary
---@param content_type string
---@return string|nil
--- 提取边界 @en Extract boundary
function XiYuanEMLParser:_extract_boundary(content_type)
    local boundary = content_type:match('boundary="([^"]+)"')
    if boundary then
        return boundary
    end
    return content_type:match('boundary=([^%s;]+)')
end

--- 解析简单正文（非 multipart）
---@param body_str string
---@return table
--- 解析简单正文 @en Parse simple body
function XiYuanEMLParser:_parse_simple_body(body_str)
    local content_type = self._headers["content-type"] or self.MIME_TYPE.TEXT_PLAIN
    local transfer_encoding = self._headers["content-transfer-encoding"] or ""

    local body = {
        content_type = content_type,
        raw = body_str,
        size = #body_str,
    }

    -- 解码内容
    if self._decode_content then
        body.decoded = self:_decode_body(body_str, transfer_encoding)
    else
        body.decoded = body_str
    end

    return body
end

--- 解析多部分正文
---@param body_str string
---@param boundary string
---@return table
--- 解析多部分 @en Parse multipart body
function XiYuanEMLParser:_parse_multipart(body_str, boundary)
    local parts = {}
    local attachments = {}

    -- 构建 boundary 模式
    local boundary_pattern = "--" .. boundary
    local end_boundary = boundary_pattern .. "--"

    -- 分割各部分
    local start_pos = 1
    local part_starts = {}

    local pos = 1
    while pos <= #body_str do
        local next_part = body_str:find(boundary_pattern, pos)
        if not next_part then
            break
        end

        -- 检查是否结束边界
        if body_str:sub(next_part, next_part + #boundary_pattern + 1) == end_boundary then
            break
        end

        if #part_starts == 0 then
            table.insert(part_starts, next_part)
        else
            -- 前一个 part 的结束位置
            local prev_end = part_starts[#part_starts]
            -- 计算上一个 part 的内容
            local part_content = body_str:sub(prev_end, next_part - 1)
            -- 去掉开头的 boundary 行
            local content_start = part_content:find("\n")
            if content_start then
                part_content = part_content:sub(content_start + 1)
            end
            table.insert(part_starts, part_content)
        end

        pos = next_part + #boundary_pattern + 2
        table.insert(part_starts, next_part)
    end

    -- 处理最后一个 part
    if #part_starts > 0 and type(part_starts[#part_starts]) == "number" then
        local last_pos = part_starts[#part_starts]
        local part_content = body_str:sub(last_pos)
        local content_start = part_content:find("\n")
        if content_start then
            part_content = part_content:sub(content_start + 1)
        end
        part_starts[#part_starts] = part_content
    end

    -- 解析各部分
    for i, part_content in ipairs(part_starts) do
        if type(part_content) == "string" and #part_content > 0 then
            local part = self:_parse_part(part_content)
            if part then
                table.insert(parts, part)

                -- 检查是否为附件
                if part.is_attachment then
                    table.insert(attachments, part)
                end
            end
        end
    end

    return {
        content_type = "multipart",
        boundary = boundary,
        parts = parts,
        attachments = attachments,
        raw = body_str,
    }
end

--- 解析单个 MIME part
---@param part_str string
---@return table|nil
--- 解析邮件部分 @en Parse mail part
function XiYuanEMLParser:_parse_part(part_str)
    local part = {}

    -- 分离头部和正文
    local header_end = part_str:find(self.HEADER_END)
    local header_end_lf = part_str:find(self.HEADER_END_LF)

    local actual_end
    if header_end and header_end_lf then
        actual_end = math.min(header_end, header_end_lf)
    else
        actual_end = header_end or header_end_lf
    end

    if not actual_end then
        return nil
    end

    local header_str = part_str:sub(1, actual_end - 1)
    local body_str = part_str:sub(actual_end + (#self.HEADER_END - 1))

    if header_end_lf and (not header_end or header_end_lf < header_end) then
        body_str = part_str:sub(actual_end + (#self.HEADER_END_LF - 1))
    end

    -- 解析头部
    part.headers = self:_parse_headers(header_str)
    part.content_type = part.headers["content-type"] or self.MIME_TYPE.TEXT_PLAIN
    part.transfer_encoding = part.headers["content-transfer-encoding"] or ""

    -- 检查是否为附件
    local disposition = part.headers["content-disposition"] or ""
    part.is_attachment = disposition:lower():find("attachment") ~= nil
    part.filename = self:_extract_filename(part.headers)

    -- 解码正文
    if self._decode_content then
        part.decoded = self:_decode_body(body_str, part.transfer_encoding)
    else
        part.decoded = body_str
    end
    part.raw = body_str
    part.size = #body_str

    -- 递归处理嵌套 multipart
    local boundary = self:_extract_boundary(part.content_type)
    if boundary then
        local nested = self:_parse_multipart(body_str, boundary)
        part.parts = nested.parts
        part.attachments = nested.attachments
    end

    return part
end

--- 提取文件名
---@param headers table
---@return string|nil
--- 提取文件名 @en Extract filename
function XiYuanEMLParser:_extract_filename(headers)
    local disposition = headers["content-disposition"] or ""
    local filename = disposition:match('filename="([^"]+)"')
    if filename then
        return filename
    end

    filename = disposition:match('filename=([^%s;]+)')
    if filename then
        return filename
    end

    local content_type = headers["content-type"] or ""
    filename = content_type:match('name="([^"]+)"')
    if filename then
        return filename
    end

    return content_type:match('name=([^%s;]+)')
end

------------------------------------------------------------------------------
-- 内容解码
------------------------------------------------------------------------------

--- 解码正文
---@param content string
---@param encoding string
---@return string
--- 解码正文 @en Decode body content
function XiYuanEMLParser:_decode_body(content, encoding)
    encoding = encoding:lower()

    if encoding == self.CONTENT_TRANSFER_ENCODING.QUOTED_PRINTABLE then
        return self:_decode_quoted_printable(content)
    elseif encoding == self.CONTENT_TRANSFER_ENCODING.BASE64 then
        return self:_decode_base64(content)
    else
        -- 7bit/8bit 不需要解码
        return content
    end
end

--- 解码 Quoted-Printable
---@param content string
---@return string
--- 解码 Quoted-Printable @en Decode quoted-printable
function XiYuanEMLParser:_decode_quoted_printable(content)
    -- 简单实现：处理 =XX 格式的十六进制编码
    local decoded = content:gsub("=(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end)

    -- 处理软换行
    decoded = decoded:gsub("=\r?\n", "")

    return decoded
end

--- 解码 Base64
---@param content string
---@return string
--- 解码 Base64 @en Decode base64
function XiYuanEMLParser:_decode_base64(content)
    -- 移除空白字符
    content = content:gsub("%s+", "")
    return XiYuanStrings.base64_decode(content)
end

--- Base64 字符转数值
---@param byte number
---@return number
function XiYuanEMLParser:_base64_char_to_val(byte)
    if byte >= 65 and byte <= 90 then
        return byte - 65 -- A-Z
    elseif byte >= 97 and byte <= 122 then
        return byte - 71 -- a-z
    elseif byte >= 48 and byte <= 57 then
        return byte + 4 -- 0-9
    elseif byte == 43 then
        return 62 -- +
    elseif byte == 47 then
        return 63 -- /
    else
        return -1 -- 无效字符
    end
end

------------------------------------------------------------------------------
-- 结果访问
------------------------------------------------------------------------------

--- 获取解析结果
---@return table
--- 获取结果 @en Get parse result
-- @treturn table 解析结果 @en Parse result
function XiYuanEMLParser:get_result()
    return {
        headers = self._headers,
        body = self._body,
        attachments = self._attachments,
        subject = self:get_subject(),
        from = self:get_from(),
        to = self:get_to(),
        date = self:get_date(),
        message_id = self:get_message_id(),
    }
end

--- 获取头部值
---@param key string
---@return string|nil
--- 获取头部 @en Get header value
-- @tparam string key 头部名称 @en Header key
-- @treturn string 头部值 @en Header value
function XiYuanEMLParser:get_header(key)
    return self._headers[self:_normalize_header_key(key)]
end

--- 获取主题
---@return string|nil
--- 获取主题 @en Get subject
-- @treturn string 主题 @en Subject
function XiYuanEMLParser:get_subject()
    return self:get_header("subject")
end

--- 获取发件人
---@return table|nil
--- 获取发件人 @en Get from address
-- @treturn table 发件人 @en From address
function XiYuanEMLParser:get_from()
    return self:_parse_address(self:get_header("from"))
end

--- 获取收件人
---@return table|nil
--- 获取收件人 @en Get to address
-- @treturn table 收件人列表 @en To addresses
function XiYuanEMLParser:get_to()
    return self:_parse_address(self:get_header("to"))
end

--- 获取日期
---@return string|nil
--- 获取日期 @en Get date
-- @treturn table 日期信息 @en Date info
function XiYuanEMLParser:get_date()
    return self:get_header("date")
end

--- 获取消息 ID
---@return string|nil
--- 获取消息 ID @en Get message ID
-- @treturn string 消息 ID @en Message ID
function XiYuanEMLParser:get_message_id()
    return self:get_header("message-id")
end

--- 解析地址字符串
---@param address_str string
---@return table
function XiYuanEMLParser:_parse_address(address_str)
    if not address_str then
        return {}
    end

    local addresses = {}

    -- 按逗号分割地址，保持 < > 内的内容完整
    for raw_addr in address_str:gmatch('([^,]+)') do
        local addr = raw_addr:gsub('^%s+', ''):gsub('%s+$', '') -- 去除首尾空白
        if #addr == 0 then
            -- 跳过空字符串
        else
            local display_name = nil
            local email = nil

            -- 尝试匹配带引号的显示名: "Display Name" <email@example.com>
            display_name = addr:match('^"([^"]+)"')
            if display_name then
                email = addr:match("<(.+)>")
            else
                -- 尝试匹配无引号的显示名: Display Name <email@example.com>
                local name_part, email_part = addr:match("^([^\"<]+)%s*<(.+)>")
                if name_part then
                    display_name = name_part:match("^%s*(.-)%s*$") -- 去除首尾空白
                    email = email_part
                end
            end

            -- 如果没有匹配到带 < > 的格式，尝试直接匹配邮箱
            if not email then
                email = addr:match("([%w%._%-]+@[%w%._%-]+)")
            end

            if email then
                table.insert(addresses, {
                    display_name = display_name,
                    email = email,
                })
            end
        end
    end

    return addresses
end

--- 获取错误
---@return string|nil
--- 获取错误 @en Get parse error
-- @treturn string 错误信息 @en Error message
function XiYuanEMLParser:get_error()
    return self._last_error
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 检测文件是否为 EML 格式
---@param filepath string
---@return boolean
--- 检查是否为 EML @en Check if file is EML
-- @tparam string filepath 文件路径 @en File path
-- @treturn boolean 是否为 EML @en Is EML
function XiYuanEMLParser.is_eml(filepath)
    local file = io.open(filepath, "rb")
    if not file then
        return false
    end

    local first_lines = {}
    for i = 1, 10 do
        local line = file:read("*l")
        if not line then
            break
        end
        table.insert(first_lines, line)
    end
    file:close()

    -- 检查是否有邮件头特征
    local header_found = false
    for _, line in ipairs(first_lines) do
        if line:match("^[%w%-]+:") then
            header_found = true
            break
        end
    end

    return header_found
end

--- 获取邮件摘要
---@param result table|nil
---@return table
--- 生成摘要 @en Generate result summary
-- @tparam table result 解析结果 @en Parse result
-- @treturn table 摘要 @en Summary
function XiYuanEMLParser.summarize(result)
    if not result then
        return {}
    end

    local summary = {
        subject = result.subject or "(无主题)",
        from = result.from and result.from[1] and result.from[1].email or "(未知)",
        to = result.to and result.to[1] and result.to[1].email or "(未知)",
        date = result.date or "(未知)",
        has_attachments = result.attachments and #result.attachments > 0,
        attachment_count = result.attachments and #result.attachments or 0,
    }

    return summary
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanEMLParser.new,
    is_eml = XiYuanEMLParser.is_eml,
    summarize = XiYuanEMLParser.summarize,
    STATE = XiYuanEMLParser.STATE,
    ERROR = XiYuanEMLParser.ERROR,
    MIME_TYPE = XiYuanEMLParser.MIME_TYPE,
    CONTENT_TRANSFER_ENCODING = XiYuanEMLParser.CONTENT_TRANSFER_ENCODING,
}
