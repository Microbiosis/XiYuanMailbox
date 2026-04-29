--[[
    POP3 协议客户端 / POP3 Protocol Client

    支持 POP3 协议收发邮件
    POP3 protocol client for email retrieval

    @module xiyuan.lib.net.pop3
    @version 1.0
]]

local _M = {}

_M._VERSION = "v1.0.0"
_M._NAME = "xiyuan.lib.net.pop3"

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

-- POP3 状态
_M.STATE = {
    DISCONNECTED = "disconnected",
    AUTHORIZED = "authorized",
    TRANSACTION = "transaction"
}

-- 默认配置
_M.DEFAULT = {
    host = "pop.gmail.com",
    port = 995,
    ssl = true,
    timeout = 30
}

--------------------------------------------------------------------------------
-- 内部函数
--------------------------------------------------------------------------------

-- 检查 socket 模块
local socket_available, socket = pcall(require, "socket")
local ssl_available, ssl = pcall(require, "ssl")

-- 创建 TCP 连接（使用 socket 或 io.popen）
local function create_connection(host, port, use_ssl)
    if socket_available then
        local tcp = socket.tcp()
        tcp:settimeout(30)
        local ok, err = tcp:connect(host, port)
        if not ok then
            return nil, "连接失败: " .. err
        end

        if use_ssl and ssl_available then
            local params = {
                mode = "client",
                protocol = "tlsv1_2",
                verify = "none"
            }
            local ssock = ssl.wrap(tcp, params)
            ssock:dohandshake()
            return ssock
        end

        return tcp
    else
        -- 无 socket 库时的模拟实现
        return nil, "socket 库不可用"
    end
end

-- 发送命令并获取响应
local function send_command(sock, cmd)
    if not sock then
        return nil, "socket 未初始化"
    end

    local ok, err = sock:send(cmd .. "\r\n")
    if not ok then
        return nil, "发送失败: " .. err
    end

    local response, err = sock:receive("*l")
    return response, err
end

-- 获取多行响应
local function receive_multiline(sock)
    local lines = {}
    while true do
        local line, err = sock:receive("*l")
        if not line then
            break
        end
        if line == "." then
            break
        end
        -- 移除前置点
        if line:sub(1, 1) == "." then
            line = line:sub(2)
        end
        table.insert(lines, line)
    end
    return lines
end

--------------------------------------------------------------------------------
-- POP3 客户端
--------------------------------------------------------------------------------

--[[
    创建 POP3 客户端实例

    @param options table 配置选项
        - host: string 服务器地址
        - port: number 端口
        - ssl: boolean 是否使用 SSL
        - username: string 用户名
        - password: string 密码
    @return table POP3 客户端
]]
function _M.new(options)
    options = options or {}
    local host = options.host or _M.DEFAULT.host
    local port = options.port or _M.DEFAULT.port
    local ssl_enabled = options.ssl ~= false

    local client = {
        host = host,
        port = port,
        ssl = ssl_enabled,
        timeout = options.timeout or _M.DEFAULT.timeout,
        socket = nil,
        state = _M.STATE.DISCONNECTED,
        messages = {}
    }

    setmetatable(client, { __index = _M })
    return client
end

--[[
    连接服务器

    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M:connect()
    local sock, err = create_connection(self.host, self.port, self.ssl)
    if not sock then
        return false, err or "无法创建连接"
    end

    -- 读取欢迎消息
    local response, err = sock:receive("*l")
    if not response then
        sock:close()
        return false, "读取欢迎消息失败: " .. err
    end

    if response:sub(1, 3) ~= "+OK" then
        sock:close()
        return false, "服务器错误: " .. response
    end

    self.socket = sock
    return true
end

--[[
    断开连接

    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M:quit()
    if not self.socket then
        return true
    end

    pcall(function()
        send_command(self.socket, "QUIT")
        self.socket:close()
    end)

    self.socket = nil
    self.state = _M.STATE.DISCONNECTED

    return true
end

--[[
    认证

    @param username string 用户名
    @param password string 密码
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M:auth(username, password)
    if not self.socket then
        return false, "未连接"
    end

    -- USER 命令
    local response, err = send_command(self.socket, "USER " .. username)
    if not response or response:sub(1, 3) ~= "+OK" then
        return false, "USER 命令失败: " .. (response or err)
    end

    -- PASS 命令
    response, err = send_command(self.socket, "PASS " .. password)
    if not response or response:sub(1, 3) ~= "+OK" then
        return false, "PASS 命令失败: " .. (response or err)
    end

    self.state = _M.STATE.AUTHORIZED
    return true
end

--[[
    获取邮件列表

    @return table|nil 邮件列表
    @return string|nil 错误信息
]]
function _M:list()
    if not self.socket then
        return nil, "未连接"
    end

    local response, err = send_command(self.socket, "LIST")
    if not response or response:sub(1, 3) ~= "+OK" then
        return nil, "LIST 命令失败: " .. (response or err)
    end

    local messages = receive_multiline(self.socket)

    self.messages = {}
    for _, line in ipairs(messages) do
        local num, size = line:match("(%d+) (%d+)")
        if num and size then
            table.insert(self.messages, {
                id = tonumber(num),
                size = tonumber(size)
            })
        end
    end

    return self.messages
end

--[[
    获取邮件数量

    @return number|nil 邮件数量
    @return string|nil 错误信息
]]
function _M:count()
    if not self.socket then
        return nil, "未连接"
    end

    local response, err = send_command(self.socket, "STAT")
    if not response or response:sub(1, 3) ~= "+OK" then
        return nil, "STAT 命令失败: " .. (response or err)
    end

    local count = response:match("%+OK%s+(%d+)")
    return tonumber(count)
end

--[[
    获取单封邮件

    @param msg_number number 邮件序号
    @return table|nil 邮件内容
    @return string|nil 错误信息
]]
function _M:retrieve(msg_number)
    if not self.socket then
        return nil, "未连接"
    end

    local response, err = send_command(self.socket, "RETR " .. msg_number)
    if not response or response:sub(1, 3) ~= "+OK" then
        return nil, "RETR 命令失败: " .. (response or err)
    end

    local lines = receive_multiline(self.socket)

    return {
        number = msg_number,
        lines = lines,
        raw = table.concat(lines, "\r\n")
    }
end

--[[
    删除邮件

    @param msg_number number 邮件序号
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M:delete(msg_number)
    if not self.socket then
        return false, "未连接"
    end

    local response, err = send_command(self.socket, "DELE " .. msg_number)
    if not response or response:sub(1, 3) ~= "+OK" then
        return false, "DELE 命令失败: " .. (response or err)
    end

    return true
end

--[[
    获取邮件头部

    @param msg_number number 邮件序号
    @param lines number|nil 行数
    @return table|nil 头部内容
    @return string|nil 错误信息
]]
function _M:top(msg_number, lines)
    lines = lines or 10

    if not self.socket then
        return nil, "未连接"
    end

    local response, err = send_command(self.socket, "TOP " .. msg_number .. " " .. lines)
    if not response or response:sub(1, 3) ~= "+OK" then
        return nil, "TOP 命令失败: " .. (response or err)
    end

    local headers = receive_multiline(self.socket)

    return {
        number = msg_number,
        headers = headers
    }
end

--[[
    检查新邮件

    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M:noop()
    if not self.socket then
        return false, "未连接"
    end

    local response, err = send_command(self.socket, "NOOP")
    if not response or response:sub(1, 3) ~= "+OK" then
        return false, "NOOP 命令失败: " .. (response or err)
    end

    return true
end

--[[
    获取唯一ID列表

    @return table|nil UID列表
    @return string|nil 错误信息
]]
function _M:uidl()
    if not self.socket then
        return nil, "未连接"
    end

    local response, err = send_command(self.socket, "UIDL")
    if not response or response:sub(1, 3) ~= "+OK" then
        return nil, "UIDL 命令失败: " .. (response or err)
    end

    local uids = {}
    local lines = receive_multiline(self.socket)

    for _, line in ipairs(lines) do
        local num, uid = line:match("(%d+) ([%w]+)")
        if num and uid then
            uids[tonumber(num)] = uid
        end
    end

    return uids
end

--------------------------------------------------------------------------------
-- 便捷函数
--------------------------------------------------------------------------------

--[[
    创建并连接

    @param options table 配置选项
    @return table|nil POP3 客户端
    @return string|nil 错误信息
]]
function _M.connect(options)
    local client = _M.new(options)
    local ok, err = client:connect()
    if not ok then
        return nil, err
    end

    if options.username and options.password then
        ok, err = client:auth(options.username, options.password)
        if not ok then
            client:quit()
            return nil, err
        end
    end

    return client
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
