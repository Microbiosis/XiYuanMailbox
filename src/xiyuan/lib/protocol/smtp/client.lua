--[[
    SMTP Client Module
    SMTP客户端模块

    Implements SMTP protocol client
    实现SMTP协议客户端

    @module xiyuan.lib.protocol.smtp.client
]]
local _M = {}
--============================================
-- Dependencies
--============================================
-- socket 模块 (必需依赖) / socket module (required dependency)
local socket_ok, socket = pcall(require, "socket")
if not socket_ok then
    error("SMTP client requires LuaSocket: " .. tostring(socket))
end

-- ssl 模块 (可选依赖，用于 TLS 加密) / ssl module (optional, for TLS encryption)
local ssl_ok, ssl = pcall(require, "ssl")
if not ssl_ok then
    ssl = nil  -- TLS 功能将降级 / TLS features will be degraded
end
--============================================
-- SMTP Response Codes
--============================================
_M.Status = {
    READY = 220,
    CLOSING = 221,
    AUTH_SUCCESS = 235,
    OK = 250,
    AUTH_CONTINUE = 334,
    START_INPUT = 354
}
_M.Error = {
    TIMEOUT = "timeout",
    CONNECTION_REFUSED = "connection refused",
    TLS_FAILED = "TLS handshake failed",
    AUTH_FAILED = "authentication failed",
    SEND_FAILED = "failed to send message"
}
--============================================
-- Connection State
--============================================
local Connection = {}
Connection.__index = Connection
--- Create new SMTP connection
---@param options table Connection options
---@return Connection
function _M.new(self, options)
    self = setmetatable(self or {}, Connection)

    self.host = options.host or "localhost"
    self.port = options.port or 25
    self.timeout = options.timeout or 30
    self.tls = options.tls or false
    self.tls_options = options.tls_options or {
        mode = "client",
        protocol = "sslv23",
        verify = "none"
    }

    self.socket = nil
    self.buffer = ""
    self.is_connected = false
    self.is_tls = false

    return self
end
--============================================
-- Low-level Operations
--============================================
--- Connect to SMTP server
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

    -- Read greeting
    local code, response = self:read_response()
    if code ~= self.Status.READY then
        self.socket:close()
        return false, "Unexpected greeting: " .. response
    end

    -- Send EHLO
    local _ = self:send_command("EHLO " .. (os.getenv("HOSTNAME") or "localhost"))
    if not _ then
        -- Try HELO as fallback
        local _, err2 = self:send_command("HELO " .. (os.getenv("HOSTNAME") or "localhost"))
        if not _ then
            self.socket:close()
            return false, "HELO failed: " .. err2
        end
    end

    self.is_connected = true
    return true, nil
end
--- Start TLS
---@return boolean, string Success and error message
function Connection:starttls()
    if not ssl then
        return false, "SSL/TLS not available (LuaSec not installed)"
    end

    local ok = self:send_command("STARTTLS")
    if not ok then
        return false, "Server does not support STARTTLS"
    end

    -- Create SSL context
    local params = {
        mode = self.tls_options.mode,
        protocol = self.tls_options.protocol,
        verify = self.tls_options.verify,
        options = self.tls_options.options or {"all"}
    }

    local success, err = socket.protect(function()
        self.socket = ssl.wrap(self.socket, params)
        self.socket:dohandshake()
        return true
    end)()

    if not success then
        return false, "TLS handshake failed: " .. (err or "unknown")
    end

    self.is_tls = true

    -- Send EHLO again after STARTTLS
    return self:send_command("EHLO " .. (os.getenv("HOSTNAME") or "localhost"))
end
--- Close connection
function Connection:close()
    if self.socket then
        pcall(function()
            self:send_command("QUIT")
            self.socket:shutdown()
            self.socket:close()
        end)
    end
    self.socket = nil
    self.is_connected = false
    self.is_tls = false
end
--- Send command and read response
---@param command string SMTP command
---@return boolean, string Success and response message
function Connection:send_command(command)
    if not self.socket then
        return false, "Not connected"
    end

    local ok, err = self.socket:send(command .. "\r\n")
    if not ok then
        return false, "Send failed: " .. (err or "unknown")
    end

    return self:read_response()
end
--- Read multi-line response
---@return number, string Response code and message
function Connection:read_response()
    local response = {}
    local code

    while true do
        local line, err = self.socket:receive("*l")
        if not line then
            return nil, "Read failed: " .. (err or "unknown")
        end

        code = tonumber(line:sub(1, 3))
        if not code then
            return nil, "Invalid response: " .. line
        end

        table.insert(response, line:sub(5))

        -- Check continuation
        if line:sub(4, 4) ~= "-" then
            break
        end
    end

    return code, table.concat(response, "\n")
