---
--- 汐源邮箱事件监听器
--- 管理事件监听器生命周期
---

local xiyuan_event_listener = {}
local xiyuan_event_listener_mt = { __name = "xiyuan_event_listener" }

-- ============================================
-- 监听器状态
-- ============================================

local STATUS = {
    ACTIVE = "active",
    PAUSED = "paused",
    STOPPED = "stopped",
}

xiyuan_event_listener.STATUS = STATUS

-- ============================================
-- 监听器创建
-- ============================================

local listeners = {}
local listener_id_counter = 0

--- 创建新的监听器
function xiyuan_event_listener.new(callback, options)
    listener_id_counter = listener_id_counter + 1

    local self = setmetatable({
        id = listener_id_counter,
        callback = callback,
        event = nil,
        namespace = nil,
        status = STATUS.ACTIVE,
        priority = options and options.priority or 0,
        once = options and options.once or false,
        async = options and options.async or false,
        context = options and options.context or nil,
        filter = options and options.filter or nil,
        called_count = 0,
        last_called_at = nil,
        created_at = os.time(),
    }, xiyuan_event_listener_mt)

    return self
end

-- ============================================
-- 监听器方法
-- ============================================

--- 执行监听器
function xiyuan_event_listener:execute(event_name, data)
    if self.status ~= STATUS.ACTIVE then
        return nil
    end

    -- 检查过滤器
    if self.filter then
        local ok, should_continue = pcall(self.filter, event_name, data)
        if ok and should_continue == false then
            return nil
        end
    end

    -- 调用回调
    local ok, result = pcall(self.callback, event_name, data, self.context)

    self.called_count = self.called_count + 1
    self.last_called_at = os.time()

    if not ok then
        return false, result  -- 返回错误
    end

    return true, result
end

--- 暂停监听器
function xiyuan_event_listener:pause()
    self.status = STATUS.PAUSED
    return self
end

--- 恢复监听器
function xiyuan_event_listener:resume()
    self.status = STATUS.ACTIVE
    return self
end

--- 停止监听器
function xiyuan_event_listener:stop()
    self.status = STATUS.STOPPED
    return self
end

--- 检查是否应该被移除
function xiyuan_event_listener:should_remove()
    if self.status == STATUS.STOPPED then
        return true
    end
    if self.once and self.called_count > 0 then
        return true
    end
    return false
end

-- ============================================
-- 监听器管理
-- ============================================

local listener_registry = {}
local registry_id_counter = 0

--- 注册监听器
function xiyuan_event_listener.register(callback, options)
    local listener = xiyuan_event_listener.new(callback, options)
    registry_id_counter = registry_id_counter + 1
    listener_registry[registry_id_counter] = listener
    return listener
end

--- 根据 ID 获取监听器
function xiyuan_event_listener.get(id)
    return listener_registry[id]
end

--- 根据 ID 移除监听器
function xiyuan_event_listener.remove(id)
    local listener = listener_registry[id]
    if listener then
        listener:stop()
        listener_registry[id] = nil
        return true
    end
    return false
end

--- 移除所有监听器
function xiyuan_event_listener.remove_all()
    for id, listener in pairs(listener_registry) do
        listener:stop()
        listener_registry[id] = nil
    end
end

--- 获取所有活跃监听器
function xiyuan_event_listener.get_active()
    local active = {}
    for id, listener in pairs(listener_registry) do
        if listener.status == STATUS.ACTIVE then
            table.insert(active, listener)
        end
    end
    return active
end

--- 获取统计信息
function xiyuan_event_listener.get_stats()
    local stats = {
        total = 0,
        active = 0,
        paused = 0,
        stopped = 0,
    }

    for _, listener in pairs(listener_registry) do
        stats.total = stats.total + 1
        if listener.status == STATUS.ACTIVE then
            stats.active = stats.active + 1
        elseif listener.status == STATUS.PAUSED then
            stats.paused = stats.paused + 1
        else
            stats.stopped = stats.stopped + 1
        end
    end

    return stats
end

-- ============================================
-- 监听器工厂
-- ============================================

--- 创建一次性监听器
function xiyuan_event_listener.once(callback, options)
    options = options or {}
    options.once = true
    return xiyuan_event_listener.register(callback, options)
end

--- 创建异步监听器
function xiyuan_event_listener.async(callback, options)
    options = options or {}
    options.async = true
    return xiyuan_event_listener.register(callback, options)
end

--- 创建带上下文的监听器
function xiyuan_event_listener.bound(callback, context, options)
    options = options or {}
    options.context = context
    return xiyuan_event_listener.register(callback, options)
end

--- 创建带优先级的监听器
function xiyuan_event_listener.prioritized(callback, priority, options)
    options = options or {}
    options.priority = priority
    return xiyuan_event_listener.register(callback, options)
end

return xiyuan_event_listener
