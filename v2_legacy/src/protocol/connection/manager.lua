--[[
  protocol/connection/manager.lua - 连接管理器

  管理 IMAP/SMTP 连接的池化和生命周期

  Author: XiYuan Mail Team
  Version: 2.0.0
]]

local xiyuan_imap_client = require("protocol.xiyuan_imap.client")
local xiyuan_smtp_client = require("protocol.xiyuan_smtp.client")
local EventBus = require("src.xiyuan.xiyuan_event")

local ConnectionManager = {}
ConnectionManager.__index = ConnectionManager

-- 连接状态
ConnectionManager.STATE = {
    DISCONNECTED = "disconnected",
    CONNECTING = "connecting",
    CONNECTED = "connected",
    AUTHENTICATED = "authenticated",
    ERROR = "error",
}

-- 创建连接管理器
function ConnectionManager.new(config)
    local self = setmetatable({}, ConnectionManager)

    config = config or {}

    -- 连接池配置
    self.max_idle_time = config.max_idle_time or 300  -- 5分钟
    self.max_connections = config.max_connections or 5
    self.connection_timeout = config.connection_timeout or 30

    -- 连接池
    self.imap_pool = {}  -- IMAP 连接池
    self.smtp_conn = nil -- SMTP 连接

    -- 当前账户
    self.account = nil

    -- 状态
    self.state = ConnectionManager.STATE.DISCONNECTED
    self.last_activity = 0

    -- 事件总线
    self.event_bus = EventBus.new()

    -- 日志
    self.logger = {
        debug = function(_, ...) end,
        info = function(_, ...) end,
        warn = function(_, ...) end,
        error = function(_, ...) end,
    }

    return self
end

-- 设置账户
function ConnectionManager:set_account(account)
    self.account = account
    return self
end

