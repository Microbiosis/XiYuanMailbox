--[[
  xiyuan_imap/idle.lua - IMAP IDLE 断线重连

  IMAP IDLE 命令支持，自动心跳检测和断线重连
]]

local xiyuan_imap_idle = {
    version = "2.0.0",
}

-- IDLE 状态常量
local IDLE_STATE = {
    IDLE = 1,
    WAITING = 2,
    DONE = 3,
}

local IdleSession = {}
IdleSession.__index = IdleSession

-- 创建 IDLE 会话
-- @param imap XiyuanIMAP IMAP 实例
-- @param timeout number 超时时间（秒）
function xiyuan_imap_idle.new(imap, timeout)
    local self = setmetatable({}, IdleSession)
    self.imap = imap
    self.timeout = timeout or 29 * 60 -- 默认 29 分钟（服务器限制）
    self.state = IDLE_STATE.IDLE
    self.last_pong = os.time()
    self.max_retries = 5
    self.retry_count = 0
    self.heartbeat_interval = 60 -- 60 秒心跳
    self.on_disconnect = nil -- 断连回调
    self.on_reconnect = nil -- 重连回调
    self._running = false
    return self
end

-- 开始 IDLE
-- @return boolean 是否成功
function IdleSession:start()
    if self._running then
        return false
    end

    self._running = true
    self.retry_count = 0
    self.last_pong = os.time()

    local ok, err = self:_idle_loop()
    return ok, err
end

-- IDLE 主循环
function IdleSession:_idle_loop()
    while self._running and self.retry_count < self.max_retries do
        local ok, result = self:_send_idle()
        if not ok then
            self.retry_count = self.retry_count + 1
            print(string.format("[IMAP] IDLE 断开，尝试重连 (%d/%d): %s",
                self.retry_count, self.max_retries, result))

            -- 触发断连回调
            if self.on_disconnect then
                self.on_disconnect(self.retry_count)
            end

            -- 等待后重连（指数退避）
            os.execute("sleep " .. math.min(self.retry_count * 2, 30))

            -- 尝试重连
            ok, err = self.imap:reconnect()
            if not ok then
                print(string.format("[IMAP] 重连失败: %s", err))
            else
                -- 触发重连回调
                if self.on_reconnect then
                    self.on_reconnect()
                end
                self.last_pong = os.time()
            end
        else
            -- 重置重试计数
            self.retry_count = 0
        end
    end

    if self.retry_count >= self.max_retries then
        return false, "超过最大重试次数"
    end

    return true
end

-- 发送 IDLE 命令
function IdleSession:_send_idle()
    -- 发送 IDLE 命令
    local tag, err = self.imap:send("IDLE")
    if not tag then
        return false, err
    end

    -- 设置非阻塞读取
    local start_time = os.time()

    while self._running do
        -- 检查心跳
        if os.time() - self.last_pong > self.heartbeat_interval then
            -- 发送 NOOP 检查连接
            local ok = self.imap:send("NOOP")
            if not ok then
                return false, "心跳检测失败"
            end
            self.last_pong = os.time()
        end

        -- 检查超时
        if os.time() - start_time > self.timeout then
            -- 发送 DONE 退出 IDLE
            self.imap:send("DONE")
            return true, "超时退出"
        end

        -- 非阻塞读取响应（1 秒超时）
        local response = self.imap:recv(1)
        if response then
            if response:match("^%* OK") then
                self.last_pong = os.time()
            elseif response:match("^%* BYE") then
                self.imap:send("DONE")
                return false, "服务器断开"
            elseif response:match("^" .. tag) then
                -- 命令完成
                self.imap:send("DONE")
                return true, "正常完成"
            end
        end
    end

    -- 发送 DONE 退出
    self.imap:send("DONE")
    return true, "用户停止"
end

-- 停止 IDLE
function IdleSession:stop()
    self._running = false
end

-- 检查连接状态
-- @return boolean 是否连接正常
function IdleSession:is_connected()
    return self._running and self.retry_count < self.max_retries
end

-- 获取状态信息
function IdleSession:get_status()
    return {
        running = self._running,
        state = self.state,
        retry_count = self.retry_count,
        max_retries = self.max_retries,
        last_pong = self.last_pong,
        heartbeat_interval = self.heartbeat_interval,
    }
end

xiyuan_imap_idle.Session = IdleSession

return xiyuan_imap_idle
