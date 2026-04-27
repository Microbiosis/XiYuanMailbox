--[[
    IMAP Parser Module
    IMAP解析器模块

    Parses IMAP responses and messages
    解析IMAP响应和消息

    @module xiyuan.lib.protocol.imap.parser
]]
local _M = {}
--============================================
-- IMAP Data Types
--============================================
_M.DataTypes = {
    ATOM = "atom",
    QUOTED_STRING = "quoted",
    PARENTHESIZED_LIST = "list",
    LITERAL = "literal",
    NIL = "nil",
    NUMBER = "number",
    RESP_TEXT = "resp_text"
}
--============================================
-- Token Parsing
--============================================
--- Tokenize IMAP response
---@param line string Response line
---@return table Array of tokens
function _M.tokenize(line)
    local tokens = {}
    local i = 1
    local len = #line

    while i <= len do
        local c = line:sub(i, i)

        if c == "(" then
            table.insert(tokens, { type = _M.DataTypes.PARENTHESIZED_LIST, value = "(" })
            i = i + 1

        elseif c == ")" then
            table.insert(tokens, { type = _M.DataTypes.PARENTHESIZED_LIST, value = ")" })
            i = i + 1

        elseif c == '"' then
            -- Quoted string
            local j = i + 1
            while j <= len and line:sub(j, j) ~= '"' do
                if line:sub(j, j) == "\\" then
                    j = j + 1
                end
                j = j + 1
            end
            local value = line:sub(i + 1, j - 1)
            table.insert(tokens, { type = _M.DataTypes.QUOTED_STRING, value = value })
            i = j + 1

        elseif c == "{" then
            -- Literal
            local j = line:find("}", i)
            local size = tonumber(line:sub(i + 1, j - 1))
            table.insert(tokens, { type = _M.DataTypes.LITERAL, size = size })
            i = j + 1

        elseif c == "[" then
            table.insert(tokens, { type = _M.DataTypes.RESP_TEXT, value = "[" })
            i = i + 1

        elseif c == "]" then
            table.insert(tokens, { type = _M.DataTypes.RESP_TEXT, value = "]" })
            i = i + 1

        elseif c:match("%s") then
            -- Skip whitespace
            i = i + 1

        elseif c:match("%d") or c == "-" then
            -- Number
            local j = i
            while j <= len and line:sub(j, j):match("[%d%-]") do
                j = j + 1
            end
            local value = tonumber(line:sub(i, j - 1))
            table.insert(tokens, { type = _M.DataTypes.NUMBER, value = value })
            i = j

        elseif c:match("%w") or c:match("[%+%]") then
            -- Atom
            local j = i
            while j <= len and (line:sub(j, j):match("%w") or line:sub(j, j):match("[%+%]")) do
                j = j + 1
            end
            local value = line:sub(i, j - 1)

            if value:upper() == "NIL" then
                table.insert(tokens, { type = _M.DataTypes.NIL, value = nil })
            else
                table.insert(tokens, { type = _M.DataTypes.ATOM, value = value })
            end
            i = j

        else
            -- Other character
            i = i + 1
        end
    end

    return tokens
end
--============================================
-- Response Parsing
--============================================
--- Parse untagged response
---@param line string Response line
---@return table Parsed response
function _M.parse_untagged(line)
    local response = {
        type = "untagged"
    }

    if line:match("^%*%s+%d+%s+EXISTS") then
        response.name = "EXISTS"
        response.count = tonumber(line:match("%*%s+(%d+)%s+EXISTS"))

    elseif line:match("^%*%s+%d+%s+RECENT") then
        response.name = "RECENT"
        response.count = tonumber(line:match("%*%s+(%d+)%s+RECENT"))

    elseif line:match("^%*%s+FLAGS") then
        response.name = "FLAGS"
        response.flags = _M.parse_flags(line)

    elseif line:match("^%*%s+OK") then
        response.name = "OK"
        response.info = _M.parse_response_text(line)

    elseif line:match("^%*%s+BAD") then
        response.name = "BAD"
        response.info = _M.parse_response_text(line)

    elseif line:match("^%*%s+NO") then
        response.name = "NO"
        response.info = _M.parse_response_text(line)

    elseif line:match("^%*%s+LIST") then
        response.name = "LIST"
        response.folder = _M.parse_list(line)

    elseif line:match("^%*%s+LSUB") then
        response.name = "LSUB"
        response.folder = _M.parse_list(line)

    elseif line:match("^%*%s+SEARCH") then
        response.name = "SEARCH"
        response.ids = {}
        for id in line:gmatch("%*%s+SEARCH%s+(.+)") do
            for num in id:gmatch("%d+") do
                table.insert(response.ids, tonumber(num))
            end
        end

    elseif line:match("^%*%s+FETCH") then
        response.name = "FETCH"
        response.message = _M.parse_fetch(line)

    elseif line:match("^%*%s+CAPABILITY") then
        response.name = "CAPABILITY"
        response.capabilities = _M.parse_capabilities(line)

    elseif line:match("^%*%s+BYE") then
        response.name = "BYE"
        response.info = _M.parse_response_text(line)
    end

    return response
end
--- Parse flags list
---@param line string Response line
---@return table Flags array
function _M.parse_flags(line)
    local flags = {}
    local flags_str = line:match("FLAGS%s+(%b())")

    if flags_str then
        for flag in flags_str:gmatch("\\%w+") do
            table.insert(flags, flag)
        end
    end

    return flags
end
--- Parse response text (info)
---@param line string Response line
---@return table Response text info
function _M.parse_response_text(line)
    local info = {}

    -- Extract text in brackets
    local bracket_text = line:match("%[%s*(.-)%s*%]")
    if bracket_text then
        info.code = bracket_text
    end

    -- Extract trailing text
    local trailing = line:match("%]%s*(.+)")
    if trailing then
        info.text = trailing
    end

    return info
end
--- Parse LIST/LSUB response
---@param line string Response line
---@return table Folder info
function _M.parse_list(line)
    local folder = {
        flags = {},
        delimiter = "/",
        name = ""
    }

    -- Parse flags
    local flags_str = line:match("%*%s+LIST%s+(%b())")
    if flags_str then
        for flag in flags_str:gmatch("\\%w+") do
            table.insert(folder.flags, flag)
        end
    end

    -- Parse delimiter and name
    local rest = line:match("%*%s+LIST%s+%b()%s+(.+)")
    if rest then
        -- Match delimiter
        local delim = rest:match('"([^"]+)"')
        if delim then
            folder.delimiter = delim
        end

        -- Match name
        local name = rest:match('"([^"]+)"%s*"[^"]+"$') or rest:match('NIL%s+(.+)') or rest:match('"([^"]+)"%s*$')
        if name then
            folder.name = name
        end
    end

    return folder
end
--- Parse FETCH response
---@param line string Response line
---@return table Message info
function _M.parse_fetch(line)
    local message = {}

    -- Parse sequence number
    local seq = line:match("%*%s+(%d+)%s+FETCH")
    if seq then
        message.seq = tonumber(seq)
    end

    -- Parse UID
    local uid = line:match("UID%s+(%d+)")
    if uid then
        message.uid = tonumber(uid)
    end

    -- Parse flags
    local flags_str = line:match("FLAGS%s+(%b())")
    if flags_str then
        message.flags = {}
        for flag in flags_str:gmatch("\\%w+") do
            table.insert(message.flags, flag)
        end
    end

    -- Parse envelope
    if line:match("ENVELOPE") then
        message.envelope = _M.parse_envelope(line)
    end

    -- Parse body structure
    if line:match("BODYSTRUCTURE") or line:match("BODY%[") then
        message.body = _M.parse_body(line)
    end

    -- Parse size
    local size = line:match("RFC822%.SIZE%s+(%d+)")
    if size then
        message.size = tonumber(size)
    end

    -- Parse internal date
    local date = line:match("INTERNALDATE%s+([^%s%]]+)")
    if date then
        message.internal_date = date
    end

    return message