end
--============================================
-- SMTP Operations
--============================================
--- Authenticate with server
---@param method string Auth method ("plain", "login", "cram-md5")
---@param username string Username
---@param password string Password
---@return boolean, string Success and error message
function Connection:auth(method, username, password)
    if method == "plain" then
        local auth_string = string.format("\0%s\0%s", username, password)
        local ok, err = self:send_command("AUTH PLAIN " .. (auth_string:gsub(".", function(c)
            return string.format("=%02X", string.byte(c))
        end)))
        return ok, err

    elseif method == "login" then
        local ok, err = self:send_command("AUTH LOGIN")
        if not ok then return false, err end

        ok, err = self:send_command((username:gsub(".", function(c)
            return string.format("=%02X", string.byte(c))
        end)))
        if not ok then return false, err end

        ok, err = self:send_command((password:gsub(".", function(c)
            return string.format("=%02X", string.byte(c))
        end)))
        return ok, err

    elseif method == "cram-md5" then
        local ok, err, code = self:send_command("AUTH CRAM-MD5")
        if not ok then return false, err end

        if code == self.Status.AUTH_CONTINUE then
            local challenge = err
            local digest = self:_cram_md5(username, password, challenge)
            return self:send_command(digest)
        end

        return false, "CRAM-MD5 challenge failed"
    end

    return false, "Unknown auth method: " .. method
end
--- CRAM-MD5 authentication helper
---@param username string Username
---@param password string Password
---@param challenge string Server challenge
---@return string Response string
function Connection._cram_md5(self, challenge)
    -- crypto 模块 (内部依赖) / crypto module (internal dependency)
    local crypto_ok, crypto = pcall(require, "xiyuan.lib.crypto")
    if not crypto_ok then
        return false, "Crypto module not available"
    end
    local digest = crypto.hash.hmac_md5(self.password or "", challenge)
    return (self.username or "") .. " " .. digest
end
--- Send mail from address
---@param from string Sender address
---@return boolean, string Success and error message
function Connection:mail_from(from)
    return self:send_command("MAIL FROM:<" .. from .. ">")
end
--- Send rcpt to address
---@param to string Recipient address
---@return boolean, string Success and error message
function Connection:rcpt_to(to)
    return self:send_command("RCPT TO:<" .. to .. ">")
end
--- Send message data
---@param content string Message content
---@return boolean, string Success and error message
function Connection:data(content)
    local ok, err = self:send_command("DATA")
    if not ok then
        return false, err
    end

    -- Escape dots at start of lines
    content = content:gsub("\r\n%.", "\r\n..")
    if content:sub(1, 1) == "." then
        content = "." .. content
    end

    ok, err = self.socket:send(content .. "\r\n.\r\n")
    if not ok then
        return false, "Failed to send data: " .. (err or "unknown")
    end

    return self:read_response()
end
--============================================
-- Message Sending
--============================================
--- Send email
---@param options table Email options
---@return boolean, string Success and error message
function Connection:send(options)
    options = options or {}

    -- Authentication
    if options.username and options.password then
        local method = options.auth_method or "login"
        local ok, err = self:auth(method, options.username, options.password)
        if not ok then
            return false, "Auth failed: " .. err
        end
    end

    -- MAIL FROM
    local ok, err = self:mail_from(options.from)
    if not ok then
        return false, "MAIL FROM failed: " .. err
    end

    -- RCPT TO
    for _, to in ipairs(options.to or {}) do
        ok, err = self:rcpt_to(to)
        if not ok then
            return false, "RCPT TO failed: " .. err
        end
    end

    -- CC
    for _, cc in ipairs(options.cc or {}) do
        ok, err = self:rcpt_to(cc)
        if not ok then
            return false, "RCPT TO (CC) failed: " .. err
        end
    end

    -- BCC
    for _, bcc in ipairs(options.bcc or {}) do
        ok, err = self:rcpt_to(bcc)
        if not ok then
            return false, "RCPT TO (BCC) failed: " .. err
        end
    end

    -- DATA
    ok, err = self:data(options.content)
    if not ok then
        return false, "DATA failed: " .. err
    end

    return true, nil
end
_M.Connection = Connection
_M._VERSION = "1.0.0"
return _M
