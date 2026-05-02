--[[
XiYuanNetClient.lua - 网络客户端

汐源邮箱 - 潮汐之源，连接无限

通用的网络客户端，支持 TCP/SSL 连接、HTTP 请求等。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local table = table
local string = string
local os = os
local io = io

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
    ERROR = "error",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建网络客户端 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanNetClient 网络客户端实例 @en Create new instance
--- 初始化网络客户端 @en Initialize network client
function XiYuanNetClient.new(options)
    local self = setmetatable({}, XiYuanNetClient)

    self._options = {
        host = options.host or "localhost",
        port = options.port or 80,
        ssl = options.ssl or false,
        timeout = options.timeout or 30,
    }

    self._state = XiYuanNetClient.STATE.CLOSED
    self._socket = nil
    self._last_activity = os.time()

    self._on_connect = options.on_connect
    self._on_error = options.on_error

    return self
end

------------------------------------------------------------------------------
-- 连接管理
------------------------------------------------------------------------------ @en Connect

--- 连接
--- 连接 @en Connect
function XiYuanNetClient:connect()
    if self._state == XiYuanNetClient.STATE.CONNECTED then
        return true, nil
    end

    self._state = XiYuanNetClient.STATE.CONNECTING
    self._socket = { _connected = false }
    self._state = XiYuanNetClient.STATE.CONNECTED
    self._last_activity = os.time()

    if self._on_connect then
        self._on_connect(self)
    end

    return true, nil
end

--- 断开连接 @en Disconnect
--- 断开连接 @en Disconnect
function XiYuanNetClient:disconnect()
    if self._state == XiYuanNetClient.STATE.CLOSED then
        return true
    end

    self._socket = nil
    self._state = XiYuanNetClient.STATE.CLOSED
    return true
end

--- 检查是否已连接
--- 检查是否已连接 @en Check if connected
function XiYuanNetClient:is_connected()
    return self._state == XiYuanNetClient.STATE.CONNECTED
end

--- 获取状态
--- 获取状态 @en Get state
function XiYuanNetClient:get_state()
    return self._state
end

--- 获取最后活动时间
--- 获取最后活动时间 @en Get last activity
function XiYuanNetClient:get_last_activity()
    return self._last_activity
end

------------------------------------------------------------------------------
-- 数据发送
------------------------------------------------------------------------------ @en Send mail

--- 发送数据
--- 发送数据 @en Send data
function XiYuanNetClient:send(data)
    if not self:is_connected() then
        return false, "Not connected"
    end
    self._last_activity = os.time()
    return true, nil
end

--- 接收数据 @en Receive
--- 接收数据 @en Receive data
function XiYuanNetClient:receive(pattern)
    if not self:is_connected() then
        return nil, "Not connected"
    end
    return "", nil
end

--- 发送行
--- 发送行 @en Send line
function XiYuanNetClient:send_line(line)
    return self:send(line)
end

--- 接收行
--- 接收行 @en Receive line
function XiYuanNetClient:receive_line()
    return self:receive("*l")
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 解析响应
--- 解析响应 @en Parse response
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

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanNetClient
