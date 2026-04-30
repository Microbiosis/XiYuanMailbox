---
--- SMTP 协议客户端
--- 汐源邮箱协议服务层 - SMTP 客户端实现
---

local xiyuan = require("xiyuan")
local xiyuan_utils = require("xiyuan.xiyuan_utils")
local xiyuan_string = xiyuan_utils.string
local xiyuan_event = require("xiyuan.xiyuan_event")
local xiyuan_error = require("xiyuan.xiyuan_error")

local xiyuan_smtp_client = {}
xiyuan_smtp_client.__index = xiyuan_smtp_client

-- ============================================
-- 状态常量
-- ============================================

local STATE = {
    DISCONNECTED = "disconnected",
    CONNECTED = "connected",
    READY = "ready",
    AUTHENTICATED = "authenticated",
    MAIL = "mail",
    RCPT = "rcpt",
    DATA = "data",
    LOGOUT = "logout",
}

-- ============================================
-- SMTP 响应码
-- ============================================

local RESPONSE_CODES = {
    SERVICE_READY = 220,
    SERVICE_CLOSING = 221,
    AUTH_SUCCESS = 235,
    OK = 250,
    AUTH_CONTINUE = 334,
    START_INPUT = 354,
    TEMP_UNAVAILABLE = 421,
    MAIL_UNAVAILABLE = 451,
    USER_LOCAL_ERROR = 452,
    CMD_UNRECOGNIZED = 500,
    PARAM_SYNTAX = 501,
    NOT_IMPLEMENTED = 502,
    BAD_SEQUENCE = 503,
    PARAM_NOT_IMPLEMENTED = 504,
    AUTH_REQUIRED = 530,
    AUTH_FAILED = 535,
    MAILBOX_UNAVAILABLE = 550,
    USER_NOT_LOCAL = 551,
    EXCEED_STORAGE = 552,
    MAILBOX_NOT_ALLOWED = 553,
    TRANSACTION_FAILED = 554,
}

-- ============================================
-- SMTP 命令
-- ============================================

local COMMANDS = {
    HELO = "HELO",
    EHLO = "EHLO",
    AUTH = "AUTH",
    MAIL = "MAIL",
    RCPT = "RCPT",
    DATA = "DATA",
    RSET = "RSET",
    SEND = "SEND",
    SOML = "SOML",
    SAML = "SAML",
    VRFY = "VRFY",
    EXPN = "EXPN",
    HELP = "HELP",
    NOOP = "NOOP",
    QUIT = "QUIT",
}

-- ============================================
-- 工具函数
-- ============================================

--- 创建新的 SMTP 客户端
local function new(config)
    local self = setmetatable({}, xiyuan_smtp_client)

    -- 配置
    self.config = xiyuan_utils.table.merge({
        host = "localhost",
        port = 465,
        ssl = true,
        username = nil,
        password = nil,
        token = nil,
        auth_type = "plain",  -- plain, login, oauth2, cram_md5
        timeout = 30,
        local_host = nil,
    }, config or {})

    -- 状态
    self.state = STATE.DISCONNECTED
    self.socket = nil
    self.capabilities = {}
    self.connected = false
    self.authenticated = false
    self.supported_auth = {}

    -- 事件
    self.event = xiyuan_event.new()

    -- 日志
    self.logger = xiyuan and xiyuan.log and xiyuan.log.get_logger and xiyuan.log.get_logger("smtp") or {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end,
    }

    -- 快捷属性
    self.host = self.config.host
    self.port = self.config.port
    self.ssl = self.config.ssl

    return self
end

--- 创建新命令
function xiyuan_smtp_client:_new_command(command_str)
    self.tag_counter = (self.tag_counter or 0) + 1
    return {
        tag = "T" .. string.format("%06d", self.tag_counter),
        command = command_str,
        args = {},
        sent = false,
    }
end

--- 解析响应行
local function parse_response(line)
    local code = tonumber(line:sub(1, 3))
    local message = line:sub(5)
    local more = line:sub(4, 4) == "-"
    return {
        code = code,
        message = message,
        more = more,
        ok = code >= 200 and code < 300,
    }
end

