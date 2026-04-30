---
--- 汐源邮箱 Maildir 锁机制
--- 支持文件锁和目录锁
---

local xiyuan_maildir_lock = {}
local _M = xiyuan_maildir_lock

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Maildir Lock"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_path = require("xiyuan.xiyuan_utils").path
local xiyuan_time = require("xiyuan.xiyuan_utils").time
local xiyuan_string = require("xiyuan.xiyuan_utils").string

-- ============================================
-- 锁类型
-- ============================================

_M.LOCK_TYPES = {
    NONE = "none",
    FLOCK = "flock",       -- BSD 风格文件锁
    FCNTL = "fcntl",       -- POSIX 文件锁
    DOTLOCK = "dotlock",   -- Maildir 风格锁文件
}

-- ============================================
-- 锁文件路径
-- ============================================

_M.LOCK_FILE = ".xiyuan.lock"

-- ============================================
-- DotLock 类
-- ============================================

local DotLock = {}
DotLock.__index = DotLock

--- 创建 DotLock 实例
function _M.create_dotlock(lock_path)
    local self = setmetatable({}, DotLock)

    self.lock_path = lock_path
    self.lock_file = nil
    self.lock_time = nil
    self._locked = false

    return self
end

--- 获取锁文件路径
function DotLock:get_lock_file_path()
    return self.lock_path .. _M.LOCK_FILE
end

--- 获取临时锁文件路径
function DotLock:get_tmp_lock_file_path()
    local unique_id = xiyuan_string.random_hex(16)
    return self.lock_path .. _M.LOCK_FILE .. "." .. unique_id
end

--- 获取当前进程信息
function DotLock:get_process_info()
    return {
        pid = _M._get_pid(),
        hostname = _M._get_hostname(),
        time = xiyuan_time.time(),
    }
end

--- 序列化进程信息
function DotLock:serialize_info(info)
    return string.format("%d %s %d",
        info.pid,
        info.hostname,
        info.time
    )
end

--- 反序列化进程信息
function DotLock:deserialize_info(data)
    local pid, hostname, time = data:match("^(%d+)%s+(%S+)%s+(%d+)")
    if pid then
        return {
            pid = tonumber(pid),
            hostname = hostname,
            time = tonumber(time),
        }
    end
    return nil
end

--- 检查锁文件是否属于活动进程
function DotLock:is_lock_stale(lock_file_path)
    local stat = xiyuan_path.stat(lock_file_path)
    if not stat then
        return true, "Lock file does not exist"
    end

    local content, err = xiyuan_path.read_file(lock_file_path)
    if not content then
        return true, "Failed to read lock file: " .. (err or "unknown")
    end

    local info = self:deserialize_info(content)
    if not info then
        return true, "Invalid lock file format"
    end

    -- 检查进程是否存活
    if _M._process_exists(info.pid) then
        return false, "Lock is held by active process"
    end

    -- 检查锁是否过期（超过 30 分钟）
    local age = xiyuan_time.time() - info.time
    if age > 1800 then
        return true, "Lock is too old (" .. age .. " seconds)"
    end

    return true, "Process is dead but lock is recent"
end

--- 获取锁
function DotLock:acquire(timeout)
    if self._locked then
        return true
    end

    timeout = timeout or 10
    local start_time = xiyuan_time.time()
    local lock_file_path = self:get_lock_file_path()
    local tmp_lock_file_path = self:get_tmp_lock_file_path()

    while (xiyuan_time.time() - start_time) < timeout do
        -- 尝试创建临时锁文件
        local info = self:get_process_info()
        local ok, err = xiyuan_path.write_file(tmp_lock_file_path, self:serialize_info(info))

        if not ok then
            xiyuan_time.sleep(0.1)
        else
            -- 尝试原子地重命名为锁文件
            ok, err = xiyuan_path.rename(tmp_lock_file_path, lock_file_path)

            if ok then
                self.lock_file = lock_file_path
                self.lock_time = xiyuan_time.time()
                self._locked = true
                return true
            end

            -- 重命名失败，说明锁文件已存在
            -- 检查旧锁是否过期
            local stale, stale_reason = self:is_lock_stale(lock_file_path)

            if stale then
                -- 删去过期锁
                xiyuan_path.remove(lock_file_path)
            else
                -- 锁被有效进程持有，等待
                xiyuan_time.sleep(0.5)
            end
        end
    end

    return false, "Failed to acquire lock after " .. timeout .. " seconds"
end

--- 释放锁
function DotLock:release()
    if not self._locked then
        return true
    end

    if self.lock_file then
        -- 验证锁是否仍属于我们
        local content, err = xiyuan_path.read_file(self.lock_file)
        if content then
            local info = self:deserialize_info(content)
            local my_info = self:get_process_info()

            if info and info.pid == my_info.pid and info.hostname == my_info.hostname then
                return xiyuan_path.remove(self.lock_file)
            end
        end
    end

    self._locked = false
    self.lock_file = nil
    self.lock_time = nil
    return true
end

--- 检查是否已锁定
function DotLock:is_locked()
    return self._locked
end

--- 自动释放
DotLock.release = DotLock.release

-- ============================================
-- FileLock 类 (flock/fcntl)
-- ============================================

local FileLock = {}
FileLock.__index = FileLock

--- 创建 FileLock 实例
function _M.create_filelock(lock_path, lock_type)
    local self = setmetatable({}, FileLock)

    self.lock_path = lock_path
    self.lock_type = lock_type or _M.LOCK_TYPES.FLOCK
    self.lock_fd = nil
    self._locked = false

    return self
end

--- 获取锁文件描述符
function FileLock:get_lock_fd()
    if self.lock_fd then
        return self.lock_fd
    end

    -- 确保目录存在
    local dir = xiyuan_path.dirname(self.lock_path)
    if not xiyuan_path.exists(dir) then
        xiyuan_path.mkdir(dir)
    end

    -- 打开或创建锁文件
    local ok, mod = pcall(require, "xiyuan_csocket")
    if ok and mod and mod.open then
        self.lock_fd = mod.open(self.lock_path, "w")
    else
        -- 使用标准文件操作
        -- 注意：纯 Lua 无法实现真正的文件锁
        -- 这里只是创建标记文件
        self.lock_fd = io.open(self.lock_path, "w")
    end

    return self.lock_fd
end

--- 获取锁
function FileLock:acquire(timeout)
    if self._locked then
        return true
    end

    local fd = self:get_lock_fd()
    if not fd then
        return false, "Failed to open lock file"
    end

    -- 实际的文件锁需要 C 扩展实现
    -- 这里使用超时重试机制模拟
    timeout = timeout or 10
    local start_time = xiyuan_time.time()

    while (xiyuan_time.time() - start_time) < timeout do
        -- 检查是否可获取锁
        if not xiyuan_path.exists(self.lock_path) then
            -- 创建锁文件
            local content = self:get_lock_info()
            local ok = xiyuan_path.write_file(self.lock_path, content)
            if ok then
                self._locked = true
                return true
            end
        else
            -- 检查锁是否过期
            local stat = xiyuan_path.stat(self.lock_path)
            if stat and (xiyuan_time.time() - stat.mtime) > 300 then
                -- 锁过期，删除并重新获取
                xiyuan_path.remove(self.lock_path)
            end
        end

        xiyuan_time.sleep(0.1)
    end

    return false, "Failed to acquire lock"
end

--- 获取锁信息
function FileLock:get_lock_info()
    return string.format("pid=%d time=%d host=%s",
        _M._get_pid(),
        xiyuan_time.time(),
        _M._get_hostname()
    )
end

--- 释放锁
function FileLock:release()
    if not self._locked then
        return true
    end

    if self.lock_fd then
        if io.type(self.lock_fd) == "file" then
            self.lock_fd:close()
        end
        self.lock_fd = nil
    end

    xiyuan_path.remove(self.lock_path)
    self._locked = false
    return true
end

--- 检查是否已锁定
function FileLock:is_locked()
    return self._locked
end

-- ============================================
-- 锁工厂函数
-- ============================================

--- 创建锁实例
function _M.create(lock_path, options)
    options = options or {}

    local lock_type = options.type or _M.LOCK_TYPES.DOTLOCK

    if lock_type == _M.LOCK_TYPES.DOTLOCK then
        return _M.create_dotlock(lock_path)
    elseif lock_type == _M.LOCK_TYPES.FLOCK then
        return _M.create_filelock(lock_path, lock_type)
    elseif lock_type == _M.LOCK_TYPES.FCNTL then
        return _M.create_filelock(lock_path, lock_type)
    else
        -- 无锁模式
        local NoLock = {}
        NoLock.__index = NoLock
        function NoLock:acquire() return true end
        function NoLock:release() return true end
        function NoLock:is_locked() return true end
        return NoLock()
    end
end

-- ============================================
-- 辅助函数
-- ============================================

--- 获取进程 ID
function _M._get_pid()
    -- 尝试不同平台的实现
    local ok, posix = pcall(require, "posix")
    if ok and posix and posix.getpid then
        return posix.getpid()
    end

    -- 回退方案
    return 0
end

--- 获取主机名
function _M._get_hostname()
    local ok, posix = pcall(require, "posix")
    if ok and posix and posix.gethostname then
        return posix.gethostname()
    end

    -- 使用 LuaSocket 的方式
    ok, socket = pcall(require, "socket")
    if ok and socket then
        return socket.dns.gethostname()
    end

    return "localhost"
end

--- 检查进程是否存在
function _M._process_exists(pid)
    if pid <= 0 then
        return false
    end

    -- 在 Unix 系统上检查 /proc
    if xiyuan_path.exists("/proc") then
        return xiyuan_path.exists("/proc/" .. pid)
    end

    -- Windows 或其他系统
    -- 需要额外的实现
    return true  -- 保守估计
end

-- ============================================
-- 锁上下文管理器
-- ============================================

--- 创建带锁的代码块执行
function _M.with_lock(lock_path, func, options)
    local lock = _M.create(lock_path, options)

    local ok, err = lock:acquire()
    if not ok then
        return false, "Failed to acquire lock: " .. (err or "unknown")
    end

    local result = {pcall(func)}

    lock:release()

    if not result[1] then
        return false, result[2]
    end

    return unpack(result, 2)
end

return _M
