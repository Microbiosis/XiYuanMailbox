--[[
XiYuanIMAPResponse.lua - IMAP 响应解析模块

汐源邮箱 - 潮汐之源，连接无限

处理 IMAP 响应的解析。
]]

local table = table
local ipairs = ipairs

local XiYuanIMAPResponse = {}
XiYuanIMAPResponse.__index = XiYuanIMAPResponse

--- 创建响应解析模块 @en Create new instance
-- @tparam XiYuanIMAP imap IMAP 客户端实例 @en Create new instance
-- @treturn XiYuanIMAPResponse 响应解析模块实例 @en Create new instance
function XiYuanIMAPResponse.new(imap)
    local self = setmetatable({}, XiYuanIMAPResponse)
    self._imap = imap
    return self
end

------------------------------------------------------------------------------
-- 响应读取
------------------------------------------------------------------------------

--- 读取响应
function XiYuanIMAPResponse:_read_response()
    local imap = self._imap
    local response = {
        tagged = nil,
        untagged = {},
    }

    local lines = {}
    local in_literal = false
    local literal_size = 0
    local literal_data = ""

    while true do
        local line = imap:_read_line()
        if not line then
            break
        end

        -- 去除 CRLF
        line = line:gsub("\r\n$", "")

        -- 处理字面量
        if in_literal then
            literal_data = literal_data .. line
            if #literal_data >= literal_size then
                in_literal = false
                literal_size = 0
                line = literal_data
                literal_data = ""
            else
                goto continue
            end
        end

        -- 检查字面量
        if line:match("%{%d+%}$") or line:match("%{%d%+%}$") then
            literal_size = tonumber(line:match("{%d+}"))
            in_literal = true
            goto continue
        end

        table.insert(lines, line)

        -- 检查是否完成
        if line:match("^%*%s+") or line:match("^[A-Z0-9]+%s+") then
            if line:find("OK") or line:find("NO") or line:find("BAD") then
                break
            end
        end

        ::continue::
    end

    -- 解析响应
    for _, line in ipairs(lines) do
        local parsed = self:_parse_line(line)
        if parsed then
            if parsed.tagged then
                response.tagged = parsed.tagged
            elseif parsed.untagged then
                table.insert(response.untagged, parsed.untagged)
            end
        end
    end

    return response
end

------------------------------------------------------------------------------
-- 行解析
------------------------------------------------------------------------------

--- 解析一行
function XiYuanIMAPResponse:_parse_line(line)
    -- 解析 tagged 响应
    local tag, response, info = line:match("^([A-Z0-9]+)%s+(OK|NO|BAD)%s*(.*)")
    if tag then
        return { tagged = { tag = tag, response = response, info = info } }
    end

    -- 解析 untagged 响应
    if line:sub(1, 2) == "* " then
        local rest = line:sub(3)

        -- EXISTS
        local count = rest:match("^([%d]+)%s+EXISTS")
        if count then
            return { untagged = { command = "EXISTS", count = tonumber(count) } }
        end

        -- RECENT
        count = rest:match("^([%d]+)%s+RECENT")
        if count then
            return { untagged = { command = "RECENT", count = tonumber(count) } }
        end

        -- FLAGS
        local flags_str = rest:match("^FLAGS%s+(%b())")
        if flags_str then
            local flags = {}
            for flag in flags_str:gmatch("%S+") do
                table.insert(flags, flag)
            end
            return { untagged = { command = "FLAGS", flags = flags } }
        end

        -- OK
        local info = rest:match("^OK%s*[%[%]]*(.*)")
        if info then
            return { untagged = { command = "OK", info = info } }
        end

        -- NO
        info = rest:match("^NO%s*(.*)")
        if info then
            return { untagged = { command = "NO", info = info } }
        end

        -- BAD
        info = rest:match("^BAD%s*(.*)")
        if info then
            return { untagged = { command = "BAD", info = info } }
        end

        -- LIST
        local attrs_str, delimiter, mailbox = rest:match('^LIST%s+(%b())%s+(".-")%s+(".-")')
        if attrs_str and delimiter and mailbox then
            local attributes = {}
            for attr in attrs_str:gmatch("%S+") do
                table.insert(attributes, attr)
            end
            return { untagged = { command = "LIST", attributes = attributes, delimiter = delimiter, mailbox = mailbox } }
        end

        -- SEARCH
        local ids_str = rest:match("^SEARCH%s+(.+)")
        if ids_str then
            local ids = {}
            for id in ids_str:gmatch("%d+") do
                table.insert(ids, tonumber(id))
            end
            return { untagged = { command = "SEARCH", ids = ids } }
        end

        -- FETCH
        local id, fetch_data = rest:match("^([%d]+)%s+FETCH%s+(.+)")
        if id then
            return { untagged = { command = "FETCH", id = tonumber(id), data = self:_parse_fetch_data(fetch_data) } }
        end

        return { untagged = { command = "UNKNOWN", raw = rest } }
    end

    -- 继续 (continuation)
    if line:sub(1, 2) == "+ " then
        return { continuation = true, data = line:sub(3) }
    end

    return nil
end

------------------------------------------------------------------------------
-- FETCH 数据解析
------------------------------------------------------------------------------

--- 解析 FETCH 数据
function XiYuanIMAPResponse:_parse_fetch_data(data)
    local result = {}

    -- 解析简单的 key value
    for key, value in data:gmatch("(%w+)%s+(.-)%s*") do
        if key == "UID" then
            result.uid = tonumber(value)
        elseif key == "SEQ" then
            result.seq = tonumber(value)
        elseif key:find("BODY") then
            result.body = value
        elseif key:find("FLAGS") then
            local flags = {}
            for flag in value:gmatch("%S+") do
                table.insert(flags, flag)
            end
            result.flags = flags
        end
    end

    return result
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanIMAPResponse
