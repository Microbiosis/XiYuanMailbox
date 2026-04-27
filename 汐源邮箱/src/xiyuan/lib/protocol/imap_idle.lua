--[[
    IMAP IDLE Real-time Push Module
    IMAP IDLE 实时推送模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides real-time mail push based on IMAP IDLE extension
    参考: RFC 2177 (IMAP4 IDLE extension)
    提供基于 IMAP IDLE 扩展的实时邮件推送功能
    参考: RFC 2177 (IMAP4 IDLE extension)
]]
local _M = {}
-- ============================================================================
-- 常量定义 (Lua 5.5 const 语义)
-- ============================================================================
local IDLE_TIMEOUT = 29 * 60        -- IDLE 超时时间（29分钟，Dovecot 推荐）
local RECONNECT_DELAY = 5          -- 重连延迟（秒）
local MAX_RECONNECT = 5             -- 最大重连次数
-- 事件类型
_M.Events = {
    EXISTS  = "EXISTS",     -- 邮箱中存在指定数量的消息
    RECENT  = "RECENT",     -- 邮箱中有指定数量的新消息
    EXPUNGE = "EXPUNGE",    -- 指定编号的消息被删除
    FETCH   = "FETCH",      -- 消息属性发生变化
    ALERT   = "ALERT",      -- 服务器警告信息
    OK      = "OK",         -- 操作成功
    BYE     = "BYE",        -- 服务器关闭连接
}
-- ============================================================================
-- IMAP IDLE 模块
-- ============================================================================
local ImapIdle = {}
ImapIdle.__index = ImapIdle
--[[
    创建新实例
    @param config table 配置表
        - host: IMAP 服务器地址
        - port: IMAP 端口（默认 993）
        - username: 用户名
        - password: 密码
        - ssl: 是否使用 SSL（默认 true）
        - timeout: 连接超时（默认 60）
]]
function ImapIdle.new(config)
    local self = setmetatable({}, ImapIdle)

    self.host = config.host or "imap.example.com"
    self.port = config.port or 993
    self.username = config.username
    self.password = config.password
    self.ssl = config.ssl ~= false
    self.timeout = config.timeout or 60

    -- 连接状态
    self.socket = nil
    self.is_connected = false
    self.is_idling = false

    -- 重连配置
    self.reconnect_count = 0
    self.auto_reconnect = true

    -- 回调函数
    self.callbacks = {
        on_exists   = nil,
        on_recent   = nil,
        on_expunge  = nil,
        on_fetch    = nil,
        on_alert    = nil,
        on_connect  = nil,
        on_disconnect = nil,
        on_error    = nil,
    }

    -- 邮箱状态
    self.mailbox = {
        exists = 0,
        recent = 0,
        unseen = 0,
    }

    -- IDLE 命令标签
    self.tag_counter = 0

    return self
end
-- ============================================================================
-- 工具函数
-- ============================================================================
--- 生成唯一标签
function ImapIdle:new_tag()
    self.tag_counter = self.tag_counter + 1
    return string.format("A%03d", self.tag_counter)
end
--- 读取一行响应
local function read_line(socket, timeout)
    socket:settimeout(timeout or 30)
    return socket:receive("*l")
end
--- 发送数据
local function send_data(socket, data)
    return socket:send(data)
end
-- ============================================================================
-- 依赖模块
-- ============================================================================
local platform_ok, platform = pcall(require, "xiyuan.lib.utils.platform")
if not platform_ok then
    platform = nil
