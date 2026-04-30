---
--- POP3 协议客户端
--- 汐源邮箱协议服务层 - POP3 客户端实现
---

local xiyuan = require("xiyuan")
local xiyuan_utils = require("xiyuan.xiyuan_utils")
local xiyuan_string = require("xiyuan.xiyuan_utils").string
local xiyuan_event = require("xiyuan.xiyuan_event")
local xiyuan_error = require("xiyuan.xiyuan_error")

local xiyuan_pop3_client = {}
xiyuan_pop3_client.__index = xiyuan_pop3_client

-- ============================================
-- 状态常量
-- ============================================

local STATE = {
    DISCONNECTED = "disconnected",
    AUTHORIZATION = "authorization",
    TRANSACTION = "transaction",
    UPDATE = "update",
}

-- ============================================
-- 响应码
-- ============================================

local RESPONSE_CODES = {
    OK = "+OK",
    ERR = "-ERR",
}

-- ============================================
-- 工具函数
-- ============================================

--- 创建新的 POP3 客户端
local function new(config)
    local self = setmetatable({}, xiyuan_pop3_client)

    -- 配置
    self.config = xiyuan_utils.table.merge({
        host = "localhost",
        port = 995,
        ssl = true,
        username = nil,
        password = nil,
        token = nil,
        timeout = 30,
        apop = true,  -- 使用 APOP 认证
    }, config or {})

    -- 状态
    self.state = STATE.DISCONNECTED
    self.socket = nil
    self.connected = false
    self.authenticated = false
    self.apop_timestamp = nil

    -- 邮箱状态
    self.mail_count = 0
    self.mailbox_size = 0

    -- 事件
    self.event = xiyuan_event.new()

    -- 日志
    self.logger = xiyuan and xiyuan.log and xiyuan.log.get_logger and xiyuan.log.get_logger("pop3") or {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end,
    }

    return self
end

--- 解析响应
local function parse_response(response)
    if response:sub(1, 3) == "+OK" then
        return {
            ok = true,
            message = response:sub(5):gsub("^%s+", ""):gsub("%s+$", ""),
        }
    else
        return {
            ok = false,
            message = response:sub(6):gsub("^%s+", ""):gsub("%s+$", ""),
        }
    end
end

--- 接收单行响应
local function receive_response(self, timeout)
    timeout = timeout or self.config.timeout
    if not self.socket then
        return nil, "Not connected"
    end

    if self.socket.settimeout then
        self.socket:settimeout(timeout)
    end

    local line, err = self.socket:receive("*l")
    if not line then
        return nil, err or "Receive timeout"
    end

    self.logger.debug("<<< " .. line)
    return parse_response(line)
end

--- 接收多行响应
local function receive_multiline_response(self, timeout)
    timeout = timeout or self.config.timeout
    if not self.socket then
        return nil, "Not connected"
    end

    if self.socket.settimeout then
        self.socket:settimeout(timeout)
    end

    local lines = {}
    local done = false

    while not done do
        local line, err = self.socket:receive("*l")
        if not line then
            return nil, err or "Receive timeout"
        end

        if line == "." then
            done = true
        elseif line:sub(1, 2) == ".." then
            -- 点填充
            table.insert(lines, line:sub(2))
        else
            table.insert(lines, line)
        end
    end

    return table.concat(lines, "\r\n")
end

--- 发送命令
local function send_command(self, cmd, expect_ok)
    self.logger.debug(">>> " .. cmd)
    local data = cmd .. "\r\n"
    local ok, err = self.socket:send(data)
    if not ok then
        return nil, xiyuan_error.new("NET", 2201, "Send failed: " .. tostring(err))
    end

    local response, err = receive_response(self)
    if not response then
        return nil, xiyuan_error.new("NET", 2202, "Response timeout")
    end

    if expect_ok ~= nil and expect_ok ~= response.ok then
        return response, xiyuan_error.new("PROT", 3201, response.message)
    end

    return response
end

-- ============================================
-- 连接管理
-- ============================================

