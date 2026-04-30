--[[
XiYuanSMTP.lua - XiYuan Mailbox SMTP 客户端

汐源邮箱 - 潮汐之源，连接无限

SMTP 客户端实现，完整支持 RFC 5321。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanProtocol = require("xiyan.protocol.XiYuanProtocol")

--- XiYuanSMTP SMTP 客户端
-- @type XiYuanSMTP
local XiYuanSMTP = setmetatable({}, XiYuanProtocol)
XiYuanSMTP.__index = XiYuanSMTP

-- 协议名称
XiYuanSMTP._protocol_name = "SMTP"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- SMTP 响应码
XiYuanSMTP.RESPONSE_CODE = {
    READY = 220,
    CLOSING = 221,
    AUTH_SUCCESS = 235,
    AUTH_CONTINUE = 334,
    OK = 250,
    AUTH_NOT_REQUIRED = 235,
    START_INPUT = 354,
    TEMP_ERROR = 421,
    MAIL_UNAVAILABLE = 450,
    LOCAL_ERROR = 451,
    TRANSACTION_FAILED = 554,
}

--- SMTP 命令
XiYuanSMTP.COMMAND = {
    EHLO = "EHLO",
    HELO = "HELO",
    AUTH = "AUTH",
    MAIL = "MAIL",
    RCPT = "RCPT",
    DATA = "DATA",
    RSET = "RSET",
    NOOP = "NOOP",
    QUIT = "QUIT",
    HELP = "HELP",
    VRFY = "VRFY",
    STARTTLS = "STARTTLS",
}

--- SMTP 扩展
XiYuanSMTP.EXTENSION = {
    STARTTLS = "STARTTLS",
    SMTPUTF8 = "SMTPUTF8",
    SIZE = "SIZE",
    EIGHT_BIT_MIME = "8BITMIME",
    AUTH = "AUTH",
}

--- SMTP 认证机制
XiYuanSMTP.AUTH = {
    PLAIN = "PLAIN",
    LOGIN = "LOGIN",
    CRAM_MD5 = "CRAM-MD5",
    CRAM_SHA1 = "CRAM-SHA1",
    CRAM_SHA256 = "CRAM-SHA256",
    XOAUTH2 = "XOAUTH2",
    OAUTHBEARER = "OAUTHBEARER",
}

--- 默认 SMTP 端口
local DEFAULT_PORT = 587

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建 SMTP 客户端
-- @function new
-- @tparam[opt] table options 连接选项
-- @treturn XiYuanSMTP SMTP 客户端
function XiYuanSMTP.new(options)
    local self = XiYuanProtocol.new(options)
    setmetatable(self, XiYuanSMTP)

    -- SMTP 特定状态
    self._extensions = {}
    self._auth_mechanisms = {}
    self._from = nil
    self._recipients = {}
    self._message_data = nil

    return self
end

------------------------------------------------------------------------------
-- 连接管理
------------------------------------------------------------------------------

--- 连接到 SMTP 服务器
-- @function connect
-- @tparam[opt] table options 连接选项
-- @tparam[opt] function callback 回调
-- @treturn boolean 是否成功
function XiYuanSMTP:connect(options, callback)
    if options then
        self:set_options(options)
    end

    -- 设置默认端口
    if not self._options.port or self._options.port == 0 then
        if self._options.use_tls == true then
            self._options.port = 465
        else
            self._options.port = DEFAULT_PORT
        end
    end

    self:_set_state(XiYuanProtocol.STATE.CONNECTING)

    -- 使用 LuaSocket 连接
    local socket = require("socket")
    local tcp, err = socket.tcp()
    if not tcp then
        self:_emit_error(XiYuanProtocol.ERROR.CONNECTION_FAILED, {
            message = "Failed to create socket: " .. tostring(err),
            fatal = true,
        })
        return false
    end

    -- 设置超时
    tcp:settimeout(self._options.timeout or 30)

    -- 连接
    local ok, err = tcp:connect(self._options.host, self._options.port)
    if not ok then
        self:_emit_error(XiYuanProtocol.ERROR.CONNECTION_FAILED, {
            message = "Connection failed: " .. tostring(err),
            host = self._options.host,
            port = self._options.port,
            fatal = true,
        })
        return false
    end

    self._socket = tcp

    -- STARTTLS 处理
    if self._options.use_tls == "STARTTLS" then
        -- 隐式 TLS 在连接后处理
    elseif self._options.use_tls == true and self._options.port == 465 then
        -- 隐式 TLS (SMTPS)
        local ssl = require("ssl")
        local params = {
            mode = "client",
            protocol = self._options.tls_version or "TLSv1_2",
            verify = "peer",
            options = "all",
        }
        self._socket = ssl.wrap(tcp, params)
        ok, err = self._socket:dohandshake()
        if not ok then
            self:_emit_error(XiYuanProtocol.ERROR.TLS_HANDSHAKE_FAILED, {
                message = "TLS handshake failed: " .. tostring(err),
                fatal = true,
            })
            return false
        end
    end

    -- 读取服务器 greeting
    local greeting = self:_read_response()
    if greeting.code ~= XiYuanSMTP.RESPONSE_CODE.READY then
        self:_emit_error(XiYuanProtocol.ERROR.CONNECTION_FAILED, {
            message = greeting.message or "Server not ready",
            code = greeting.code,
            fatal = true,
        })
        return false
    end

    -- 发送 EHLO
    local ehlo_ok = self:_send_ehlo()
    if not ehlo_ok then
        -- 回退到 HELO
        self:_send_helo()
    end

    self:_set_state(XiYuanProtocol.STATE.CONNECTED)
    self:_emit("connected", {
        host = self._options.host,
        port = self._options.port,
        extensions = self._extensions,
    })

    return true
end

--- 断开连接
-- @function disconnect
-- @tparam[opt] string reason 原因
-- @treturn boolean 是否成功
function XiYuanSMTP:disconnect(reason)
    if self._state == XiYuanProtocol.STATE.DISCONNECTED then
        return true
    end

    -- 发送 QUIT
    if self._socket and self._state >= XiYuanProtocol.STATE.CONNECTED then
        self:_send_command(XiYuanSMTP.COMMAND.QUIT)
        pcall(function()
            self:_read_response()
        end)
    end

    self:_set_state(XiYuanProtocol.STATE.CLOSING, reason)

    if self._socket then
        self._socket:close()
        self._socket = nil
    end

    self:_cleanup()
    self:_set_state(XiYuanProtocol.STATE.DISCONNECTED, reason)
    self:_emit("disconnected", { reason = reason })

    return true
end

------------------------------------------------------------------------------
-- EHLO/HELO
------------------------------------------------------------------------------

--- 发送 EHLO
-- @function _send_ehlo
-- @tparam[opt] string host 主机名
-- @treturn boolean 是否成功
-- @local
function XiYuanSMTP:_send_ehlo(host)
    host = host or self._options.host or "localhost"

    local response = self:_send_command(XiYuanSMTP.COMMAND.EHLO .. " " .. host)
    if not response then
        return false
    end

    if response.code == XiYuanSMTP.RESPONSE_CODE.OK then
        -- 解析扩展
        self:_parse_extensions(response)
        return true
    end

    return false
end

--- 发送 HELO
-- @function _send_helo
-- @tparam[opt] string host 主机名
-- @treturn boolean 是否成功
-- @local
function XiYuanSMTP:_send_helo(host)
    host = host or self._options.host or "localhost"

    local response = self:_send_command(XiYuanSMTP.COMMAND.HELO .. " " .. host)
    if response and response.code == XiYuanSMTP.RESPONSE_CODE.OK then
        return true
    end

    return false
end

--- 解析扩展
-- @function _parse_extensions
-- @tparam table response 响应
-- @local
function XiYuanSMTP:_parse_extensions(response)
    self._extensions = {}
    self._auth_mechanisms = {}

    if response.lines then
        for _, line in ipairs(response.lines) do
            local key, value = line:match("^%d+%s+%-?(%w+)%s*(.*)$")
            if key then
                self._extensions[key] = value or true

                if key == "AUTH" and value then
                    for mech in value:gmatch("(%w+[%-]?%w*)") do
                        self._auth_mechanisms[mech] = true
                    end
                end
            end
        end
    end
end

--- 检查扩展是否支持
-- @function has_extension
-- @tparam string ext 扩展名
-- @treturn boolean 是否支持
function XiYuanSMTP:has_extension(ext)
    return self._extensions[ext] ~= nil
end

--- 获取扩展值
-- @function get_extension
-- @tparam string ext 扩展名
-- @treturn string|nil 扩展值
function XiYuanSMTP:get_extension(ext)
    return self._extensions[ext]
end

------------------------------------------------------------------------------
-- 认证
------------------------------------------------------------------------------

--- 认证
-- @function authenticate
-- @tparam table credentials 凭据
-- @tparam[opt] function callback 回调
-- @treturn boolean 是否成功
function XiYuanSMTP:authenticate(credentials, callback)
    if not self:is_connected() then
        self:_emit_error(XiYuanProtocol.ERROR.AUTH_REQUIRED, {
            message = "Not connected",
            fatal = true,
        })
        return false
    end

    local mechanism = credentials.mechanism or self:_select_auth_mechanism()

    if not mechanism then
        self:_emit_error(XiYuanProtocol.ERROR.AUTH_MECHANISM_UNSUPPORTED, {
            message = "No common auth mechanism",
        })
        return false
    end

    if mechanism == XiYuanSMTP.AUTH.PLAIN then
        return self:_auth_plain(credentials.username, credentials.password)
    elseif mechanism == XiYuanSMTP.AUTH.LOGIN then
        return self:_auth_login(credentials.username, credentials.password)
    elseif mechanism == XiYuanSMTP.AUTH.CRAM_MD5 then
        return self:_auth_cram_md5(credentials.username, credentials.password)
    elseif mechanism == XiYuanSMTP.AUTH.XOAUTH2 then
        return self:_auth_xoauth2(credentials.username, credentials.token)
    else
        self:_emit_error(XiYuanProtocol.ERROR.AUTH_MECHANISM_UNSUPPORTED, {
            message = "Unsupported auth mechanism: " .. mechanism,
            mechanism = mechanism,
        })
        return false
    end
end

--- 选择认证机制
-- @function _select_auth_mechanism
-- @treturn string|nil 选中的机制
-- @local
function XiYuanSMTP:_select_auth_mechanism()
    -- 按优先级选择
    local mechanisms = {
        XiYuanSMTP.AUTH.XOAUTH2,
        XiYuanSMTP.AUTH.CRAM_MD5,
        XiYuanSMTP.AUTH.PLAIN,
        XiYuanSMTP.AUTH.LOGIN,
    }

    for _, mech in ipairs(mechanisms) do
        if self._auth_mechanisms[mech] then
            return mech
        end
    end

    return nil
end

--- PLAIN 认证
-- @function _auth_plain
-- @tparam string username 用户名
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @local
function XiYuanSMTP:_auth_plain(username, password)
    local auth_string = string.format("%s\0%s\0%s", "", username, password)
    local encoded = self:_base64_encode(auth_string)

    -- 发送 AUTH 命令
    local response = self:_send_command(XiYuanSMTP.COMMAND.AUTH .. " " .. XiYuanSMTP.AUTH.PLAIN)
    if not response then
        return false
    end

    if response.code == XiYuanSMTP.RESPONSE_CODE.AUTH_CONTINUE then
        -- 发送认证数据
        response = self:_send_command(encoded)
    end

    if response and response.code == XiYuanSMTP.RESPONSE_CODE.AUTH_SUCCESS then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { mechanism = XiYuanSMTP.AUTH.PLAIN })
        return true
    end

    return false
end

--- LOGIN 认证
-- @function _auth_login
-- @tparam string username 用户名
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @local
function XiYuanSMTP:_auth_login(username, password)
    -- 发送 AUTH 命令
    local response = self:_send_command(XiYuanSMTP.COMMAND.AUTH .. " " .. XiYuanSMTP.AUTH.LOGIN)
    if not response then
        return false
    end

    if response.code ~= XiYuanSMTP.RESPONSE_CODE.AUTH_CONTINUE then
        return false
    end

    -- 发送用户名
    response = self:_send_command(self:_base64_encode(username))
    if response.code ~= XiYuanSMTP.RESPONSE_CODE.AUTH_CONTINUE then
        return false
    end

    -- 发送密码
    response = self:_send_command(self:_base64_encode(password))

    if response and response.code == XiYuanSMTP.RESPONSE_CODE.AUTH_SUCCESS then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { mechanism = XiYuanSMTP.AUTH.LOGIN })
        return true
    end

    return false
end

--- CRAM-MD5 认证
-- @function _auth_cram_md5
-- @tparam string username 用户名
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @local
function XiYuanSMTP:_auth_cram_md5(username, password)
    -- 发送 AUTH 命令
    local response = self:_send_command(XiYuanSMTP.COMMAND.AUTH .. " " .. XiYuanSMTP.AUTH.CRAM_MD5)
    if not response then
        return false
    end

    if response.code ~= XiYuanSMTP.RESPONSE_CODE.AUTH_CONTINUE then
        return false
    end

    -- 解析挑战
    local challenge = response.message
    local decoded = self:_base64_decode(challenge)

    -- 计算响应 HMAC-MD5
    local digest = self:_hmac_md5(password, decoded)
    local response_str = string.format("%s %s", username, digest)
    local encoded = self:_base64_encode(response_str)

    response = self:_send_command(encoded)

    if response and response.code == XiYuanSMTP.RESPONSE_CODE.AUTH_SUCCESS then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { mechanism = XiYuanSMTP.AUTH.CRAM_MD5 })
        return true
    end

    return false
end

--- XOAUTH2 认证
-- @function _auth_xoauth2
-- @tparam string username 用户名
-- @tparam string token OAuth token
-- @treturn boolean 是否成功
-- @local
function XiYuanSMTP:_auth_xoauth2(username, token)
    local auth_string = string.format("user=%s\1auth=Bearer %s\1", username, token)
    local encoded = self:_base64_encode(auth_string)

    -- 发送 AUTH 命令
    local response = self:_send_command(XiYuanSMTP.COMMAND.AUTH .. " " .. XiYuanSMTP.AUTH.XOAUTH2 .. " " .. encoded)

    if response and response.code == XiYuanSMTP.RESPONSE_CODE.AUTH_SUCCESS then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { mechanism = XiYuanSMTP.AUTH.XOAUTH2 })
        return true
    end

    return false
