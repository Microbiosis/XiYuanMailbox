--[[
    IMAP Parser Module
    IMAP 解析器模块

    Provides IMAP protocol parsing functionality
    提供 IMAP 协议解析功能

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
]]
local _M = {}
-- IMAP Response Tags / IMAP 响应标签
_M.Responses = {
    OK = "OK",
    NO = "NO",
    BAD = "BAD",
    PREAUTH = "PREAUTH",
    BYE = "BYE"
}
--[[
    Generate unique tag
    生成唯一标签

    @param prefix string Tag prefix / 标签前缀
    @return string Tag / 标签
]]
function _M.generate_tag(prefix)
    prefix = prefix or "A"
    local counter = os.time() % 10000
    return string.format("%s%04d", prefix, counter)
end
--[[
    Parse IMAP response line
    解析 IMAP 响应行

    @param line string Response line / 响应行
    @return table Parsed response / 解析后的响应
]]
function _M.parse_response(line)
    local response = {
        raw = line,
        tag = nil,
        status = nil,
        information = "",
        is_untagged = false,
        is_continuation = false
    }

    if line:sub(1, 1) == "+" then
        response.is_continuation = true
        response.information = line:sub(4)
        return response
    end

    local tag, rest = line:match("^(%S+)%s+(.+)$")
    if tag and rest then
        response.tag = tag

        local status, info = rest:match("^(%w+)%s*(.*)$")
        if status then
            response.status = status:upper()
            response.information = info or ""
            response.is_untagged = (tag == "*")
        end
    end

    return response
end
--[[
    Parse mailbox list response
    解析邮箱列表响应

    @param response string Response / 响应
    @return table Mailbox list / 邮箱列表
]]
function _M.parse_mailbox_list(response)
    local mailboxes = {}

    for line in response:gmatch("[^\r\n]+") do
        local parsed = _M.parse_response(line)
        if parsed.is_untagged and parsed.status == "LIST" then
            local mailbox = _M.parse_list_line(parsed.information)
            if mailbox then
                table.insert(mailboxes, mailbox)
            end
        end
    end

    return mailboxes
end
--[[
    Parse LIST response line
    解析 LIST 响应行

    @param line string Response line / 响应行
    @return table|nil Mailbox info / 邮箱信息
]]
function _M.parse_list_line(line)
    -- Parse flags / 解析标志
    local flags_str = line:match("%(([^)]+)%)")
    local delimiter = line:match("%)%s+([^%s])%s+")
    local name_start = delimiter and line:find(delimiter, 1, true)
    local name = name_start and line:sub(name_start + #delimiter)

    -- Trim quotes from name / 去除名称的引号
    if name and name:sub(1, 1) == "\"" and name:sub(-1) == "\"" then
        name = name:sub(2, -2)
    end

    return {
        flags = flags_str and _M.parse_flags(flags_str) or {},
        delimiter = delimiter,
        name = name
    }
end
--[[
    Parse flags string
    解析标志字符串

    @param flags_str string Flags string / 标志字符串
    @return table Flags / 标志列表
]]
function _M.parse_flags(flags_str)
    local flags = {}
    for flag in flags_str:gmatch("%S+") do
        flags[flag] = true
    end
    return flags
end
--[[
    Parse search response
    解析搜索响应

    @param response string Response / 响应
    @return table Message numbers / 消息编号列表
]]
function _M.parse_search_response(response)
    local numbers = {}

    for line in response:gmatch("[^\r\n]+") do
        local parsed = _M.parse_response(line)
        if parsed.is_untagged and parsed.status == "SEARCH" then
            for num in parsed.information:gmatch("%d+") do
                table.insert(numbers, tonumber(num))
            end
        end
    end

    return numbers
end
--[[
    Parse fetch response
    解析获取响应

    @param response string Response / 响应
    @return table Fetch results / 获取结果
]]
function _M.parse_fetch_response(response)
    local results = {}

    for line in response:gmatch("[^\r\n]+") do
        local parsed = _M.parse_response(line)
        if parsed.is_untagged and parsed.status == "FETCH" then
            local current = _M.parse_fetch_line(parsed.information)
            if current then
                table.insert(results, current)
            end
        end
    end

    return results
end
--[[
    Parse FETCH response line
    解析 FETCH 响应行

    @param line string Response line / 响应行
    @return table|nil Fetch result / 获取结果
]]
function _M.parse_fetch_line(line)
    local result = {}

    -- Extract sequence number / 提取序列号
    local seq, rest = line:match("^(%d+)%s+(.+)$")
    if not seq then return nil end

    result.sequence_number = tonumber(seq)

    -- Parse attributes / 解析属性
    result.attributes = {}
    local attrs_str = rest:match("%((.-)%)")
    if attrs_str then
        -- Simple attribute parsing / 简单属性解析
        for key, val in attrs_str:gmatch("(%w+)%s+([%S]+)") do
            result.attributes[key:upper()] = val
        end
    end

    return result
end
--[[
    Parse EXISTS/RECENT responses
    解析 EXISTS/RECENT 响应

    @param response string Response / 响应
    @return table Message counts / 消息计数
]]
function _M.parse_message_counts(response)
    local counts = {
        exists = 0,
        recent = 0,
        unseen = 0
    }

    for line in response:gmatch("[^\r\n]+") do
        local parsed = _M.parse_response(line)
        if parsed.is_untagged then
            local num, status = parsed.information:match("^(%d+)%s+(%w+)$")
            if num then
                num = tonumber(num)
                if status == "EXISTS" then
                    counts.exists = num
                elseif status == "RECENT" then
                    counts.recent = num
                elseif status == "UNSEEN" then
                    counts.unseen = num
                end
            end
        end
    end

    return counts
end
--[[
    Check if response indicates success
    检查响应是否表示成功

    @param response table Parsed response / 解析后的响应
    @return boolean Whether response indicates success / 响应是否表示成功
]]
function _M.is_success(response)
    return response.status == _M.Responses.OK
end
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
return _M