-- 获取 IMAP 连接
function ConnectionManager:get_imap_connection()
    -- 检查空闲连接
    local now = os.time()
    for i, conn in ipairs(self.imap_pool) do
        if now - conn.last_used > self.max_idle_time then
            -- 连接超时，关闭
            conn.client:disconnect()
            table.remove(self.imap_pool, i)
        end
    end

    -- 复用现有连接
    if #self.imap_pool > 0 then
        local conn = self.imap_pool[#self.imap_pool]
        table.remove(self.imap_pool)
        conn.last_used = now
        return conn.client
    end

    -- 创建新连接
    return self:_create_imap_connection()
end

-- 创建 IMAP 连接
function ConnectionManager:_create_imap_connection()
    if not self.account then
        return nil, "No account configured"
    end

    local imap_config = {
        host = self.account.imap_host or self.account.host,
        port = self.account.imap_port or 993,
        ssl = self.account.imap_ssl ~= false,
        username = self.account.username,
        password = self.account.password,
        oauth2_token = self.account.oauth2_token,
        timeout = self.connection_timeout,
    }

    local client = xiyuan_imap_client.new(imap_config)
    return client
end

-- 释放 IMAP 连接
function ConnectionManager:release_imap_connection(client)
    if #self.imap_pool >= self.max_connections then
        -- 连接池已满，关闭连接
        client:disconnect()
        return
    end

    table.insert(self.imap_pool, {
        client = client,
        last_used = os.time(),
    })
end

-- 获取 SMTP 连接
function ConnectionManager:get_smtp_connection()
    if self.smtp_conn then
        return self.smtp_conn
    end

    if not self.account then
        return nil, "No account configured"
    end

    local smtp_config = {
        host = self.account.smtp_host or self.account.host,
        port = self.account.smtp_port or 465,
        ssl = self.account.smtp_ssl ~= false,
        username = self.account.username,
        password = self.account.password,
        oauth2_token = self.account.oauth2_token,
        timeout = self.connection_timeout,
    }

    self.smtp_conn = xiyuan_smtp_client.new(smtp_config)
    return self.smtp_conn
end

-- 连接 IMAP
function ConnectionManager:connect_imap()
    local client, err = self:get_imap_connection()
    if not client then
        return false, err
    end

    local ok, connect_err = client:connect()
    if not ok then
        self.state = ConnectionManager.STATE.ERROR
        return false, connect_err
    end

    -- 认证
    if self.account.password then
        ok, auth_err = client:login(self.account.username, self.account.password)
    elseif self.account.oauth2_token then
        ok, auth_err = client:oauth2(self.account.username, self.account.oauth2_token)
    end

    if not ok then
        client:disconnect()
        self.state = ConnectionManager.STATE.ERROR
        return false, auth_err
    end

    self.state = ConnectionManager.STATE.AUTHENTICATED
    self.last_activity = os.time()
    self.event_bus:emit("connected", { protocol = "imap" })

    return true
end

-- 连接 SMTP
function ConnectionManager:connect_smtp()
    local client, err = self:get_smtp_connection()
    if not client then
        return false, err
    end

    local ok, connect_err = client:connect()
    if not ok then
        self.smtp_conn = nil
        self.state = ConnectionManager.STATE.ERROR
        return false, connect_err
    end

    -- 认证
    if self.account.password then
        ok, auth_err = client:login(self.account.username, self.account.password)
    elseif self.account.oauth2_token then
        ok, auth_err = client:oauth2(self.account.username, self.account.oauth2_token)
    end

    if not ok then
        client:disconnect()
        self.smtp_conn = nil
        self.state = ConnectionManager.STATE.ERROR
        return false, auth_err
    end

    self.state = ConnectionManager.STATE.AUTHENTICATED
    self.last_activity = os.time()
    self.event_bus:emit("connected", { protocol = "smtp" })

    return true
end

-- 连接全部
function ConnectionManager:connect_all()
    local imap_ok, imap_err = self:connect_imap()
    local smtp_ok, smtp_err = self:connect_smtp()

    if imap_ok and smtp_ok then
        self.state = ConnectionManager.STATE.AUTHENTICATED
        return true
    end

    local errors = {}
    if not imap_ok then
        errors.imap = imap_err
    end
    if not smtp_ok then
        errors.smtp = smtp_err
    end

    return false, errors
end

-- 断开全部
function ConnectionManager:disconnect_all()
    -- 关闭 IMAP 连接池
    for _, conn in ipairs(self.imap_pool) do
        conn.client:disconnect()
    end
    self.imap_pool = {}

    -- 关闭 SMTP 连接
    if self.smtp_conn then
        self.smtp_conn:disconnect()
        self.smtp_conn = nil
    end

    self.state = ConnectionManager.STATE.DISCONNECTED
    self.event_bus:emit("disconnected", {})

    return true
end

-- 发送邮件
function ConnectionManager:send_mail(from, to, message)
    local smtp = self.smtp_conn
    if not smtp then
        local ok, err = self:connect_smtp()
        if not ok then
            return false, err
        end
        smtp = self.smtp_conn
    end

    local ok, err = smtp:send(from, to, message)
    if ok then
        self.last_activity = os.time()
    end

    return ok, err
end

-- 同步文件夹
function ConnectionManager:sync_folder(folder, callback)
    local imap = self.imap_pool[1] and self.imap_pool[1].client
    if not imap then
        local ok, err = self:connect_imap()
        if not ok then
            return false, err
        end
        imap = self.imap_pool[1] and self.imap_pool[1].client
    end

    if not imap then
        return false, "No IMAP connection"
    end

    -- 选择文件夹
    local ok, err = imap:select(folder)
    if not ok then
        return false, err
    end

    -- 获取邮件列表
    local messages, list_err = imap:list_messages("1:*", "UID")
    if not messages then
        return false, list_err
    end

    -- 调用回调处理每封邮件
    if callback then
        for _, msg_info in ipairs(messages) do
            callback(msg_info)
        end
    end

    self.last_activity = os.time()
    return true
end

-- 获取邮件内容
function ConnectionManager:fetch_message(uid, parts)
    local imap = self.imap_pool[1] and self.imap_pool[1].client
    if not imap then
        local ok, err = self:connect_imap()
        if not ok then
            return nil, err
        end
        imap = self.imap_pool[1] and self.imap_pool[1].client
    end

    if not imap then
        return nil, "No IMAP connection"
    end

    parts = parts or { "BODY[]" }
    return imap:fetch_message(uid, parts)
end

-- 标记邮件
function ConnectionManager:mark_message(uid, flags)
    local imap = self.imap_pool[1] and self.imap_pool[1].client
    if not imap then
        return false, "No IMAP connection"
    end

    return imap:store(uid, "+FLAGS", flags)
end

-- 删除邮件
function ConnectionManager:delete_message(uid)
    return self:mark_message(uid, "\\Deleted")
end

-- 移动邮件
function ConnectionManager:move_message(uid, target_folder)
    local imap = self.imap_pool[1] and self.imap_pool[1].client
    if not imap then
        return false, "No IMAP connection"
    end

    return imap:move(uid, target_folder)
end

-- 检查连接状态
function ConnectionManager:is_connected()
    return self.state == ConnectionManager.STATE.CONNECTED or
           self.state == ConnectionManager.STATE.AUTHENTICATED
end

-- 检查是否空闲
function ConnectionManager:is_idle()
    return os.time() - self.last_activity > self.max_idle_time
end

-- 清理空闲连接
function ConnectionManager:cleanup_idle()
    local now = os.time()
    local removed = 0

    for i = #self.imap_pool, 1, -1 do
        local conn = self.imap_pool[i]
        if now - conn.last_used > self.max_idle_time then
            conn.client:disconnect()
            table.remove(self.imap_pool, i)
            removed = removed + 1
        end
    end

    if self.smtp_conn and now - self.last_activity > self.max_idle_time then
        self.smtp_conn:disconnect()
        self.smtp_conn = nil
        removed = removed + 1
    end

    return removed
end

-- 获取状态
function ConnectionManager:get_status()
    return {
        state = self.state,
        imap_pool_size = #self.imap_pool,
        smtp_connected = self.smtp_conn ~= nil,
        last_activity = self.last_activity,
        account = self.account and self.account.username,
    }
end

return ConnectionManager
