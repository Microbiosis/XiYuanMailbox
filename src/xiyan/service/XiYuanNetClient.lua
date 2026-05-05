--[[
XiYuanNetClient.lua - 网络客户端

汐源邮箱 - 潮汐之源，连接无限

通用的网络客户端，使用 ext.bindings 进行真实 TCP/SSL 网络通信。
]]

local setmetatable = setmetatable
local type = type
local pcall = pcall
local os = os
local string = string
local table = table

-- 加载 C 扩展绑定
local ext_ok, ext = pcall(require, "ext.bindings")
if not ext_ok then ext = nil end

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanNetClient - 网络客户端
-- @type XiYuanNetClient
local XiYuanNetClient = {}
XiYuanNetClient.__index = XiYuanNetClient
XiYuanNetClient.__name = "XiYuanNetClient"

------------------------------------------------------------------------------
-- 连接状态
------------------------------------------------------------------------------

XiYuanNetClient.STATE = {
    CLOSED = "closed",
    CONNECTING = "connecting",
    CONNECTED = "connected",
    TLS_HANDSHAKE = "tls_handshake",
    ERROR = "error",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建网络客户端
-- @tparam table options 配置选项
--   host: 服务器地址
--   port: 端口号
--   ssl: 是否使用 SSL/TLS (默认 false)
--   starttls: 是否使用 STARTTLS (默认 false)
--   timeout: 超时秒数 (默认 30)
--   on_connect: 连接成功回调
--   on_error: 错误回调
-- @treturn XiYuanNetClient 网络客户端实例
function XiYuanNetClient.new(options)
    options = options or {}
    local self = setmetatable({}, XiYuanNetClient)

    self._options = {
        host = options.host or "localhost",
        port = options.port or 80,
        ssl = options.ssl or false,
        starttls = options.starttls or false,
        timeout = options.timeout or 30,
        tls_options = options.tls_options or {},
    }

    self._state = XiYuanNetClient.STATE.CLOSED
    self._socket = nil
    self._tls = nil
    self._last_activity = os.time()
    self._recv_buffer = ""

    self._on_connect = options.on_connect
    self._on_error = options.on_error
    self._on_data = options.on_data
    self._on_close = options.on_close

    return self
end

------------------------------------------------------------------------------
-- 连接管理
------------------------------------------------------------------------------

--- 连接到服务器
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
function XiYuanNetClient:connect()
    if self._state == XiYuanNetClient.STATE.CONNECTED then
        return true, nil
    end

    if not ext or not ext.is_available("socket") then
        return false, "Socket extension not available"
    end

    self._state = XiYuanNetClient.STATE.CONNECTING

    -- 创建并连接 TCP socket
    local sock, err = ext.socket_create("tcp")
    if not sock then
        self._state = XiYuanNetClient.STATE.ERROR
        return false, "Failed to create socket: " .. tostring(err)
    end

    -- 设置超时
    sock:setopt("timeout", self._options.timeout * 1000)
    sock:setopt("nodelay", 1)

    -- 连接到服务器
    local ok, connect_err = pcall(sock.connect, sock, self._options.host, self._options.port)
    if not ok then
        self._state = XiYuanNetClient.STATE.ERROR
        sock:close()
        local err_msg = "Connection failed: " .. tostring(connect_err)
        if self._on_error then self._on_error(self, err_msg) end
        return false, err_msg
    end

    self._socket = sock

    -- 如果使用直接 SSL (如 IMAP 993, SMTP 465)
    if self._options.ssl and not self._options.starttls then
        local tls_ok, tls_err = self:_start_tls()
        if not tls_ok then
            self._state = XiYuanNetClient.STATE.ERROR
            return false, tls_err
        end
    end

    self._state = XiYuanNetClient.STATE.CONNECTED
    self._last_activity = os.time()

    if self._on_connect then
        self._on_connect(self)
    end

    return true, nil
end

--- 启动 TLS (STARTTLS 模式，如 SMTP 587)
-- 在明文连接建立后调用
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
function XiYuanNetClient:starttls()
    if not self._socket then
        return false, "Not connected"
    end
    if self._tls then
        return true, nil  -- TLS 已经激活
    end
    return self:_start_tls()
end

--- 内部 TLS 启动
-- @local
function XiYuanNetClient:_start_tls()
    if not ext or not ext.is_available("tls") then
        return false, "TLS extension not available"
    end

    self._state = XiYuanNetClient.STATE.TLS_HANDSHAKE

    local tls, err = ext.tls_wrap_socket(self._socket, self._options.host)
    if not tls then
        self._state = XiYuanNetClient.STATE.ERROR
        local err_msg = "TLS handshake failed: " .. tostring(err)
        if self._on_error then self._on_error(self, err_msg) end
        return false, err_msg
    end

    self._tls = tls
    self._state = XiYuanNetClient.STATE.CONNECTED
    return true, nil
end

--- 断开连接
-- @treturn boolean 总是返回 true
function XiYuanNetClient:disconnect()
    if self._state == XiYuanNetClient.STATE.CLOSED then
        return true
    end

    -- 关闭 TLS
    if self._tls then
        pcall(self._tls.close, self._tls)
        self._tls = nil
    end

    -- 关闭 socket
    if self._socket then
        pcall(self._socket.close, self._socket)
        self._socket = nil
    end

    self._state = XiYuanNetClient.STATE.CLOSED
    self._recv_buffer = ""

    if self._on_close then
        self._on_close(self)
    end

    return true
end

--- 检查是否已连接
-- @treturn boolean
function XiYuanNetClient:is_connected()
    return self._state == XiYuanNetClient.STATE.CONNECTED
        or self._state == XiYuanNetClient.STATE.TLS_HANDSHAKE
end

--- 检查 TLS 是否已激活
-- @treturn boolean
function XiYuanNetClient:is_tls_active()
    return self._tls ~= nil
end

--- 获取状态
-- @treturn string
function XiYuanNetClient:get_state()
    return self._state
end

--- 获取最后活动时间
-- @treturn number
function XiYuanNetClient:get_last_activity()
    return self._last_activity
end

------------------------------------------------------------------------------
-- 数据收发
------------------------------------------------------------------------------

--- 发送原始数据
-- @tparam string data 要发送的数据
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
function XiYuanNetClient:send(data)
    if not self:is_connected() then
        return false, "Not connected"
    end

    local ok, err

    if self._tls then
        ok, err = pcall(self._tls.send, self._tls, data)
    else
        ok, err = pcall(self._socket.send, self._socket, data)
    end

    if not ok then
        self._state = XiYuanNetClient.STATE.ERROR
        local err_msg = "Send failed: " .. tostring(err)
        if self._on_error then self._on_error(self, err_msg) end
        return false, err_msg
    end

    self._last_activity = os.time()
    return true, nil
end

--- 接收原始数据
-- @tparam[opt] number size 接收字节数 (默认 4096)
-- @treturn string|nil 接收到的数据
-- @treturn string|nil 错误信息
function XiYuanNetClient:receive(size)
    if not self:is_connected() then
        return nil, "Not connected"
    end

    size = size or 4096

    -- 先检查缓冲区
    if #self._recv_buffer > 0 then
        local data = self._recv_buffer
        self._recv_buffer = ""
        self._last_activity = os.time()
        return data, nil
    end

    local ok, data
    if self._tls then
        ok, data = pcall(self._tls.recv, self._tls, size)
    else
        ok, data = pcall(self._socket.recv, self._socket, size)
    end

    if not ok then
        self._state = XiYuanNetClient.STATE.ERROR
        local err_msg = "Receive failed: " .. tostring(data)
        if self._on_error then self._on_error(self, err_msg) end
        return nil, err_msg
    end

    self._last_activity = os.time()

    if self._on_data then
        self._on_data(self, data)
    end

    return data, nil
end

--- 发送一行 (追加 \r\n)
-- @tparam string line 行内容
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
function XiYuanNetClient:send_line(line)
    return self:send(line .. "\r\n")
end

--- 接收一行 (直到 \r\n)
-- @treturn string|nil 行内容
-- @treturn string|nil 错误信息
function XiYuanNetClient:receive_line()
    if not self:is_connected() then
        return nil, "Not connected"
    end

    -- 从接收缓冲区中查找换行
    while true do
        local crlf_pos = string.find(self._recv_buffer, "\r\n", 1, true)
        if crlf_pos then
            local line = string.sub(self._recv_buffer, 1, crlf_pos - 1)
            self._recv_buffer = string.sub(self._recv_buffer, crlf_pos + 2)
            self._last_activity = os.time()
            return line, nil
        end

        -- 没有完整的行，继续接收
        local chunk, err = self:receive(4096)
        if not chunk then
            return nil, err
        end
        self._recv_buffer = self._recv_buffer .. chunk
    end
end

--- 接收指定字节数
-- @tparam number byte_count 字节数
-- @treturn string|nil 数据
-- @treturn string|nil 错误信息
function XiYuanNetClient:receive_bytes(byte_count)
    if not self:is_connected() then
        return nil, "Not connected"
    end

    while #self._recv_buffer < byte_count do
        local chunk, err = self:receive(4096)
        if not chunk then
            return nil, err
        end
        self._recv_buffer = self._recv_buffer .. chunk
    end

    local data = string.sub(self._recv_buffer, 1, byte_count)
    self._recv_buffer = string.sub(self._recv_buffer, byte_count + 1)
    return data, nil
end

------------------------------------------------------------------------------
-- 轮询支持 (用于协议层的非阻塞检查)
------------------------------------------------------------------------------

--- 检查是否有立即可读的数据
-- @treturn boolean 有数据可读
function XiYuanNetClient:poll(timeout_ms)
    if not self._socket then
        return false
    end

    timeout_ms = timeout_ms or 0

    -- 缓冲区中已有数据
    if #self._recv_buffer > 0 then
        return true
    end

    -- 尝试设置短暂超时并接收
    local ok, data = pcall(self._socket.recv, self._socket, 1)
    if ok and data then
        self._recv_buffer = self._recv_buffer .. data
        return true
    end

    return false
end

--- 获取底层 socket 对象 (高级用法)
-- @treturn userdata|nil
function XiYuanNetClient:get_socket()
    return self._socket
end

--- 获取 TLS 对象 (高级用法)
-- @treturn userdata|nil
function XiYuanNetClient:get_tls()
    return self._tls
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 解析 SMTP/IMAP 响应行
-- @local
function XiYuanNetClient:_parse_response(response)
    local code, status, message = response:match("^(%d%d%d)([%s%-])(.*)")
    if not code then
        return nil
    end

    return {
        code = tonumber(code),
        status = status,
        success = status == " ",
        message = message,
    }
end

--- 获取连接信息字符串
function XiYuanNetClient:__tostring()
    return string.format(
        "XiYuanNetClient<%s:%d, state=%s, tls=%s>",
        self._options.host,
        self._options.port,
        self._state,
        self._tls and "active" or "inactive"
    )
end

--- 垃圾回收自动断开
function XiYuanNetClient:__gc()
    self:disconnect()
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanNetClient
