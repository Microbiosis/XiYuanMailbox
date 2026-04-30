---
--- 汐源邮箱 TLS/Lua 绑定层
---
--- 提供 Lua 风格的 TLS/SSL 接口

local xiyuan_tls = {}
local _M = xiyuan_tls

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan TLS Binding"

-- 尝试加载 C 扩展
local ok_c, xiyuan_tls_c = pcall(require, "xiyuan_tls")

-- 版本常量
_M.TLS = {
    SSL3 = 0x0300,
    TLS_1_0 = 0x0301,
    TLS_1_1 = 0x0302,
    TLS_1_2 = 0x0303,
    TLS_1_3 = 0x0304,
}

-- 验证模式
_M.VERIFY = {
    NONE = 0,
    PEER = 1,
    CLIENT_ONCE = 2,
    FAIL_IF_NO_PEER_CERT = 4,
}

-- ============================================
-- TLS 上下文
-- ============================================

local TLSContext = {}
TLSContext.__index = TLSContext

--- 创建 TLS 上下文
function _M.new_context(options)
    options = options or {}
    local self = setmetatable({}, TLSContext)

    self._ctx = nil

    if ok_c then
        -- 使用 C 扩展
        self._ctx = xiyuan_tls_c.ctx_new(
            options.min_version or _M.TLS.TLS_1_2,
            options.max_version or _M.TLS.TLS_1_3
        )
    else
        -- 使用 Lua 模拟
        self.min_version = options.min_version or _M.TLS.TLS_1_2
        self.max_version = options.max_version or _M.TLS.TLS_1_3
        self.verify_mode = _M.VERIFY.NONE
        self.ca_file = options.ca_file
        self.ca_path = options.ca_path
        self.cert_file = options.cert_file
        self.key_file = options.key_file
    end

    return self
end

--- 设置验证模式
function TLSContext:set_verify(mode)
    if self._ctx and ok_c then
        return xiyuan_tls_c.ctx_set_verify(self._ctx, mode) == 0
    else
        self.verify_mode = mode
        return true
    end
end

--- 设置 CA 证书
function TLSContext:set_ca(ca_file, ca_path)
    if self._ctx and ok_c then
        return xiyuan_tls_c.ctx_set_ca(self._ctx, ca_file, ca_path) == 0
    else
        self.ca_file = ca_file
        self.ca_path = ca_path
        return true
    end
end

--- 设置客户端证书
function TLSContext:set_cert(cert_file, key_file, password)
    if self._ctx and ok_c then
        return xiyuan_tls_c.ctx_set_cert(self._ctx, cert_file, key_file, password) == 0
    else
        self.cert_file = cert_file
        self.key_file = key_file
        return true
    end
end

--- 设置加密套件
function TLSContext:set_ciphers(ciphers)
    if self._ctx and ok_c then
        return xiyuan_tls_c.ctx_set_ciphers(self._ctx, ciphers) == 0
    else
        self.ciphers = ciphers
        return true
    end
end

--- 设置 SNI
function TLSContext:set_sni(name)
    if self._ctx and ok_c then
        return xiyuan_tls_c.ctx_set_sni(self._ctx, name) == 0
    else
        self.sni_name = name
        return true
    end
end

--- 释放上下文
function TLSContext:free()
    if self._ctx and ok_c then
        xiyuan_tls_c.ctx_free(self._ctx)
    end
    self._ctx = nil
end

-- ============================================
-- TLS 连接
-- ============================================

local TLSConnection = {}
TLSConnection.__index = TLSConnection

--- 创建 TLS 连接
function _M.new_connection(ctx)
    local self = setmetatable({}, TLSConnection)

    self._tls = nil
    self._ctx = ctx
    self.connected = false
    self.host = nil
    self.port = nil
    self.cipher = nil
    self.protocol_version = nil

    if ctx._ctx and ok_c then
        self._tls = xiyuan_tls_c.new(ctx._ctx)
    end

    return self
end

--- 设置底层 socket
function TLSConnection:set_fd(fd)
    if self._tls and ok_c then
        return xiyuan_tls_c.set_fd(self._tls, fd) == 0
    else
        self.fd = fd
        return true
    end
end

--- 连接服务器
function TLSConnection:connect(host, port)
    if self._tls and ok_c then
        local ret = xiyuan_tls_c.connect(self._tls, host, port)
        if ret == 0 then
            self.connected = true
            self.host = host
            self.port = port
        end
        return ret == 0
    else
        -- Lua 模拟：总是成功
        self.connected = true
        self.host = host
        self.port = port
        self.cipher = "TLS_AES_256_GCM_SHA384"
        self.protocol_version = _M.TLS.TLS_1_3
        return true
    end
end

--- 读取数据
function TLSConnection:read(size)
    size = size or 4096
    if self._tls and ok_c then
        local buf = {}
        local ret = xiyuan_tls_c.read(self._tls, buf, size)
        if ret > 0 then
            return table.concat(buf)
        end
        return nil, ret
    else
        -- Lua 模拟：返回空
        return ""
    end
end

--- 写入数据
function TLSConnection:write(data)
    if self._tls and ok_c then
        local ret = xiyuan_tls_c.write(self._tls, data, #data)
        return ret >= 0, ret
    else
        -- Lua 模拟：总是成功
        return true, #data
    end
end

--- 关闭连接
function TLSConnection:close()
    if self._tls and ok_c then
        xiyuan_tls_c.close(self._tls)
    end
    self.connected = false
    self._tls = nil
end

--- 获取证书信息
function TLSConnection:get_peer_cert()
    if self._tls and ok_c then
        local info = xiyuan_tls_c.get_peer_cert(self._tls)
        if info then
            local result = {
                subject = info.subject,
                issuer = info.issuer,
                not_before = info.not_before,
                not_after = info.not_after,
                fingerprint = info.fingerprint,
            }
            xiyuan_tls_c.free_cert_info(info)
            return result
        end
    end
    return nil
end

--- 验证证书
function TLSConnection:verify_cert()
    if self._tls and ok_c then
        return xiyuan_tls_c.verify_cert(self._tls)
    else
        return true
    end
end

--- 获取加密套件
function TLSConnection:get_cipher()
    if self._tls and ok_c then
        return xiyuan_tls_c.get_cipher(self._tls)
    else
        return self.cipher
    end
end

--- 获取协议版本
function TLSConnection:get_protocol_version()
    if self._tls and ok_c then
        return xiyuan_tls_c.get_protocol_version(self._tls)
    else
        return self.protocol_version
    end
end

--- 检查是否已连接
function TLSConnection:is_established()
    if self._tls and ok_c then
        return xiyuan_tls_c.is_established(self._tls)
    else
        return self.connected
    end
end

-- ============================================
-- 工具函数
-- ============================================

--- 计算指纹
function _M.compute_fingerprint(data, algo)
    algo = algo or "sha256"
    if ok_c then
        return xiyuan_tls_c.compute_fingerprint(data, #data, algo)
    else
        -- Lua 简单实现
        local hash = require("xiyuan.xiyuan_utils").hash
        if hash and hash[algo] then
            return hash[algo](data)
        end
        return nil
    end
end

--- 生成随机字节
function _M.random_bytes(len)
    len = len or 32
    if ok_c then
        local buf = {}
        local ret = xiyuan_tls_c.random_bytes(buf, len)
        if ret == 0 then
            return table.concat(buf)
        end
        return nil
    else
        -- Lua 模拟
        local result = {}
        for i = 1, len do
            result[i] = string.char(math.random(0, 255))
        end
        return table.concat(result)
    end
end

--- 获取错误字符串
function _M.get_error_string(err)
    if ok_c then
        return xiyuan_tls_c.get_error_string(err)
    else
        return "Unknown error"
    end
end

-- ============================================
-- 便捷函数
-- ============================================

--- 创建 HTTPS 连接（简单版本）
function _M.https_request(options)
    options = options or {}
    local host = options.host or options.hostname
    local port = options.port or 443
    local path = options.path or "/"
    local method = options.method or "GET"
    local headers = options.headers or {}
    local body = options.body

    -- 创建 TLS 上下文
    local ctx = _M.new_context({
        min_version = options.min_version,
        max_version = options.max_version,
    })

    -- 设置验证
    if options.verify ~= false then
        ctx:set_verify(_M.VERIFY.PEER)
    else
        ctx:set_verify(_M.VERIFY.NONE)
    end

    -- 设置 CA
    if options.ca_file then
        ctx:set_ca(options.ca_file)
    end

    -- 创建连接
    local conn = _M.new_connection(ctx)

    -- 连接
    local ok, err = conn:connect(host, port)
    if not ok then
        ctx:free()
        return nil, "Failed to connect: " .. tostring(err)
    end

    -- 构建请求
    local request = method .. " " .. path .. " HTTP/1.1\r\n"
    request = request .. "Host: " .. host .. "\r\n"

    for k, v in pairs(headers) do
        request = request .. k .. ": " .. v .. "\r\n"
    end

    if body then
        request = request .. "Content-Length: " .. #body .. "\r\n"
    end

    request = request .. "\r\n"

    -- 发送请求
    local _, err = conn:write(request)
    if err then
        conn:close()
        ctx:free()
        return nil, "Failed to send request: " .. tostring(err)
    end

    -- 发送 body
    if body then
        conn:write(body)
    end

    -- 读取响应
    local response = ""
    while true do
        local data, err = conn:read(4096)
        if not data or #data == 0 then
            break
        end
        response = response .. data
        if #data < 4096 then
            break
        end
    end

    -- 关闭连接
    conn:close()
    ctx:free()

    return response
end

--- 检查扩展是否可用
function _M.is_available()
    return ok_c
end

--- 获取扩展信息
function _M.get_info()
    return {
        available = ok_c,
        version = _M._VERSION,
        name = _M._NAME,
        backend = ok_c and "C (OpenSSL)" or "Lua (mock)",
    }
end

return _M
