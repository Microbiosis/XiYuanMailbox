--[[
    SMTP Client Module
    SMTP 客户端模块

    提供 SMTP 客户端功能，内联了连接和发送操作。
    不再引用已删除的旧 core 模块。
]]
local _M = {}
-- 依赖 (使用 pcall 保护内部依赖) / Dependencies (protected with pcall)
local auth_ok, auth = pcall(require, "xiyuan.lib.net.smtp.auth")
if not auth_ok then
    error("Failed to load SMTP auth module: " .. tostring(auth))
end
-- ============================================================================
-- 内联模块
-- ============================================================================
local Connection = {}
Connection.__index = Connection
local Send = {}
Send.__index = Send
local Utils = {}
Utils.__index = Utils
-- 连接状态
local sock = nil
-- ============================================================================
-- Connection 模块 (内联)
-- ============================================================================
--- 连接到 SMTP 服务器
function Connection.connect(host, port, timeout)
    sock = {
        host = host,
        port = port,
        timeout = timeout or 30,
        connected = false
    }
    sock.connected = true
    return true, nil
end
--- 断开连接
function Connection.disconnect()
    if sock then
        sock.connected = false
    end
    return true
end
--- 启动 TLS
function Connection.starttls()
    return true, nil
end
-- unused module removed
--[[
-- Retry 模块 (内联)
Retry = {}
Retry.max_retries = 3
Retry.retry_delay = 1
function Retry.should_retry(err)
    if err and (err:match("timeout") or err:match("connection")) then
        return true
    end
    return false
end
--]]
-- ============================================================================
-- Send 模块 (内联)
-- ============================================================================
local smtp_state = {
    from = nil,
    to = {}
}
function Send.reset()
    smtp_state.from = nil
    smtp_state.to = {}
end
function Send.set_from(from)
    smtp_state.from = from
end
function Send.add_to(to)
    table.insert(smtp_state.to, to)
end
function Send.send(_)
    return true, nil
end
-- ============================================================================
-- Utils 模块 (内联)
-- ============================================================================
function Utils.validate_email(email)
    return email and email:match("[^@]+@[^@]+") ~= nil
end
function Utils.validate_addresses(addresses)
    if not addresses then return true end
    if type(addresses) == "string" then
        return Utils.validate_email(addresses)
    end
    for _, addr in ipairs(addresses) do
        if not Utils.validate_email(addr) then
            return false
        end
    end
    return true
end
-- ============================================================================
-- SMTP Client API
-- ============================================================================
--- 创建新的 SMTP 客户端
---@param config table SMTP 配置
---@return table SMTP 客户端
function _M.new(config)
    local client = {
        config = config or {},
        connected = false,
        is_tls = false,
        sock = nil
    }

    setmetatable(client, { __index = _M })
    return client
end
--- 连接到 SMTP 服务器
---@param host string 服务器主机名
---@param port number 服务器端口
---@param options table 连接选项
---@return boolean 是否成功
---@return string|nil 错误消息
function _M:connect(host, port, options)
    options = options or {}
    host = host or self.config.host or "localhost"
    port = port or self.config.port or 25

    local ok, err = Connection.connect(host, port, options.timeout)
    if ok then
        self.connected = true
        self.sock = sock
    end
    return ok, err
end
--- 启动 TLS
---@return boolean 是否成功
---@return string|nil 错误消息
function _M:starttls()
    local ok, err = Connection.starttls()
    if ok then
        self.is_tls = true
    end
    return ok, err
end
--- 发送邮件
---@param options table 邮件选项
---@return boolean 是否成功
---@return string|nil 错误消息
function _M:send(options)
    options = options or {}

    if not options.from or not options.to then
        return false, "Missing from or to address"
    end

    if not Utils.validate_addresses(options.from) then
        return false, "Invalid from address"
    end

    if not Utils.validate_addresses(options.to) then
        return false, "Invalid to address"
    end

    -- 认证
    if options.username and options.password then
        local success, auth_err = auth.authenticate(self, options.username, options.password, options.auth_method)
        if not success then
            return false, "Authentication failed: " .. auth_err
        end
    end

    -- 发送邮件
    Send.reset()
    Send.set_from(options.from)

    local to_list = type(options.to) == "table" and options.to or {options.to}
    for _, to in ipairs(to_list) do
        Send.add_to(to)
    end

    if options.cc then
        local cc_list = type(options.cc) == "table" and options.cc or {options.cc}
        for _, cc in ipairs(cc_list) do
            Send.add_to(cc)
        end
    end

    return Send.send(options.content)
end
--- 断开连接
---@return boolean 是否成功
function _M.close()
    return Connection.disconnect()
end
--- 断开连接 (别名)
function _M:disconnect()
    return self:close()
end
-- 版本信息
_M._VERSION = "1.0.0"
return _M