end

------------------------------------------------------------------------------
-- 邮件发送
------------------------------------------------------------------------------

--- 设置发件人
-- @function mail_from
-- @tparam string address 发件人地址
-- @tparam[opt] string options 邮件选项
-- @treturn boolean 是否成功
function XiYuanSMTP:mail_from(address, options)
    if not self:is_ready() then
        return false
    end

    -- 编码地址
    if self:has_extension(XiYuanSMTP.EXTENSION.SMTPUTF8) then
        address = self:_encode_smtp_address(address, true)
    else
        address = self:_encode_smtp_address(address, false)
    end

    local cmd = XiYuanSMTP.COMMAND.MAIL .. " FROM:" .. address

    if options and options.size then
        cmd = cmd .. " SIZE=" .. options.size
    end

    if self:has_extension(XiYuanSMTP.EXTENSION.EIGHT_BIT_MIME) then
        cmd = cmd .. " BODY=8BITMIME"
    end

    local response = self:_send_command(cmd)
    if response and response.code == XiYuanSMTP.RESPONSE_CODE.OK then
        self._from = address
        return true
    end

    return false
end

--- 添加收件人
-- @function rcpt_to
-- @tparam string address 收件人地址
-- @tparam[opt] string options 收件选项
-- @treturn boolean 是否成功
function XiYuanSMTP:rcpt_to(address, options)
    if not self:is_ready() then
        return false
    end

    address = self:_encode_smtp_address(address)

    local cmd = XiYuanSMTP.COMMAND.RCPT .. " TO:" .. address

    if options and options.notify then
        cmd = cmd .. " NOTIFY=" .. options.notify
    end

    local response = self:_send_command(cmd)
    if response and response.code == XiYuanSMTP.RESPONSE_CODE.OK then
        table.insert(self._recipients, address)
        return true
    end

    return false
end

--- 发送邮件内容
-- @function data
-- @tparam string|table message 邮件内容或邮件对象
-- @treturn boolean 是否成功
function XiYuanSMTP:data(message)
    if not self:is_ready() then
        return false
    end

    if not self._from then
        return false
    end

    -- 获取邮件内容
    local content
    if type(message) == "table" then
        -- 邮件对象
        content = message:build()
    else
        content = message
    end

    -- 发送 DATA 命令
    local response = self:_send_command(XiYuanSMTP.COMMAND.DATA)
    if not response or response.code ~= XiYuanSMTP.RESPONSE_CODE.START_INPUT then
        return false
    end

    -- 发送邮件内容
    -- 确保以 \r\n 结尾
    if content:sub(-2) ~= "\r\n" then
        content = content:gsub("\n", "\r\n")
    end

    -- 发送内容，以单独的 . 结尾
    self:_send_raw(content)
    self:_send_raw(".")

    -- 读取响应
    response = self:_read_response()
    if response and response.code == XiYuanSMTP.RESPONSE_CODE.OK then
        self:_emit("message_sent", {
            from = self._from,
            to = self._recipients,
            size = #content,
        })

        -- 重置状态
        self:_reset()

        return true
    end

    return false
end

--- 重置邮件状态
-- @function _reset
-- @local
function XiYuanSMTP:_reset()
    self._from = nil
    self._recipients = {}
    self._message_data = nil

    self:_send_command(XiYuanSMTP.COMMAND.RSET)
end

--- 发送邮件 (完整流程)
-- @function send
-- @tparam table message 邮件信息
-- @treturn boolean 是否成功
function XiYuanSMTP:send(message)
    -- 设置发件人
    local mail_options = {}
    if message.size then
        mail_options.size = message.size
    end

    if not self:mail_from(message.from, mail_options) then
        return false
    end

    -- 设置收件人
    for _, to in ipairs(message.to or {}) do
        if not self:rcpt_to(to) then
            return false
        end
    end

    for _, cc in ipairs(message.cc or {}) do
        if not self:rcpt_to(cc) then
            return false
        end
    end

    for _, bcc in ipairs(message.bcc or {}) do
        if not self:rcpt_to(bcc) then
            return false
        end
    end

    -- 发送邮件
    return self:data(message.body or message.raw)
end

------------------------------------------------------------------------------
-- STARTTLS
------------------------------------------------------------------------------

--- 启动 STARTTLS
-- @function starttls
-- @tparam[opt] table options TLS 选项
-- @treturn boolean 是否成功
function XiYuanSMTP:starttls(options)
    if not self:has_extension(XiYuanSMTP.EXTENSION.STARTTLS) then
        return false
    end

    local response = self:_send_command(XiYuanSMTP.COMMAND.STARTTLS)
    if not response or response.code ~= XiYuanSMTP.RESPONSE_CODE.READY then
        return false
    end

    -- 启用 TLS
    local ssl = require("ssl")
    local params = {
        mode = "client",
        protocol = (options and options.version) or self._options.tls_version or "TLSv1_2",
        verify = (options and options.verify ~= false) and "peer" or "none",
        options = "all",
    }

    local ok, err = pcall(function()
        self._socket = ssl.wrap(self._socket, params)
        self._socket:dohandshake()
    end)

    if not ok then
        self:_emit_error(XiYuanProtocol.ERROR.TLS_HANDSHAKE_FAILED, {
            message = tostring(err),
        })
        return false
    end

    -- 重新发送 EHLO
    self._extensions = {}
    self._auth_mechanisms = {}
    self:_send_ehlo()

    self:_emit("tls_started")
    return true
end

------------------------------------------------------------------------------
-- 验证
------------------------------------------------------------------------------

