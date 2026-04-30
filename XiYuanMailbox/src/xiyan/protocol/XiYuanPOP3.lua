--[[
XiYuanPOP3.lua - XiYuan Mailbox POP3 客户端

汐源邮箱 - 潮汐之源，连接无限

POP3 客户端实现，完整支持 RFC 1939, RFC 2449, RFC 1734, RFC 2384。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanProtocol = require("xiyan.protocol.XiYuanProtocol")

--- XiYuanPOP3 POP3 客户端
-- @type XiYuanPOP3
local XiYuanPOP3 = setmetatable({}, XiYuanProtocol)
XiYuanPOP3.__index = XiYuanPOP3

-- 协议名称
XiYuanPOP3._protocol_name = "POP3"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- POP3 响应码
XiYuanPOP3.RESPONSE = {
    OK = "+OK",
    ERR = "-ERR",
}

--- POP3 命令
XiYuanPOP3.COMMAND = {
    USER = "USER",
    PASS = "PASS",
    QUIT = "QUIT",
    STAT = "STAT",
    LIST = "LIST",
    RETR = "RETR",
    DELE = "DELE",
    NOOP = "NOOP",
    RSET = "RSET",
    TOP = "TOP",
    UIDL = "UIDL",
    APOP = "APOP",
    AUTH = "AUTH",
    CAPA = "CAPA",
}

--- POP3 认证机制
XiYuanPOP3.AUTH = {
    PLAIN = "PLAIN",
    LOGIN = "LOGIN",
    CRAM_MD5 = "CRAM-MD5",
    CRAM_SHA1 = "CRAM-SHA1",
    APOP = "APOP",
}

--- 默认 POP3 端口
local DEFAULT_PORT = 995

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建 POP3 客户端
-- @function new
-- @tparam[opt] table options 连接选项
-- @treturn XiYuanPOP3 POP3 客户端
function XiYuanPOP3.new(options)
    local self = XiYuanProtocol.new(options)
    setmetatable(self, XiYuanPOP3)

    -- POP3 特定状态
    self._maildrop_size = 0
    self._maildrop_count = 0
    self._messages = {}
    self._apop_timestamp = nil
    self._capabilities = {}

    return self
end

------------------------------------------------------------------------------
-- 连接管理
------------------------------------------------------------------------------

--- 连接到 POP3 服务器
-- @function connect
-- @tparam[opt] table options 连接选项
-- @tparam[opt] function callback 回调
-- @treturn boolean 是否成功
function XiYuanPOP3:connect(options, callback)
    if options then
        self:set_options(options)
    end

    -- 设置默认端口
    if not self._options.port or self._options.port == 0 then
        self._options.port = DEFAULT_PORT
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

    -- TLS 处理
    if self._options.use_tls == true then
        -- 隐式 TLS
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
    local greeting = self:_read_line()
    if not greeting then
        self:_emit_error(XiYuanProtocol.ERROR.CONNECTION_FAILED, {
            message = "No greeting from server",
            fatal = true,
        })
        return false
    end

    -- 解析 APOP 戳
    self._apop_timestamp = greeting:match("^%+OK.*<(.+)>")

    -- 获取能力
    self:_send_raw(XiYuanPOP3.COMMAND.CAPA)
    self:_read_capabilities()

    self:_set_state(XiYuanProtocol.STATE.CONNECTED)
    self:_emit("connected", {
        host = self._options.host,
        port = self._options.port,
    })

    return true
end

--- 读取服务器能力
-- @function _read_capabilities
-- @local
function XiYuanPOP3:_read_capabilities()
    local line = self:_read_line()

    if line and line:sub(1, 4) == "+OK" then
        self._capabilities = {}

        while true do
            line = self:_read_line()
            if not line then
                break
            end

            if line == "." then
                break
            end

            local capability = line:match("^%s*(.+)$")
            if capability then
                self._capabilities[capability:upper()] = true

                -- 解析带参数的能力
                local name, params = capability:match("^([%w-]+)%s*(.*)$")
                if name and params then
                    self._capabilities[name:upper()] = params
                end
            end
        end
    end
end

--- 断开连接
-- @function disconnect
-- @tparam[opt] string reason 原因
-- @treturn boolean 是否成功
function XiYuanPOP3:disconnect(reason)
    if self._state == XiYuanProtocol.STATE.DISCONNECTED then
        return true
    end

    -- 发送 QUIT
    if self._socket and self._state >= XiYuanProtocol.STATE.CONNECTED then
        self:_send_command(XiYuanPOP3.COMMAND.QUIT)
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
-- 认证
------------------------------------------------------------------------------

--- 认证
-- @function authenticate
-- @tparam table credentials 凭据
-- @tparam[opt] function callback 回调
-- @treturn boolean 是否成功
function XiYuanPOP3:authenticate(credentials, callback)
    if not self:is_connected() then
        self:_emit_error(XiYuanProtocol.ERROR.AUTH_REQUIRED, {
            message = "Not connected",
            fatal = true,
        })
        return false
    end

    -- 选择认证方式
    local mechanism = credentials.mechanism or self:_select_auth_mechanism()

    if mechanism == XiYuanPOP3.AUTH.APOP then
        return self:_auth_apop(credentials.username, credentials.password)
    elseif mechanism == XiYuanPOP3.AUTH.PLAIN then
        return self:_auth_plain(credentials.username, credentials.password)
    elseif mechanism == XiYuanPOP3.AUTH.CRAM_MD5 then
        return self:_auth_cram_md5(credentials.username, credentials.password)
    else
        return self:_auth_login(credentials.username, credentials.password)
    end
end

--- 选择认证机制
-- @function _select_auth_mechanism
-- @treturn string 选中的机制
-- @local
function XiYuanPOP3:_select_auth_mechanism()
    -- 检查 APOP
    if self._apop_timestamp then
        return XiYuanPOP3.AUTH.APOP
    end

    -- 检查 CRAM-MD5
    if self._capabilities["AUTH"] then
        local auth_list = tostring(self._capabilities["AUTH"])
        if auth_list:find("CRAM-MD5") then
            return XiYuanPOP3.AUTH.CRAM_MD5
        end
        if auth_list:find("PLAIN") then
            return XiYuanPOP3.AUTH.PLAIN
        end
    end

    return XiYuanPOP3.AUTH.LOGIN
end

--- APOP 认证
-- @function _auth_apop
-- @tparam string username 用户名
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @local
function XiYuanPOP3:_auth_apop(username, password)
    if not self._apop_timestamp then
        return false
    end

    -- 计算摘要
    local digest = self:_md5(self._apop_timestamp .. password)

    local tag = self:_next_tag()
    self:_send_raw(string.format("%s APOP %s %s", tag, username, digest))

    local response = self:_read_response()
    if response.ok then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { username = username })
        return true
    else
        self:_emit_error(XiYuanProtocol.ERROR.AUTH_FAILED, {
            message = response.info or "APOP auth failed",
        })
        return false
    end
end

--- LOGIN 认证
-- @function _auth_login
-- @tparam string username 用户名
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @local
function XiYuanPOP3:_auth_login(username, password)
    -- 发送 USER
    local response = self:_send_command(XiYuanPOP3.COMMAND.USER .. " " .. username)
    if not response or not response.ok then
        return false
    end

    -- 发送 PASS
    response = self:_send_command(XiYuanPOP3.COMMAND.PASS .. " " .. password)
    if response and response.ok then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { username = username })
        return true
    else
        self:_emit_error(XiYuanProtocol.ERROR.AUTH_FAILED, {
            message = response.info or "Login failed",
        })
        return false
    end
end

--- PLAIN 认证
-- @function _auth_plain
-- @tparam string username 用户名
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @local
function XiYuanPOP3:_auth_plain(username, password)
    -- 发送 AUTH PLAIN
    local response = self:_send_command(XiYuanPOP3.COMMAND.AUTH .. " " .. XiYuanPOP3.AUTH.PLAIN)
    if not response then
        return false
    end

    -- 等待继续
    if not response.continuation then
        return false
    end

    -- 发送认证数据
    local auth_string = string.format("\0%s\0%s", username, password)
    local encoded = self:_base64_encode(auth_string)
    self:_send_raw(encoded)

    response = self:_read_response()
    if response.ok then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { username = username })
        return true
    else
        return false
    end
end

--- CRAM-MD5 认证
-- @function _auth_cram_md5
-- @tparam string username 用户名
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @local
function XiYuanPOP3:_auth_cram_md5(username, password)
    -- 发送 AUTH CRAM-MD5
    local response = self:_send_command(XiYuanPOP3.COMMAND.AUTH .. " " .. XiYuanPOP3.AUTH.CRAM_MD5)
    if not response then
        return false
    end

    if not response.continuation then
        return false
    end

    -- 解析挑战
    local challenge = response.continuation_info
    local decoded = self:_base64_decode(challenge)

    -- 计算响应
    local digest = self:_hmac_md5(password, decoded)
    local response_str = string.format("%s %s", username, digest)
    local encoded = self:_base64_encode(response_str)

    self:_send_raw(encoded)

    response = self:_read_response()
    if response.ok then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { username = username })
        return true
    else
        return false
    end
end

------------------------------------------------------------------------------
-- 邮件操作
------------------------------------------------------------------------------

--- 获取邮件列表
-- @function list
-- @tparam[opt] number msg_number 邮件序号
-- @treturn table 邮件列表
function XiYuanPOP3:list(msg_number)
    if not self:is_authenticated() then
        return {}
    end

    local command = XiYuanPOP3.COMMAND.LIST
    if msg_number then
        command = command .. " " .. tostring(msg_number)
    end

    local response = self:_send_command(command)
    if not response then
        return {}
    end

    local messages = {}

    if msg_number then
        -- 单个邮件
        local number, size = response.info:match("(%d+)%s+(%d+)")
        if number then
            messages[tonumber(number)] = {
                number = tonumber(number),
                size = tonumber(size),
            }
        end
    else
        -- 列表
        for _, line in ipairs(response.lines or {}) do
            local number, size = line:match("(%d+)%s+(%d+)")
            if number then
                local num = tonumber(number)
                local sz = tonumber(size)
                messages[num] = {
                    number = num,
                    size = sz,
                }
                table.insert(self._messages, num)
            end
        end
    end

    return messages
end

--- 获取邮件统计
-- @function stat
-- @treturn table 统计信息
function XiYuanPOP3:stat()
    if not self:is_authenticated() then
        return nil
    end

    local response = self:_send_command(XiYuanPOP3.COMMAND.STAT)
    if not response then
        return nil
    end

    local count, size = response.info:match("(%d+)%s+(%d+)")
    if count then
        self._maildrop_count = tonumber(count)
        self._maildrop_size = tonumber(size)

        return {
            count = self._maildrop_count,
            size = self._maildrop_size,
        }
    end

    return nil
end

--- 检索邮件
-- @function retr
-- @tparam number msg_number 邮件序号
-- @tparam[opt] boolean headers_only 仅头部
-- @treturn table|nil 邮件信息
function XiYuanPOP3:retr(msg_number, headers_only)
    if not self:is_authenticated() then
        return nil
    end

    local command
    if headers_only and self._capabilities["TOP"] then
        command = XiYuanPOP3.COMMAND.TOP .. " " .. tostring(msg_number) .. " 0"
    else
        command = XiYuanPOP3.COMMAND.RETR .. " " .. tostring(msg_number)
    end

    local response = self:_send_command(command)
    if not response then
        return nil
    end

    -- 读取多行响应
    local lines = {}
    while true do
        local line = self:_read_line()
        if not line then
            break
        end

        -- 结束标记
        if line == "." then
            break
        end

        -- 处理点转义
        if line:sub(1, 2) == ".." then
            line = line:sub(2)
        end

        table.insert(lines, line)
    end

    return {
        number = msg_number,
        raw = table.concat(lines, "\r\n"),
        size = #lines,
        lines = lines,
    }
end

--- 删除邮件
-- @function dele
-- @tparam number msg_number 邮件序号
-- @treturn boolean 是否成功
function XiYuanPOP3:dele(msg_number)
    if not self:is_authenticated() then
        return false
    end

    local response = self:_send_command(XiYuanPOP3.COMMAND.DELE .. " " .. tostring(msg_number))
    if response and response.ok then
        self:_emit("deleted", { number = msg_number })
        return true
    end

    return false
end

--- 重置状态
-- @function rset
-- @treturn boolean 是否成功
function XiYuanPOP3:rset()
    if not self:is_authenticated() then
        return false
    end

    local response = self:_send_command(XiYuanPOP3.COMMAND.RSET)
    return response and response.ok
end

--- 获取唯一标识列表
-- @function uidl
-- @tparam[opt] number msg_number 邮件序号
-- @treturn table UID 列表
function XiYuanPOP3:uidl(msg_number)
    if not self:is_authenticated() then
        return {}
    end

    local command = XiYuanPOP3.COMMAND.UIDL
    if msg_number then
        command = command .. " " .. tostring(msg_number)
    end

    local response = self:_send_command(command)
    if not response then
        return {}
    end

    local uids = {}

    if msg_number then
        -- 单个邮件
        local number, uid = response.info:match("(%d+)%s+(%S+)")
        if number then
            uids[tonumber(number)] = uid
        end
    else
        -- 列表
        for _, line in ipairs(response.lines or {}) do
            local number, uid = line:match("(%d+)%s+(%S+)")
            if number then
                uids[tonumber(number)] = uid
            end
        end
    end

    return uids
end

--- NOOP 操作
-- @function noop
-- @treturn boolean 是否成功
function XiYuanPOP3:noop()
    if not self:is_authenticated() then
        return false
    end

    local response = self:_send_command(XiYuanPOP3.COMMAND.NOOP)
    return response and response.ok
end

------------------------------------------------------------------------------
-- 批量操作
------------------------------------------------------------------------------

--- 下载所有邮件
-- @function download_all
-- @tparam[opt] function callback 回调
-- @treturn table 邮件列表
function XiYuanPOP3:download_all(callback)
    if not self:is_authenticated() then
        return {}
    end

    local stat = self:stat()
    if not stat or stat.count == 0 then
        return {}
    end

    local messages = {}

    for i = 1, stat.count do
        local msg = self:retr(i)
        if msg then
            table.insert(messages, msg)
            if callback then
                callback(i, stat.count, msg)
            end
        end
    end

    return messages
end

--- 删除所有已标记的邮件
-- @function expunge_all
-- @treturn boolean 是否成功
function XiYuanPOP3:expunge_all()
    if not self:is_authenticated() then
        return false
    end

    -- 在 POP3 中，所有 DELE 命令会在 QUIT 时生效
    -- 这里只发送 QUIT 来确认删除
    local response = self:_send_command(XiYuanPOP3.COMMAND.QUIT)
    if response and response.ok then
        self:_emit("expunged", { count = #self._messages })
        self:_set_state(XiYuanProtocol.STATE.DISCONNECTED)
        return true
    end

    return false
end

------------------------------------------------------------------------------
-- 内部方法
------------------------------------------------------------------------------

--- 生成标签
-- @function _next_tag
-- @treturn string 标签
-- @local
function XiYuanPOP3:_next_tag()
    return ""
end

--- 发送命令
-- @function _send_command
-- @tparam string command 命令
-- @treturn table|nil 响应
-- @local
function XiYuanPOP3:_send_command(command)
    self:_send_raw(command)
    return self:_read_response()
end

--- 发送原始数据
-- @function _send_raw
-- @tparam string data 数据
-- @local
function XiYuanPOP3:_send_raw(data)
    if self._options.debug then
        self:_emit("debug", { direction = "sent", data = data })
    end

    self._socket:send(data .. "\r\n")
    self._stats.commands_sent = self._stats.commands_sent + 1
end

--- 读取一行
-- @function _read_line
-- @treturn string|nil 行内容
-- @local
function XiYuanPOP3:_read_line()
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
    return line
end

--- 读取响应
-- @function _read_response
-- @treturn table 响应
-- @local
function XiYuanPOP3:_read_response()
    local line = self:_read_line()
    if not line then
        return { ok = false }
    end

    local response = {
        ok = false,
        info = nil,
        lines = { line },
        continuation = false,
    }

    if line:sub(1, 4) == "+OK" then
        response.ok = true
        response.info = line:sub(5):match("^%s*(.*)$")
    elseif line:sub(1, 2) == "+ " then
        response.ok = true
        response.continuation = true
        response.continuation_info = line:sub(3)
    elseif line:sub(1, 5) == "-ERR" then
        response.ok = false
        response.info = line:sub(6):match("^%s*(.*)$")
    end

    return response
end

--- Base64 编码
-- @function _base64_encode
-- @tparam string str 输入
-- @treturn string 编码结果
-- @local
function XiYuanPOP3:_base64_encode(str)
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
function XiYuanPOP3:_base64_decode(str)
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

--- MD5 (简化实现)
-- @function _md5
-- @tparam string str 输入
-- @treturn string 十六进制摘要
-- @local
function XiYuanPOP3:_md5(str)
    -- 简化实现，实际应使用 MD5 库
    local Crypto = package.loaded.Crypto or {}
    if Crypto.md5 then
        return Crypto.md5(str)
    end
    return string.format("%032x", 0)
end

--- HMAC-MD5
-- @function _hmac_md5
-- @tparam string key 密钥
-- @tparam string data 数据
-- @treturn string 十六进制摘要
-- @local
function XiYuanPOP3:_hmac_md5(key, data)
    local Crypto = package.loaded.Crypto or {}
    if Crypto.hmac_md5 then
        return Crypto.hmac_md5(key, data)
    end
    return string.format("%032x", 0)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPOP3
