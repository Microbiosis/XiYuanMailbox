--[[
    Network Layer Module
    网络层模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides cross-platform network connection functionality
    提供跨平台的网络连接功能
]]
local _M = {}
-- Error codes module / 错误码模块
local error_codes = require("xiyuan.core.error_codes")
-- 路径分隔符
-- socket 模块 (尝试加载)
local socket = nil
--[[
    初始化网络模块
]]
function _M.init()
    -- 尝试使用 LuaSocket
    local success
    success, socket = pcall(require, "socket")

    if not success then
        -- 尝试 socket.core
        success, socket = pcall(require, "socket.core")
    end

    if not success then
        socket = nil
    end
end
--[[
    创建 TCP 连接
    @param host string 主机地址
    @param port number 端口号
    @param timeout number 超时时间 (秒)
    @return table|socket 连接对象
]]
function _M.create_connection(host, port, timeout)
    timeout = timeout or 30

    -- 初始化
    if not socket then
        _M.init()
    end

    if not socket then
        -- NET_001: Failed to load socket library / 无法加载socket库
        return nil, error_codes.new("NET_001", "无法加载 socket 库")
    end

    local ok, tcp_or_err = pcall(function() return socket.tcp() end)
    local tcp, err
    if ok then tcp, err = tcp_or_err, nil else tcp, err = nil, tcp_or_err end
    if not tcp then
        -- NET_002: Failed to create socket / 创建socket失败
        return nil, error_codes.new("NET_002", "创建 socket 失败: " .. tostring(err))
    end

    -- 设置超时
    tcp:settimeout(timeout)

    -- 连接
    local success, _ = tcp:connect(host, port)
    if not success then
        tcp:close()
        -- NET_003: Connection failed / 连接失败
        return nil, error_codes.new("NET_003", "连接失败: " .. tostring(err))
    end

    -- 设置为阻塞模式
    tcp:settimeout(timeout)

    return tcp
end
--[[
    写入数据
    @param sock table socket 对象
    @param data string 数据
    @return boolean 是否成功
]]
function _M.write(sock, data)
    if not sock then
        -- NET_004: Invalid socket / 无效的socket
        return false, error_codes.new("NET_004", "无效的 socket")
    end

    local success, err = sock:send(data)

    if not success then
        -- NET_005: Send failed / 发送失败
        return false, error_codes.new("NET_005", err or "发送失败")
    end

    return true
end
--[[
    读取一行数据
    @param sock table socket 对象
    @return string|nil 数据
]]
function _M.read_line(sock)
    if not sock then
        -- NET_004: Invalid socket / 无效的socket
        return nil, error_codes.new("NET_004", "无效的 socket")
    end

    local line, err = sock:receive("*l")

    if err and err ~= "timeout" then
        -- NET_006: Receive failed / 接收失败
        return nil, error_codes.new("NET_006", err)
    end

    return line
end
--[[
    读取指定长度数据
    @param sock table socket 对象
    @param length number 长度
    @return string|nil 数据
]]
function _M.read(sock, length)
    if not sock then
        -- NET_004: Invalid socket / 无效的socket
        return nil, error_codes.new("NET_004", "无效的 socket")
    end

    local data, err = sock:receive(length)

    if err and err ~= "timeout" then
        -- NET_006: Receive failed / 接收失败
        return nil, error_codes.new("NET_006", err)
    end

    return data
end
--[[
    读取所有可用数据
    @param sock table socket 对象
    @param length number 最大长度
    @return string|nil 数据
]]
function _M.read_all(sock, length)
    length = length or 8192

    if not sock then
        -- NET_004: Invalid socket / 无效的socket
        return nil, error_codes.new("NET_004", "无效的 socket")
    end

    sock:settimeout(0.1)
    local chunks = {}

    while true do
        local chunk, err = sock:receive(length)

        if chunk then
            table.insert(chunks, chunk)
        else
            break
        end

        if err and err ~= "timeout" then
            break
        end
    end

    sock:settimeout(30)

    return table.concat(chunks)
end
--[[
    关闭连接
    @param sock table socket 对象
]]
function _M.close(sock)
    if sock then
        pcall(function()
            sock:close()
        end)
    end
end
--[[
    设置超时
    @param sock table socket 对象
    @param timeout number 超时时间 (秒)
]]
function _M.set_timeout(sock, timeout)
    if sock then
        sock:settimeout(timeout)
    end
end
--[[
    获取本地地址
    @param sock table socket 对象
    @return string 地址
    @return number 端口
]]
function _M.getsockname(sock)
    if sock then
        return sock:getsockname()
    end
    return nil, 0
end
--[[
    获取远程地址
    @param sock table socket 对象
    @return string 地址
    @return number 端口
]]
function _M.getpeername(sock)
    if sock then
        return sock:getpeername()
    end
    return nil, 0
end
--[[
    DNS 解析
    @param hostname string 主机名
    @return table IP 地址列表
]]
function _M.dns_resolve(hostname)
    if not socket then
        _M.init()
    end

    if not socket then
        return {}
    end

    local success, results = pcall(socket.dns.getaddrinfo, hostname)

    if not success or not results then
        return {}
    end

    local ips = {}
    for _, result in ipairs(results) do
        if result.addr then
            table.insert(ips, result.addr)
        end
    end

    return ips
end
--[[
    HTTP GET 请求 (简化版)
    @param url string URL
    @param headers table 请求头
    @return string|nil 响应内容
    @return number 状态码
]]
function _M.http_get(url, headers)
    -- 解析 URL
    local protocol, host, port, path = url:match("^(https?)://([^:/]+):?(%d*)(.*)$")

    if not protocol then
        return nil, 0
    end

    port = tonumber(port) or (protocol == "https" and 443 or 80)
    path = path or "/"

    if path == "" then
        path = "/"
    end

    -- 创建连接
    local conn = _M.create_connection(host, port)
    if not conn then
        return nil, 0
    end

    -- 构建请求
    local request = {
        "GET " .. path .. " HTTP/1.1",
        "Host: " .. host,
        "Connection: close",
        "User-Agent: LuaMail/1.0"
    }

    if headers then
        for k, v in pairs(headers) do
            table.insert(request, k .. ": " .. v)
        end
    end

    table.insert(request, "\r\n")

    -- 发送请求
    _M.write(conn, table.concat(request, "\r\n"))

    -- 读取响应
    local response = _M.read_all(conn)
    _M.close(conn)

    -- 解析状态码
    local status = response:match("^HTTP/[%d%.]+ (%d+)")

    return response, tonumber(status) or 0
end
-- 检查是否支持 socket
_M.support_socket = function()
    if not socket then
        _M.init()
    end
    return socket ~= nil
end
-- 初始化
_M.init()
return _M
