--[[
XiYuanPOP3.lua - POP3 协议实现

汐源邮箱 - 潮汐之源，连接无限

POP3 协议客户端实现，支持邮件接收和管理。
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

--- XiYuanPOP3 - POP3 协议客户端
-- @type XiYuanPOP3
local XiYuanPOP3 = {}
XiYuanPOP3.__index = XiYuanPOP3
XiYuanPOP3.__name = "XiYuanPOP3"

------------------------------------------------------------------------------
-- POP3 状态
------------------------------------------------------------------------------

XiYuanPOP3.STATE = {
    DISCONNECTED = "disconnected",
    AUTHORIZATION = "authorization",
    TRANSACTION = "transaction",
    UPDATE = "update",
}

XiYuanPOP3.COMMAND = {
    USER = "USER",
    PASS = "PASS",
    APOP = "APOP",
    STAT = "STAT",
    LIST = "LIST",
    RETR = "RETR",
    DELE = "DELE",
    NOOP = "NOOP",
    RSET = "RSET",
    TOP = "TOP",
    UIDL = "UIDL",
    CAPA = "CAPA",
    AUTH = "AUTH",
    QUIT = "QUIT",
}

XiYuanPOP3.RESPONSE = {
    OK = "+OK",
    ERR = "-ERR",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建 POP3 客户端 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanPOP3 POP3 客户端实例 @en Create new instance
--- 初始化 POP3 客户端 @en Initialize POP3 client
function XiYuanPOP3.new(options)
    local self = setmetatable({}, XiYuanPOP3)

    -- 配置
    self._options = {
        host = options.host or "localhost",
        port = options.port or 995,
        ssl = options.ssl ~= false,  -- 默认使用 SSL
        timeout = options.timeout or 30,
        username = options.username or "",
        password = options.password or "",
    }

    -- 状态
    self._state = XiYuanPOP3.STATE.DISCONNECTED
    self._maildrop_stats = nil
    self._maildrop = {}  -- 邮件列表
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
function XiYuanPOP3:connect(callback)
    if self._state ~= XiYuanPOP3.STATE.DISCONNECTED then
        return false, "Already connected"
    end

    -- 创建 socket
    local socket_impl = self:_create_socket()
    if not socket_impl then
        return false, "Failed to create socket"
    end

    self._socket = socket_impl
    self._state = XiYuanPOP3.STATE.AUTHORIZATION

    -- 读取服务器欢迎信息
    local response = self:_read_response()
    if not response then
        self:disconnect()
        return false, "No response from server"
    end

    -- 解析欢迎信息（APOP 认证需要）
    if response.message then
        self._greeting = response.message
    end

    -- 触发回调
    if self._on_connect then
        self._on_connect(self)
    end

    return true, nil
end

--- 创建 socket（ext.bindings 真实 TCP）
--- 创建套接字 @en Create socket
function XiYuanPOP3:_create_socket()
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
function XiYuanPOP3:disconnect()
    if self._state == XiYuanPOP3.STATE.DISCONNECTED then
        return true
    end

    -- 发送 QUIT
    if self._socket then
        if self._state == XiYuanPOP3.STATE.TRANSACTION then
            self:_send_command("QUIT")
            self:_read_response()
        end
        self._socket:close()
        self._socket = nil
    end

    self._state = XiYuanPOP3.STATE.DISCONNECTED
    self._maildrop = {}
    return true
end

--- 检查连接状态
-- @treturn boolean 是否已连接
--- 检查是否已连接 @en Check if connected
function XiYuanPOP3:is_connected()
    return self._state ~= XiYuanPOP3.STATE.DISCONNECTED
end

--- 检查是否已认证
-- @treturn boolean 是否已认证
--- 检查是否已认证 @en Check if authenticated
function XiYuanPOP3:is_authenticated()
    return self._state == XiYuanPOP3.STATE.TRANSACTION
end

--- 获取当前状态
-- @treturn string 当前状态
--- 获取状态 @en Get state
function XiYuanPOP3:get_state()
    return self._state
end

------------------------------------------------------------------------------
-- 认证
------------------------------------------------------------------------------

--- 用户名
-- @tparam string username 用户名
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 发送用户名 @en Send username
function XiYuanPOP3:user(username)
    if self._state ~= XiYuanPOP3.STATE.AUTHORIZATION then
        return false, "Not in authorization state"
    end

    self._options.username = username

    local ok, err = self:_send_command("USER", username)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    return response and response.success, response and response.message or "USER failed"
end

--- 密码
-- @tparam string password 密码
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 发送密码 @en Send password
function XiYuanPOP3:pass(password)
    if self._state ~= XiYuanPOP3.STATE.AUTHORIZATION then
        return false, "Not in authorization state"
    end

    self._options.password = password

    local ok, err = self:_send_command("PASS", password)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if response and response.success then
        self._state = XiYuanPOP3.STATE.TRANSACTION
        return true, nil
    end

    return false, response and response.message or "PASS failed"
end

--- 登录（USER + PASS）
-- @tparam string username 用户名
-- @tparam string password 密码 @en Login
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 登录认证 @en Login authentication
function XiYuanPOP3:login(username, password)
    local ok, err = self:user(username)
    if not ok then
        return false, err
    end

    return self:pass(password)
end

--- APOP 认证
-- @tparam string username 用户名
-- @tparam string password 密码
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- APOP 认证 @en APOP authentication
function XiYuanPOP3:apop(username, password)
    if self._state ~= XiYuanPOP3.STATE.AUTHORIZATION then
        return false, "Not in authorization state"
    end

    if not self._greeting then
        return false, "Server does not support APOP"
    end

    -- 提取 challenge
    local challenge = self._greeting:match("<[^>]+>")
    if not challenge then
        return false, "Invalid server greeting"
    end

    -- 计算 digest
    local digest = self:_md5_digest(challenge .. password)

    local ok, err = self:_send_command("APOP", username .. " " .. digest)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if response and response.success then
        self._state = XiYuanPOP3.STATE.TRANSACTION
        self._options.username = username
        return true, nil
    end

    return false, response and response.message or "APOP failed"
end

--- AUTH 认证
-- @tparam string mechanism 认证机制
-- @tparam function auth_func 认证函数 @en Authenticate
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 通用认证 @en Generic authentication
function XiYuanPOP3:auth(mechanism, auth_func)
    if self._state ~= XiYuanPOP3.STATE.AUTHORIZATION then
        return false, "Not in authorization state"
    end

    mechanism = mechanism:upper()

    -- 发送 AUTH 命令
    local ok, err = self:_send_command("AUTH", mechanism)
    if not ok then
        return false, err
    end

    -- 读取服务器响应
    local response = self:_read_response()
    if not response or response.code ~= XiYuanPOP3.RESPONSE.OK then
        return false, "AUTH not accepted"
    end

    -- 如果没有后续数据，直接成功
    if not response.message or response.message == "" then
        return true, nil
    end

    -- 生成响应
    local response_data = auth_func(response.message)
    if response_data then
        self:_send_raw(response_data .. "\r\n")

        -- 读取最终响应
        response = self:_read_response()
        if response and response.success then
            self._state = XiYuanPOP3.STATE.TRANSACTION
            return true, nil
        end
    end

    return false, "Authentication failed"
end

--- AUTH PLAIN 认证
-- @tparam string username 用户名
-- @tparam string password 密码
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- PLAIN 认证 @en PLAIN authentication
function XiYuanPOP3:auth_plain(username, password)
    local credentials = string.format("\0%s\0%s", username, password)
    local encoded = self:_base64_encode(credentials)

    return self:auth("PLAIN", function()
        return encoded
    end)
end

--- AUTH LOGIN 认证
-- @tparam string username 用户名
-- @tparam string password 密码
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- LOGIN 认证 @en LOGIN authentication
function XiYuanPOP3:auth_login(username, password)
    return self:auth("LOGIN", function(challenge)
        -- 简化实现
        if challenge == "" then
            return self:_base64_encode(username)
        else
            return self:_base64_encode(password)
        end
    end)
end

------------------------------------------------------------------------------
-- 邮件操作
------------------------------------------------------------------------------

--- STAT - 获取邮件统计
-- @tparam function callback 回调函数
-- @treturn table, string 统计信息和错误信息
--- 获取邮箱统计 @en Get mailbox statistics
function XiYuanPOP3:stat()
    if self._state ~= XiYuanPOP3.STATE.TRANSACTION then
        return nil, "Not in transaction state"
    end

    local ok, err = self:_send_command("STAT")
    if not ok then
        return nil, err
    end

    local response = self:_read_response()
    if response and response.success then
        local count, size = response.message:match("(%d+)%s+(%d+)")
        self._maildrop_stats = {
            count = tonumber(count) or 0,
            size = tonumber(size) or 0,
        }
        return self._maildrop_stats, nil
    end

    return nil, response and response.message or "STAT failed"
end

--- LIST - 列出邮件
-- @tparam number|string id 邮件 ID（可选） @en List
-- @tparam function callback 回调函数
-- @treturn table, string 邮件列表和错误信息
--- 列出邮件 @en List messages
function XiYuanPOP3:list(id)
    if self._state ~= XiYuanPOP3.STATE.TRANSACTION then
        return {}, "Not in transaction state"
    end

    local ok, err
    if id then
        ok, err = self:_send_command("LIST", tostring(id))
    else
        ok, err = self:_send_command("LIST")
    end

    if not ok then
        return {}, err
    end

    if id then
        -- 单个邮件
        local response = self:_read_response()
        if response and response.success then
            local msg_id, size = response.message:match("(%d+)%s+(%d+)")
            return { id = tonumber(id), size = tonumber(size) or 0 }, nil
        end
        return {}, response and response.message or "LIST failed"
    else
        -- 所有邮件
        local messages = {}
        while true do
            local response = self:_read_response()
            if not response then
                break
            end
            if response.message == "." then
                break
            end
            local msg_id, size = response.message:match("(%d+)%s+(%d+)")
            if msg_id then
                table.insert(messages, {
                    id = tonumber(msg_id),
                    size = tonumber(size) or 0,
                })
            end
        end
        self._maildrop = messages
        return messages, nil
    end
end

--- RETR - 获取邮件
-- @tparam number id 邮件 ID
-- @tparam function callback 回调函数
-- @treturn table, string 邮件内容和错误信息
--- 获取邮件内容 @en Retrieve message
function XiYuanPOP3:retr(id)
    if self._state ~= XiYuanPOP3.STATE.TRANSACTION then
        return nil, "Not in transaction state"
    end

    local ok, err = self:_send_command("RETR", tostring(id))
    if not ok then
        return nil, err
    end

    local response = self:_read_response()
    if not response or not response.success then
        return nil, response and response.message or "RETR failed"
    end

    -- 读取多行响应
    local lines = {}
    while true do
        local line = self._socket:receive("*l")
        if not line then
            break
        end

        -- 结束标记
        if line == "." then
            break
        end

        -- 处理 dots-stuffing
        if line:sub(1, 2) == ".." then
            line = line:sub(2)
        end

        table.insert(lines, line)
    end

    local content = table.concat(lines, "\r\n")

    return {
        id = id,
        content = content,
        size = #content,
    }, nil
end

--- DELE - 删除邮件
-- @tparam number id 邮件 ID
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 删除邮件 @en Delete message
function XiYuanPOP3:dele(id)
    if self._state ~= XiYuanPOP3.STATE.TRANSACTION then
        return false, "Not in transaction state"
    end

    local ok, err = self:_send_command("DELE", tostring(id))
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    return response and response.success, response and response.message or "DELE failed"
end

--- NOOP - 空操作
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 空操作 @en No operation
function XiYuanPOP3:noop()
    if self._state ~= XiYuanPOP3.STATE.TRANSACTION then
        return false, "Not in transaction state"
    end

    local ok, err = self:_send_command("NOOP")
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    return response and response.success, response and response.message or "NOOP failed"
end

--- RSET - 重置
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 重置状态 @en Reset state
function XiYuanPOP3:rset()
    if self._state ~= XiYuanPOP3.STATE.TRANSACTION then
        return false, "Not in transaction state"
    end

    local ok, err = self:_send_command("RSET")
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    return response and response.success, response and response.message or "RSET failed"
end

--- TOP - 获取邮件头部和指定行数正文
-- @tparam number id 邮件 ID
-- @tparam number lines 需要的行数
-- @tparam function callback 回调函数
-- @treturn string, string 内容和错误信息
function XiYuanPOP3:top(id, lines)
    if self._state ~= XiYuanPOP3.STATE.TRANSACTION then
        return "", "Not in transaction state"
    end

    lines = lines or 0

    local ok, err = self:_send_command("TOP", tostring(id) .. " " .. tostring(lines))
    if not ok then
        return "", err
    end

    local response = self:_read_response()
    if not response or not response.success then
        return "", response and response.message or "TOP failed"
    end

    -- 读取多行响应
    local content_lines = {}
    while true do
        local line = self._socket:receive("*l")
        if not line then
            break
        end

        if line == "." then
            break
        end

        if line:sub(1, 2) == ".." then
            line = line:sub(2)
        end

        table.insert(content_lines, line)
    end

    return table.concat(content_lines, "\r\n"), nil
end

--- UIDL - 获取邮件唯一标识列表
-- @tparam number|string id 邮件 ID（可选）
-- @tparam function callback 回调函数
-- @treturn table, string UID 列表和错误信息
function XiYuanPOP3:uidl(id)
    if self._state ~= XiYuanPOP3.STATE.TRANSACTION then
        return {}, "Not in transaction state"
    end

    local ok, err
    if id then
        ok, err = self:_send_command("UIDL", tostring(id))
    else
        ok, err = self:_send_command("UIDL")
    end

    if not ok then
        return {}, err
    end

    if id then
        local response = self:_read_response()
        if response and response.success then
            local msg_id, uid = response.message:match("(%d+)%s+(.+)")
            return { id = tonumber(id), uid = uid }, nil
        end
        return {}, response and response.message or "UIDL failed"
    else
        local uids = {}
        while true do
            local response = self:_read_response()
            if not response then
                break
            end
            if response.message == "." then
                break
            end
            local msg_id, uid = response.message:match("(%d+)%s+(.+)")
            if msg_id then
                table.insert(uids, {
                    id = tonumber(msg_id),
                    uid = uid,
                })
            end
        end
        return uids, nil
    end
end

--- CAPA - 获取服务器能力
-- @tparam function callback 回调函数
-- @treturn table, string 能力列表和错误信息
function XiYuanPOP3:capa()
    local ok, err = self:_send_command("CAPA")
    if not ok then
        return {}, err
    end

    local response = self:_read_response()
    if not response or not response.success then
        return {}, response and response.message or "CAPA failed"
    end

    local capabilities = {}
    while true do
        local line = self._socket:receive("*l")
        if not line then
            break
        end

        if line == "." then
            break
        end

        table.insert(capabilities, line)
    end

    return capabilities, nil
end

--- 获取所有新邮件
-- @tparam function callback 回调函数
-- @treturn table, string 邮件列表和错误信息
function XiYuanPOP3:retrieve_all()
    if self._state ~= XiYuanPOP3.STATE.TRANSACTION then
        return {}, "Not in transaction state"
    end

    -- 获取邮件列表
    local messages, err = self:list()
    if err then
        return {}, err
    end

    -- 获取每封邮件内容
    local results = {}
    for _, msg in ipairs(messages) do
        local mail, mail_err = self:retr(msg.id)
        if mail then
            table.insert(results, mail)
        end
    end

    return results, nil
end

--- 删除标记的邮件
function XiYuanPOP3:expire()
    if self._state ~= XiYuanPOP3.STATE.TRANSACTION then
        return false, "Not in transaction state"
    end

    local ok, err = self:_send_command("QUIT")
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if response and response.success then
        self._state = XiYuanPOP3.STATE.UPDATE
        self._socket:close()
        self._socket = nil
        self._state = XiYuanPOP3.STATE.DISCONNECTED
        return true, nil
    end

    return false, response and response.message or "QUIT failed"
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 发送命令
function XiYuanPOP3:_send_command(cmd, arg)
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
function XiYuanPOP3:_send_raw(data)
    if not self._socket then
        return false
    end
    return self._socket:send(data)
end

--- 读取响应
function XiYuanPOP3:_read_response()
    if not self._socket then
        return nil
    end

    local line = self._socket:receive("*l")
    if not line then
        return nil
    end

    return self:_parse_response_line(line)
end

--- 解析响应行
function XiYuanPOP3:_parse_response_line(line)
    local success = line:sub(1, 3) == XiYuanPOP3.RESPONSE.OK
    local message = line:sub(5)

    return {
        success = success,
        message = message,
        code = line:sub(1, 3),
    }
end

--- MD5 摘要（简化实现）
function XiYuanPOP3:_md5_digest(data)
    -- 简化实现，实际应使用真实的 MD5
    local hash = 0
    for i = 1, #data do
        hash = (hash * 31 + string.byte(data, i)) % 2147483647
    end
    return string.format("%08x", hash)
end

--- Base64 编码
function XiYuanPOP3:_base64_encode(data)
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

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPOP3
