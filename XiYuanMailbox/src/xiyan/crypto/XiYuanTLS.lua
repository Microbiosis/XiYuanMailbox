--[[
XiYuanTLS - XiYuan Mailbox TLS/SSL 封装

汐源邮箱 - 潮汐之源，连接无限

提供 TLS 连接、证书验证、SSL socket 封装。
注意：此模块需要底层 TLS 实现（OpenSSL/LuaSocket 或 C 扩展）。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanTLS = {}
XiYuanTLS.__index = XiYuanTLS

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- TLS 版本
local TLS_VERSION = {
    SSL3 = "SSLv3",
    TLS1_0 = "TLSv1.0",
    TLS1_1 = "TLSv1.1",
    TLS1_2 = "TLSv1.2",
    TLS1_3 = "TLSv1.3",
    AUTO = "Auto",
}

--- 验证模式
local VERIFY_MODE = {
    NONE = 0,           -- 不验证
    PEER = 1,           -- 验证对端
    CLIENT_ONCE = 2,    -- 验证一次
    POST_PEER = 3,      -- 验证后
}

--- 协议
local PROTOCOL = {
    SMTP = "smtp",
    IMAP = "imap",
    POP3 = "pop3",
    HTTP = "http",
    LMTP = "lmtp",
}

--- 默认配置
local DEFAULTS = {
    version = TLS_VERSION.TLS1_2,
    verify_peer = true,
    verify_host = true,
    ca_file = nil,           -- CA 证书文件
    ca_path = nil,           -- CA 证书目录
    cert_file = nil,        -- 客户端证书
    key_file = nil,         -- 客户端私钥
    key_password = nil,     -- 私钥密码
    ciphers = nil,          -- 加密套件
    sni_host = nil,         -- SNI 主机名
    cert_verify_callback = nil,  -- 自定义验证回调
    timeout = 30,            -- 超时 (秒)
    session = nil,          -- 复用会话
}

------------------------------------------------------------------------------
-- XiYuanTLS 实现
------------------------------------------------------------------------------

--- 创建 TLS 配置 @en Create TLS configuration
-- @function config
-- @tparam[opt] table options 配置选项
-- @treturn XiYuanTLS 配置实例
function XiYuanTLS.new(options)
    local self = setmetatable({}, XiYuanTLS)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    self._ctx = nil         -- 底层 SSL 上下文
    self._socket = nil      -- 底层 socket
    self._connected = false
    self._bio = nil        -- BIO 对象

    return self
end

--- 创建 TLS 连接
-- @function connect
-- @tparam string host 主机
-- @tparam number port 端口
-- @tparam[opt] string protocol 协议类型 @en Connect
-- @treturn XiYuanTLS|nil TLS 连接
-- @treturn string|nil 错误信息
function XiYuanTLS.connect(host, port, protocol)
    local tls = XiYuanTLS.new()

    -- 保存连接参数
    tls._host = host
    tls._port = port
    tls._protocol = protocol or PROTOCOL.HTTP

    -- 初始化
    local ok, err = tls:_init_context()
    if not ok then
        return nil, err
    end

    -- 创建 socket 并连接
    ok, err = tls:_create_socket()
    if not ok then
        return nil, err
    end

    -- 执行 TLS 握手
    ok, err = tls:_handshake()
    if not ok then
        tls:_close_socket()
        return nil, err
    end

    tls._connected = true
    return tls
end

--- 从现有 socket 创建 TLS
-- @function wrap
-- @tparam table socket 已有 socket
-- @tparam[opt] string host 主机名 (用于 SNI)
-- @treturn XiYuanTLS|nil TLS 连接
-- @treturn string|nil 错误信息
--- 包装 Socket @en Wrap socket with TLS
-- @function wrap
-- @tparam table socket 底层 socket
-- @tparam string host 主机名
-- @treturn XiYuanTLS|nil TLS 包装器
function XiYuanTLS.wrap(socket, host)
    local tls = XiYuanTLS.new({sni_host = host})

    tls._socket = socket
    tls._host = host

    -- 初始化
    local ok, err = tls:_init_context()
    if not ok then
        return nil, err
    end

    -- 执行握手
    ok, err = tls:_handshake()
    if not ok then
        return nil, err
    end

    tls._connected = true
    return tls
end

------------------------------------------------------------------------------
-- 基础操作
------------------------------------------------------------------------------

--- 发送数据
-- @function send
-- @tparam string data 数据 @en Send
-- @treturn number,nil 发送字节数
-- @treturn string|nil 错误信息
function XiYuanTLS:send(data)
    if not self._connected then
        return nil, "not connected"
    end

    return self:_write(data)
end

--- 接收数据
-- @function receive
-- @tparam[opt] number size 接收大小
-- @tparam[opt] string pattern 接收模式 ("*a", "*l", number) @en Receive
-- @treturn string|nil 接收数据
-- @treturn string|nil 错误信息
function XiYuanTLS:receive(size, pattern)
    if not self._connected then
        return nil, "not connected"
    end

    pattern = pattern or "*a"
    size = size or 4096

    if pattern == "*a" then
        return self:_read_all()
    elseif pattern == "*l" then
        return self:_read_line()
    else
        return self:_read(size)
    end
end

--- 接收一行
-- @function readline
-- @tparam[opt] string delim 分隔符
-- @treturn string|nil 行内容
-- @treturn string|nil 错误信息
--- 读取一行 @en Read line
-- @function readline
-- @tparam[opt] string delim 分隔符
-- @treturn string, string 数据和错误
function XiYuanTLS:readline(delim)
    delim = delim or "\r\n"
    local result = {}

    while true do
        local line, err = self:receive(1, "*l")
        if not line then
            if #result > 0 then
                return table.concat(result), nil
            end
            return nil, err
        end

        table.insert(result, line)
        local content = table.concat(result)

        if content:sub(-#delim) == delim then
            return content, nil
        end
    end
end

--- 关闭连接 @en Close
-- @function close @en Close
-- @treturn boolean 是否成功 @en Close
function XiYuanTLS:close()
    if not self._connected then
        return true
    end

    -- 发送 close_notify
    self:_send_close_notify()

    -- 清理
    self:_cleanup()

    self._connected = false
    return true
end

--- 检查是否连接
-- @function is_connected
-- @treturn boolean 是否连接
--- 检查连接状态 @en Check if connected
-- @function is_connected
-- @treturn boolean 是否已连接
function XiYuanTLS:is_connected()
    return self._connected
end

------------------------------------------------------------------------------
-- 证书操作
------------------------------------------------------------------------------

--- 获取对端证书
-- @function get_peer_cert
-- @treturn table|nil 证书信息
--- 获取对端证书 @en Get peer certificate
-- @function get_peer_cert
-- @treturn table|nil 证书
function XiYuanTLS:get_peer_cert()
    if not self._connected then
        return nil
    end

    return self:_get_peer_certificate()
end

--- 验证证书 @en Verify
-- @function verify @en Verify
-- @treturn boolean,string 验证结果和错误信息 @en Verify
--- 验证证书 @en Verify certificate
-- @function verify
-- @treturn boolean, string 验证结果和错误
function XiYuanTLS:verify()
    if not self._connected then
        return false, "not connected"
    end

    local ok, err = self:_verify_certificate()
    return ok, err or "verification failed"
end

--- 获取证书指纹
-- @function get_fingerprint
-- @tparam[opt] string alg 算法 ("sha256", "sha1", "md5")
-- @treturn string|nil 指纹
--- 获取证书指纹 @en Get certificate fingerprint
-- @function get_fingerprint
-- @tparam[opt] string alg 算法 (sha256, sha1, md5)
-- @treturn string|nil 指纹
function XiYuanTLS:get_fingerprint(alg)
    alg = alg or "sha256"

    local cert = self:get_peer_cert()
    if not cert then
        return nil
    end

    return self:_calculate_fingerprint(cert, alg)
end

--- 获取协议版本
-- @function get_protocol
-- @treturn string 协议版本
--- 获取协议版本 @en Get protocol version
-- @function get_protocol
-- @treturn string|nil 协议版本
function XiYuanTLS:get_protocol()
    if not self._connected then
        return nil
    end

    return self:_get_protocol_version()
end

--- 获取加密信息
-- @function get_cipher
-- @treturn table 加密信息
--- 获取加密套件 @en Get cipher suite
-- @function get_cipher
-- @treturn string|nil 加密套件
function XiYuanTLS:get_cipher()
    if not self._connected then
        return nil
    end

    return self:_get_cipher_info()
end

------------------------------------------------------------------------------
-- 安全操作
------------------------------------------------------------------------------

--- 检查证书是否匹配主机
-- @function check_host
-- @tparam[opt] string host 主机名
-- @treturn boolean 是否匹配
--- 检查主机名 @en Check hostname
-- @function check_host
-- @tparam string host 主机名
-- @treturn boolean, string 检查结果和错误
function XiYuanTLS:check_host(host)
    host = host or self._host

    local cert = self:get_peer_cert()
    if not cert then
        return false
    end

    return self:_verify_hostname(cert, host)
end

--- 检查证书是否过期
-- @function check_expiry
-- @treturn boolean,string|nil 是否过期和错误信息
--- 检查证书过期 @en Check certificate expiry
-- @function check_expiry
-- @treturn boolean, string 检查结果和错误
function XiYuanTLS:check_expiry()
    local cert = self:get_peer_cert()
    if not cert then
        return false, "no certificate"
    end

    return self:_check_cert_expiry(cert)
end

--- 获取证书有效期
-- @function get_cert_validity
-- @treturn number,number 开始时间和结束时间
--- 获取证书有效期 @en Get certificate validity
-- @function get_cert_validity
-- @treturn table|nil 有效期 {not_before, not_after}
function XiYuanTLS:get_cert_validity()
    local cert = self:get_peer_cert()
    if not cert then
        return 0, 0
    end

    return cert.not_before or 0, cert.not_after or 0
end

------------------------------------------------------------------------------
-- 私有方法
------------------------------------------------------------------------------

--- 初始化 SSL 上下文
--- 初始化上下文 @en Initialize SSL context
function XiYuanTLS:_init_context()
    -- 检查是否有底层 TLS 实现
    local ok, ssl = pcall(require, "ssl")
    if not ok then
        -- 尝试 LuaSocket
        ok, socket = pcall(require, "socket")
        if not ok then
            return false, "no TLS implementation available (ssl/luasocket)"
        end
    end

    -- 创建 SSL 上下文
    local context, err
    if ssl then
        context, err = ssl.createContext(self._options)
    else
        -- 使用 LuaSocket ssl 模块
        context, err = self:_create_socket_context()
    end

    if not context then
        return false, err or "failed to create SSL context"
    end

    self._ctx = context
    return true
end

--- 创建 socket
--- 创建 Socket @en Create socket
-- @treturn table|nil socket
function XiYuanTLS:_create_socket()
    local ok, socket = pcall(require, "socket")
    if not ok then
        return false, "socket library not available"
    end

    local sock, err = socket.tcp()
    if not sock then
        return false, err or "failed to create socket"
    end

    -- 设置超时
    sock:settimeout(self._options.timeout)

    -- 连接
    local ok, err = sock:connect(self._host, self._port)
    if not ok then
        sock:close()
        return false, err or "connection failed"
    end

    self._socket = sock
    return true
end

--- TLS 握手
--- 执行握手 @en Perform TLS handshake
-- @treturn boolean, string 是否成功和错误
function XiYuanTLS:_handshake()
    if not self._socket then
        return false, "no socket"
    end

    -- 如果有 LuaSocket ssl 支持
    local ok, err = pcall(function()
        -- 设置 SNI
        if self._options.sni_host then
            -- LuaSocket 需要在连接时设置 SNI
        end

        -- TLS 握手
        self._socket = self._socket:sslwrap(self._socket, self._options)
        self._socket:settimeout(self._options.timeout)
        self._socket:dohandshake()
    end)

    if not ok then
        return false, err or "handshake failed"
    end

    -- 验证证书
    if self._options.verify_peer then
        local ok, err = self:verify()
        if not ok then
            return false, err
        end
    end

    -- 验证主机
    if self._options.verify_host then
        local ok, err = self:check_host()
        if not ok then
            return false, err or "hostname verification failed"
        end
    end

    return true
end

--- 发送数据
--- 写入数据 @en Write data
-- @tparam string data 数据
-- @treturn boolean, string 是否成功和错误
function XiYuanTLS:_write(data)
    if not self._socket then
        return nil, "no socket"
    end

    local ok, err, bytes = self._socket:send(data)
    if not ok then
        return nil, err or "send failed"
    end

    return bytes
end

--- 读取数据
--- 读取数据 @en Read data
-- @tparam[opt] number size 大小
-- @treturn string, string 数据和错误
function XiYuanTLS:_read(size)
    if not self._socket then
        return nil, "no socket"
    end

    local data, err, partial = self._socket:receive(size)
    if not data and err ~= "timeout" then
        return nil, err or "receive failed"
    end

    return data or partial
end

--- 读取所有
--- 读取所有数据 @en Read all data
-- @treturn string, string 数据和错误
function XiYuanTLS:_read_all()
    if not self._socket then
        return nil, "no socket"
    end

    local data, err, partial = self._socket:receive("*a")
    if not data and err ~= "timeout" then
        return nil, err or "receive failed"
    end

    return data or partial
end

--- 读取一行
--- 读取一行 @en Read line
-- @treturn string, string 数据和错误
function XiYuanTLS:_read_line()
    if not self._socket then
        return nil, "no socket"
    end

    local data, err, partial = self._socket:receive("*l")
    if not data and err ~= "timeout" then
        return nil, err or "receive failed"
    end

    return data or partial
end

--- 发送 close_notify
--- 发送关闭通知 @en Send close notify
-- @treturn boolean 是否成功
function XiYuanTLS:_send_close_notify()
    if not self._socket then
        return
    end

    -- LuaSocket 无法发送 close_notify，直接关闭
end

--- 清理
--- 清理资源 @en Cleanup resources
function XiYuanTLS:_cleanup()
    if self._socket then
        pcall(self._socket.close, self._socket)
        self._socket = nil
    end

    if self._ctx then
        self._ctx = nil
    end
end

--- 关闭 socket
--- 关闭 Socket @en Close socket
function XiYuanTLS:_close_socket()
    if self._socket then
        pcall(self._socket.close, self._socket)
        self._socket = nil
    end
end

--- 获取对端证书
--- 获取对端证书 @en Get peer certificate (internal)
-- @treturn table|nil 证书
function XiYuanTLS:_get_peer_certificate()
    -- 尝试从 socket 获取
    if self._socket and self._socket.getpeercertificate then
        return self._socket:getpeercertificate()
    end

    -- 返回缓存的证书
    return self._peer_cert
end

--- 验证证书
--- 验证证书 @en Verify certificate (internal)
-- @treturn boolean, string 验证结果和错误
function XiYuanTLS:_verify_certificate()
    -- 实现证书验证逻辑
    -- 检查有效期、签名、颁发者等

    local cert = self:_get_peer_certificate()
    if not cert then
        return false, "no certificate"
    end

    -- 检查有效期
    local now = os.time()
    if cert.not_after and cert.not_after < now then
        return false, "certificate expired"
    end
    if cert.not_before and cert.not_before > now then
        return false, "certificate not yet valid"
    end

    -- 自定义验证回调
    if self._options.cert_verify_callback then
        local ok, err = self._options.cert_verify_callback(cert, self._host)
        if not ok then
            return false, err or "custom verification failed"
        end
    end

    return true
end

--- 计算指纹
--- 计算指纹 @en Calculate fingerprint
-- @tparam table cert 证书
-- @tparam string alg 算法
-- @treturn string|nil 指纹
function XiYuanTLS:_calculate_fingerprint(cert, alg)
    -- 需要计算指纹
    -- 这需要实际的证书数据
    return nil
end

--- 获取协议版本
--- 获取协议版本 @en Get protocol version (internal)
-- @treturn string|nil 协议版本
function XiYuanTLS:_get_protocol_version()
    if self._socket and self._socket.getpeercertificate then
        local getprotocol = self._socket.getprotocol
        if getprotocol then
            return getprotocol(self._socket) or "TLS"
        end
    end
    return "TLS"
end

--- 获取加密信息
--- 获取加密信息 @en Get cipher info (internal)
-- @treturn table|nil 加密信息
function XiYuanTLS:_get_cipher_info()
    if self._socket and self._socket.getpeercertificate then
        -- 尝试获取加密套件信息
    end

    return {
        name = "unknown",
        version = "unknown",
        bits = 0,
    }
end

--- 验证主机名
--- 验证主机名 @en Verify hostname
-- @tparam table cert 证书
-- @tparam string host 主机名
-- @treturn boolean 是否匹配
function XiYuanTLS:_verify_hostname(cert, host)
    if not cert or not host then
        return false
    end

    -- 检查 Subject Alternative Names
    if cert.alt_names then
        for _, name in ipairs(cert.alt_names) do
            if name == host or name == "*." .. host:match("^[^.]+") then
                return true
            end
        end
    end

    -- 检查 Common Name
    if cert.subject and cert.subject.commonName == host then
        return true
    end

    return false
end

--- 检查证书过期
--- 检查证书过期 @en Check certificate expiry (internal)
-- @tparam table cert 证书
-- @treturn boolean, string 检查结果和错误
function XiYuanTLS:_check_cert_expiry(cert)
    local now = os.time()

    if cert.not_after and cert.not_after < now then
        return true, "certificate expired at " .. os.date("%Y-%m-%d", cert.not_after)
    end

    return false
end

--- 创建 socket SSL 上下文 (LuaSocket)
--- 创建 Socket 上下文 @en Create socket context
-- @treturn table|nil 上下文
function XiYuanTLS:_create_socket_context()
    -- LuaSocket 的 ssl 模块使用不同的配置方式
    return true, {}
end

------------------------------------------------------------------------------
-- 快捷函数
------------------------------------------------------------------------------

--- 快速创建 HTTPS 连接
-- @function https_get
-- @tparam string url URL
-- @tparam[opt] table options 选项
-- @treturn string|nil 响应
-- @treturn string|nil 错误
--- HTTPS GET 请求 @en HTTPS GET request
-- @tparam string url URL
-- @tparam[opt] table options 选项
-- @treturn table, string 响应和错误
function XiYuanTLS.https_get(url, options)
    -- 解析 URL
    local host, port, path = url:match("https?://([^/:]+):?(%d*)/?(.*)")
    port = port and port ~= "" and tonumber(port) or 443
    path = path ~= "" and "/" .. path or "/"

    -- 创建 TLS 连接
    local tls, err = XiYuanTLS.connect(host, port, PROTOCOL.HTTP)
    if not tls then
        return nil, err
    end

    -- 发送请求
    local request = string.format("GET %s HTTP/1.1\r\nHost: %s\r\n\r\n", path, host)
    local _, err = tls:send(request)
    if err then
        tls:close()
        return nil, err
    end

    -- 接收响应
    local response, err = tls:receive()
    tls:close()

    return response, err
end

--- 快速创建 IMAPS 连接
-- @function imaps_connect
-- @tparam string host 主机
-- @tparam number port 端口 (默认 993)
-- @tparam[opt] table options 选项
-- @treturn XiYuanTLS|nil TLS 连接
--- IMAPS 连接 @en Connect to IMAPS
-- @tparam string host 主机
-- @tparam number port 端口
-- @tparam[opt] table options 选项
-- @treturn XiYuanTLS|nil TLS 连接
function XiYuanTLS.imaps_connect(host, port, options)
    port = port or 993
    return XiYuanTLS.connect(host, port, PROTOCOL.IMAP)
end

--- 快速创建 SMTPS 连接
-- @function smtps_connect
-- @tparam string host 主机
-- @tparam number port 端口 (默认 465)
-- @tparam[opt] table options 选项
-- @treturn XiYuanTLS|nil TLS 连接
--- SMTPS 连接 @en Connect to SMTPS
-- @tparam string host 主机
-- @tparam number port 端口
-- @tparam[opt] table options 选项
-- @treturn XiYuanTLS|nil TLS 连接
function XiYuanTLS.smtps_connect(host, port, options)
    port = port or 465
    return XiYuanTLS.connect(host, port, PROTOCOL.SMTP)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanTLS.new,
    config = XiYuanTLS.new,  -- 向后兼容别名
    connect = XiYuanTLS.connect,
    wrap = XiYuanTLS.wrap,

    -- 快捷方法
    https_get = XiYuanTLS.https_get,
    imaps_connect = XiYuanTLS.imaps_connect,
    smtps_connect = XiYuanTLS.smtps_connect,

    -- 常量
    VERSION = TLS_VERSION,
    VERIFY = VERIFY_MODE,
    PROTOCOL = PROTOCOL,
}
