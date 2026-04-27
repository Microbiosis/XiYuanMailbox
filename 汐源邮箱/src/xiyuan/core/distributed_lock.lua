--[[
    Distributed Lock
    分布式锁

    Simple distributed locking mechanism
    简单的分布式锁机制

    Author: Microbiosis (明微)
    @version 1.0
]]
local _M = {}
-- Lock states / 锁状态
_M.State = { UNLOCKED = "unlocked", LOCKED = "locked", EXPIRED = "expired" }
-- Internal state / 内部状态
local locks = {}  -- lockKey -> lock info
local config = { default_timeout = 30 }
--[[
    Acquire a lock
    获取锁
    @param key string Lock key
    @param opts table|nil (timeout, holder)
    @return boolean, string|nil lockId
]]
function _M.acquire(key, opts)
    opts = opts or {}
    local timeout = opts.timeout or config.default_timeout
    local holder = opts.holder or "default"

    local existing = locks[key]
    if existing and existing.state == _M.State.LOCKED then
        if os.time() < existing.expires_at then
            return false, "Lock held by " .. existing.holder
        end
    end

    local lockId = key .. "_" .. tostring(os.time()) .. "_" .. tostring(math.random(10000, 99999))

    locks[key] = {
        key = key,
        id = lockId,
        holder = holder,
        state = _M.State.LOCKED,
        acquired_at = os.time(),
        expires_at = os.time() + timeout,
        timeout = timeout
    }

    return true, lockId
end
--[[
    Release a lock
    释放锁
    @param key string Lock key
    @param lockId string Lock ID from acquire
    @return boolean
]]
function _M.release(key, lockId)
    local lock = locks[key]
    if not lock then return false, "Lock not found" end
    if lock.id ~= lockId then return false, "Lock ID mismatch" end

    locks[key] = nil
    return true
end
--[[
    Extend lock timeout
    延长锁超时
    @param key string Lock key
    @param lockId string Lock ID
    @param additional_seconds number
    @return boolean
]]
function _M.extend(key, lockId, additional_seconds)
    local lock = locks[key]
    if not lock then return false, "Lock not found" end
    if lock.id ~= lockId then return false, "Lock ID mismatch" end

    lock.expires_at = lock.expires_at + additional_seconds
    return true
end
--[[
    Check if lock is held
    检查锁是否被持有
    @param key string Lock key
    @return boolean
]]
function _M.isLocked(key)
    local lock = locks[key]
    if not lock then return false end

    if lock.state == _M.State.LOCKED and os.time() < lock.expires_at then
        return true
    end

    -- Expired / 已过期
    lock.state = _M.State.EXPIRED
    return false
end
--[[
    Get lock info
    获取锁信息
    @param key string Lock key
    @return table|nil
]]
function _M.getInfo(key)
    local lock = locks[key]
    if not lock then return nil end

    -- Check expiration / 检查过期
    if lock.state == _M.State.LOCKED and os.time() >= lock.expires_at then
        lock.state = _M.State.EXPIRED
    end

    return lock
end
--[[
    Get all locks
    获取所有锁
    @return table
]]
function _M.getAll()
    local result = {}
    for key, lock in pairs(locks) do
        -- Update expired state / 更新过期状态
        if lock.state == _M.State.LOCKED and os.time() >= lock.expires_at then
            lock.state = _M.State.EXPIRED
        end
        result[key] = lock
    end
    return result
end
--[[
    Cleanup expired locks
    清理过期锁
    @return number cleaned count
]]
function _M.cleanup()
    local cleaned = 0
    local now = os.time()

    for key, lock in pairs(locks) do
        if lock.expires_at < now then
            locks[key] = nil
            cleaned = cleaned + 1
        end
    end

    return cleaned
end
--[[
    Force release a lock (admin only)
    强制释放锁（仅管理员）
    @param key string Lock key
    @return boolean
]]
function _M.forceRelease(key)
    if not locks[key] then return false, "Lock not found" end
    locks[key] = nil
    return true
end
return _M
