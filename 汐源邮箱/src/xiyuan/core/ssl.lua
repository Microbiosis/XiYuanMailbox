--[[
    SSL/TLS Encryption Module
    SSL/TLS 加密模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides SSL/TLS encrypted connection functionality
    提供 SSL/TLS 加密连接功能
]]
local _M = {}
-- Error codes module / 错误码模块
local error_codes = require("xiyuan.core.error_codes")
-- SSL 模块
local ssl_ctx = nil
--[[
    初始化 SSL 模块
]]
function _M.init()
    -- 尝试加载 LuaSec
    local success
    success, ssl_ctx = pcall(require, "ssl")

    if not success then
        ssl_ctx = nil
    end
end
--[[
    获取 SSL 参数配置
    @param hostname string 主机名
    @param verify boolean 是否验证证书
    @return table SSL 参数
]]
function _M.get_ssl_params(_, verify)
    verify = verify ~= false

    return {
        mode = "client",
        protocol = "any",  -- 自动适配 TLS 1.0/1.1/1.2/1.3
        verify = verify and "peer" or "none",
        options = {
            "no_sslv2",
            "no_sslv3",
            "no_tlsv1",
            "no_tlsv1_1"
        }
    }
end
--[[
    包装 socket 为 SSL 连接
    @param sock table 原始 socket
    @param hostname string 主机名
    @param verify boolean 是否验证证书
    @return table|nil SSL socket
    @return string|nil 错误信息
]]
function _M.wrap_socket(sock, hostname, verify)
    if not sock then
        -- SSL_001: Invalid socket / 无效的socket
        return nil, error_codes.new("SSL_001", "无效的 socket")
    end

    if not ssl_ctx then
        _M.init()
    end

    if not ssl_ctx then
        -- SSL_002: SSL library not installed / SSL库未安装
        return nil, error_codes.new("SSL_002", "SSL 库未安装")
    end

    local params = _M.get_ssl_params(hostname, verify)

    local success, ssock = pcall(ssl_ctx.wrap, sock, params)

    if not success then
        -- SSL_003: SSL wrapping failed / SSL包装失败
        return nil, error_codes.new("SSL_003", tostring(ssock))
    end

    if not ssock then
        -- SSL_003: SSL wrapping failed / SSL包装失败
        return nil, error_codes.new("SSL_003", "SSL 包装失败")
    end

    -- 执行握手
    local handshake_ok, handshake_err = ssock:dohandshake()

    if not handshake_ok then
        -- SSL_004: SSL handshake failed / SSL握手失败
        return nil, error_codes.new("SSL_004", "SSL 握手失败: " .. tostring(handshake_err))
    end

    return ssock
end
--[[
    检查 SSL 是否可用
    @return boolean 是否可用
]]
function _M.is_available()
    if not ssl_ctx then
        _M.init()
    end
    return ssl_ctx ~= nil
end
--[[
    获取证书信息
    @param sock table SSL socket
    @return table|nil 证书信息
]]
function _M.get_certificate(sock)
    if not sock then
        return nil
    end

    local success, info = pcall(function()
        return sock:getpeercertificate()
    end)

    if not success or not info then
        return nil
    end

    return {
        subject = info.subject,
        issuer = info.issuer,
        valid = info.valid
    }
end
--[[
    获取协议版本
    @param sock table SSL socket
    @return string 协议版本
]]
function _M.get_protocol_version(sock)
    if not sock then
        return "unknown"
    end

    local success, version = pcall(function()
        return sock:getprotocol()
    end)

    if not success then
        return "unknown"
    end

    return version or "unknown"
end
--[[
    读取一行数据 (SSL 版本)
    @param sock table SSL socket
    @return string|nil 数据
]]
function _M.read_line(sock)
    if not sock then
        -- SSL_001: Invalid socket / 无效的socket
        return nil, error_codes.new("SSL_001", "无效的 socket")
    end

    local success, line, err = pcall(function()
        return sock:receive("*l")
    end)

    if not success then
        -- SSL_005: Failed to read line / 读取行失败
        return nil, error_codes.new("SSL_005", tostring(line))
    end

    if err and err ~= "timeout" then
        -- SSL_005: Failed to read line / 读取行失败
        return nil, error_codes.new("SSL_005", err)
    end

    return line
end
--[[
    读取数据 (SSL 版本)
    @param sock table SSL socket
    @param length number 长度
    @return string|nil 数据
]]
function _M.read(sock, length)
    if not sock then
        -- SSL_001: Invalid socket / 无效的socket
        return nil, error_codes.new("SSL_001", "无效的 socket")
    end

    local success, data, err = pcall(function()
        return sock:receive(length)
    end)

    if not success then
        -- SSL_006: Failed to read data / 读取数据失败
        return nil, error_codes.new("SSL_006", tostring(data))
    end

    if err and err ~= "timeout" then
        -- SSL_006: Failed to read data / 读取数据失败
        return nil, error_codes.new("SSL_006", err)
    end

    return data
end
--[[
    写入数据 (SSL 版本)
    @param sock table SSL socket
    @param data string 数据
    @return boolean 是否成功
]]
function _M.write(sock, data)
    if not sock then
        return false, "无效的 socket"
    end

    local success, err = pcall(function()
        return sock:send(data)
    end)

    if not success then
        return false, tostring(err)
    end

    if err and err ~= "timeout" then
        return false, err
    end

    return true
end
--[[
    关闭 SSL 连接
    @param sock table SSL socket
]]
function _M.close(sock)
    if sock then
        pcall(function()
            sock:shutdown()
            sock:close()
        end)
    end
end
-- 初始化
_M.init()
return _M