--- 接收响应
local function receive_response(self, timeout)
    timeout = timeout or self.config.timeout
    if not self.socket then
        return nil, "Not connected"
    end

    -- 设置超时
    if self.socket.settimeout then
        self.socket:settimeout(timeout)
    end

    local responses = {}
    local done = false

    while not done do
        local line, err = self.socket:receive("*l")
        if not line then
            return nil, err or "Receive timeout"
        end

        self.logger.debug("<<< " .. line)

        local response = parse_response(line)
        table.insert(responses, response)

        -- 多行响应的最后一行
        done = not response.more
    end

    -- 合并多行消息
    local code = responses[1].code
    local message = table.concat((function()
        local msgs = {}
        for _, r in ipairs(responses) do
            table.insert(msgs, r.message)
        end
        return msgs
    end)(), " ")

    return {
        code = code,
        message = message,
        responses = responses,
        ok = responses[1].ok,
    }
end

--- 发送命令并接收响应
local function send_command(self, cmd, expect_code)
    self.logger.debug(">>> " .. cmd)
    local data = cmd .. "\r\n"
    local ok, err = self.socket:send(data)
    if not ok then
        return nil, xiyuan_error.new("NET", 2101, "Send failed: " .. tostring(err))
    end

    local response, err = receive_response(self)
    if not response then
        return nil, xiyuan_error.new("NET", 2102, "Response timeout")
    end

    -- 检查预期响应码
    if expect_code and response.code ~= expect_code then
        return response, xiyuan_error.new("PROT", 3101, "Unexpected response: " .. response.code .. " " .. response.message)
    end

    return response
end

-- ============================================
-- 连接管理
-- ============================================

--- 连接到服务器
function xiyuan_smtp_client:connect(timeout)
    if self.connected then
        return true, "Already connected"
    end

    timeout = timeout or self.config.timeout

    -- 加载 socket 模块
    local socket_ok, socket = pcall(require, "socket")
    if not socket_ok then
        socket_ok, socket = pcall(require, "xiyuan_socket")
        if not socket_ok then
            return false, xiyuan_error.new("NET", 2105, "No socket library available")
        end
    end

    local tcp
    local err

    -- 创建 TCP 连接
    if self.config.ssl then
        -- SSL 连接 (SMTPS / 隐式 TLS)
        local ssl_ok, ssl
        ssl_ok, ssl = pcall(require, "ssl")
        if not ssl_ok then
            ssl_ok, ssl = pcall(require, "xiyuan_tls")
        end

        if not ssl_ok then
            return false, xiyuan_error.new("NET", 2106, "SSL library not available")
        end

        tcp, err = socket.tcp()
        if not tcp then
            return false, xiyuan_error.new("NET", 2107, "Create socket failed")
        end

        tcp:settimeout(timeout)
        local connect_err = tcp:connect(self.config.host, self.config.port)
        if connect_err then
            return false, xiyuan_error.new("NET", 2108, "Connect failed: " .. tostring(connect_err))
        end

        -- SSL 握手
        self.socket = ssl.wrap(tcp, {
            mode = "client",
            protocol = "tlsv1_2",
            verify = self.config.verify_ssl and "peer" or "none",
            options = "all",
        })

        local handshake_err = self.socket:dohandshake()
        if handshake_err then
            return false, xiyuan_error.new("NET", 2109, "SSL handshake failed: " .. tostring(handshake_err))
        end
    else
        -- 普通 TCP 连接 (STARTTLS / 明文)
        tcp, err = socket.tcp()
        if not tcp then
            return false, xiyuan_error.new("NET", 2107, "Create socket failed")
        end

        tcp:settimeout(timeout)
        local connect_err = tcp:connect(self.config.host, self.config.port)
        if connect_err then
            return false, xiyuan_error.new("NET", 2108, "Connect failed: " .. tostring(connect_err))
        end

        self.socket = tcp

        -- 尝试 STARTTLS
        if self.config.starttls then
            local response = send_command(self, "EHLO " .. (self.config.local_host or "localhost"))
            if response and response.code == 250 then
                -- 检查是否支持 STARTTLS
                if response.message:match("STARTTLS") then
                    local tls_response = send_command(self, "STARTTLS")
                    if tls_response and tls_response.code == 220 then
                        -- 升级到 TLS
                        local ssl_ok, ssl = pcall(require, "ssl")
                        if not ssl_ok then
                            ssl_ok, ssl = pcall(require, "xiyuan_tls")
                        end
                        if ssl_ok then
                            self.socket = ssl.wrap(self.socket, {
                                mode = "client",
                                protocol = "tlsv1_2",
                                verify = self.config.verify_ssl and "peer" or "none",
                            })
                            local handshake_err = self.socket:dohandshake()
                            if handshake_err then
                                return false, xiyuan_error.new("NET", 2109, "STARTTLS failed")
                            end
                            -- 重新发送 EHLO
                            response = send_command(self, "EHLO " .. (self.config.local_host or "localhost"))
                        end
                    end
                end
            end
        end
    end

    self.connected = true
    self.state = STATE.CONNECTED

    -- 接收服务器问候
    local greeting, err = receive_response(self, timeout)
    if not greeting then
        self:disconnect()
        return false, xiyuan_error.new("NET", 2110, "No greeting: " .. tostring(err))
    end

    if greeting.code ~= 220 then
        self:disconnect()
        return false, xiyuan_error.new("NET", 2111, "Server rejected connection: " .. greeting.message)
    end

    -- 发送 EHLO
    local local_host = self.config.local_host or self.config.host
    local response = send_command(self, "EHLO " .. local_host)

    if response and response.code == 250 then
        self.state = STATE.READY
        self.capabilities = {}
        -- 解析能力
        for _, r in ipairs(response.responses) do
            if r.message and r.message ~= "" then
                local parts = {}
                for part in r.message:gmatch("%S+") do
                    table.insert(parts, part)
                end
                local cap_name = parts[1]
                self.capabilities[cap_name] = parts[2] or true
                if cap_name == "AUTH" then
                    for i = 2, #parts do
                        self.supported_auth[parts[i]:upper()] = true
                    end
                end
            end
        end
    else
        -- 降级到 HELO
        response = send_command(self, "HELO " .. local_host, 250)
        if response and response.code == 250 then
            self.state = STATE.READY
        end
    end

    self.logger.info("Connected to " .. self.config.host .. ":" .. self.config.port)
    return true
end

--- 断开连接
function xiyuan_smtp_client:disconnect()
    if self.socket then
        if self.connected then
            pcall(function()
                send_command(self, "QUIT")
            end)
        end
        self.socket:close()
        self.socket = nil
    end

    self.connected = false
    self.authenticated = false
    self.state = STATE.DISCONNECTED

    self.logger.info("Disconnected")
    return true
end

-- ============================================
-- 认证
-- ============================================

--- 登录认证
local function auth_login(self, username, password)
    -- 用户名
    local response = send_command(self, "AUTH LOGIN")
    if not response or response.code ~= 334 then
        return false, xiyuan_error.new("AUTH", 5101, "AUTH LOGIN not supported")
    end

    -- 发送用户名 (Base64)
    response = send_command(self, xiyuan_string.base64_encode(username))
    if not response or response.code ~= 334 then
        return false, xiyuan_error.new("AUTH", 5102, "Username rejected")
    end

    -- 发送密码 (Base64)
    response = send_command(self, xiyuan_string.base64_encode(password))
    if not response or response.code ~= 235 then
        return false, xiyuan_error.new("AUTH", 5103, "Password rejected")
    end

    return true
end

--- PLAIN 认证
local function auth_plain(self, username, password)
    local auth_string = "\0" .. username .. "\0" .. password
    local response = send_command(self, "AUTH PLAIN " .. xiyuan_string.base64_encode(auth_string))
    if not response or response.code ~= 235 then
        return false, xiyuan_error.new("AUTH", 5104, "PLAIN auth failed")
    end
    return true
end

--- OAuth2 认证 (XOAUTH2)
local function auth_oauth2(self, username, token)
    local auth_string = "user=" .. username .. "\1auth=Bearer " .. token .. "\1"
    local response = send_command(self, "AUTH XOAUTH2 " .. xiyuan_string.base64_encode(auth_string))
    if not response or response.code ~= 235 then
        return false, xiyuan_error.new("AUTH", 5105, "OAuth2 auth failed")
    end
    return true
end

--- CRAM-MD5 认证
local function auth_cram_md5(self, username, password)
    local response = send_command(self, "AUTH CRAM-MD5")
    if not response or response.code ~= 334 then
        return false, xiyuan_error.new("AUTH", 5106, "CRAM-MD5 not supported")
    end

    -- 解码挑战
    local challenge = xiyuan_string.base64_decode(response.message)

    -- 计算响应
    local hmac_md5 = require("xiyuan.xiyuan_crypto") and require("xiyuan.xiyuan_crypto").hmac_md5
    if not hmac_md5 then
        -- 简单实现
        local digest = xiyuan_string.md5(password .. challenge)
        local auth_response = username .. " " .. digest
        response = send_command(self, xiyuan_string.base64_encode(auth_response))
    else
        local digest = hmac_md5(password, challenge)
        local auth_response = username .. " " .. digest
        response = send_command(self, xiyuan_string.base64_encode(auth_response))
    end

    if not response or response.code ~= 235 then
        return false, xiyuan_error.new("AUTH", 5107, "CRAM-MD5 failed")
    end

    return true
end

--- 执行认证
function xiyuan_smtp_client:auth(username, password, token)
    if not self.connected then
        return false, xiyuan_error.new("NET", 2101, "Not connected")
    end

    username = username or self.config.username
    password = password or self.config.password
    token = token or self.config.token

    local auth_type = self.config.auth_type

    -- 确定认证方式
    if auth_type == "oauth2" and token then
        local ok, err = auth_oauth2(self, username, token)
        if ok then
            self.authenticated = true
            self.state = STATE.AUTHENTICATED
            self.logger.info("Authenticated via OAuth2")
            self:event("auth", { type = "oauth2", success = true })
            return true
        end
        return false, err
    end

    -- 检查支持的认证方式
    if self.supported_auth["XOAUTH2"] and token then
        local ok, err = auth_oauth2(self, username, token)
        if ok then
            self.authenticated = true
            self.state = STATE.AUTHENTICATED
            self.logger.info("Authenticated via XOAUTH2")
            self:event("auth", { type = "xoauth2", success = true })
            return true
        end
        return false, err
    end

    if self.supported_auth["CRAM-MD5"] then
        local ok, err = auth_cram_md5(self, username, password)
        if ok then
            self.authenticated = true
            self.state = STATE.AUTHENTICATED
            self.logger.info("Authenticated via CRAM-MD5")
            self:event("auth", { type = "cram_md5", success = true })
            return true
        end
        return false, err
    end

    if self.supported_auth["PLAIN"] then
        local ok, err = auth_plain(self, username, password)
        if ok then
            self.authenticated = true
            self.state = STATE.AUTHENTICATED
            self.logger.info("Authenticated via PLAIN")
            self:event("auth", { type = "plain", success = true })
            return true
        end
        return false, err
    end

    if self.supported_auth["LOGIN"] then
        local ok, err = auth_login(self, username, password)
        if ok then
            self.authenticated = true
            self.state = STATE.AUTHENTICATED
            self.logger.info("Authenticated via LOGIN")
            self:event("auth", { type = "login", success = true })
            return true
        end
        return false, err
    end

    return false, xiyuan_error.new("AUTH", 5108, "No supported auth method")
end

--- 快捷登录
function xiyuan_smtp_client:login(username, password)
    return self:auth(username, password)
end

-- ============================================
-- 邮件发送
-- ============================================

--- 开始邮件会话
function xiyuan_smtp_client:mail(from, options)
    if not self.connected then
        return false, xiyuan_error.new("NET", 2101, "Not connected")
    end

    options = options or {}
    local from_param = "FROM:<" .. from .. ">"

    -- 添加 SIZE 参数
    if options.size then
        from_param = from_param .. " SIZE=" .. options.size
    end

    -- 添加其他参数
    if options.body then
        from_param = from_param .. " BODY=" .. options.body
    end

    local response = send_command(self, "MAIL " .. from_param, 250)
    if not response or response.code ~= 250 then
        return false, xiyuan_error.new("PROT", 3102, response and response.message or "MAIL failed")
    end

    self.state = STATE.MAIL
    self.current_from = from
    self.current_rcpts = {}

    return true
end

--- 添加收件人
function xiyuan_smtp_client:rcpt(to, options)
    if self.state ~= STATE.MAIL and self.state ~= STATE.RCPT then
        return false, xiyuan_error.new("PROT", 3103, "Bad sequence: MAIL not sent")
    end

    options = options or {}
    local to_param = "TO:<" .. to .. ">"

    -- 添加 NOTIFY 参数 (RFC 1891)
    if options.notify then
        to_param = to_param .. " NOTIFY=" .. options.notify
    end

    local response = send_command(self, "RCPT " .. to_param, 250)
    if not response or response.code ~= 250 then
        return false, xiyuan_error.new("PROT", 3104, response and response.message or "RCPT failed")
    end

    self.state = STATE.RCPT
    table.insert(self.current_rcpts, to)

    return true
end

--- 发送数据
function xiyuan_smtp_client:data(message)
    if self.state ~= STATE.RCPT then
        return false, xiyuan_error.new("PROT", 3103, "Bad sequence: RCPT not sent")
    end

    local response = send_command(self, "DATA", 354)
    if not response or response.code ~= 354 then
        return false, xiyuan_error.new("PROT", 3105, response and response.message or "DATA failed")
    end

    self.state = STATE.DATA

    -- 发送邮件内容
    -- 处理点填充 (RFC 1870)
    local data = message:gsub("\r\n%.", "\r\n..")
    -- 确保以 CRLF 结束
    if data:sub(-2) ~= "\r\n" then
        data = data .. "\r\n"
    end
    -- 添加结束标记
    data = data .. ".\r\n"

    local ok, send_err = self.socket:send(data)
    if not ok then
        return false, xiyuan_error.new("NET", 2112, "Send data failed")
    end

    -- 接收响应
    response = receive_response(self)
    if not response or response.code ~= 250 then
        return false, xiyuan_error.new("PROT", 3106, response and response.message or "Message rejected")
    end

    self.state = STATE.READY
    self:event("message:sent", {
        from = self.current_from,
        to = self.current_rcpts
    })

    return true
end

--- 快捷发送
function xiyuan_smtp_client:send(from, to, message)
    local ok, err

    -- 开始邮件
    ok, err = self:mail(from)
    if not ok then
        return false, err
    end

    -- 添加收件人
    if type(to) == "string" then
        ok, err = self:rcpt(to)
    elseif type(to) == "table" then
        for _, recipient in ipairs(to) do
            ok, err = self:rcpt(recipient)
            if not ok then
                return false, err
            end
        end
    end
    if not ok then
        return false, err
    end

    -- 发送数据
    return self:data(message)
end

-- ============================================
-- 其他命令
-- ============================================

--- 重置会话
function xiyuan_smtp_client:reset()
    local response = send_command(self, "RSET", 250)
    if response and response.code == 250 then
        self.state = STATE.READY
        self.current_from = nil
        self.current_rcpts = {}
        return true
    end
    return false
end

--- 验证地址
function xiyuan_smtp_client:vrfy(address)
    local response = send_command(self, "VRFY <" .. address .. ">")
    if response then
        if response.code == 250 then
            return true, response.message
        elseif response.code == 252 then
            return true, "Cannot verify, will attempt to send"
        elseif response.code == 550 then
            return false, xiyuan_error.new("AUTH", 5109, "Address not found")
        end
    end
    return false, xiyuan_error.new("PROT", 3107, "VRFY failed")
end

--- NOOP
function xiyuan_smtp_client:noop()
    local response = send_command(self, "NOOP", 250)
    return response and response.code == 250
end

--- 帮助
function xiyuan_smtp_client:help(topic)
    local cmd = topic and "HELP " .. topic or "HELP"
    local response = send_command(self, cmd)
    if response then
        return true, response.message
    end
    return false
end

-- ============================================
-- 事件系统
-- ============================================

--- 绑定事件
function xiyuan_smtp_client:on(event, callback)
    self.event:on(event, callback)
    return self
end

--- 解绑事件
function xiyuan_smtp_client:off(event, callback)
    self.event:off(event, callback)
    return self
end

--- 触发事件
function xiyuan_smtp_client:event(event, data)
    self.event:emit("smtp:" .. event, data or {})
    self.event:emit(event, data or {})
end

-- ============================================
-- 属性
-- ============================================

--- 获取状态
function xiyuan_smtp_client:get_state()
    return self.state
end

--- 是否已连接
function xiyuan_smtp_client:is_connected()
    return self.connected
end

--- 是否已认证
function xiyuan_smtp_client:is_authenticated()
    return self.authenticated
end

--- 获取能力
function xiyuan_smtp_client:get_capabilities()
    return self.capabilities
end

-- ============================================
-- 导出
-- ============================================

return {
    new = new,
    STATE = STATE,
    RESPONSE_CODES = RESPONSE_CODES,
}