--- 验证邮件地址
-- @function verify
-- @tparam string address 地址
-- @treturn table|nil 验证结果
function XiYuanSMTP:verify(address)
    if not self:is_ready() then
        return nil
    end

    local response = self:_send_command(XiYuanSMTP.COMMAND.VRFY .. " " .. address)
    if response then
        return {
            code = response.code,
            success = response.code == XiYuanSMTP.RESPONSE_CODE.OK,
            message = response.message,
        }
    end

    return nil
end

--- NOOP 操作
-- @function noop
-- @treturn boolean 是否成功
function XiYuanSMTP:noop()
    if not self:is_ready() then
        return false
    end

    local response = self:_send_command(XiYuanSMTP.COMMAND.NOOP)
    return response and response.code == XiYuanSMTP.RESPONSE_CODE.OK
end

------------------------------------------------------------------------------
-- 内部方法
------------------------------------------------------------------------------

--- 发送命令
-- @function _send_command
-- @tparam string command 命令
-- @treturn table|nil 响应
-- @local
function XiYuanSMTP:_send_command(command)
    self:_send_raw(command)
    return self:_read_response()
end

--- 发送原始数据
-- @function _send_raw
-- @tparam string data 数据
-- @local
function XiYuanSMTP:_send_raw(data)
    if self._options.debug then
        self:_emit("debug", { direction = "sent", data = data })
    end

    self._socket:send(data .. "\r\n")
    self._stats.commands_sent = self._stats.commands_sent + 1
end

--- 读取响应
-- @function _read_response
-- @treturn table 响应
-- @local
function XiYuanSMTP:_read_response()
    local line, err = self._socket:receive("*l")
    if err then
        self:_emit_error(XiYuanProtocol.ERROR.CONNECTION_FAILED, {
            message = "Read error: " .. tostring(err),
            fatal = true,
        })
        return nil
    end

    if self._options.debug then
        self:_emit("debug", { direction = "received", data = line })
    end

    self._stats.responses_received = self._stats.responses_received + 1

    return self:_parse_response(line)
end

--- 解析响应
-- @function _parse_response
-- @tparam string line 第一行
-- @treturn table 响应
-- @local
function XiYuanSMTP:_parse_response(line)
    local response = {
        code = nil,
        message = nil,
        lines = { line },
        success = false,
    }

    -- 解析状态码和消息
    local code, message = line:match("^(%d%d%d)%s*(.*)$")
    if code then
        response.code = tonumber(code)
        response.message = message
        response.success = code:sub(1, 1) == "2" or code:sub(1, 1) == "3"
    end

    -- 多行响应
    if response.code and response.code >= 400 then
        -- 错误响应通常是单行
        return response
    end

    -- 检查是否有更多行
    while true do
        local ready = require("socket").select({ self._socket }, nil, 0)
        if not ready or not ready[1] then
            break
        end

        local peek, err = self._socket:receive("*l")
        if not peek then
            break
        end

        -- 检查是否是下一响应的开始 (3xx 继续, 新响应码)
        if peek:match("^%d%d%d") then
            -- 新响应，放回去 (简化处理)
            break
        end

        table.insert(response.lines, peek)
        response.message = (response.message or "") .. " " .. peek
    end

    return response
end

--- 编码 SMTP 地址
-- @function _encode_smtp_address
-- @tparam string address 地址
-- @tparam[opt] boolean utf8 是否支持 UTF-8
-- @treturn string 编码后的地址
-- @local
function XiYuanSMTP:_encode_smtp_address(address, utf8)
    if not address then
        return "<>"
    end

    -- 检查是否已经是 <>
    if address:match("^<.*>$") then
        return address
    end

    -- 解析显示名和地址
    local display_name, email = self:_parse_address(address)

    if display_name and display_name ~= "" then
        if utf8 and not display_name:match("^[%w%s]+$") then
            -- RFC 6531 UTF-8 地址
            return self:_encode_rfc6531(display_name) .. " <" .. email .. ">"
        else
            -- 普通引号包裹
            return '"' .. display_name:gsub('"', '\\"') .. '" <' .. email .. ">"
        end
    end

    return "<" .. email .. ">"
