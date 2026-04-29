--[[
  xiyuan_oauth_fix.lua - OAuth 令牌刷新竞态修复

  问题：多线程同时刷新 OAuth 令牌导致冲突
  影响：可能出现 401 认证失败

  修复方案：
  1. 添加令牌刷新锁机制
  2. 实现单例刷新模式
  3. 队列化并发请求
]]

local M = {}

-- 令牌锁状态
local _refresh_locks = {}
local _refresh_queue = {}
local _processing = {}

-- 锁超时时间（秒）
local LOCK_TIMEOUT = 30

-- 获取当前时间
local function now()
    return os.time()
end

-- 尝试获取锁
-- @param key 锁的标识符（如 account_id）
-- @param timeout 等待超时（秒）
-- @return boolean 是否获取成功
function M.try_lock(key, timeout)
    timeout = timeout or LOCK_TIMEOUT

    -- 检查是否已有有效锁
    local lock = _refresh_locks[key]
    if lock then
        -- 检查锁是否过期
        if now() - lock.started < lock.timeout then
            -- 锁还在有效期内
            if lock.holder == "self" then
                -- 自己持有锁，直接返回
                return true
            else
                -- 其他人持有锁，等待或失败
                return false
            end
        end
        -- 锁已过期，清理
        _refresh_locks[key] = nil
    end

    -- 创建新锁
    _refresh_locks[key] = {
        started = now(),
        timeout = timeout,
        holder = "self"
    }

    return true
end

-- 释放锁
-- @param key 锁的标识符
function M.release_lock(key)
    _refresh_locks[key] = nil

    -- 处理队列中的下一个请求
    local queue = _refresh_queue[key]
    if queue and #queue > 0 then
        local next_callback = table.remove(queue, 1)
        if next_callback then
            next_callback()
        end
    end
end

-- 安全的令牌刷新
-- @param key 令牌标识符
-- @param refresh_fn 刷新函数（异步，返回 Promise 或直接返回值）
-- @param opts 配置选项
-- @return Promise/值
function M.safe_refresh(key, refresh_fn, opts)
    opts = opts or {}
    local timeout = opts.timeout or LOCK_TIMEOUT
    local retry_count = opts.retry or 3
    local retry_delay = opts.retry_delay or 1000 -- ms

    -- 如果正在处理中，加入队列
    if _processing[key] then
        return new Promise(function(resolve, reject)
            table.insert(_refresh_queue[key], function()
                M.safe_refresh(key, refresh_fn, opts):then(resolve, reject)
            end)
        end)
    end

    -- 尝试获取锁
    local locked = M.try_lock(key, timeout)
    if not locked then
        -- 锁被占用，等待后重试
        return new Promise(function(resolve, reject)
            local retries = 0
            local function wait_and_retry()
                retries = retries + 1
                if retries > retry_count then
                    reject("Failed to acquire refresh lock after " .. retry_count .. " retries")
                    return
                end

                -- 等待后重试
                set_timeout(retry_delay, function()
                    local locked = M.try_lock(key, timeout)
                    if locked then
                        _do_refresh(key, refresh_fn, opts, resolve, reject)
                    else
                        wait_and_retry()
                    end
                end)
            end
            wait_and_retry()
        end)
    end

    -- 执行刷新
    return _do_refresh(key, refresh_fn, opts, nil, nil)
end

-- 内部：执行刷新
function _do_refresh(key, refresh_fn, opts, resolve, reject)
    _processing[key] = true

    local success, result = pcall(function()
        return refresh_fn()
    end)

    -- 释放锁
    M.release_lock(key)
    _processing[key] = nil

    if success then
        if resolve then
            resolve(result)
        end
        return result
    else
        if reject then
            reject(result)
        end
        error(result)
    end
end

-- 创建 Promise（简化版，用于无外部库时）
function new Promise(executor)
    local self = {
        _state = "pending",
        _value = nil,
        _callbacks = {}
    }

    function self:resolve(value)
        if self._state == "pending" then
            self._state = "fulfilled"
            self._value = value
            for _, cb in ipairs(self._callbacks) do
                cb.onFulfilled(value)
            end
        end
    end

    function self:reject(reason)
        if self._state == "pending" then
            self._state = "rejected"
            self._value = reason
            for _, cb in ipairs(self._callbacks) do
                cb.onRejected(reason)
            end
        end
    end

    function self:then(onFulfilled, onRejected)
        return new Promise(function(resolve, reject)
            local callback = {
                onFulfilled = function(value)
                    if onFulfilled then
                        local success, result = pcall(onFulfilled, value)
                        if success then
                            resolve(result)
                        else
                            reject(result)
                        end
                    else
                        resolve(value)
                    end
                end,
                onRejected = function(reason)
                    if onRejected then
                        local success, result = pcall(onRejected, reason)
                        if success then
                            resolve(result)
                        else
                            reject(result)
                        end
                    else
                        reject(reason)
                    end
                end
            }

            if self._state == "fulfilled" then
                callback.onFulfilled(self._value)
            elseif self._state == "rejected" then
                callback.onRejected(self._value)
            else
                table.insert(self._callbacks, callback)
            end
        end)
    end

    function self:catch(onRejected)
        return self:then(nil, onRejected)
    end

    -- 立即执行
    executor(self.resolve, self.reject)

    return self
end

-- 简化的 set_timeout（兼容实现）
local _timers = {}
function set_timeout(ms, fn)
    local id = #_timers + 1
    _timers[id] = {
        fn = fn,
        at = os.clock() + ms / 1000
    }
    -- 在实际环境中替换为正确的定时器实现
    return id
end

-- 清理函数（用于测试）
function M.cleanup()
    _refresh_locks = {}
    _refresh_queue = {}
    _processing = {}
    _timers = {}
end

return M
