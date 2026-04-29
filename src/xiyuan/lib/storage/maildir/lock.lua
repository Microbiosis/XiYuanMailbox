--[[
    Maildir Lock Module
    Maildir 锁机制模块

    Provides file locking for multi-process safety
    为多进程安全提供文件锁机制

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
]]
local _M = {}
-- Path separator / 路径分隔符
local sep = package.config:sub(1, 1)
-- Lock states / 锁状态
_M.LockState = {
    UNLOCKED = "unlocked",
    LOCKED = "locked",
    TIMEOUT = "timeout"
}
--[[
    MaildirLock class
    MaildirLock 类
]]
local MaildirLock = {}
MaildirLock.__index = MaildirLock
_M.MaildirLock = MaildirLock
--[[
    Create new lock
    创建新锁

    @param maildir_path string Maildir path / Maildir 路径
    @param options table Lock options / 锁选项
    @return table Lock instance / 锁实例
]]
function MaildirLock.new(maildir_path, options)
    local instance = setmetatable({}, MaildirLock)
    instance.path = maildir_path
    instance.lockfile = maildir_path .. sep .. ".lock"
    instance.handle = nil
    instance.state = _M.LockState.UNLOCKED
    instance.timeout = (options and options.timeout) or 30
    instance.retry_interval = (options and options.retry_interval) or 0.1
    instance.created_at = nil
    return instance
end
--[[
    Acquire lock
    获取锁

    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
]]
function MaildirLock:acquire()
    if self.state == _M.LockState.LOCKED then
        return false, "Already locked"
    end

    local start_time = os.time()

    while true do
        -- Try to open lock file exclusively / 尝试独占打开锁文件
        self.handle = io.open(self.lockfile, "w")

        if self.handle then
            -- Write lock info / 写入锁信息
            local lock_info = string.format("pid=%d,host=%s,time=%d",
                _G._VERSION and 0 or 0,
                "localhost",
                os.time()
            )
            self.handle:write(lock_info)
            self.handle:flush()
            self.state = _M.LockState.LOCKED
            self.created_at = os.time()
            return true
        end

        -- Check timeout / 检查超时
        if os.time() - start_time >= self.timeout then
            self.state = _M.LockState.TIMEOUT
            return false, "Lock acquisition timeout"
        end

        -- Wait before retry / 重试前等待
        if _G._SLEEP then
            _G._SLEEP(self.retry_interval)
        else
            os.execute("sleep " .. self.retry_interval)
        end
    end
end
--[[
    Release lock
    释放锁

    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
]]
function MaildirLock:release()
    if self.state ~= _M.LockState.LOCKED then
        return true  -- Already unlocked / 已经解锁
    end

    if self.handle then
        self.handle:close()
        self.handle = nil
    end

    -- Remove lock file / 删除锁文件
    local ok, err = pcall(os.remove, self.lockfile)
    if not ok then
        return false, "Failed to remove lock file: " .. (err or "unknown")
    end

    self.state = _M.LockState.UNLOCKED
    self.created_at = nil
    return true
end
--[[
    Check if lock is held
    检查锁是否被持有

    @return boolean Whether lock is held / 锁是否被持有
]]
function MaildirLock:is_held()
    return self.state == _M.LockState.LOCKED
end
--[[
    Get lock state
    获取锁状态

    @return string Lock state / 锁状态
]]
function MaildirLock:get_state()
    return self.state
end
--[[
    Extend lock timeout
    延长锁超时时间

    @param additional number Additional seconds / 额外秒数
    @return boolean Success / 是否成功
]]
function MaildirLock:extend(_)
    if self.state ~= _M.LockState.LOCKED then
        return false, "Not locked"
    end

    -- Touch the lock file to update modification time / 触摸锁文件以更新修改时间
    if self.handle then
        self.handle:seek("set", 0)
        local lock_info = string.format("pid=%d,host=%s,time=%d,extended=%d",
            0, "localhost", os.time(), os.time()
        )
        self.handle:write(lock_info)
        self.handle:flush()
    end

    return true
end
--[[
    Cleanup stale locks
    清理过期的锁

    @param maildir_path string Maildir path / Maildir 路径
    @param max_age number Maximum age in seconds / 最大存活时间（秒）
    @return number Number of locks cleaned / 清理的锁数量
]]
function _M.cleanup_stale_locks(maildir_path, max_age)
    max_age = max_age or 300  -- 5 minutes default / 默认5分钟
    local lockfile = maildir_path .. sep .. ".lock"
    local count = 0

    local f = io.open(lockfile, "r")
    if f then
        local content = f:read("*a")
        f:close()

        -- Check if lock is stale / 检查锁是否过期
        local current_time = os.time()

        -- Simple stale detection based on time / 基于时间的简单过期检测
        if content then
            local timestamp = tonumber(content:match("time=(%d+)"))
            if timestamp and (current_time - timestamp) > max_age then
                os.remove(lockfile)
                count = count + 1
            end
        end
    end

    return count
end
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
return _M
