--[[
    SMTP Server Module
    SMTP服务器模块

    Implements SMTP server functionality
    实现SMTP服务器功能

    @module xiyuan.lib.protocol.smtp.server
]]
local _M = {}
--============================================
-- Dependencies
--============================================
-- socket 模块 (必需依赖) / socket module (required dependency)
local socket_ok, socket = pcall(require, "socket")
if not socket_ok then
    error("SMTP server requires LuaSocket: " .. tostring(socket))
end
--============================================
-- SMTP Response Templates
--============================================
_M.Responses = {
    READY = "220 %s SMTP Server Ready",
    CLOSING = "221 %s closing connection",
    OK = "250 %s OK",
    AUTH_SUCCESS = "235 Authentication successful",
    AUTH_CONTINUE = "334 %s",
    START_INPUT = "354 Start mail input",
    UNKNOWN_COMMAND = "500 Command not recognized",
    SYNTAX_ERROR = "501 Syntax error",
    NOT_IMPLEMENTED = "502 Command not implemented",
    BAD_SEQUENCE = "503 Bad sequence of commands",
    AUTH_REQUIRED = "530 Authentication required",
    AUTH_FAILED = "535 Authentication failed",
    MAILBOX_UNAVAILABLE = "550 Mailbox unavailable",
    USER_NOT_LOCAL = "551 User not local",
    STORAGE_EXCEEDED = "552 Storage exceeded"
}
--============================================
-- Server State
--============================================
local Server = {}
Server.__index = Server
--- Create new SMTP server
---@param options table Server options
---@return Server
function _M.new(self, options)
    self = setmetatable(self or {}, Server)

    self.host = options.host or "*"
    self.port = options.port or 25
    self.timeout = options.timeout or 300
    self.max_message_size = options.max_message_size or 1024 * 1024 * 10 -- 10MB

    self.hostname = options.hostname or "localhost"
    self.handlers = {
        on_connect = options.on_connect,
        on_mail = options.on_mail,
        on_rcpt = options.on_rcpt,
        on_data = options.on_data,
        on_disconnect = options.on_disconnect
    }

    self.socket = nil
    self.running = false
    self.clients = {}

    return self
end
--============================================
-- Server Lifecycle
--============================================
--- Start the server
---@return boolean, string Success and error message
function Server:start()
    self.socket = socket.bind(self.host, self.port)
    if not self.socket then
        return false, "Failed to bind to " .. self.host .. ":" .. tostring(self.port)
    end

    self.socket:settimeout(10)
    self.running = true

    -- Start accept loop in background (simplified)
    return true, nil
end
--- Stop the server
function Server:stop()
    self.running = false

    -- Close all client connections
    for _, client in ipairs(self.clients) do
        pcall(function() client.socket:close() end)
    end
    self.clients = {}

    if self.socket then
        self.socket:close()
        self.socket = nil
    end
end
--- Accept new connection
---@return Client|nil Client object
function Server:accept()
    if not self.socket then
        return nil, "Server not started"
    end

    local client_socket, err = self.socket:accept()
    if not client_socket then
        return nil, err
    end

    local client = self:_create_client(client_socket)
    table.insert(self.clients, client)
    return client, nil
end
--============================================
-- Client Handling
--============================================
--- Create client object
---@param client_socket socket Socket object
---@return Client
function Server:_create_client(client_socket)
    local client = {
        socket = client_socket,
        state = "connect",
        helo = nil,
        from = nil,
        recipients = {},
        data = "",
        data_size = 0
    }

    client_socket:settimeout(self.timeout)

    -- Send greeting
    client_socket:send(string.format(self.Responses.READY, self.hostname) .. "\r\n")

    return setmetatable(client, { __index = Server })
end
--- Process client command
---@param client Client Client object
---@param command string Command string
---@return string Response string
function Server:process_command(client, command)
    local cmd = command:upper():match("^%s*(%S+)")
    local args = command:match("^%s*%S+%s*(.*)")

    -- Validate command sequence
    if client.state == "connect" then
        if cmd ~= "EHLO" and cmd ~= "HELO" and cmd ~= "QUIT" then
            return self.Responses.BAD_SEQUENCE
        end
    elseif client.state == "mail" then
        if cmd ~= "RCPT" and cmd ~= "DATA" and cmd ~= "RSET" and cmd ~= "QUIT" then
            return self.Responses.BAD_SEQUENCE
        end
    elseif client.state == "rcpt" then
        if cmd ~= "RCPT" and cmd ~= "DATA" and cmd ~= "RSET" and cmd ~= "QUIT" then
            return self.Responses.BAD_SEQUENCE
        end
    end

    -- Handle commands
    if cmd == "EHLO" then
        return self:_handle_ehlo(client, args)
    elseif cmd == "HELO" then
        return self:_handle_helo(client, args)
    elseif cmd == "MAIL" then
        return self:_handle_mail(client, args)
    elseif cmd == "RCPT" then
        return self:_handle_rcpt(client, args)
    elseif cmd == "DATA" then
        return self:_handle_data(client)
    elseif cmd == "RSET" then
        return self:_handle_rset(client)
    elseif cmd == "NOOP" then
        return string.format(self.Responses.OK, "OK")
    elseif cmd == "QUIT" then
        return string.format(self.Responses.CLOSING, self.hostname)
    else
        return self.Responses.UNKNOWN_COMMAND
    end
end
--============================================
-- SMTP Command Handlers
--============================================
function Server:_handle_ehlo(client, args)
    client.helo = args
    client.state = "ready"

    local response = {
        string.format(self.Responses.OK, self.hostname),
        "250-SIZE " .. tostring(self.max_message_size),
        "250-8BITMIME",
        "250-STARTTLS",
        "250 AUTH PLAIN LOGIN CRAM-MD5"
    }

    return table.concat(response, "\r\n")
end
function Server:_handle_helo(client, args)
    client.helo = args
    client.state = "ready"
    return string.format(self.Responses.OK, self.hostname)
end
function Server:_handle_mail(client, args)
    local from = args:match("FROM:%s*<?([^>]+)>?")
    if not from then
        return self.Responses.SYNTAX_ERROR
    end

    client.from = from
    client.state = "mail"
    client.recipients = {}

    -- Call handler
    if self.handlers.on_mail then
        local ok, err = self.handlers.on_mail(client, from)
        if not ok then
            return self.Responses.MAILBOX_UNAVAILABLE .. " " .. (err or "")
        end
    end

    return string.format(self.Responses.OK, "OK")
end
function Server:_handle_rcpt(client, args)
    if client.state == "connect" or client.state == "ready" then
        return self.Responses.BAD_SEQUENCE
    end

    local to = args:match("TO:%s*<?([^>]+)>?")
    if not to then
        return self.Responses.SYNTAX_ERROR
    end

    table.insert(client.recipients, to)
    client.state = "rcpt"

    -- Call handler
    if self.handlers.on_rcpt then
        local ok, err = self.handlers.on_rcpt(client, to)
        if not ok then
            return self.Responses.USER_NOT_LOCAL .. " " .. (err or "")
        end
    end

    return string.format(self.Responses.OK, "OK")
end
function Server:_handle_data(client)
    if client.state == "connect" or client.state == "ready" then
        return self.Responses.BAD_SEQUENCE
    end

    client.state = "data"
    client.data = ""
    client.data_size = 0

    return self.Responses.START_INPUT
end
function Server:_handle_rset(client)
    client.from = nil
    client.recipients = {}
    client.data = ""
    client.data_size = 0
    client.state = "ready"
    return string.format(self.Responses.OK, "OK")
end
--- Process data input
---@param client Client Client object
---@param chunk string Data chunk
---@return boolean, string Complete and response
function Server:process_data(client, chunk)
    if chunk == "." then
        -- End of data
        if client.data_size > self.max_message_size then
            return true, self.Responses.STORAGE_EXCEEDED
        end

        -- Call handler
        if self.handlers.on_data then
            local ok, err = self.handlers.on_data(client, client.data)
            if not ok then
                return true, self.Responses.MAILBOX_UNAVAILABLE .. " " .. (err or "")
            end
        end

        client.data = ""
        client.data_size = 0
        client.state = "ready"

        return true, string.format(self.Responses.OK, "Message accepted")
    end

    -- Remove leading dot (dot-stuffing)
    if chunk:sub(1, 1) == "." then
        chunk = chunk:sub(2)
    end

    client.data = client.data .. chunk .. "\r\n"
    client.data_size = client.data_size + #chunk

    return false, nil
end
--============================================
-- Utility Functions
--============================================
--- Get client info
---@param client Client Client object
---@return table Client information
function Server.get_client_info(client)
    return {
        address = client.socket:getpeername(),
        helo = client.helo,
        from = client.from,
        recipients = client.recipients,
        state = client.state
    }
end
--- Send response to client
---@param client Client Client object
---@param response string Response string
---@return boolean Success
function Server.send_response(_, client, response)
    if client.socket then
        local ok = client.socket:send(response .. "\r\n")
        return ok ~= nil
    end
    return false
end
_M.Server = Server
_M._VERSION = "1.0.0"
return _M