end
-- ============================================================================
-- 连接管理
-- ============================================================================
--- 连接到服务器
function ImapIdle:connect()
    -- 使用 LuaSocket
    local socket_ok, socket_lib = pcall(require, "socket")
    if not socket_ok then
        return false, "LuaSocket 未安装"
    end

    -- 创建 TCP 连接
    local sock, err = socket_lib.tcp()
    if not sock then
        return false, "无法创建 socket: " .. tostring(err)
    end

    sock:settimeout(self.timeout)

    -- 连接
    local connect_err = sock:connect(self.host, self.port)
    if not connect_err then
        sock:close()
        return false, "无法连接到 " .. self.host .. ":" .. self.port
    end

    -- 如果需要 SSL
    if self.ssl then

        local ssl_ok, ssl_lib = pcall(require, "ssl")
        if ssl_ok then
            local params = {
                mode = "client",
                protocol = "tlsv1_2",
                verify = "none",
                options = "all",
            }
            sock, err = ssl_lib.wrap(sock, params)
            if sock then
                local ok, ssl_err = sock:dohandshake()
                if not ok then
                    sock:close()
                    return false, "SSL handshake 失败: " .. tostring(ssl_err)
                end
            else
                return false, "SSL wrap 失败: " .. tostring(err)
            end
        else
            -- 无 SSL 支持，尝试 STARTTLS
            return self:_starttls(sock)
        end
    end

    self.socket = sock

    -- 读取服务器问候
    local greeting, _ = read_line(self.socket)
    if not greeting then
        self:disconnect()
        return false, "读取服务器问候失败: " .. tostring(err)
    end

    -- 检查服务器是否就绪
    if greeting:find("* OK") then
        self.is_connected = true

        if self.callbacks.on_connect then
            self.callbacks.on_connect(greeting)
        end

        return true
    else
        self:disconnect()
        return false, "服务器未就绪: " .. greeting
    end
end
--- STARTTLS 升级
function ImapIdle:_starttls(sock)
    -- 发送 STARTTLS 命令
    local tag = self:new_tag()
    local ok, _ = send_data(sock, tag .. " STARTTLS\r\n")
    if not ok then
        return false, "发送 STARTTLS 失败"
    end

    -- 读取响应
    local response = read_line(sock)
    if not response:find(tag .. " OK") then
        return false, "STARTTLS 不被支持"
    end

    -- 升级到 SSL
    local ssl_ok, ssl_lib = pcall(require, "ssl")
    if ssl_ok then
        local ssl_sock = ssl_lib.wrap(sock, {
            mode = "client",
            protocol = "tlsv1_2",
        })
        if ssl_sock then
            local handshake_ok = ssl_sock:dohandshake()
            if not handshake_ok then
                return false, "SSL handshake 失败"
            end
            self.socket = ssl_sock
            self.is_connected = true
            return true
        end
    end

    return false, "SSL 不可用"
end
--- 断开连接
function ImapIdle:disconnect()
    if self.socket then
        pcall(function()
            -- 发送 LOGOUT
            local tag = self:new_tag()
            self.socket:send(tag .. " LOGOUT\r\n")
            self.socket:receive("*l")  -- 读取响应
        end)
        self.socket:close()
        self.socket = nil
    end
    self.is_connected = false
    self.is_idling = false

    if self.callbacks.on_disconnect then
        self.callbacks.on_disconnect()
    end
end
-- ============================================================================
-- IMAP 命令
-- ============================================================================
--- 发送命令并读取响应
function ImapIdle:send_command(cmd, timeout)
    if not self.socket or not self.is_connected then
        return false, "未连接"
    end

    local tag = self:new_tag()
    local full_cmd = tag .. " " .. cmd .. "\r\n"

    local ok, err = send_data(self.socket, full_cmd)
    if not ok then
        return false, "发送失败: " .. tostring(err)
    end

    return self:read_response(tag, timeout or self.timeout)
