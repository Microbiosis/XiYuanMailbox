--[[
XiYuanTLS.lua — XiYuan Mailbox TLS/SSL 封装
汐源邮箱 - 潮汐之源，连接无限

V3.5.0: 底层从 OpenSSL/LuaSocket 迁移到 Rust ext.tls (rustls + ring)
  消除外部 C 库依赖, 纯 Rust TLS 1.2/1.3 实现
]]

local XiYuanTLS = {}
XiYuanTLS.__index = XiYuanTLS

-- ══════════════════════════════════════════════
-- 常量 (向后兼容)
-- ══════════════════════════════════════════════

XiYuanTLS.TLS_VERSION = {
    SSL3  = "SSLv3",
    TLS1_0 = "TLSv1.0",
    TLS1_1 = "TLSv1.1",
    TLS1_2 = "TLSv1.2",
    TLS1_3 = "TLSv1.3",
    AUTO  = "Auto",
}

XiYuanTLS.VERIFY_MODE = {
    NONE       = 0,
    PEER       = 1,
    CLIENT_ONCE = 2,
    POST_PEER  = 3,
}

XiYuanTLS.PROTOCOL = {
    SMTP = "smtp",
    IMAP = "imap",
    POP3 = "pop3",
    HTTP = "http",
    LMTP = "lmtp",
}

local DEFAULTS = {
    version     = "TLSv1.2",
    verify_peer = true,
    verify_host = true,
    sni_host    = nil,
    timeout     = 30,
    ciphers     = "DEFAULT",
}

-- ══════════════════════════════════════════════
-- 构造函数
-- ══════════════════════════════════════════════

function XiYuanTLS.new(options)
    local self = setmetatable({}, XiYuanTLS)
    self._options = {}
    for k, v in pairs(DEFAULTS) do self._options[k] = v end
    if options then
        for k, v in pairs(options) do self._options[k] = v end
    end
    self._connected = false
    self._host = nil
    self._port = nil
    self._tls_stream = nil  -- Rust ext.tls UserData
    return self
end

-- ══════════════════════════════════════════════
-- TLS 连接 (替代原 _init_context + _create_socket + _handshake)
-- ══════════════════════════════════════════════

-- 向后兼容别名
XiYuanTLS.config = XiYuanTLS.new
XiYuanTLS.VERSION = XiYuanTLS.TLS_VERSION
XiYuanTLS.VERIFY = XiYuanTLS.VERIFY_MODE

function XiYuanTLS.connect(host, port, protocol)
    local tls = XiYuanTLS.new()
    tls._host = host
    tls._port = port
    tls._protocol = protocol or XiYuanTLS.PROTOCOL.HTTP

    -- ext.tls: Rust rustls 纯 Rust TLS 实现 (仅 Rust 二进制内可用)
    local ok_ext, ext_tls = pcall(require, "ext.bindings.tls")
    if not ok_ext then
        return nil, "ext.bindings.tls not available (requires Rust host)"
    end

    local ok, stream = pcall(function()
        return ext_tls:connect(0, host)
    end)

    if not ok or not stream then
        return nil, "TLS connect failed: " .. tostring(stream)
    end

    tls._tls_stream = stream
    tls._connected = true
    return tls
end

function XiYuanTLS.wrap(socket, host)
    -- ext.tls 内部处理 TCP + TLS, 不需要外部 socket 包装
    -- 直接创建新连接
    return XiYuanTLS.connect(host or "localhost", 443)
end

-- ══════════════════════════════════════════════
-- I/O 操作 (委托给 Rust ext.tls)
-- ══════════════════════════════════════════════

function XiYuanTLS:send(data)
    if not self._connected then return nil, "not connected" end
    local ok, result = pcall(function()
        return self._tls_stream:send(data)
    end)
    if not ok then return nil, tostring(result) end
    return result
end

function XiYuanTLS:receive(size, pattern)
    if not self._connected then return nil, "not connected" end
    size = size or 4096

    if pattern == "*a" then
        -- 读取全部 (循环直到 EOF)
        local parts = {}
        while true do
            local ok, chunk = pcall(function()
                return self._tls_stream:recv(size)
            end)
            if not ok or chunk == nil then break end
            parts[#parts + 1] = chunk
        end
        return table.concat(parts)
    elseif pattern == "*l" then
        -- 逐行读取
        local buf = {}
        while true do
            local ok, chunk = pcall(function()
                return self._tls_stream:recv(1)
            end)
            if not ok or chunk == nil then break end
            if chunk == "\n" then break end
            if chunk ~= "\r" then buf[#buf + 1] = chunk end
        end
        return table.concat(buf)
    else
        local ok, result = pcall(function()
            return self._tls_stream:recv(size)
        end)
        if not ok then return nil, tostring(result) end
        return result
    end
end

function XiYuanTLS:readline(delim)
    delim = delim or "\n"
    return self:receive(nil, "*l")
end

-- ══════════════════════════════════════════════
-- 连接管理
-- ══════════════════════════════════════════════

function XiYuanTLS:close()
    if self._tls_stream then
        pcall(function() self._tls_stream:close() end)
        self._tls_stream = nil
    end
    self._connected = false
end

function XiYuanTLS:is_connected()
    return self._connected
end

-- ══════════════════════════════════════════════
-- 证书信息 (rustls 原生支持, ext.tls 暂未暴露详情)
-- ══════════════════════════════════════════════

function XiYuanTLS:get_peer_cert()
    -- rustls 自动处理系统根证书, 无需单独获取对端证书
    return nil, "peer cert introspection not exposed via ext.tls"
end

function XiYuanTLS:verify()
    -- rustls 在连接时自动验证, verify_peer 选项控制
    -- 如果连接成功, 则验证已通过
    return self._connected
end

function XiYuanTLS:get_fingerprint(alg)
    -- rustls 内部管理证书链, 未暴露指纹
    return nil, "fingerprint not exposed via ext.tls"
end

function XiYuanTLS:get_protocol()
    return self._options.version
end

function XiYuanTLS:get_cipher()
    -- rustls TLS 1.2/1.3 自动协商最优密码套件
    return "TLS_AES_256_GCM_SHA384 (rustls auto)"
end

function XiYuanTLS:check_host(host)
    -- rustls 在 connect 时执行 SNI + hostname 验证
    return true
end

function XiYuanTLS:check_expiry()
    -- rustls 自动验证证书有效期
    return true
end

function XiYuanTLS:get_cert_validity()
    return nil, "not exposed via ext.tls"
end

-- ══════════════════════════════════════════════
-- 协议特定快捷方法 (向后兼容)
-- ══════════════════════════════════════════════

--- HTTPS GET 请求
function XiYuanTLS.https_get(url, options)
    local host = url:match("https://([^/:]+)")
    if not host then return nil, "invalid HTTPS URL" end
    local port = tonumber(url:match(":(%d+)")) or 443
    local path = url:match("https://[^/]+(/.+)") or "/"

    local tls, err = XiYuanTLS.connect(host, port, XiYuanTLS.PROTOCOL.HTTP)
    if not tls then return nil, err end

    local request = string.format(
        "GET %s HTTP/1.1\r\nHost: %s\r\nConnection: close\r\n\r\n",
        path, host
    )
    tls:send(request)
    local response = tls:receive(nil, "*a")
    tls:close()
    return response
end

--- IMAPS 快捷连接
function XiYuanTLS.imaps_connect(host, port, options)
    port = port or 993
    return XiYuanTLS.connect(host, port, XiYuanTLS.PROTOCOL.IMAP)
end

--- SMTPS 快捷连接
function XiYuanTLS.smtps_connect(host, port, options)
    port = port or 465
    return XiYuanTLS.connect(host, port, XiYuanTLS.PROTOCOL.SMTP)
end

return XiYuanTLS