end
--- Parse envelope
---@param line string Response line
---@return table Envelope info
function _M.parse_envelope(line)
    local envelope = {}

    -- Parse date
    local date = line:match('ENVELOPE%s+%b()')
    if date then
        local date_str = date:match('"([^"]+)"')
        if date_str then
            envelope.date = date_str
        end
    end

    return envelope
end
--- Parse body structure
---@param line string Response line
---@return table Body info
function _M.parse_body(line)
    local body = {}

    -- Simple body type parsing
    if line:match('"TEXT"') then
        body.type = "text"
        local subtype = line:match('"TEXT"%s+"(%w+)"')
        body.subtype = subtype or "PLAIN"
    elseif line:match('"MULTIPART"') then
        body.type = "multipart"
        local subtype = line:match('"MULTIPART"%s+"(%w+)"')
        body.subtype = subtype or "MIXED"
    elseif line:match('"MESSAGE"') then
        body.type = "message"
    elseif line:match('"APPLICATION"') then
        body.type = "application"
    elseif line:match('"IMAGE"') then
        body.type = "image"
    elseif line:match('"AUDIO"') then
        body.type = "audio"
    elseif line:match('"VIDEO"') then
        body.type = "video"
    end

    -- Parse basic parameters
    local params = line:match('"TEXT".-%(%s*"([^"]+)"')
    if params then
        body.charset = params
    end

    return body
end
--- Parse capabilities
---@param line string Response line
---@return table Capabilities
function _M.parse_capabilities(line)
    local caps = {}

    for cap in line:gmatch("([^%s%]]+)") do
        if cap ~= "*" and cap ~= "CAPABILITY" and cap ~= "IMAP4rev1" then
            local key, value = cap:match("^(%w+)=(.+)")
            if key then
                caps[key] = value
            else
                caps[cap] = true
            end
        end
    end

    caps.IMAP4rev1 = true

    return caps
end
--============================================
-- Message Parsing
--============================================
--- Parse email message
---@param content string Raw email content
---@return table Parsed message
function _M.parse_message(content)
    -- 复用 SMTP parser 来解析邮件内容 / Reuse SMTP parser for message parsing
    local parser_ok, parser = pcall(require, "xiyuan.lib.protocol.smtp.parser")
    if not parser_ok then
        return nil, "SMTP parser not available: " .. tostring(parser)
    end
    return parser.parse_message(content)
end
--============================================
-- Command Building
--============================================
--- Build FETCH command
---@param sequence string Sequence or UID
---@param items table Items to fetch
---@return string Command string
function _M.build_fetch(sequence, items)
    items = items or { "FLAGS", "ENVELOPE", "BODY[]" }
    local items_str = table.concat(items, " ")

    -- Check if using UID
    if sequence:sub(1, 3):upper() == "UID" then
        return "UID FETCH " .. sequence:sub(5) .. " " .. items_str
    else
        return "FETCH " .. sequence .. " " .. items_str
    end
end
--- Build SEARCH command
---@param criteria table Search criteria
---@param charset string Optional charset
---@return string Command string
function _M.build_search(criteria, charset)
    local cmd = "SEARCH"

    if charset then
        cmd = cmd .. " CHARSET " .. charset
    end

    for _, crit in ipairs(criteria) do
        cmd = cmd .. " " .. crit
    end

    return cmd
end
--- Build STORE command
---@param sequence string Sequence or UID
---@param flags table Flags
---@param action string Action (set, add, remove)
---@return string Command string
function _M.build_store(sequence, flags, action)
    action = action or "set"
    local action_map = {
        set = "FLAGS",
        add = "+FLAGS",
        remove = "-FLAGS"
    }

    local cmd = action_map[action] or "FLAGS"
    local flags_str = "(" .. table.concat(flags, " ") .. ")"

    -- Check if using UID
    if sequence:sub(1, 3):upper() == "UID" then
        return "UID STORE " .. sequence:sub(5) .. " " .. cmd .. " " .. flags_str
    else
        return "STORE " .. sequence .. " " .. cmd .. " " .. flags_str
    end
end
_M._VERSION = "1.0.0"
return _M
