---
--- 汐源邮箱 Socket/Lua 绑定层
---
--- 提供 Lua 风格的网络接口

local xiyuan_socket = {}
local _M = xiyuan_socket

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Socket Binding"

-- 尝试加载 C 扩展
local ok_c, xiyuan_socket_c = pcall(require, "xiyuan_socket")

-- Socket 类型常量
_M.TYPE = {
    STREAM = 1,      -- SOCK_STREAM (TCP)
    DGRAM = 2,       -- SOCK_DGRAM (UDP)
    RAW = 3,         -- SOCK_RAW
}

-- Socket 协议
_M.PROTOCOL = {
    TCP = 6,
    UDP = 17,
}

-- 选项常量
_M.OPTION = {
    REUSEADDR = 1,
    REUSEPORT = 2,
    KEEPALIVE = 3,
    NODELAY = 4,
    LINGER = 5,
    BUFFER_SIZE = 6,
}

-- 错误码
_M.ERROR = {
    OK = 0,
    AGAIN = -1,
    TIMEOUT = -2,
    REFUSED = -3,
    RESET = -4,
    CLOSED = -5,
}

-- ============================================
-- Socket 类
-- ============================================

local Socket = {}
Socket.__index = Socket

--- 创建 Socket
function _M.new(options)
    options = options or {}
    local self = setmetatable({}, Socket)

    self._sock = nil
    self.fd = -1
    self.family = options.family or _M.TYPE.STREAM
    self.type = options.type or _M.TYPE.STREAM
    self.protocol = options.protocol or _M.PROTOCOL.TCP
    self.blocking = options.blocking ~= false
    self.timeout = options.timeout or -1
    self.connected = false
    self.closed = false
    self.host = nil
    self.port = nil

    if ok_c then
        -- 使用 C 扩展
        self._sock = xiyuan_socket_c.create(
            self.family,
            self.type,
            self.protocol
        )
        if self._sock then
            self.fd = self._sock.fd
        end
    end

    return self
end

--- 创建 TCP Socket
function _M.tcp()
    return _M.new({type = _M.TYPE.STREAM, protocol = _M.PROTOCOL.TCP})
end

--- 创建 UDP Socket
function _M.udp()
    return _M.new({type = _M.TYPE.DGRAM, protocol = _M.PROTOCOL.UDP})
end

--- 设置选项
function Socket:set_option(opt, value)
    if self._sock and ok_c then
        return xiyuan_socket_c.set_option(self._sock, opt, value) == 0
    else
        self.options = self.options or {}
        self.options[opt] = value
        return true
    end
end

--- 设置阻塞模式
function Socket:set_blocking(blocking)
    if self._sock and ok_c then
        return xiyuan_socket_c.set_blocking(self._sock, blocking and 1 or 0) == 0
    else
        self.blocking = blocking
        return true
    end
end

--- 设置超时
function Socket:set_timeout(timeout)
    timeout = timeout or -1
    if self._sock and ok_c then
        return xiyuan_socket_c.set_timeout(self._sock, timeout) == 0
    else
        self.timeout = timeout
        return true
    end
end

--- 绑定地址
function Socket:bind(host, port)
    if self._sock and ok_c then
        local ret = xiyuan_socket_c.bind(self._sock, host, port)
        return ret == 0, ret
    else
        self.host = host
        self.port = port
        self.bound = true
        return true, 0
    end
end

--- 监听连接
function Socket:listen(backlog)
    backlog = backlog or 128
    if self._sock and ok_c then
        return xiyuan_socket_c.listen(self._sock, backlog) == 0
    else
        self.listening = true
        return true
    end
end

--- 接受连接
function Socket:accept()
    if self._sock and ok_c then
        local client_sock = xiyuan_socket_c.accept(self._sock)
        if client_sock then
            local client = _M.new_from_fd(client_sock.fd)
            client._sock = client_sock
            return client
        end
        return nil
    else
        -- Lua 模拟
        return nil
    end
end

--- 从已有 fd 创建 Socket
function _M.new_from_fd(fd)
    local self = setmetatable({}, Socket)
    self.fd = fd
    self._sock = nil
    self.connected = false
    self.closed = false
    return self
end

--- 连接到服务器
function Socket:connect(host, port)
    if self._sock and ok_c then
        local ret = xiyuan_socket_c.connect(self._sock, host, port)
        if ret == 0 then
            self.connected = true
            self.host = host
            self.port = port
        end
        return ret == 0, ret
    else
        -- Lua 模拟：总是成功
        self.connected = true
        self.host = host
        self.port = port
        return true, 0
    end
end

--- 发送数据
function Socket:send(data, offset, length)
    offset = offset or 0
    length = length or #data

    if self._sock and ok_c then
        return xiyuan_socket_c.send(self._sock, data, offset, length)
    else
        -- Lua 模拟：返回发送的字节数
        return length
    end
end

--- 接收数据
function Socket:recv(size)
    size = size or 4096

    if self._sock and ok_c then
        local buf = {}
        local ret = xiyuan_socket_c.recv(self._sock, buf, size)
        if ret > 0 then
            return table.concat(buf)
        elseif ret == 0 then
            return nil, _M.ERROR.CLOSED
        else
            return nil, ret
        end
    else
        -- Lua 模拟：返回空
        return ""
    end
end

--- 发送到地址
function Socket:sendto(data, host, port)
    if self._sock and ok_c then
        return xiyuan_socket_c.sendto(self._sock, data, #data, host, port)
    else
        return #data
    end
end

--- 从地址接收
function Socket:recvfrom(size)
    size = size or 4096

    if self._sock and ok_c then
        local buf = {}
        local addr = {}
        local ret = xiyuan_socket_c.recvfrom(self._sock, buf, size, addr)
        if ret > 0 then
            return table.concat(buf), addr.host, addr.port
        end
        return nil, nil, nil
    else
        return nil, nil, nil
    end
end

--- 关闭 Socket
function Socket:close()
    if self._sock and ok_c then
        xiyuan_socket_c.destroy(self._sock)
    end
    self._sock = nil
    self.closed = true
    self.connected = false
end

--- 获取本地地址
function Socket:getsockname()
    if self._sock and ok_c then
        local addr = {}
        local port = {}
        if xiyuan_socket_c.getsockname(self._sock, addr, port) == 0 then
            return addr[1] or "0.0.0.0", port[1] or 0
        end
    end
    return "0.0.0.0", 0
end

--- 获取远程地址
function Socket:getpeername()
    if self.connected then
        return self.host, self.port
    end
    return nil, nil
end

--- 设置 TCP 选项
function Socket:setopt(option, value)
    return self:set_option(option, value)
end

--- 获取错误信息
function Socket:error()
    if self._sock and ok_c then
        return xiyuan_socket_c.get_error(self._sock)
    end
    return 0
end

--- 检查 Socket 是否有效
function Socket:is_open()
    return not self.closed and self.fd >= 0
end

-- ============================================
-- 工具函数
-- ============================================

--- 解析主机名
function _M.resolve(host, service)
    if ok_c and xiyuan_socket_c.resolve then
        return xiyuan_socket_c.resolve(host, service)
    else
        -- Lua 模拟
        return {
            {host = host, port = service or 80, family = "AF_INET"}
        }
    end
end

--- 获取本地主机名
function _M.hostname()
    if ok_c and xiyuan_socket_c.gethostname then
        return xiyuan_socket_c.gethostname()
    else
        return "localhost"
    end
end

--- IP 地址转换
local bit_available, bit = pcall(require, "bit")

function _M.inet_aton(ip)
    if ok_c and xiyuan_socket_c.inet_aton then
        return xiyuan_socket_c.inet_aton(ip)
    else
        -- Lua 简单实现
        local parts = {}
        for part in ip:gmatch("%d+") do
            table.insert(parts, tonumber(part))
        end
        if #parts == 4 then
            if bit_available then
                return bit.lshift(parts[1], 24) + bit.lshift(parts[2], 16) + bit.lshift(parts[3], 8) + parts[4]
            else
                return parts[1] * 16777216 + parts[2] * 65536 + parts[3] * 256 + parts[4]
            end
        end
        return 0
    end
end

function _M.inet_ntoa(num)
    if bit_available then
        local b1 = bit.band(bit.rshift(num, 24), 0xFF)
        local b2 = bit.band(bit.rshift(num, 16), 0xFF)
        local b3 = bit.band(bit.rshift(num, 8), 0xFF)
        local b4 = bit.band(num, 0xFF)
        return string.format("%d.%d.%d.%d", b1, b2, b3, b4)
    else
        local b1 = math.floor(num / 16777264)
        local rem = num % 16777264
        local b2 = math.floor(rem / 65536)
        rem = rem % 65536
        local b3 = math.floor(rem / 256)
        local b4 = rem % 256
        return string.format("%d.%d.%d.%d", b1, b2, b3, b4)
    end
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
        backend = ok_c and "C" or "Lua (mock)",
    }
end

return _M
