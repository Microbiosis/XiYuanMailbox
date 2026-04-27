--[[
    IMAP Client Module
    IMAP客户端模块

    Implements IMAP4rev1 client functionality
    实现IMAP4rev1客户端功能

    @module xiyuan.lib.protocol.imap.client
]]
local _M = {}
--============================================
-- Dependencies
--============================================
-- socket 模块 (必需依赖) / socket module (required dependency)
local socket_ok, socket = pcall(require, "socket")
if not socket_ok then
    error("IMAP client requires LuaSocket: " .. tostring(socket))
end

-- ssl 模块 (可选依赖，用于 TLS 加密) / ssl module (optional, for TLS encryption)
local ssl_ok, ssl = pcall(require, "ssl")
if not ssl_ok then
    ssl = nil  -- TLS 功能将降级 / TLS features will be degraded
end
--============================================
-- IMAP Response Tags
--============================================
_M.Responses = {
    OK = "OK",
    NO = "NO",
    BAD = "BAD",
    PREAUTH = "PREAUTH",
    BYE = "BYE"
}
_M.Flags = {
    SEEN = "\\Seen",
    ANSWERED = "\\Answered",
    FLAGGED = "\\Flagged",
    DELETED = "\\Deleted",
    DRAFT = "\\Draft",
    RECENT = "\\Recent"
}
--============================================
-- Connection State
--============================================
local Connection = {}
Connection.__index = Connection
--- Create new IMAP connection
---@param options table Connection options
---@return Connection
function _M.new(options)
    local self = setmetatable({}, Connection)

    self.host = options.host or "localhost"
    self.port = options.port or 993
    self.username = options.username
    self.password = options.password
    self.timeout = options.timeout or 60
    self.tls = options.tls ~= false -- Default to TLS
    self.tls_options = options.tls_options or {
        mode = "client",
        protocol = "tlsv1_2",
        verify = "none"
    }

    self.socket = nil
    self.tag_counter = 0
    self.is_connected = false
    self.is_authenticated = false
    self.is_tls = false
    self.selected_folder = nil
    self.capabilities = {}

    return self
end
--============================================
-- Connection Lifecycle
--============================================
--- Connect to IMAP server
---@return boolean, string Success and error message
function Connection:connect()
    self.socket = socket.tcp()
    if not self.socket then
        return false, "Failed to create socket"
    end

    self.socket:settimeout(self.timeout)

    local ok, err = self.socket:connect(self.host, self.port)
    if not ok then
        self.socket:close()
        return false, "Connection failed: " .. (err or "unknown")
    end

    -- Read server greeting
    local greeting = self:_read_line()
    if not greeting then
        self.socket:close()
        return false, "Failed to read greeting"
    end

    -- Check for PREAUTH or OK
    if not greeting:match("^%*%s+(OK|PREAUTH)") then
        self.socket:close()
        return false, "Unexpected greeting: " .. greeting
    end

    -- Parse capabilities
    if greeting:match("CAPABILITY") then
        self:_parse_capabilities(greeting)
    end

    -- Upgrade to TLS if not already
    if self.tls and not self.is_tls then
        local _, err2 = self:starttls()
        if not _ then
            return false, "STARTTLS failed: " .. (err2 or "unknown")
        end
    end

    self.is_connected = true
    return true, nil
end
--- Upgrade connection to TLS
---@return boolean, string Success and error message
function Connection:starttls()
    if not ssl then
        return false, "SSL/TLS not available (LuaSec not installed)"
    end

    -- Send STARTTLS if server supports it
    if not self.capabilities.STARTTLS then
        return false, "Server does not support STARTTLS"
    end

    local ok = self:_send_command("STARTTLS")
    if not ok then
        return false, "STARTTLS command failed"
    end

    -- Create SSL context
    local params = {
        mode = self.tls_options.mode,
        protocol = self.tls_options.protocol,
        verify = self.tls_options.verify
    }

    local success, ssl_err = socket.protect(function()
        self.socket = ssl.wrap(self.socket, params)
        self.socket:dohandshake()
        return true
    end)()

    if not success then
        return false, "TLS handshake failed: " .. (ssl_err or "unknown")
    end

    self.is_tls = true

    -- Re-fetch capabilities after TLS
    local _, err = self:_send_command("CAPABILITY")
    if ok then
        self:_parse_capabilities(err)
    end

    return true, nil