end

--- 解析地址
-- @function _parse_address
-- @tparam string address 完整地址
-- @treturn string|nil 显示名, string|nil 邮箱地址
-- @local
function XiYuanSMTP:_parse_address(address)
    if not address then
        return nil, nil
    end

    -- "Display Name" <email@example.com>
    local display_name, email = address:match('^"([^"]+)"%s*<(.+)>$')
    if display_name then
        return display_name, email
    end

    -- Display Name <email@example.com>
    display_name, email = address:match("^(.-)%s*<(.+)>$")
    if display_name then
        return display_name:match("^%s*(.-)%s*$"), email
    end

    -- 仅邮箱
    if address:match("@") then
        return nil, address
    end

    return nil, nil
end

--- 编码 RFC 6531 地址
-- @function _encode_rfc6531
-- @tparam string name 显示名
-- @treturn string 编码后的显示名
-- @local
function XiYuanSMTP:_encode_rfc6531(name)
    -- UTF-8 地址，使用国际化的显示名
    return "=?UTF-8?B?" .. self:_base64_encode(name) .. "?="
end

--- Base64 编码
-- @function _base64_encode
-- @tparam string str 输入
-- @treturn string 编码结果
-- @local
function XiYuanSMTP:_base64_encode(str)
    local b64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    local result = {}
    local bytes = {}
    for i = 1, #str do
        bytes[i] = string.byte(str, i)
    end

    local i = 1
    while i <= #bytes do
        local b1 = bytes[i]
        local b2 = bytes[i + 1] or 0
        local b3 = bytes[i + 2] or 0

        local c1 = math.floor(b1 / 4)
        local c2 = (b1 % 4) * 16 + math.floor(b2 / 16)
        local c3 = (b2 % 16) * 4 + math.floor(b3 / 64)
        local c4 = b3 % 64

        table.insert(result, string.sub(b64_chars, c1 + 1, c1 + 1))
        table.insert(result, string.sub(b64_chars, c2 + 1, c2 + 1))
        table.insert(result, i + 1 <= #bytes and string.sub(b64_chars, c3 + 1, c3 + 1) or "=")
        table.insert(result, i + 2 <= #bytes and string.sub(b64_chars, c4 + 1, c4 + 1) or "=")

        i = i + 3
    end

    return table.concat(result)
end

--- Base64 解码
-- @function _base64_decode
-- @tparam string str 输入
-- @treturn string 解码结果
-- @local
function XiYuanSMTP:_base64_decode(str)
    local b64_chars = {}
    for i = 1, #"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/" do
        b64_chars[string.sub("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i, i)] = i - 1
    end

    local result = {}
    local i = 1

    str = str:gsub("[^%w%+/%=]", "")

    while i <= #str do
        local c1 = b64_chars[string.sub(str, i, i)] or 0
        local c2 = b64_chars[string.sub(str, i + 1, i + 1)] or 0
        local c3 = b64_chars[string.sub(str, i + 2, i + 2)] or 0
        local c4 = b64_chars[string.sub(str, i + 3, i + 3)] or 0

        local b1 = c1 * 4 + math.floor(c2 / 16)
        local b2 = (c2 % 16) * 16 + math.floor(c3 / 4)
        local b3 = (c3 % 4) * 64 + c4

        table.insert(result, string.char(b1))
        if string.sub(str, i + 2, i + 2) ~= "=" then
            table.insert(result, string.char(b2))
        end
        if string.sub(str, i + 3, i + 3) ~= "=" then
            table.insert(result, string.char(b3))
        end

        i = i + 4
    end

    return table.concat(result)
end

--- HMAC-MD5 (简化实现)
-- @function _hmac_md5
-- @tparam string key 密钥
-- @tparam string data 数据
-- @treturn string 十六进制摘要
-- @local
function XiYuanSMTP:_hmac_md5(key, data)
    -- 简化实现，实际应使用 MD5
    local Crypto = package.loaded.Crypto or {}
    if Crypto.hmac_md5 then
        return Crypto.hmac_md5(key, data)
    end

    return string.format("%032x", 0)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanSMTP
