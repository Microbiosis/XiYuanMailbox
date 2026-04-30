--[[
  xiyuan_event/listener.lua - 事件监听器管理

  提供事件监听器的生命周期管理，防止内存泄漏
]]

local _M = {
    _VERSION = "2.0.0",
}

--------------------------------------------------------------------------------
-- 监听器存储
--------------------------------------------------------------------------------

local ListenerStore = {}
ListenerStore.__index = ListenerStore

function ListenerStore.new()
    local self = setmetatable({}, ListenerStore)
    self._listeners = {}      -- id -> listener info
    self._next_id = 1
    self._weak_refs = {}      -- 弱引用追踪
    return self
end

-- 注册监听器
function ListenerStore:register(emitter, event, callback, options)
    options = options or {}

    local id = self._next_id
    self._next_id = self._next_id + 1

    self._listeners[id] = {
        emitter = emitter,
        event = event,
        callback = callback,
        options = options,
        created_at = os.time(),
        last_used = os.time(),
        auto_cleanup = options.auto_cleanup,
        max_age = options.max_age,
        max_uses = options.max_uses,
        use_count = 0,
    }

    return id
end

-- 获取监听器
function ListenerStore:get(id)
    local info = self._listeners[id]
    if info then
        info.last_used = os.time()
        info.use_count = info.use_count + 1
    end
    return info
end

-- 移除监听器
function ListenerStore:unregister(id)
    if self._listeners[id] then
        self._listeners[id] = nil
        return true
    end
    return false
end

-- 清理过期监听器
function ListenerStore:cleanup(max_age)
    max_age = max_age or 3600  -- 默认 1 小时

    local now = os.time()
    local removed = 0

    for id, info in pairs(self._listeners) do
        -- 检查年龄
        if info.max_age and (now - info.created_at) > info.max_age then
            self:_remove_listener(info)
            self._listeners[id] = nil
            removed = removed + 1
        -- 检查使用次数
        elseif info.max_uses and info.use_count >= info.max_uses then
            self:_remove_listener(info)
            self._listeners[id] = nil
            removed = removed + 1
        end
    end

    return removed
end

-- 移除监听器回调
function ListenerStore:_remove_listener(info)
    if info.emitter and info.event then
        -- 如果 emitter 还存在，尝试移除监听
        pcall(function()
            if info.emitter.off then
                info.emitter:off(info.event, info.id)
            end
        end)
    end
end

-- 清理所有监听器
function ListenerStore:clear()
    for id, info in pairs(self._listeners) do
        self:_remove_listener(info)
    end
    self._listeners = {}
end

-- 获取统计
function ListenerStore:stats()
    local stats = {
        total = 0,
        by_event = {},
        oldest = nil,
        newest = nil,
    }

    local now = os.time()
    local oldest_time = now

    for id, info in pairs(self._listeners) do
        stats.total = stats.total + 1

        -- 按事件统计
        local event_name = info.event or "unknown"
        stats.by_event[event_name] = (stats.by_event[event_name] or 0) + 1

        -- 最老的
        if info.created_at < oldest_time then
            oldest_time = info.created_at
            stats.oldest = {
                id = id,
                age = now - info.created_at,
                event = info.event,
            }
        end
    end

    -- 最新的
    local newest_time = 0
    for id, info in pairs(self._listeners) do
        if info.created_at > newest_time then
            newest_time = info.created_at
            stats.newest = {
                id = id,
                age = now - info.created_at,
                event = info.event,
            }
        end
    end

    return stats
end

--------------------------------------------------------------------------------
-- 监听器上下文
--------------------------------------------------------------------------------

local ListenerContext = {}
ListenerContext.__index = ListenerContext

-- 创建监听上下文
function ListenerContext.new(emitter)
    local self = setmetatable({}, ListenerContext)
    self.emitter = emitter
    self.store = ListenerStore.new()
    self._active_listeners = {}  -- 本地上下文管理的监听器
    return self
end

-- 注册并管理监听器
function ListenerContext:listen(event, callback, options)
    options = options or {}
    options.auto_cleanup = true

    local id = self.emitter:on(event, callback, options)
    local store_id = self.store:register(self.emitter, event, callback, options)

    self._active_listeners[store_id] = {
        emitter_id = id,
        event = event,
    }

    return store_id
end

-- 注册一次性监听
function ListenerContext:once(event, callback, options)
    return self:listen(event, callback, options)
end

-- 移除监听器
function ListenerContext:unlisten(id)
    local info = self._active_listeners[id]
    if info then
        self.emitter:off(info.event, info.emitter_id)
        self.store:unregister(id)
        self._active_listeners[id] = nil
        return true
    end
    return false
end

-- 清理所有监听器
function ListenerContext:cleanup()
    for id in pairs(self._active_listeners) do
        self:unlisten(id)
    end
    self.store:clear()
end

-- 获取监听器统计
function ListenerContext:stats()
    return self.store:stats()
end

--------------------------------------------------------------------------------
-- 全局实例
--------------------------------------------------------------------------------

_M.Store = ListenerStore
_M.Context = ListenerContext

local _global_store = ListenerStore.new()

-- 全局注册
function _M.register(emitter, event, callback, options)
    return _global_store:register(emitter, event, callback, options)
end

-- 全局清理
function _M.cleanup(max_age)
    return _global_store:cleanup(max_age)
end

-- 全局统计
function _M.stats()
    return _global_store:stats()
end

-- 全局清理所有
function _M.clear()
    _global_store:clear()
end

-- 创建上下文
function _M.create_context(emitter)
    return ListenerContext.new(emitter)
end

return _M