--- 连接到服务器
function xiyuan_pop3_client:connect(timeout)
    if self.connected then
        return true, "Already connected"
    end

    timeout = timeout or self.config.timeout

    -- 加载 socket 模块
    local socket_ok, socket = pcall(require, "socket")
    if not socket_ok then
        socket_ok, socket = pcall(require, "xiyuan_socket")
        if not socket_ok then
            return false, xiyuan_error.new("NET", 2205, "No socket library available")
        end
    end

    local tcp
    local err

    -- 创建 TCP 连接
    if self.config.ssl then
        -- SSL 连接 (POP3S)
        local ssl_ok, ssl
        ssl_ok, ssl = pcall(require, "ssl")
        if not ssl_ok then
            ssl_ok, ssl = pcall(require, "xiyuan_tls")
        end

        if not ssl_ok then
            return false, xiyuan_error.new("NET", 2206, "SSL library not available")
        end

        tcp, err = socket.tcp()
        if not tcp then
            return false, xiyuan_error.new("NET", 2207, "Create socket failed")
        end

        tcp:settimeout(timeout)
        local connect_err = tcp:connect(self.config.host, self.config.port)
        if connect_err then
            return false, xiyuan_error.new("NET", 2208, "Connect failed: " .. tostring(connect_err))
        end

        -- SSL 握手
        self.socket = ssl.wrap(tcp, {
            mode = "client",
            protocol = "tlsv1_2",
            verify = self.config.verify_ssl and "peer" or "none",
            options = "all",
        })

        local handshake_err = self.socket:dohandshake()
        if handshake_err then
            return false, xiyuan_error.new("NET", 2209, "SSL handshake failed")
        end
    else
        -- 普通 TCP
        tcp, err = socket.tcp()
        if not tcp then
            return false, xiyuan_error.new("NET", 2207, "Create socket failed")
        end

        tcp:settimeout(timeout)
        local connect_err = tcp:connect(self.config.host, self.config.port)
        if connect_err then
            return false, xiyuan_error.new("NET", 2208, "Connect failed: " .. tostring(connect_err))
        end

        self.socket = tcp

        -- 尝试 STLS
        if self.config.starttls then
            local response = send_command(self, "STLS")
            if response and response.ok then
                local ssl_ok, ssl = pcall(require, "ssl")
                if ssl_ok then
                    self.socket = ssl.wrap(self.socket, {
                        mode = "client",
                        protocol = "tlsv1_2",
                    })
                    local handshake_err = self.socket:dohandshake()
                    if handshake_err then
                        return false, xiyuan_error.new("NET", 2209, "STLS failed")
                    end
                end
            end
        end
    end

    self.connected = true
    self.state = STATE.AUTHORIZATION

    -- 接收服务器问候
    local greeting, err = receive_response(self, timeout)
    if not greeting then
        self:disconnect()
        return false, xiyuan_error.new("NET", 2210, "No greeting: " .. tostring(err))
    end

    -- 检查 APOP 问候
    local apop_match = greeting.message:match("<(.+)>")
    if apop_match then
        self.apop_timestamp = apop_match
    end

    self.logger.info("Connected to " .. self.config.host .. ":" .. self.config.port)
    return true
end

--- 断开连接
function xiyuan_pop3_client:disconnect()
    if self.socket then
        if self.connected then
            if self.state == STATE.TRANSACTION then
                pcall(function()
                    send_command(self, "QUIT")
                end)
            end
        end
        self.socket:close()
        self.socket = nil
    end

    self.connected = false
    self.authenticated = false
    self.state = STATE.DISCONNECTED

    self.logger.info("Disconnected")
    return true
end

-- ============================================
-- 认证
-- ============================================

--- USER/PASS 认证
local function auth_user_pass(self, username, password)
    local response = send_command(self, "USER " .. username)
    if not response or not response.ok then
        return false, xiyuan_error.new("AUTH", 5201, "USER rejected")
    end

    response = send_command(self, "PASS " .. password)
    if not response or not response.ok then
        return false, xiyuan_error.new("AUTH", 5202, "PASS rejected")
    end

    return true
end

--- APOP 认证
local function auth_apop(self, username, password)
    if not self.apop_timestamp then
        return false, xiyuan_error.new("AUTH", 5203, "APOP not supported by server")
    end

    -- 计算 MD5 摘要
    local digest = xiyuan_string.md5(self.apop_timestamp .. password)
    local response = send_command(self, "APOP " .. username .. " " .. digest)

    if not response or not response.ok then
        return false, xiyuan_error.new("AUTH", 5204, "APOP failed")
    end

    return true