end
--- 读取服务器响应
function ImapIdle:read_response(expected_tag, timeout)
    local responses = {}
    local socket = self.socket

    socket:settimeout(timeout or self.timeout)

    while true do

        local line, err = socket:receive("*l")
        if not line then
            return false, "读取失败: " .. tostring(err)
        end

        table.insert(responses, line)

        -- 检查是否是标签响应
        if line:find("^" .. expected_tag) then
            break
        end

        -- 检查 BYE
        if line:find("* BYE") then
            self.is_connected = false
            if self.callbacks.on_disconnect then
                self.callbacks.on_disconnect(line)
            end
            return false, "服务器关闭连接"
        end
    end

    -- 检查是否成功
    local last_response = responses[#responses]
    local success = last_response:find(expected_tag .. " OK")

    return success, responses
end
--- 登录
function ImapIdle:login()
    if not self.username or not self.password then
        return false, "缺少用户名或密码"
    end

    local cmd = string.format('LOGIN "%s" "%s"', self.username, self.password)
    local success, err = self:send_command(cmd)

    if not success then
        if self.callbacks.on_error then
            self.callbacks.on_error("login", err)
        end
        return false, "登录失败"
    end

    return true
end
--- 选择邮箱
function ImapIdle:select_mailbox(mailbox)
    mailbox = mailbox or "INBOX"
    local cmd = 'SELECT "' .. mailbox .. '"'
    local success, responses = self:send_command(cmd)

    if success then

        -- 解析邮箱状态
        for _, line in ipairs(responses or {}) do

            -- EXISTS
            local exists = line:match("%* (%d+) EXISTS")
            if exists then
                self.mailbox.exists = tonumber(exists)
            end

            -- RECENT
            local recent = line:match("%* (%d+) RECENT")
            if recent then
                self.mailbox.recent = tonumber(recent)
            end

            -- UNSEEN
            local unseen = line:match("%* (%d+) UNSEEN")
            if unseen then
                self.mailbox.unseen = tonumber(unseen)
            end
        end
        return true
    end

    return false, "选择邮箱失败"
end
--- 检查邮箱状态
function ImapIdle:check_mailbox()
    local cmd = 'STATUS INBOX (MESSAGES UNSEEN RECENT)'
    local success, responses = self:send_command(cmd)

    if success then

        for _, line in ipairs(responses or {}) do

            local messages = line:match("MESSAGES (%d+)")
            local unseen = line:match("UNSEEN (%d+)")
            local recent = line:match("RECENT (%d+)")

            if messages then self.mailbox.exists = tonumber(messages) end
            if unseen then self.mailbox.unseen = tonumber(unseen) end
            if recent then self.mailbox.recent = tonumber(recent) end
        end
        return true, self.mailbox
    end

    return false
end
-- ============================================================================
-- IDLE 模式
-- ============================================================================
--- 开始 IDLE
function ImapIdle:idle()
    if not self.is_connected then
        return false, "未连接"
    end

    local tag = self:new_tag()
    local ok = send_data(self.socket, tag .. " IDLE\r\n")

    if not ok then
        return false, "发送 IDLE 命令失败"
    end

    -- 等待服务器响应 +IDLE
    self.socket:settimeout(self.timeout)
    local response = self.socket:receive("*l")

    if not response or not response:find("+IDLE") then
        return false, "服务器不支持 IDLE"
    end

    self.is_idling = true
    return true
end
--- 等待通知
function ImapIdle:wait_for_notify(timeout)
    if not self.is_idling then
        return false, "未在 IDLE 状态"
    end

    self.socket:settimeout(timeout or IDLE_TIMEOUT)

    while true do

        local line, err = self.socket:receive("*l")

        if not line then
            self.is_idling = false
            return false, "读取失败: " .. tostring(err)
        end

        -- 处理 untagged 响应
        if line:find("^%* ") then

            -- EXISTS
            local exists = line:match("%* (%d+) EXISTS")
            if exists then
                local old_exists = self.mailbox.exists
                self.mailbox.exists = tonumber(exists)
                if self.callbacks.on_exists then
                    self.callbacks.on_exists(tonumber(exists), old_exists)
                end
            end

            -- RECENT
            local recent = line:match("%* (%d+) RECENT")
            if recent then
                self.mailbox.recent = tonumber(recent)
                if self.callbacks.on_recent then
                    self.callbacks.on_recent(tonumber(recent))
                end
            end

            -- EXPUNGE
            local expunge = line:match("%* (%d+) EXPUNGE")
            if expunge and self.callbacks.on_expunge then
                self.callbacks.on_expunge(tonumber(expunge))
            end

            -- FETCH
            if line:find("%* %d+ FETCH") then
                if self.callbacks.on_fetch then
                    self.callbacks.on_fetch(line)
                end
            end

            -- ALERT
            if line:find("ALERT") and self.callbacks.on_alert then
                self.callbacks.on_alert(line)
            end
            -- OK (一般响应)
            if line:find("%* OK") and not line:find("OK%s+") then
                if self.callbacks.on_ok then
                    self.callbacks.on_ok(line)
                end
            end
        else
            -- 标签响应或错误
            if line:find("BYE") then
                self.is_connected = false
                self.is_idling = false
                if self.callbacks.on_disconnect then
                    self.callbacks.on_disconnect(line)
                end
                return false, "服务器关闭连接"
            end

            if line:find("OK") or line:find("BAD") or line:find("NO") then
                self.is_idling = false
                return true, line
            end
        end
    end
end
--- 完成 IDLE (发送 DONE)
function ImapIdle:done()
    if not self.is_idling then
        return false
    end

    local ok, err = send_data(self.socket, "DONE\r\n")
    if ok then
        -- 读取完成响应
        self.socket:settimeout(self.timeout)
        self.socket:receive("*l")
        self.is_idling = false
    end

    return ok, err
end
--- IDLE 循环
function ImapIdle:idle_loop(callback)
    callback = callback or function() end

    while self.is_connected and self.auto_reconnect do

        -- 开始 IDLE
        local ok, err = self:idle()
        if not ok then
            if self.callbacks.on_error then
                self.callbacks.on_error("idle", err)
            end
            break
        end

        -- 等待通知
        local notify_ok = self:wait_for_notify(IDLE_TIMEOUT)

        -- IDLE 结束（超时或其他原因）
        if not notify_ok then

            if self.is_connected then

                self.reconnect_count = self.reconnect_count + 1

                if self.reconnect_count <= MAX_RECONNECT then
                    -- Wait and reconnect / 等待后重连
                    if platform and platform.sleep then
                        platform.sleep(RECONNECT_DELAY)
                    end
                    self:disconnect()
                    ok = self:connect()
                    if ok then
                        ok = self:login()
                        if ok then
                            self:select_mailbox()
                            callback("reconnected")
                        end
                    end
                else
                    if self.callbacks.on_error then
                        self.callbacks.on_error("reconnect", "超过最大重连次数")
                    end
                    break
                end
            end
        else
            -- IDLE 完成，callback 后继续
            callback("idle_done")
        end
    end
end
-- ============================================================================
-- 回调管理
-- ============================================================================
--- 设置回调
function ImapIdle:on(event, callback)
    if self.callbacks[event] then
        self.callbacks[event] = callback
    end
    return self
end
--- 设置所有回调
function ImapIdle:on_all(callbacks)
    for event, callback in pairs(callbacks) do
        if self.callbacks[event] then
            self.callbacks[event] = callback
        end
    end
    return self
end
--- 设置自动重连
function ImapIdle:set_auto_reconnect(enabled)
    self.auto_reconnect = enabled
end
--- 获取邮箱状态
function ImapIdle:get_mailbox_status()
    return self.mailbox
end
--- 是否已连接
function ImapIdle:is_connected()
    return self.is_connected
end
--- 是否在 IDLE 状态
function ImapIdle:is_idling()
    return self.is_idling
end
-- ============================================================================
-- 工厂函数
-- ============================================================================
--- 创建并连接
function _M.create(config)
    local idle = ImapIdle.new(config)
    local ok, err = idle:connect()

    if not ok then
        return nil, err
    end

    ok, err = idle:login()
    if not ok then
        idle:disconnect()
        return nil, err
    end

    return idle
end
--- 创建自动回复监视器
function _M.create_watcher(config, on_new_mail)
    local idle = ImapIdle.new(config)

    idle:on("exists", function(new_count, old_count)
        if new_count > old_count then
            local new_mails = new_count - old_count
            if on_new_mail then
                on_new_mail(new_mails)
            end
        end
    end)

    return idle
end
return _M