end
--- Authenticate with server
---@param method string Auth method ("login", "plain", "oauth2")
---@return boolean, string Success and error message
function Connection:auth(method)
    method = method or "login"

    if method == "login" then
        -- Simple LOGIN command
        local ok, err = self:_send_command("LOGIN", self.username, self.password)
        if not ok then
            return false, "LOGIN failed: " .. err
        end

    elseif method == "plain" then
        -- AUTHENTICATE PLAIN
        local auth_string = ("\0%s\0%s"):format(self.username, self.password)
        local encoded = self:_base64_encode(auth_string)
        local ok, err = self:_send_command("AUTHENTICATE PLAIN " .. encoded)
        if not ok then
            return false, "AUTHENTICATE PLAIN failed: " .. err
        end

    else
        return false, "Unsupported auth method: " .. method
    end

    self.is_authenticated = true
    return true, nil
end
--- Disconnect from server
function Connection:disconnect()
    if self.socket then
        pcall(function()
            self:_send_command("LOGOUT")
            self.socket:shutdown()
            self.socket:close()
        end)
    end
    self.socket = nil
    self.is_connected = false
    self.is_authenticated = false
    self.selected_folder = nil
end
--============================================
-- IMAP Commands
--============================================
--- Select folder
---@param folder string Folder name
---@return boolean, table Success and folder info
function Connection:select(folder)
    local ok, resp = self:_send_command("SELECT", folder)
    if not ok then
        return false, resp
    end

    self.selected_folder = folder

    -- Parse response
    local info = self:_parse_select_response(resp)
    return true, info
end
--- List folders
---@param reference string Folder reference
---@param pattern string Folder pattern
---@return boolean, table Success and folder list
function Connection:list(reference, pattern)
    reference = reference or ""
    pattern = pattern or "*"

    local ok, resp = self:_send_command("LIST", reference, pattern)
    if not ok then
        return false, resp
    end

    return true, self:_parse_list_response(resp)
end
--- Fetch message data
---@param sequence string Sequence or UID
---@param items string Data items to fetch
---@return boolean, table Success and message data
function Connection:fetch(sequence, items)
    local ok, resp = self:_send_command("FETCH", sequence, items)
    if not ok then
        return false, resp
    end

    return true, self:_parse_fetch_response(resp)
end
--- Search messages
---@param criteria table Search criteria
---@param charset string Charset (optional)
---@return boolean, table Success and message IDs
function Connection:search(criteria, charset)
    local criteria_str = table.concat(criteria, " ")
    local ok, resp

    if charset then
        ok, resp = self:_send_command("SEARCH", "CHARSET", charset, criteria_str)
        if not ok then
            return false, resp
        end
    else
        ok, resp = self:_send_command("SEARCH", criteria_str)
        if not ok then
            return false, resp
        end
    end

    return true, self:_parse_search_response(resp)
end
--- Store message flags
---@param sequence string Sequence or UID
---@param flags table Flags to set
---@param action string Action: "set", "add", "remove"
---@return boolean, string Success and response
function Connection:store(sequence, flags, action)
    action = action or "set"
    local action_cmd = action:upper() .. "FLAGS"

    local flags_str = "(" .. table.concat(flags, " ") .. ")"
    local ok, resp = self:_send_command("STORE", sequence, action_cmd, flags_str)

    return ok, resp
end
--- Copy messages to folder
---@param sequence string Sequence or UID
---@param folder string Destination folder
---@return boolean, string Success and response
function Connection:copy(sequence, folder)
    return self:_send_command("COPY", sequence, folder)
end
--- Move messages to folder (extension)
---@param sequence string Sequence or UID
---@param folder string Destination folder
---@return boolean, string Success and response
function Connection:move(sequence, folder)
    -- Check for MOVE extension
    if self.capabilities.MOVE then
        return self:_send_command("MOVE", sequence, folder)
    else
        -- Fallback: copy then delete
        local ok, err = self:copy(sequence, folder)
        if not ok then
            return false, err
        end

        return self:store(sequence, { self.Flags.DELETED }, "add")
    end
end
--- Delete messages
---@param sequence string Sequence or UID
---@return boolean, string Success and response
function Connection:delete(sequence)
    return self:store(sequence, { self.Flags.DELETED }, "add")
end
--============================================
-- Low-level Communication
--============================================
--- Send IMAP command
---@param ... Command parts
---@return boolean, string Success and response
function Connection:_send_command(...)
    local parts = {...}
    self.tag_counter = self.tag_counter + 1
    local tag = string.format("A%04d", self.tag_counter)

    local cmd = tag .. " " .. table.concat(parts, " ")
    local ok, send_err = self.socket:send(cmd .. "\r\n")
    if not ok then
        return false, "Send failed: " .. (send_err or "unknown")
    end

    return self:_read_response(tag)
