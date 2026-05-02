--- XiYuanMboxParser.lua - MBOX 邮箱格式解析器
-- 解析 Unix MBOX 格式邮箱文件
-- @module XiYuanMboxParser
-- @release v3.2.0

local XiYuanMboxParser = {}
XiYuanMboxParser.__index = XiYuanMboxParser

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- MBOX 格式常量
XiYuanMboxParser.FROM_LINE = "From "
XiYuanMboxParser.FROM_PATTERN = "^From%s+"
XiYuanMboxParser.HEADER_END = "\r\n\r\n" -- 邮件头与正文分隔

--- 解析状态
XiYuanMboxParser.STATE = {
    READY = "ready",         -- 就绪
    READING_HEADER = "header", -- 读取邮件头
    READING_BODY = "body",    -- 读取邮件正文
    FINISHED = "finished",    -- 完成
    ERROR = "error",          -- 错误
}

--- 错误类型
XiYuanMboxParser.ERROR = {
    INVALID_FORMAT = "invalid_format",     -- 无效格式
    MISSING_FROM = "missing_from",         -- 缺少 From 行
    TRUNCATED = "truncated",               -- 文件被截断
    IO_ERROR = "io_error",                 -- IO 错误
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建 MBOX 解析器 @en Create new instance
---@param options table|nil 配置选项 @en Create new instance
---@return table @en Create new instance
--- 初始化 MBOX 解析器 @en Initialize MBOX parser
--- 创建 Mbox 解析器 @en Create Mbox parser
-- @tparam[opt] table options 配置选项 @en Options
-- @treturn XiYuanMboxParser Mbox 解析器 @en Mbox parser
function XiYuanMboxParser.new(options)
    local self = setmetatable({}, XiYuanMboxParser)

    self._options = options or {}
    self._file = nil
    self._buffer = ""
    self._position = 0
    self._line_number = 0
    self._state = self.STATE.READY
    self._current_mail = nil
    self._mail_count = 0
    self._stats = {
        total_size = 0,
        mail_count = 0,
        parse_time = 0,
        errors = {},
    }

    -- 配置
    self._chunk_size = self._options.chunk_size or 8192
    self._max_mail_size = self._options.max_mail_size or 100 * 1024 * 1024 -- 100MB
    self._skip_invalid = self._options.skip_invalid or false

    return self
end

------------------------------------------------------------------------------
-- 文件操作
------------------------------------------------------------------------------ @en Open

--- 打开 MBOX 文件 @en Open
---@param filepath string 文件路径 @en Open
---@return boolean, string|nil @en Open
--- 打开文件 @en Open mbox file
-- @tparam string filepath 文件路径 @en File path
-- @treturn boolean 是否成功 @en Success
function XiYuanMboxParser:open(filepath)
    local file, err = io.open(filepath, "rb")
    if not file then
        return false, "无法打开文件: " .. tostring(err)
    end

    self._file = file
    self._filepath = filepath
    self._buffer = ""
    self._position = 0
    self._line_number = 0
    self._state = self.STATE.READY
    self._current_mail = nil
    self._mail_count = 0

    -- 获取文件大小
    self._file:seek("end")
    self._stats.total_size = self._file:seek("set")
    self._file:seek("set")

    return true
end

--- 关闭文件 @en Close
--- 关闭文件 @en Close mbox file
function XiYuanMboxParser:close()
    if self._file then
        self._file:close()
        self._file = nil
    end
end

--- 检查是否到达文件末尾
---@return boolean
--- 检查是否结束 @en Check if EOF
-- @treturn boolean 是否结束 @en Is EOF
function XiYuanMboxParser:is_eof()
    if not self._file then
        return true
    end
    return self._position >= self._stats.total_size
end

------------------------------------------------------------------------------
-- 解析方法
------------------------------------------------------------------------------

--- 从字符串解析 MBOX 内容
---@param content string MBOX 内容
---@return boolean, string|nil
--- 解析字符串 @en Parse mbox string
-- @tparam string content Mbox 内容 @en Mbox content
-- @treturn table 解析结果 @en Parse result
function XiYuanMboxParser:parse_string(content)
    if not content then
        self:_set_error("invalid_content", "内容为空")
        return false, "内容为空"
    end

    self._content = content
    self._length = #content
    self._buffer = content
    self._position = 0
    self._state = self.STATE.READY
    self._current_mail = nil
    self._stats.total_size = #content

    return true
end

--- 解析单封邮件
---@return table|nil, string|nil
--- 解析下一封邮件 @en Parse next mail
--- 解析下一封 @en Parse next message
-- @treturn table|nil 邮件 @en Mail
function XiYuanMboxParser:parse_next()
    if self._state == self.STATE.FINISHED then
        return nil
    end

    if self._state == self.STATE.ERROR then
        return nil, self._last_error
    end

    local mail = self:_read_mail()
    if mail then
        self._mail_count = self._mail_count + 1
        self._stats.mail_count = self._mail_count
        return mail
    end

    return nil
end

--- 解析所有邮件
---@return table[], string[]|nil
--- 解析所有邮件 @en Parse all mails
--- 解析所有 @en Parse all messages
-- @treturn table 邮件列表 @en Mail list
function XiYuanMboxParser:parse_all()
    local mails = {}
    local errors = {}

    while true do
        local mail, err = self:parse_next()
        if mail then
            table.insert(mails, mail)
        elseif err then
            table.insert(errors, err)
            if not self._skip_invalid then
                break
            end
        else
            break
        end
    end

    if #errors > 0 and not self._skip_invalid then
        return mails, errors
    end

    return mails
end

--- 增量解析（生成器风格）
---@return function
--- 创建迭代器 @en Create iterator
--- 获取迭代器 @en Get mail iterator
-- @treturn function 迭代器 @en Iterator
function XiYuanMboxParser:iter()
    return function()
        return self:parse_next()
    end
end

------------------------------------------------------------------------------
-- 内部解析逻辑
------------------------------------------------------------------------------

--- 读取单封邮件
---@return table|nil, string|nil
--- 读取邮件 @en Read mail
function XiYuanMboxParser:_read_mail()
    -- 跳过空白行，找到 From 行
    local from_line = self:_find_from_line()
    if not from_line then
        self._state = self.STATE.FINISHED
        return nil
    end

    -- 解析 From 行
    local sender_info = self:_parse_from_line(from_line)

    -- 读取邮件头
    local headers, header_end_pos = self:_read_headers()

    -- 读取邮件正文
    local body, next_from_pos = self:_read_body(header_end_pos)

    -- 构建邮件对象
    local mail = {
        index = self._mail_count + 1,
        sender = sender_info,
        headers = headers,
        body = body,
        raw_from = from_line,
        raw_size = next_from_pos and (next_from_pos - self:_get_from_position(from_line)) or nil,
    }

    return mail
end

--- 查找下一条 From 行
---@return string|nil
--- 查找 From 行 @en Find From line
function XiYuanMboxParser:_find_from_line()
    while true do
        local line = self:_read_line()
        if not line then
            return nil -- EOF
        end

        if line:match("^From%s+") then
            return line
        end
    end
end

--- 解析 From 行
---@param from_line string From 行内容
---@return table
--- 解析 From 行 @en Parse From line
function XiYuanMboxParser:_parse_from_line(from_line)
    -- From 行格式: "From sender@domain Wed May  1 12:34:56 2024"
    -- 或: "From \"Display Name\" <sender@domain>"

    local sender_info = {
        raw = from_line,
        address = nil,
        display_name = nil,
        timestamp = nil,
    }

    -- 尝试匹配带引号的格式
    local quoted = from_line:match("^From%s+[\"'](.-)[\"']%s*<(.+)>")
    if quoted then
        sender_info.display_name = quoted
        sender_info.address = from_line:match("<(.+)>")
        sender_info.timestamp = self:_parse_from_timestamp(from_line)
        return sender_info
    end

    -- 尝试匹配无引号格式
    local addr = from_line:match("^From%s+<?([%w%._%-]+@[%w%._%-]+)>?")
    if addr then
        sender_info.address = addr
        sender_info.timestamp = self:_parse_from_timestamp(from_line)
        return sender_info
    end

    -- 尝试匹配时间戳格式
    local timestamp = from_line:match("From%s+.+%s+(%w+%s+%d+%s+%d+:%d+:%d+%s+%d+)")
    if timestamp then
        sender_info.timestamp = self:_parse_timestamp(timestamp)
    end

    return sender_info
end

--- 解析 From 行时间戳
---@param from_line string
---@return string|nil
--- 解析时间戳 @en Parse timestamp
function XiYuanMboxParser:_parse_from_timestamp(from_line)
    local timestamp = from_line:match("From%s+%S+%s+(%w+%s+%d+%s+%d+:%d+:%d+%s+%d+)")
    if timestamp then
        return self:_parse_timestamp(timestamp)
    end
    return nil
end

--- 解析时间戳字符串
---@param str string
---@return string|nil
--- 解析日期字符串 @en Parse date string
function XiYuanMboxParser:_parse_timestamp(str)
    -- 尝试多种时间格式
    local patterns = {
        "(%d+)%s+(%w+)%s+(%d+)%s+(%d+):(%d+):(%d+)%s+(%d+)", -- "1 May 2024 12:34:56 2024"
        "(%w+)%s+(%d+)%s+(%d+)%s+(%d+):(%d+):(%d+)%s+(%d+)", -- "May 1 2024 12:34:56 2024"
    }

    for _, pattern in ipairs(patterns) do
        local d, mon, y, h, m, s, y2 = str:match(pattern)
        if d then
            local month_num = {
                Jan = 1, Feb = 2, Mar = 3, Apr = 4, May = 5, Jun = 6,
                Jul = 7, Aug = 8, Sep = 9, Oct = 10, Nov = 11, Dec = 12,
            }
            if month_num[mon] then
                return string.format("%04d-%02d-%02d %02d:%02d:%02d",
                    tonumber(y2 or y), month_num[mon], tonumber(d),
                    tonumber(h), tonumber(m), tonumber(s))
            end
        end
    end

    return nil
end

--- 读取邮件头
---@return table, number
--- 读取头部 @en Read headers
function XiYuanMboxParser:_read_headers()
    local headers = {}
    local header_end_pos = self._position

    while true do
        local line = self:_read_line()
        if not line then
            break -- EOF
        end

        -- 空行表示邮件头结束
        if line == "" then
            header_end_pos = self._position
            break
        end

        -- 检查下一行是否 Continuation
        if line:match("^[%s\t]") then
            -- 折叠的头，继续添加到上一行
            local last_key = nil
            for k in pairs(headers) do
                last_key = k
            end
            if last_key then
                headers[last_key] = headers[last_key] .. line:match("^%s+(.*)")
            end
        else
            -- 新头
            local key, value = line:match("^([^:]+):%s*(.*)")
            if key and value then
                local normalized_key = self:_normalize_header_key(key)
                headers[normalized_key] = value
            end
        end
    end

    return headers, header_end_pos
end

--- 规范化邮件头键名
---@param key string
---@return string
--- 规范化头部键 @en Normalize header key
function XiYuanMboxParser:_normalize_header_key(key)
    return key:gsub("%s+", "-"):lower()
end

--- 读取邮件正文
---@param header_end_pos number 邮件头结束位置
---@return string, number|nil
--- 读取正文 @en Read body
function XiYuanMboxParser:_read_body(header_end_pos)
    local body_lines = {}
    local start_pos = self._position
    local max_size = self._max_mail_size

    while true do
        local line = self:_peek_line()
        if not line then
            break -- EOF
        end

        -- 检查是否到达下一封邮件
        if line:match("^From%s+") then
            break
        end

        -- 消费这一行
        self:_read_line()

        -- 检查大小限制
        if self._position - start_pos > max_size then
            self:_set_error("mail_too_large", "邮件大小超过限制: " .. max_size)
            break
        end

        table.insert(body_lines, line)
    end

    local body = table.concat(body_lines, "\r\n")
    return body, self._position
end

------------------------------------------------------------------------------
-- 低级 IO 操作
------------------------------------------------------------------------------

--- 读取一行
---@return string|nil
--- 读取一行 @en Read line
function XiYuanMboxParser:_read_line()
    -- 从缓冲区读取
    local newline = self._buffer:find("\n")
    if newline then
        local line = self._buffer:sub(1, newline - 1)
        self._buffer = self._buffer:sub(newline + 1)
        self._position = self._position + newline + (#self._buffer - (#self._buffer - newline)) - 1
        self._line_number = self._line_number + 1
        return line
    end

    -- 缓冲区空，读取更多数据
    if self._file then
        local chunk = self._file:read(self._chunk_size)
        if chunk then
            self._buffer = self._buffer .. chunk
            return self:_read_line()
        end
    end

    -- EOF
    if #self._buffer > 0 then
        local line = self._buffer
        self._buffer = ""
        self._position = self._position + #line + 1
        self._line_number = self._line_number + 1
        return line
    end

    return nil
end

--- 预读一行（不消费）
---@return string|nil
--- 预览一行 @en Peek line
function XiYuanMboxParser:_peek_line()
    local saved_buffer = self._buffer
    local saved_pos = self._position
    local saved_line = self._line_number

    local line = self:_read_line()

    -- 恢复状态
    self._buffer = saved_buffer
    self._position = saved_pos
    self._line_number = saved_line

    return line
end

--- 获取指定行的位置
---@param from_line string
---@return number
--- 获取 From 位置 @en Get From position
function XiYuanMboxParser:_get_from_position(from_line)
    return self._position - #from_line - 1
end

------------------------------------------------------------------------------
-- 错误处理
------------------------------------------------------------------------------

--- 设置错误
---@param code string
---@param message string
--- 设置错误 @en Set error
function XiYuanMboxParser:_set_error(code, message)
    self._state = self.STATE.ERROR
    self._last_error = {
        code = code,
        message = message,
        line = self._line_number,
        position = self._position,
    }
    table.insert(self._stats.errors, self._last_error)
end

--- 获取最后错误
---@return table|nil
--- 获取最后错误 @en Get last error
--- 获取错误 @en Get last error
-- @treturn table 错误信息 @en Error
function XiYuanMboxParser:get_last_error()
    return self._last_error
end

------------------------------------------------------------------------------
-- 统计信息
------------------------------------------------------------------------------

--- 获取统计信息
---@return table
--- 获取统计 @en Get statistics
--- 获取统计 @en Get parser statistics
-- @treturn table 统计信息 @en Statistics
function XiYuanMboxParser:get_stats()
    return {
        total_size = self._stats.total_size,
        mail_count = self._stats.mail_count,
        parse_time = self._stats.parse_time,
        error_count = #self._stats.errors,
        errors = self._stats.errors,
        position = self._position,
        progress = self._stats.total_size > 0 and (self._position / self._stats.total_size * 100) or 0,
    }
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 检测文件是否为 MBOX 格式
---@param filepath string 文件路径
---@return boolean
--- 检查是否为 MBOX 文件 @en Check if MBOX file
--- 检查是否为 Mbox @en Check if file is mbox
-- @tparam string filepath 文件路径 @en File path
-- @treturn boolean 是否为 Mbox @en Is mbox
function XiYuanMboxParser.is_mbox(filepath)
    local file = io.open(filepath, "rb")
    if not file then
        return false
    end

    local first_line = file:read("*l")
    file:close()

    if not first_line then
        return false
    end

    return first_line:match("^From%s+") ~= nil
end

--- 提取邮件地址
---@param from_line string From 行
---@return string|nil
--- 从 From 行提取地址 @en Extract address from From line
--- 提取地址 @en Extract from address
-- @tparam string from_line From 行 @en From line
-- @treturn string 地址 @en Address
function XiYuanMboxParser.extract_address(from_line)
    local addr = from_line:match("<([%w%._%-]+@[%w%._%-]+)>")
    if addr then
        return addr
    end
    return from_line:match("([%w%._%-]+@[%w%._%-]+)")
end

--- 清理邮件正文（转换 UUCP-style From）
---@param body string
---@return string
--- 清理正文 @en Clean body
--- 清理正文 @en Clean mail body
-- @tparam string body 正文 @en Body
-- @treturn string 清理后的正文 @en Cleaned body
function XiYuanMboxParser.clean_body(body)
    return body:gsub("^>From ", "From ")
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanMboxParser.new,
    is_mbox = XiYuanMboxParser.is_mbox,
    extract_address = XiYuanMboxParser.extract_address,
    clean_body = XiYuanMboxParser.clean_body,
    STATE = XiYuanMboxParser.STATE,
    ERROR = XiYuanMboxParser.ERROR,
}