end

--- 执行认证
function xiyuan_pop3_client:auth(username, password)
    if not self.connected then
        return false, xiyuan_error.new("NET", 2201, "Not connected")
    end

    username = username or self.config.username
    password = password or self.config.password

    local ok, err

    -- 优先使用 APOP
    if self.config.apop and self.apop_timestamp then
        ok, err = auth_apop(self, username, password)
        if ok then
            self.authenticated = true
            self.state = STATE.TRANSACTION
            self:update_status()
            self.logger.info("Authenticated via APOP")
            self:event("auth", { type = "apop", success = true })
            return true
        end
    end

    -- 降级到 USER/PASS
    ok, err = auth_user_pass(self, username, password)
    if ok then
        self.authenticated = true
        self.state = STATE.TRANSACTION
        self:update_status()
        self.logger.info("Authenticated via USER/PASS")
        self:event("auth", { type = "user_pass", success = true })
        return true
    end

    return false, err
end

--- 快捷登录
function xiyuan_pop3_client:login(username, password)
    return self:auth(username, password)
end

-- ============================================
-- 邮箱操作
-- ============================================

--- 更新邮箱状态
function xiyuan_pop3_client:update_status()
    if self.state ~= STATE.TRANSACTION then
        return false
    end

    local response = send_command(self, "STAT")
    if response and response.ok then
        local match = response.message:match("(%d+)%s+(%d+)")
        if match then
            self.mail_count = tonumber(match:match("^(%d+)"))
            self.mailbox_size = tonumber(match:match("%d+%s+(%d+)$"))
            return true
        end
    end
    return false
end

--- 获取邮件列表
function xiyuan_pop3_client:list()
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    local response = send_command(self, "LIST")
    if not response or not response.ok then
        return false, xiyuan_error.new("PROT", 3203, "LIST failed")
    end

    local data = receive_multiline_response(self)
    local messages = {}

    for line in data:gmatch("[^\r\n]+") do
        local num, size = line:match("(%d+)%s+(%d+)")
        if num and size then
            table.insert(messages, {
                number = tonumber(num),
                size = tonumber(size),
            })
        end
    end

    return true, messages
end

--- 获取单个邮件大小
function xiyuan_pop3_client:list_single(message_number)
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    local response = send_command(self, "LIST " .. tostring(message_number))
    if not response or not response.ok then
        return false, xiyuan_error.new("PROT", 3204, "LIST failed")
    end

    local num, size = response.message:match("(%d+)%s+(%d+)")
    if num and size then
        return true, {
            number = tonumber(num),
            size = tonumber(size),
        }
    end

    return false, xiyuan_error.new("PROT", 3205, "Invalid response")
end

-- ============================================
-- 邮件操作
-- ============================================

--- 检索邮件 (完整)
function xiyuan_pop3_client:retrieve(message_number)
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    local response = send_command(self, "RETR " .. tostring(message_number))
    if not response or not response.ok then
        return false, xiyuan_error.new("PROT", 3206, "RETR failed: " .. (response and response.message or ""))
    end

    local data = receive_multiline_response(self)
    return true, data
end

--- 顶部 (仅头部)
function xiyuan_pop3_client:top(message_number, lines)
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    lines = lines or 0
    local response = send_command(self, "TOP " .. tostring(message_number) .. " " .. tostring(lines))
    if not response or not response.ok then
        return false, xiyuan_error.new("PROT", 3207, "TOP failed")
    end

    local data = receive_multiline_response(self)
    return true, data
end

--- 邮件唯一ID
function xiyuan_pop3_client:uidl()
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    local response = send_command(self, "UIDL")
    if not response or not response.ok then
        return false, xiyuan_error.new("PROT", 3208, "UIDL failed")
    end

    local data = receive_multiline_response(self)
    local messages = {}

    for line in data:gmatch("[^\r\n]+") do
        local num, uid = line:match("(%d+)%s+(.+)")
        if num and uid then
            messages[tonumber(num)] = uid
        end
    end

    return true, messages
end

