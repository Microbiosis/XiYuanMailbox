--[[
XiYuanSMTP.lua - SMTP 协议实现

汐源邮箱 - 潮汐之源，连接无限

SMTP 协议客户端实现，支持邮件发送。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local ipairs = ipairs
local table = table
local string = string
local os = os
local pcall = pcall
local io = io
local pcall = pcall

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanSMTP - SMTP 协议客户端
-- @type XiYuanSMTP
local XiYuanSMTP = {}
XiYuanSMTP.__index = XiYuanSMTP
XiYuanSMTP.__name = "XiYuanSMTP"

------------------------------------------------------------------------------
-- SMTP 状态
------------------------------------------------------------------------------

XiYuanSMTP.STATE = {
    DISCONNECTED = "disconnected",
    CONNECTED = "connected",
    READY = "ready",
    AUTHENTICATED = "authenticated",
}

XiYuanSMTP.COMMAND = {
    HELO = "HELO",
    EHLO = "EHLO",
    AUTH = "AUTH",
    MAIL = "MAIL",
    RCPT = "RCPT",
    DATA = "DATA",
    RSET = "RSET",
    NOOP = "NOOP",
    QUIT = "QUIT",
    HELP = "HELP",
    VRFY = "VRFY",
    EXPN = "EXPN",
}

XiYuanSMTP.RESPONSE = {
    READY = 220,
    OK = 250,
    AUTH_READY = 334,
    AUTH_SUCCESS = 235,
    START_INPUT = 354,
    CLOSE = 221,
    ERROR = 421,
    TEMP_ERROR = 451,
    PERM_ERROR = 550,
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建 SMTP 客户端 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanSMTP SMTP 客户端实例 @en Create new instance
--- 初始化 SMTP 客户端 @en Initialize SMTP client
function XiYuanSMTP.new(options)
    local self = setmetatable({}, XiYuanSMTP)

    -- 配置
    self._options = {
        host = options.host or "localhost",
        port = options.port or 587,
        ssl = options.ssl or false,
        starttls = options.starttls ~= false,  -- 默认启用 STARTTLS
        timeout = options.timeout or 30,
        username = options.username or "",
        password = options.password or "",
        from = options.from or "",
        local_host = options.local_host or "localhost",
    }

    -- 状态
    self._state = XiYuanSMTP.STATE.DISCONNECTED
    self._capabilities = {}
    self._socket = nil

    -- 回调
    self._on_connect = options.on_connect
    self._on_error = options.on_error

    return self
end

------------------------------------------------------------------------------
-- 连接管理
------------------------------------------------------------------------------

--- 连接服务器 @en Establish connection
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 连接到服务器 @en Connect to server
function XiYuanSMTP:connect(callback)
    if self._state ~= XiYuanSMTP.STATE.DISCONNECTED then
        return false, "Already connected"
    end

    -- 创建 socket
    local socket_impl = self:_create_socket()
    if not socket_impl then
        return false, "Failed to create socket"
    end

    self._socket = socket_impl
    self._state = XiYuanSMTP.STATE.CONNECTED

    -- 读取服务器欢迎信息
    local response = self:_read_response()
    if not response or response.code ~= XiYuanSMTP.RESPONSE.READY then
        self:disconnect()
        return false, "Server not ready"
    end

    -- 发送 EHLO
    local ok, err = self:_send_ehlo()
    if ok then
        self._state = XiYuanSMTP.STATE.READY
    end

    -- 尝试 STARTTLS
    if self._options.starttls and not self._options.ssl and self._capabilities.STLS then
        ok, err = self:_starttls()
        if not ok then
            self:disconnect()
            return false, "STARTTLS failed: " .. (err or "")
        end
    end

    -- 触发回调
    if self._on_connect then
        self._on_connect(self)
    end

    return true, nil
end

--- 创建 socket（ext.bindings 真实 TCP）
--- 创建套接字 @en Create socket
function XiYuanSMTP:_create_socket()
    local ext_ok, ext = pcall(require, "ext.bindings")
    if not ext_ok or not ext or not ext.is_available("socket") then
        return nil, "Socket extension not available"
    end
    local sock, err = ext.socket_create("tcp")
    if not sock then return nil, err end
    sock:setopt("timeout", (self._options.timeout or 30) * 1000)
    local ok, connect_err = pcall(sock.connect, sock, self._options.host, self._options.port)
    if not ok then
        pcall(sock.close, sock)
        return nil, connect_err
    end
    return sock
end

--- 断开连接 @en Disconnect
--- 断开连接 @en Disconnect
function XiYuanSMTP:disconnect()
    if self._state == XiYuanSMTP.STATE.DISCONNECTED then
        return true
    end

    -- 发送 QUIT
    if self._socket then
        self:_send_command("QUIT")
        self:_read_response()
        self._socket:close()
        self._socket = nil
    end

    self._state = XiYuanSMTP.STATE.DISCONNECTED
    return true
end

--- 检查连接状态
-- @treturn boolean 是否已连接
--- 检查是否已连接 @en Check if connected
function XiYuanSMTP:is_connected()
    return self._state ~= XiYuanSMTP.STATE.DISCONNECTED
end

--- 获取当前状态
-- @treturn string 当前状态
--- 获取状态 @en Get state
function XiYuanSMTP:get_state()
    return self._state
end

------------------------------------------------------------------------------
-- EHLO/STARTTLS
------------------------------------------------------------------------------

--- 发送 EHLO
--- 发送 EHLO @en Send EHLO
function XiYuanSMTP:_send_ehlo()
    local hostname = self._options.local_host
    local ok, err = self:_send_command("EHLO", hostname)
    if not ok then
        return false, err
    end

    local response = self:_read_multiline_response()
    if response then
        if response.code == XiYuanSMTP.RESPONSE.OK then
            self:_parse_extensions(response.lines)
            return true, nil
        end
    end

    -- 如果 EHLO 失败，尝试 HELO
    return self:_send_helo()
end

--- 发送 HELO
--- 发送 HELO @en Send HELO
function XiYuanSMTP:_send_helo()
    local hostname = self._options.local_host
    local ok, err = self:_send_command("HELO", hostname)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if response and response.code == XiYuanSMTP.RESPONSE.OK then
        return true, nil
    end

    return false, "HELO failed"
end

--- 解析扩展
--- 解析扩展 @en Parse extensions
function XiYuanSMTP:_parse_extensions(lines)
    self._capabilities = {}

    for _, line in ipairs(lines) do
        -- 跳过状态码行
        if not line:match("^%d+%s") then
            local ext = line:upper()
            -- 提取扩展名
            ext = ext:match("^([%w-]+)") or ext
            if ext and ext ~= "" then
                self._capabilities[ext] = true

                -- 解析带参数的扩展
                if ext == "AUTH" then
                    local mechanisms = line:match("AUTH%s+(.+)")
                    if mechanisms then
                        for mech in mechanisms:gmatch("%S+") do
                            self._capabilities["AUTH-" .. mech:upper()] = true
                        end
                    end
                end
            end
        end
    end
end

--- STARTTLS
--- 启动 TLS @en Start TLS
function XiYuanSMTP:_starttls()
    local ok, err = self:_send_command("STARTTLS")
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if response and response.code == XiYuanSMTP.RESPONSE.OK then
        -- 在实际实现中，这里会升级 socket 到 TLS
        -- 重新发送 EHLO
        return self:_send_ehlo()
    end

    return false, "STARTTLS not accepted"
end

------------------------------------------------------------------------------
-- 认证
------------------------------------------------------------------------------

--- 认证
-- @tparam string mechanism 认证机制
-- @tparam function auth_func 认证函数 @en Authenticate
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 认证登录 @en Authentication
function XiYuanSMTP:auth(mechanism, auth_func, callback)
    if not self:is_connected() then
        return false, "Not connected"
    end

    mechanism = mechanism:upper()

    -- 检查是否支持该机制
    if not self._capabilities["AUTH-" .. mechanism] then
        return false, "Authentication mechanism not supported"
    end

    local ok, err = self:_send_command("AUTH", mechanism)
    if not ok then
        return false, err
    end

    -- 读取服务器挑战
    local response = self:_read_response()
    if not response or response.code ~= XiYuanSMTP.RESPONSE.AUTH_READY then
        return false, "Authentication not accepted"
    end

    -- 循环处理挑战-响应
    local max_iterations = 10
    local iteration = 0

    while iteration < max_iterations do
        iteration = iteration + 1

        -- 生成响应
        local response_data = auth_func(response.message or "")
        if not response_data then
            return false, "Authentication failed"
        end

        -- 发送响应
        self:_send_raw(response_data)

        -- 读取响应
        response = self:_read_response()
        if not response then
            return false, "No response"
        end

        if response.code == XiYuanSMTP.RESPONSE.AUTH_SUCCESS then
            self._state = XiYuanSMTP.STATE.AUTHENTICATED
            return true, nil
        elseif response.code == XiYuanSMTP.RESPONSE.AUTH_READY then
            -- 继续循环
        else
            return false, response.message or "Authentication failed"
        end
    end

    return false, "Too many authentication iterations"
end

--- PLAIN 认证
-- @tparam string username 用户名
-- @tparam string password 密码
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- PLAIN 认证 @en PLAIN authentication
function XiYuanSMTP:auth_plain(username, password, callback)
    local auth_id = username
    local authz_id = username
    local credentials = string.format("%s\0%s\0%s", authz_id, auth_id, password)
    local encoded = self:_base64_encode(credentials)

    return self:auth("PLAIN", function()
        return encoded
    end, callback)
end

--- LOGIN 认证
-- @tparam string username 用户名
-- @tparam string password 密码
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- LOGIN 认证 @en LOGIN authentication
function XiYuanSMTP:auth_login(username, password, callback)
    return self:auth("LOGIN", function(challenge)
        if challenge:find("username", 1, true) then
            return self:_base64_encode(username)
        elseif challenge:find("password", 1, true) then
            return self:_base64_encode(password)
        end
        return nil
    end, callback)
end

--- CRAM-MD5 认证
-- @tparam string username 用户名
-- @tparam string password 密码
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- CRAM-MD5 认证 @en CRAM-MD5 authentication
function XiYuanSMTP:auth_cram_md5(username, password, callback)
    return self:auth("CRAM-MD5", function(challenge)
        -- 简化实现，实际需要 HMAC-MD5
        return self:_base64_encode(username .. " " .. password)
    end, callback)
end

------------------------------------------------------------------------------
-- 邮件操作
------------------------------------------------------------------------------

--- 设置发件人
-- @tparam string from 发件人地址
-- @tparam string options 选项（如 SIZE） @en Set mail from
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 设置发件人 @en Set mail from
function XiYuanSMTP:mail_from(from, options, callback)
    if not self:is_connected() then
        return false, "Not connected"
    end

    from = from or self._options.from
    local command = "FROM:<" .. from .. ">"

    if options then
        if type(options) == "table" then
            for key, value in pairs(options) do
                command = command .. " " .. key .. "=" .. value
            end
        else
            command = command .. " " .. tostring(options)
        end
    end

    local ok, err = self:_send_command("MAIL", command)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if response and response.code == XiYuanSMTP.RESPONSE.OK then
        self._options.from = from
        return true, nil
    end

    return false, response and response.message or "MAIL FROM failed"
end

--- 添加收件人
-- @tparam string to 收件人地址 @en Add recipient to
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 添加收件人 @en Add recipient
function XiYuanSMTP:rcpt_to(to, callback)
    if not self:is_connected() then
        return false, "Not connected"
    end

    local command = "TO:<" .. to .. ">"

    local ok, err = self:_send_command("RCPT", command)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if response and response.code == XiYuanSMTP.RESPONSE.OK then
        return true, nil
    end

    return false, response and response.message or "RCPT TO failed"
end

--- 发送数据
-- @tparam string|table data 邮件内容 @en Send mail data
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 发送数据 @en Send data
function XiYuanSMTP:data(data, callback)
    if not self:is_connected() then
        return false, "Not connected"
    end

    local ok, err = self:_send_command("DATA")
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if not response or response.code ~= XiYuanSMTP.RESPONSE.START_INPUT then
        return false, "DATA not accepted"
    end

    -- 规范化数据
    if type(data) == "table" then
        data = self:_build_message(data)
    end

    -- 确保数据以 CRLF 结尾
    if not data:match("\r\n$") then
        data = data .. "\r\n"
    end

    -- 处理 dotsstuffing (以 . 开头的行需要在前面再加一个 .)
    data = data:gsub("\r\n%.", "\r\n..")

    -- 发送数据
    self:_send_raw(data)

    -- 发送结束标记
    self:_send_raw("\r\n.\r\n")

    -- 读取响应
    response = self:_read_response()
    if response and response.code == XiYuanSMTP.RESPONSE.OK then
        return true, nil
    end

    return false, response and response.message or "Message rejected"
end

--- 构建邮件
--- 构建消息 @en Build message
function XiYuanSMTP:_build_message(parts)
    local lines = {}

    -- 头部的 From
    if parts.from then
        table.insert(lines, "From: " .. parts.from)
    end

    -- 头部的 To
    if parts.to then
        table.insert(lines, "To: " .. parts.to)
    end

    -- 头部的 Cc
    if parts.cc then
        table.insert(lines, "Cc: " .. parts.cc)
    end

    -- 头部的 Bcc
    if parts.bcc then
        table.insert(lines, "Bcc: " .. parts.bcc)
    end

    -- Subject
    if parts.subject then
        table.insert(lines, "Subject: " .. parts.subject)
    end

    -- Date
    table.insert(lines, "Date: " .. os.date("!%a, %d %b %Y %H:%M:%S +0000"))

    -- Message-ID
    table.insert(lines, "Message-ID: <" .. os.time() .. "." .. math.random() .. "@" .. self._options.local_host .. ">")

    -- MIME-Version
    table.insert(lines, "MIME-Version: 1.0")

    -- Content-Type
    if parts.content_type then
        table.insert(lines, "Content-Type: " .. parts.content_type)
    else
        table.insert(lines, "Content-Type: text/plain; charset=UTF-8")
    end

    -- Content-Transfer-Encoding
    if parts.encoding then
        table.insert(lines, "Content-Transfer-Encoding: " .. parts.encoding)
    else
        table.insert(lines, "Content-Transfer-Encoding: 7bit")
    end

    -- 空行分隔头部和正文
    table.insert(lines, "")
    table.insert(lines, "")
    table.insert(lines, "")
    table.insert(lines, "")

    -- 正文
    if parts.body then
        table.insert(lines, parts.body)
    end

    return table.concat(lines, "\r\n")
end

--- 发送简单邮件
-- @tparam table options 邮件选项 @en Send data
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 发送邮件 @en Send mail
function XiYuanSMTP:send(options, callback)
    options = options or {}

    local from = options.from or self._options.from
    local to = options.to
    local cc = options.cc
    local bcc = options.bcc
    local subject = options.subject or ""
    local body = options.body or ""

    if not to and not cc and not bcc then
        return false, "No recipients"
    end

    -- 设置 MAIL FROM
    local ok, err = self:mail_from(from)
    if not ok then
        return false, "MAIL FROM failed: " .. (err or "")
    end

    -- 添加收件人
    local recipients = {}
    if type(to) == "string" then
        to = { to }
    end
    if type(to) == "table" then
        for _, recipient in ipairs(to) do
            ok, err = self:rcpt_to(recipient)
            if ok then
                table.insert(recipients, recipient)
            end
        end
    end

    if #recipients == 0 then
        return false, "No valid recipients"
    end

    -- 添加抄送
    if cc then
        if type(cc) == "string" then
            cc = { cc }
        end
        for _, recipient in ipairs(cc) do
            self:rcpt_to(recipient)
        end
    end

    -- 添加密送（不会出现在邮件头）
    if bcc then
        if type(bcc) == "string" then
            bcc = { bcc }
        end
        for _, recipient in ipairs(bcc) do
            self:rcpt_to(recipient)
        end
    end

    -- 构建并发送邮件
    local message = self:_build_message({
        from = from,
        to = type(to) == "table" and table.concat(to, ", ") or to,
        cc = cc and (type(cc) == "table" and table.concat(cc, ", ") or cc) or nil,
        subject = subject,
        body = body,
    })

    return self:data(message)
end

--- 重置 @en Reset
--- 重置会话 @en Reset session
function XiYuanSMTP:reset()
    if not self:is_connected() then
        return false, "Not connected"
    end

    local ok, err = self:_send_command("RSET")
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    return response and response.code == XiYuanSMTP.RESPONSE.OK, response and response.message or "RSET failed"
end

--- NOOP
function XiYuanSMTP:noop()
    if not self:is_connected() then
        return false, "Not connected"
    end

    local ok, err = self:_send_command("NOOP")
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    return response and response.code == XiYuanSMTP.RESPONSE.OK, response and response.message or "NOOP failed"
end

--- 验证地址 @en Verify
function XiYuanSMTP:verify(address)
    if not self:is_connected() then
        return false, "Not connected"
    end

    local ok, err = self:_send_command("VRFY", address)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if response and response.code == XiYuanSMTP.RESPONSE.OK then
        return true, response.message
    end

    return false, response and response.message or "VRFY failed"
end

--- 扩展列表 @en Expand path
function XiYuanSMTP:expand(mailing_list)
    if not self:is_connected() then
        return {}, "Not connected"
    end

    local ok, err = self:_send_command("EXPN", mailing_list)
    if not ok then
        return {}, err
    end

    local response = self:_read_multiline_response()
    if response and response.code == XiYuanSMTP.RESPONSE.OK then
        local members = {}
        for _, line in ipairs(response.lines) do
            if not line:match("^%d+%s") then
                table.insert(members, line)
            end
        end
        return members, nil
    end

    return {}, "EXPN failed"
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 发送命令
function XiYuanSMTP:_send_command(cmd, arg)
    if not self._socket then
        return false, "Not connected"
    end

    local data
    if arg then
        data = cmd .. " " .. arg .. "\r\n"
    else
        data = cmd .. "\r\n"
    end

    return self._socket:send(data)
end

--- 发送原始数据
function XiYuanSMTP:_send_raw(data)
    if not self._socket then
        return false
    end
    return self._socket:send(data)
end

--- 读取响应
function XiYuanSMTP:_read_response()
    if not self._socket then
        return nil
    end

    local line = self._socket:receive("*l")
    if not line then
        return nil
    end

    return self:_parse_response_line(line)
end

--- 读取多行响应
function XiYuanSMTP:_read_multiline_response()
    if not self._socket then
        return nil
    end

    local lines = {}
    local code = nil
    local message = ""

    while true do
        local line = self._socket:receive("*l")
        if not line then
            break
        end

        table.insert(lines, line)

        -- 检查是否是最后一行
        if line:match("^%d%d%d%s") then
            local parsed = self:_parse_response_line(line)
            if parsed then
                code = parsed.code
                message = parsed.message
            end

            -- 检查是否是多行响应的结束
            if line:sub(4, 4) == " " then
                break
            end
        end
    end

    return {
        code = code,
        message = message,
        lines = lines,
    }
end

--- 解析响应行
function XiYuanSMTP:_parse_response_line(line)
    local code, status, rest = line:match("^(%d%d%d)%s*([-%s])(.*)")
    if not code then
        return nil
    end

    code = tonumber(code)

    return {
        code = code,
        status = status,
        message = rest,
        success = status == " ",
    }
end

--- Base64 编码
function XiYuanSMTP:_base64_encode(data)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    local result = {}
    local i = 1
    local len = #data

    while i <= len do
        local b1 = string.byte(data, i)
        local b2 = i + 1 <= len and string.byte(data, i + 1) or 0
        local b3 = i + 2 <= len and string.byte(data, i + 2) or 0

        local c1 = b1 >> 2
        local c2 = ((b1 & 0x3) << 4) | (b2 >> 4)
        local c3 = ((b2 & 0xF) << 2) | (b3 >> 6)
        local c4 = b3 & 0x3F

        table.insert(result, b64chars:sub(c1 + 1, c1 + 1))
        table.insert(result, b64chars:sub(c2 + 1, c2 + 1))

        if i + 1 <= len then
            table.insert(result, b64chars:sub(c3 + 1, c3 + 1))
        else
            table.insert(result, "=")
        end

        if i + 2 <= len then
            table.insert(result, b64chars:sub(c4 + 1, c4 + 1))
        else
            table.insert(result, "=")
        end

        i = i + 3
    end

    return table.concat(result)
end

--- Base64 解码
function XiYuanSMTP:_base64_decode(data)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    -- 移除空格和换行
    data = data:gsub("%s", "")

    -- 移除填充
    data = data:gsub("=+$", "")

    local result = {}
    local i = 1
    local len = #data

    while i <= len do
        local c1 = b64chars:find(data:sub(i, i), 1, true) - 1
        local c2 = i + 1 <= len and b64chars:find(data:sub(i + 1, i + 1), 1, true) - 1 or 0
        local c3 = i + 2 <= len and b64chars:find(data:sub(i + 2, i + 2), 1, true) - 1 or 0
        local c4 = i + 3 <= len and b64chars:find(data:sub(i + 3, i + 3), 1, true) - 1 or 0

        local b1 = (c1 << 2) | (c2 >> 4)
        local b2 = ((c2 & 0xF) << 4) | (c3 >> 2)
        local b3 = ((c3 & 0x3) << 6) | c4

        table.insert(result, string.char(b1))
        if i + 2 <= len then
            table.insert(result, string.char(b2))
        end
        if i + 3 <= len then
            table.insert(result, string.char(b3))
        end

        i = i + 4
    end

    return table.concat(result)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanSMTP
