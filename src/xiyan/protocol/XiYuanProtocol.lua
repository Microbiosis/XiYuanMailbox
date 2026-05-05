--[[
XiYuanProtocol.lua - XiYuan Mailbox 协议基类

汐源邮箱 - 潮汐之源，连接无限

本模块提供所有邮件协议的通用基类，包含：
- 连接管理
- 状态机
- 事件系统
- 错误处理
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanProtocol 协议基类
-- @type XiYuanProtocol
local setmetatable = setmetatable
local pcall = pcall

local XiYuanProtocol = {}
XiYuanProtocol.__index = XiYuanProtocol

-- 网络客户端（延迟加载）
local NetClient_ok, NetClient = pcall(require, "xiyan.service.XiYuanNetClient")
if not NetClient_ok then NetClient = nil end

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 协议状态
XiYuanProtocol.STATE = {
    DISCONNECTED = 0,    -- 未连接
    CONNECTING = 1,      -- 连接中
    CONNECTED = 2,       -- 已连接
    AUTHENTICATED = 3,   -- 已认证
    CLOSING = 4,         -- 关闭中
    ERROR = 5,           -- 错误状态
}

--- 状态名称映射
XiYuanProtocol.STATE_NAMES = {
    [0] = "DISCONNECTED",
    [1] = "CONNECTING",
    [2] = "CONNECTED",
    [3] = "AUTHENTICATED",
    [4] = "CLOSING",
    [5] = "ERROR",
}

--- 默认连接选项
local DEFAULT_OPTIONS = {
    host = "localhost",
    port = 0,
    username = nil,
    password = nil,
    use_tls = true,
    tls_version = "TLSv1.2",
    timeout = 30,
    keepalive = true,
    debug = false,
}

--- 默认端口
local DEFAULT_PORTS = {
    IMAP = 993,
    SMTP = 587,
    POP3 = 995,
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建新的协议客户端 @en Create new instance
-- @function new @en Create new instance
-- @tparam table options 连接选项 @en Create new instance
-- @treturn XiYuanProtocol 协议客户端实例 @en Create new instance
function XiYuanProtocol.new(options)
    local self = setmetatable({}, XiYuanProtocol)

    -- 状态
    self._state = XiYuanProtocol.STATE.DISCONNECTED
    self._options = {}
    self._socket = nil
    self._reader = nil
    self._writer = nil

    -- 网络客户端（如有）
    self._net_client = nil
    if NetClient then
        self._net_client = NetClient.new({
            host = options and options.host or "localhost",
            port = options and options.port or 0,
            ssl = options and options.use_tls ~= false,
            timeout = options and options.timeout or 30,
        })
    end

    -- 事件
    self._event_handlers = {}

    -- 统计
    self._stats = {
        bytes_sent = 0,
        bytes_received = 0,
        commands_sent = 0,
        responses_received = 0,
    }

    -- 配置选项
    self:set_options(options)

    return self
end

------------------------------------------------------------------------------
-- 选项管理
------------------------------------------------------------------------------

--- 设置连接选项
-- @function set_options
-- @tparam table options 选项表
-- @treturn XiYuanProtocol self
function XiYuanProtocol:set_options(options)
    if options then
        for key, value in pairs(DEFAULT_OPTIONS) do
            self._options[key] = options[key] ~= nil and options[key] or value
        end
    else
        self._options = {}
        for key, value in pairs(DEFAULT_OPTIONS) do
            self._options[key] = value
        end
    end
    return self
end

--- 获取连接选项
-- @function get_options
-- @treturn table 选项表
function XiYuanProtocol:get_options()
    return self._options
end

--- 获取单个选项
-- @function get_option
-- @tparam string key 选项名
-- @treturn mixed 选项值
function XiYuanProtocol:get_option(key)
    return self._options[key]
end

------------------------------------------------------------------------------
-- 状态管理
------------------------------------------------------------------------------

--- 获取当前状态
-- @function get_state
-- @treturn number 状态码
function XiYuanProtocol:get_state()
    return self._state
end

--- 获取状态名称
-- @function get_state_name
-- @treturn string 状态名称
function XiYuanProtocol:get_state_name()
    return XiYuanProtocol.STATE_NAMES[self._state] or "UNKNOWN"
end

--- 检查是否已连接
-- @function is_connected
-- @treturn boolean 是否已连接
function XiYuanProtocol:is_connected()
    return self._state >= XiYuanProtocol.STATE.CONNECTED
end

--- 检查是否已认证
-- @function is_authenticated
-- @treturn boolean 是否已认证
function XiYuanProtocol:is_authenticated()
    return self._state == XiYuanProtocol.STATE.AUTHENTICATED
end

--- 检查是否可操作
-- @function is_ready
-- @treturn boolean 是否可以发送命令
function XiYuanProtocol:is_ready()
    return self._state >= XiYuanProtocol.STATE.CONNECTED
end

--- 设置状态
-- @function _set_state
-- @tparam number state 状态码
-- @tparam[opt] string reason 原因
-- @local
function XiYuanProtocol:_set_state(state, reason)
    local old_state = self._state
    self._state = state

    -- 触发状态变化事件
    self:_emit("state_change", {
        old_state = old_state,
        new_state = state,
        old_state_name = XiYuanProtocol.STATE_NAMES[old_state],
        new_state_name = XiYuanProtocol.STATE_NAMES[state],
        reason = reason,
    })
end

------------------------------------------------------------------------------
-- 事件系统
------------------------------------------------------------------------------

--- 注册事件处理器 @en Register listener
-- @function on @en Register listener
-- @tparam string event 事件名 @en Register listener
-- @tparam function handler 处理器 @en Register listener
-- @treturn function 取消函数 @en Register listener
function XiYuanProtocol:on(event, handler)
    if not self._event_handlers[event] then
        self._event_handlers[event] = {}
    end
    table.insert(self._event_handlers[event], handler)

    -- 返回取消函数
    return function()
        self:off(event, handler)
    end
end

--- 注册一次性事件处理器
-- @function once
-- @tparam string event 事件名
-- @tparam function handler 处理器
function XiYuanProtocol:once(event, handler)
    local wrapper
    wrapper = function(...)
        self:off(event, wrapper)
        handler(...)
    end
    self:on(event, wrapper)
end

--- 取消事件处理器 @en Remove listener
-- @function off @en Remove listener
-- @tparam string event 事件名 @en Remove listener
-- @tparam[opt] function handler 处理器 (nil 则取消所有) @en Remove listener
function XiYuanProtocol:off(event, handler)
    if not self._event_handlers[event] then
        return
    end

    if handler then
        for i, h in ipairs(self._event_handlers[event]) do
            if h == handler then
                table.remove(self._event_handlers[event], i)
                break
            end
        end
    else
        self._event_handlers[event] = {}
    end
end

--- 触发事件
-- @function _emit
-- @tparam string event 事件名
-- @param ... 事件参数
-- @local
function XiYuanProtocol:_emit(event, ...)
    if not self._event_handlers[event] then
        return
    end

    for _, handler in ipairs(self._event_handlers[event]) do
        local ok, err = pcall(handler, ...)
        if not ok then
            self:_emit_error("handler_error", {
                event = event,
                error = err,
            })
        end
    end
end

------------------------------------------------------------------------------
-- 连接管理 (基础实现，子类重写)
------------------------------------------------------------------------------

--- 连接服务器
-- @function connect
-- @tparam table options 连接选项 @en Connect
-- @tparam[opt] function callback 回调 (异步模式)
-- @treturn boolean|thread 是否成功或协程
function XiYuanProtocol:connect(options, callback)
    if options then
        self:set_options(options)
    end

    self:_set_state(XiYuanProtocol.STATE.CONNECTING)

    -- 子类实现
    return self:_do_connect(callback)
end

--- 断开连接
-- @function disconnect
-- @tparam[opt] string reason 断开原因 @en Disconnect
-- @tparam[opt] function callback 回调
-- @treturn boolean 是否成功
function XiYuanProtocol:disconnect(reason, callback)
    if self._state == XiYuanProtocol.STATE.DISCONNECTED then
        return true
    end

    self:_set_state(XiYuanProtocol.STATE.CLOSING, reason)

    local ok = self:_do_disconnect(reason)

    self:_cleanup()
    self:_set_state(XiYuanProtocol.STATE.DISCONNECTED, reason)

    return ok
end

--- 重连
-- @function reconnect
-- @tparam[opt] function callback 回调
-- @treturn boolean 是否成功
function XiYuanProtocol:reconnect(callback)
    self:disconnect("reconnect")
    return self:connect(nil, callback)
end

------------------------------------------------------------------------------
-- 子类可重写方法
------------------------------------------------------------------------------

--- 执行实际连接
-- @function _do_connect
-- @tparam[opt] function callback 回调
-- @treturn boolean|thread 是否成功
-- @local
function XiYuanProtocol:_do_connect(callback)
    if not self._net_client then
        return false, "Network client not available (ext.bindings required)"
    end

    -- 更新 NetClient 配置
    self._net_client._options.host = self._options.host
    self._net_client._options.port = self._options.port
    self._net_client._options.ssl = self._options.use_tls
    self._net_client._options.timeout = self._options.timeout

    local ok, err = self._net_client:connect()
    if not ok then
        self._state = XiYuanProtocol.STATE.ERROR
        return false, self:create_error("CONNECTION_FAILED", err)
    end

    -- 暴露底层 socket 给子类的协议特定 I/O 方法
    self._socket = self._net_client._socket
    self._state = XiYuanProtocol.STATE.CONNECTED
    if callback then callback(true) end
    return true, nil
end

--- 执行实际断开
-- @function _do_disconnect
-- @tparam string reason 原因
-- @treturn boolean 是否成功
-- @local
function XiYuanProtocol:_do_disconnect(reason)
    if self._net_client then
        self._net_client:disconnect()
    end
    if self._socket then
        pcall(self._socket.close, self._socket)
        self._socket = nil
    end
    return true
end

--- 清理资源
-- @function _cleanup
-- @local
function XiYuanProtocol:_cleanup()
    self._socket = nil
    self._reader = nil
    self._writer = nil
end

--- 发送命令
-- @function _send_command
-- @tparam string command 命令
-- @tparam[opt] function callback 回调
-- @treturn boolean 是否成功
-- @local
function XiYuanProtocol:_send_command(command, callback)
    if not self._net_client then
        return false, "Network client not available"
    end
    -- 子类应重写此方法以添加协议特定的命令格式化
    -- 基类提供原始发送能力
    return self._net_client:send(command .. "\r\n")
end

--- 接收响应
-- @function _receive_response
-- @tparam[opt] function callback 回调
-- @treturn table 响应
-- @local
function XiYuanProtocol:_receive_response(callback)
    if not self._net_client then
        return nil, "Network client not available"
    end
    -- 子类应重写此方法以解析协议特定的响应格式
    -- 基类提供原始接收能力
    return self._net_client:receive()
end

------------------------------------------------------------------------------
-- 错误处理
------------------------------------------------------------------------------

--- 错误类型
XiYuanProtocol.ERROR = {
    CONNECTION_FAILED = "connection_failed",
    CONNECTION_TIMEOUT = "connection_timeout",
    CONNECTION_REFUSED = "connection_refused",
    NETWORK_UNREACHABLE = "network_unreachable",
    TLS_HANDSHAKE_FAILED = "tls_handshake_failed",
    TLS_CERTIFICATE_INVALID = "tls_certificate_invalid",
    AUTH_FAILED = "auth_failed",
    AUTH_REQUIRED = "auth_required",
    AUTH_MECHANISM_UNSUPPORTED = "auth_mechanism_unsupported",
    PROTOCOL_ERROR = "protocol_error",
    COMMAND_REJECTED = "command_rejected",
    RESPONSE_PARSE_ERROR = "response_parse_error",
    SERVER_ERROR = "server_error",
    SERVICE_UNAVAILABLE = "service_unavailable",
    TIMEOUT = "timeout",
}

--- 创建错误对象 (使用统一的 XiYuanError)
-- @function create_error
-- @tparam string error_type 错误类型
-- @tparam string message 错误消息
-- @tparam[opt] table context 上下文
-- @treturn XiYuanError 错误对象
function XiYuanProtocol:create_error(error_type, message, context)
    local XiYuanError = require("xiyan.core.XiYuanError")
    local err = XiYuanError.new(XiYuanError.TYPE.PROTOCOL, message, context)
        :with_context("protocol", self._protocol_name or "unknown")
        :with_context("error_subtype", error_type)
    return err
end

--- 触发错误事件
-- @function _emit_error
-- @tparam string error_type 错误类型
-- @tparam table data 错误数据
-- @local
function XiYuanProtocol:_emit_error(error_type, data)
    self:_emit("error", self:create_error(error_type, data.message or error_type, data))

    -- 严重错误转为 ERROR 状态
    if data.fatal then
        self:_set_state(XiYuanProtocol.STATE.ERROR, error_type)
    end
end

--- 检查错误类型
-- @function is_error_type
-- @tparam table error 错误对象
-- @tparam string expected 期望的错误类型
-- @treturn boolean 是否匹配
function XiYuanProtocol.is_error_type(error, expected)
    local XiYuanError = require("xiyan.core.XiYuanError")
    if XiYuanError.is(error) then
        local ctx = error:get_context()
        return ctx and ctx.error_subtype == expected
    end
    return error and error.type == expected
end

------------------------------------------------------------------------------
-- 统计信息
------------------------------------------------------------------------------

--- 获取统计信息
-- @function get_stats
-- @treturn table 统计信息
function XiYuanProtocol:get_stats()
    return {
        bytes_sent = self._stats.bytes_sent,
        bytes_received = self._stats.bytes_received,
        commands_sent = self._stats.commands_sent,
        responses_received = self._stats.responses_received,
        state = self:get_state_name(),
    }
end

--- 重置统计
-- @function reset_stats
function XiYuanProtocol:reset_stats()
    self._stats.bytes_sent = 0
    self._stats.bytes_received = 0
    self._stats.commands_sent = 0
    self._stats.responses_received = 0
end

--- 更新发送统计
-- @function _update_sent_stats
-- @tparam number bytes 字节数
-- @local
function XiYuanProtocol:_update_sent_stats(bytes)
    self._stats.bytes_sent = self._stats.bytes_sent + bytes
end

--- 更新接收统计
-- @function _update_received_stats
-- @tparam number bytes 字节数
-- @local
function XiYuanProtocol:_update_received_stats(bytes)
    self._stats.bytes_received = self._stats.bytes_received + bytes
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 等待指定时间 (基于 socket.select 的非阻塞等待)
-- @function sleep
-- @tparam number seconds 秒数
function XiYuanProtocol.sleep(seconds)
    -- 尝试使用 socket.select 进行非 CPU 忙等的等待
    local ok, socket_lib = pcall(require, "socket")
    if ok and socket_lib and socket_lib.select then
        socket_lib.select(nil, nil, seconds)
    else
        -- 回退: 使用协程让出 (如果运行在协程中)
        local co = coroutine.running()
        if co then
            local deadline = os.clock() + seconds
            while os.clock() < deadline do
                coroutine.yield()
            end
        else
            -- 最终回退: 短时 sleep (仍然使用 socket 如果可用)
            local ok_select = pcall(function()
                local s = require("socket")
                s.select(nil, nil, math.min(seconds, 0.1))
            end)
            if not ok_select then
                -- 无 socket 库时的最简实现
                local deadline = os.clock() + seconds
                while os.clock() < deadline do end
            end
        end
    end
end

--- 超时包装 (基于协程的超时控制)
-- @function with_timeout
-- @tparam number timeout 超时秒数
-- @tparam function fn 执行函数
-- @tparam[opt] function timeout_fn 超时回调
-- @treturn boolean 是否成功
function XiYuanProtocol.with_timeout(timeout, fn, timeout_fn)
    local co = coroutine.create(function()
        local ok, result = fn()
        if ok then
            coroutine.yield(true, result)
        else
            coroutine.yield(false, result)
        end
    end)

    local start = os.time()
    local deadline = start + timeout

    while os.time() < deadline do
        local ok, success, result = coroutine.resume(co)

        if not ok then
            if timeout_fn then timeout_fn() end
            return false, "coroutine error: " .. tostring(success)
        end

        if coroutine.status(co) == "dead" then
            return success, result
        end

        -- 让出 CPU (10ms)
        XiYuanProtocol.sleep(0.01)
    end

    if timeout_fn then timeout_fn() end
    return false, "timeout"
end

--- 生成唯一标签
-- @function generate_tag
-- @tparam[opt] string prefix 前缀
-- @treturn string 标签
function XiYuanProtocol.generate_tag(prefix)
    prefix = prefix or "TAG"
    local timestamp = os.time()
    local random = string.format("%04x", math.random(0, 0xFFFF))
    return string.format("%s%d%s", prefix, timestamp, random)
end

------------------------------------------------------------------------------
-- 元方法
------------------------------------------------------------------------------

--- 字符串表示
function XiYuanProtocol:__tostring()
    return string.format(
        "%s<%s, state=%s, host=%s:%d>",
        self._protocol_name or "XiYuanProtocol",
        tostring(self):sub(8),
        self:get_state_name(),
        self._options.host or "?",
        self._options.port or 0
    )
end

--- 垃圾回收
function XiYuanProtocol:__gc()
    self:disconnect("gc")
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanProtocol
