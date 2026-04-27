--[[
    文件锁模块
    提供跨平台文件锁功能

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local lfs_available, lfs = pcall(require, "lfs")
local path_utils = require("xiyuan.platform.utils.path")
local _M = {}
-- 锁存储
local locks = setmetatable({}, { __mode = "v" })
-- 锁配置
local config = {
    lock_dir = nil,      -- 锁文件目录，默认使用系统临时目录
    timeout = 0,         -- 获取锁超时，0 表示无限等待
    retry_interval = 0.1, -- 重试间隔（秒）
    max_retries = 100,   -- 最大重试次数
}
--[[
    配置锁模块
    @param opts table 配置选项
]]
function _M.configure(opts)
    if opts.lock_dir then
        config.lock_dir = opts.lock_dir
    end
    if opts.timeout then
        config.timeout = opts.timeout
    end
    if opts.retry_interval then
        config.retry_interval = opts.retry_interval
    end
    if opts.max_retries then
        config.max_retries = opts.max_retries
    end
end
--[[
    获取锁文件路径
    @param name string 锁名称
    @return string 锁文件路径
]]
function _M.get_lock_path(name)
    local dir = config.lock_dir
    if not dir then
        -- 使用临时目录
        dir = os.getenv("TMPDIR") or os.getenv("TEMP") or os.getenv("TMP") or "/tmp"
        -- Windows 特殊处理
        if package.config:sub(1,1) == "\\" and dir == "/tmp" then
            dir = os.getenv("TEMP") or "C:\\Windows\\Temp"
        end
    end

    -- 创建锁目录
    if not lfs_available or not lfs.attributes(dir) then
        -- 直接使用传入的名称作为路径
        return name
    end

    local lock_dir = path_utils.join(dir, ".xiyuan_locks")
    if not lfs.attributes(lock_dir) then
        lfs.mkdir(lock_dir)
    end

    return path_utils.join(lock_dir, name .. ".lock")
end
--[[
    创建文件锁
    @param name string 锁名称
    @param mode string 锁模式 "shared" | "exclusive"
    @param timeout number 获取锁超时
    @return table|nil 锁对象
]]
function _M.acquire(name, mode, timeout)
    if not lfs_available then
        return nil, "LuaFileSystem 未安装"
    end

    local lock_path = _M.get_lock_path(name)
    timeout = timeout or config.timeout

    local start_time = os.time()
    local retries = 0

    while true do
        -- 尝试创建锁文件
        local lock_file = io.open(lock_path, "w")
        if lock_file then
            -- 尝试锁定
            local lock_handle = io.open(lock_path, mode == "shared" and "r" or "r+")
            if lock_handle then
                -- 使用 lfs.lock 锁定文件描述符
                local lock_type = mode == "shared" and "r" or "w"
                local ok = lfs.lock(lock_handle, lock_type)

                if ok then
                    local lock_obj = {
                        name = name,
                        path = lock_path,
                        mode = mode,
                        handle = lock_handle,
                        file = lock_file,
                        locked = true,
                    }

                    setmetatable(lock_obj, {
                        __index = lock_obj,
                        __gc = function(self)
                            if self.locked then
                                _M.release(self)
                            end
                        end,
                        __tostring = function(self)
                            return string.format("Lock: %s (%s)", self.name, self.mode)
                        end
                    })

                    locks[lock_path] = lock_obj
                    return lock_obj
                else
                    lock_handle:close()
                end
            end
            lock_file:close()
        end

        -- 检查超时
        retries = retries + 1
        if timeout > 0 and os.time() - start_time >= timeout then
            return nil, "获取锁超时: " .. name
        end

        if retries >= config.max_retries then
            return nil, "达到最大重试次数: " .. name
        end

        -- 等待后重试
        if config.retry_interval > 0 then
            local start = os.clock()
            repeat until os.clock() - start >= config.retry_interval
        end
    end
end
--[[
    释放锁
    @param lock_obj table 锁对象
    @return boolean, err
]]
function _M.release(lock_obj)
    if not lock_obj or not lock_obj.locked then
        return true
    end

    local ok, err = lfs.unlock(lock_obj.handle)
    if ok then
        lock_obj.handle:close()
        lock_obj.file:close()
        lock_obj.locked = false
        locks[lock_obj.path] = nil

        -- 删除锁文件
        os.remove(lock_obj.path)
    end

    return ok, err
end
--[[
    检查锁是否被持有
    @param name string 锁名称
    @return boolean
]]
function _M.is_locked(name)
    local lock_path = _M.get_lock_path(name)
    return locks[lock_path] ~= nil and locks[lock_path].locked
end
--[[
    执行带锁的操作
    @param name string 锁名称
    @param fn function 要执行的函数
    @param mode string 锁模式
    @param timeout number 超时
    @return any, err 函数返回值或错误
]]
function _M.with_lock(name, fn, mode, timeout)
    local lock_obj, err = _M.acquire(name, mode or "exclusive", timeout)
    if not lock_obj then
        return nil, err
    end

    local ok, result = pcall(fn)

    _M.release(lock_obj)

    if not ok then
        return nil, result
    end

    return result
end
--[[
    共享锁（读锁）
    @param name string 锁名称
    @param fn function 要执行的函数
    @param timeout number 超时
    @return any, err
]]
function _M.with_shared(name, fn, timeout)
    return _M.with_lock(name, fn, "shared", timeout)
end
--[[
    排他锁（写锁）
    @param name string 锁名称
    @param fn function 要执行的函数
    @param timeout number 超时
    @return any, err
]]
function _M.with_exclusive(name, fn, timeout)
    return _M.with_lock(name, fn, "exclusive", timeout)
end
--[[
    尝试获取锁（非阻塞）
    @param name string 锁名称
    @param mode string 锁模式
    @return table|nil, err
]]
function _M.try_acquire(name, mode)
    return _M.acquire(name, mode or "exclusive", 0)
end
--[[
    创建锁管理器
    用于管理多个锁
    @return table 锁管理器
]]
function _M.manager()
    local mgr = {
        locks = {},
    }

    --[[
        获取锁
    ]]
    function mgr:acquire(name, mode, timeout)
        local lock_obj, err = _M.acquire(name, mode or "exclusive", timeout)
        if lock_obj then
            self.locks[name] = lock_obj
        end
        return lock_obj, err
    end

    --[[
        释放所有锁
    ]]
    function mgr:release_all()
        local errors = {}
        for name, lock_obj in pairs(self.locks) do
            local ok, err = _M.release(lock_obj)
            if not ok then
                table.insert(errors, string.format("%s: %s", name, err))
            end
        end
        self.locks = {}

        if #errors > 0 then
            return false, table.concat(errors, "\n")
        end
        return true
    end

    --[[
        释放指定锁
    ]]
    function mgr:release(name)
        if self.locks[name] then
            local ok, err = _M.release(self.locks[name])
            self.locks[name] = nil
            return ok, err
        end
        return true
    end

    --[[
        获取已持有的锁
    ]]
    function mgr:get(name)
        return self.locks[name]
    end

    --[[
        检查是否持有锁
    ]]
    function mgr:has(name)
        return self.locks[name] ~= nil and self.locks[name].locked
    end

    --[[
        获取锁数量
    ]]
    function mgr:count()
        return #(self.locks)
    end

    -- 元方法：自动释放
    setmetatable(mgr, {
        __gc = function(self)
            self:release_all()
        end
    })

    return mgr
end
--[[
    分布式锁（基于文件锁的多进程同步）
    @param resource string 资源标识
    @param process_id string 进程ID
    @return table 分布式锁对象
]]
function _M.distributed(resource, process_id)
    -- Lua 5.1 没有 os.getpid，使用环境变量作为后备
    -- luacheck: ignore 143
    local pid = os.getpid and os.getpid() or os.getenv and os.getenv("PID") or tostring(process_id or "unknown")
    process_id = process_id or pid

    local dl = {
        resource = resource,
        process_id = process_id,
        locked = false,
    }

    --[[
        尝试获取分布式锁
    ]]
    function dl:try_acquire()
        local lock_obj, err = _M.try_acquire(
            string.format("%s_%s", self.resource, self.process_id),
            "exclusive"
        )
        if lock_obj then
            self.lock_obj = lock_obj
            self.locked = true
            return true
        end
        return false, err
    end

    --[[
        释放分布式锁
    ]]
    function dl:release()
        if self.lock_obj then
            _M.release(self.lock_obj)
            self.locked = false
            self.lock_obj = nil
        end
        return true
    end

    --[[
        检查资源是否被锁定
    ]]
    function dl:is_locked()
        local lock_path = _M.get_lock_path(self.resource)
        local handle = io.open(lock_path, "r")
        if handle then
            handle:close()
            return true
        end
        return false
    end

    setmetatable(dl, {
        __gc = function(self)
            self:release()
        end
    })

    return dl
end
return _M