end
--- Read response to a tagged command
---@param tag string Command tag
---@return boolean, string Success and response data
function Connection:_read_response(tag)
    local responses = {}

    while true do
        local line = self:_read_line()
        if not line then
            return false, "Connection closed"
        end

        -- Check if this is our tagged response
        if line:match("^" .. tag .. " ") then
            local status = line:match("^" .. tag .. " (%w+)")
            if status == "OK" then
                return true, table.concat(responses, "\n")
            else
                return false, line
            end
        end

        table.insert(responses, line)
    end
end
--- Read single line
---@return string|nil Line read
function Connection:_read_line()
    local line, err = self.socket:receive("*l")
    return line, err
end
--============================================
-- Response Parsing
--============================================
function Connection:_parse_capabilities(greeting)
    local caps = greeting:match("CAPABILITY%s+(.+)")
    if caps then
        for cap in caps:gmatch("%S+") do
            local key, value = cap:match("^(%w+)(?:[=](.+))?")
            if key then
                self.capabilities[key] = value or true
            end
        end
    end
end
function Connection._parse_select_response(response)
    local info = {
        exists = 0,
        recent = 0,
        uidvalidity = nil,
        uidnext = nil,
        flags = {}
    }

    for line in response:gmatch("[^\r\n]+") do
        if line:match("^%*%s+%d+%s+EXISTS") then
            info.exists = tonumber(line:match("%*%s+(%d+)"))
        elseif line:match("^%*%s+%d+%s+RECENT") then
            info.recent = tonumber(line:match("%*%s+(%d+)"))
        elseif line:match("^%*%s+OK%s+") then
            if line:match("UIDVALIDITY") then
                info.uidvalidity = tonumber(line:match("UIDVALIDITY%s+(%d+)"))
            elseif line:match("UIDNEXT") then
                info.uidnext = tonumber(line:match("UIDNEXT%s+(%d+)"))
            end
        elseif line:match("^%*%s+FLAGS") then
            local flags_str = line:match("FLAGS%s+(%b())")
            if flags_str then
                for flag in flags_str:gmatch("\\%w+") do
                    table.insert(info.flags, flag)
                end
            end
        end
    end

    return info
end
function Connection._parse_list_response(response)
    local folders = {}

    for line in response:gmatch("[^\r\n]+") do
        if line:match("^%*%s+LIST") then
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
                local delim, name = rest:match('"([^"]+)"%s+"(.+)"')
                if delim then
                    folder.delimiter = delim
                    folder.name = name
                end
            end

            if folder.name ~= "" then
                table.insert(folders, folder)
            end
        end
    end

    return folders
end
function Connection._parse_fetch_response(response)
    local messages = {}

    for line in response:gmatch("[^\r\n]+") do
        if line:match("^%*%s+%d+%s+FETCH") then
            local msg = {}

            -- Parse UID
            local uid = line:match("UID%s+(%d+)")
            if uid then msg.uid = tonumber(uid) end

            -- Parse flags
            local flags_str = line:match("FLAGS%s+(%b())")
            if flags_str then
                msg.flags = {}
                for flag in flags_str:gmatch("\\%w+") do
                    table.insert(msg.flags, flag)
                end
            end

            -- Parse body
            if line:match("BODY") then
                msg.body = line:match("BODY%s+%b[]")
            end

            table.insert(messages, msg)
        end
    end

    return messages
end
function Connection._parse_search_response(response)
    local ids = {}

    for line in response:gmatch("[^\r\n]+") do
        if line:match("^%*%s+SEARCH") then
            for id in line:gmatch("%d+") do
                table.insert(ids, tonumber(id))
            end
        end
    end

    return ids
end
function Connection._base64_encode(data)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}

    for i = 1, #data, 3 do
        local b1, b2, b3 = string.byte(data, i, i + 2)

        result[#result + 1] = b64chars:sub((b1 >> 2) + 1, (b1 >> 2) + 1)

        if b2 then
            result[#result + 1] = b64chars:sub((((b1 & 3) << 4) | (b2 >> 4)) + 1, (((b1 & 3) << 4) | (b2 >> 4)) + 1)
            result[#result + 1] = b64chars:sub((((b2 & 15) << 2) | (b3 >> 6)) + 1, (((b2 & 15) << 2) | (b3 >> 6)) + 1)
        else
            result[#result + 1] = b64chars:sub((b1 & 3) << 4 + 1, (b1 & 3) << 4 + 1)
            result[#result + 1] = "=="
        end

        if b3 then
            result[#result + 1] = b64chars:sub((b3 & 63) + 1, (b3 & 63) + 1)
        else
            result[#result + 1] = "="
        end
    end

    return table.concat(result)
end
_M.Connection = Connection
_M._VERSION = "1.0.0"
return _M