--- 单个邮件唯一ID
function xiyuan_pop3_client:uidl_single(message_number)
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    local response = send_command(self, "UIDL " .. tostring(message_number))
    if not response or not response.ok then
        return false, xiyuan_error.new("PROT", 3209, "UIDL failed")
    end

    local num, uid = response.message:match("(%d+)%s+(.+)")
    if num and uid then
        return true, uid
    end

    return false, xiyuan_error.new("PROT", 3210, "Invalid response")
end

--- 删除邮件
function xiyuan_pop3_client:delete(message_number)
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    local response = send_command(self, "DELE " .. tostring(message_number))
    if not response or not response.ok then
        return false, xiyuan_error.new("PROT", 3211, "DELE failed")
    end

    return true
end

--- 保留邮件
function xiyuan_pop3_client:retain(message_number)
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    -- POP3 没有 RETAIN 命令，这是 NOOP 的别名
    return self:noop()
end

--- 重置 (撤销删除标记)
function xiyuan_pop3_client:reset()
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    local response = send_command(self, "RSET")
    if not response or not response.ok then
        return false, xiyuan_error.new("PROT", 3212, "RSET failed")
    end

    return true
end

--- NOOP
function xiyuan_pop3_client:noop()
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    local response = send_command(self, "NOOP")
    return response and response.ok
end

--- 关闭并更新
function xiyuan_pop3_client:quit()
    if not self.connected then
        return true
    end

    if self.state == STATE.TRANSACTION then
        self.state = STATE.UPDATE
        local response = send_command(self, "QUIT")
        if response and response.ok then
            self:event("quit", { success = true })
            return true
        end
        return false
    end

    self:disconnect()
    return true
end

-- ============================================
-- 快捷操作
-- ============================================

--- 获取所有邮件
function xiyuan_pop3_client:retrieve_all()
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    local messages = {}
    for i = 1, self.mail_count do
        local ok, data = self:retrieve(i)
        if ok then
            table.insert(messages, {
                number = i,
                data = data,
            })
        end
    end

    return true, messages
end

--- 下载邮件并删除
function xiyuan_pop3_client:download_and_delete()
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    local messages = {}
    for i = self.mail_count, 1, -1 do
        local ok, data = self:retrieve(i)
        if ok then
            table.insert(messages, 1, {
                number = i,
                data = data,
            })
            self:delete(i)
        end
    end

    return true, messages
end

--- 同步下载 (使用 UIDL 避免重复)
function xiyuan_pop3_client:sync_download(seen_uids)
    if self.state ~= STATE.TRANSACTION then
        return false, xiyuan_error.new("PROT", 3202, "Not in transaction state")
    end

    seen_uids = seen_uids or {}

    local ok, uidl_list = self:uidl()
    if not ok then
        return false, uidl_list
    end

    local new_messages = {}
    for num, uid in pairs(uidl_list) do
        if not seen_uids[uid] then
            local ok, data = self:retrieve(num)
            if ok then
                table.insert(new_messages, {
                    number = num,
                    uid = uid,
                    data = data,
                })
            end
        end
    end

    return true, new_messages
end

-- ============================================
-- 事件系统
-- ============================================

--- 绑定事件
function xiyuan_pop3_client:on(event, callback)
    self.event:on(event, callback)
    return self
end

--- 解绑事件
function xiyuan_pop3_client:off(event, callback)
    self.event:off(event, callback)
    return self
end

--- 触发事件
function xiyuan_pop3_client:event(event, data)
    self.event:emit("pop3:" .. event, data or {})
    self.event:emit(event, data or {})
end

-- ============================================
-- 属性
-- ============================================

--- 获取状态
function xiyuan_pop3_client:get_state()
    return self.state
end

--- 是否已连接
function xiyuan_pop3_client:is_connected()
    return self.connected
end

--- 是否已认证
function xiyuan_pop3_client:is_authenticated()
    return self.authenticated
end

--- 获取邮件数量
function xiyuan_pop3_client:get_mail_count()
    return self.mail_count
end

--- 获取邮箱大小
function xiyuan_pop3_client:get_mailbox_size()
    return self.mailbox_size
end

--- 是否支持 APOP
function xiyuan_pop3_client:supports_apop()
    return self.apop_timestamp ~= nil
end

-- ============================================
-- 导出
-- ============================================

return {
    new = new,
    STATE = STATE,
}
