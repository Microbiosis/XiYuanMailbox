--[[
  xiyuan_desktop/event_bus.lua - Desktop 事件总线

  提供应用内的事件发布/订阅机制
]]

local EventBus = {}
EventBus.__index = EventBus

-- 创建事件总线
function EventBus.new()
    local self = setmetatable({}, EventBus)

    -- 事件订阅者
    self.subscribers = {}

    -- 事件队列
    self.queue = {}
    self.processing = false

    -- 配置
    self.async = true  -- 异步处理
    self.debug = false

    return self
end

-- 订阅事件
function EventBus:on(event, callback, options)
    options = options or {}

    if not self.subscribers[event] then
        self.subscribers[event] = {}
    end

    local id = #self.subscribers[event] + 1

    self.subscribers[event][id] = {
        callback = callback,
        priority = options.priority or 0,
        once = options.once or false,
        async = options.async or false,
        context = options.context,
        id = id,
    }

    -- 按优先级排序
    table.sort(self.subscribers[event], function(a, b)
        return a.priority > b.priority
    end)

    return id
end

-- 订阅一次
function EventBus:once(event, callback, options)
    options = options or {}
    options.once = true
    return self:on(event, callback, options)
end

-- 取消订阅
function EventBus:off(event, id)
    if self.subscribers[event] then
        self.subscribers[event][id] = nil
        return true
    end
    return false
end

-- 取消所有订阅
function EventBus:off_all(event)
    if event then
        self.subscribers[event] = nil
    else
        self.subscribers = {}
    end
end

-- 发布事件
function EventBus:emit(event, ...)
    if self.debug then
        print(string.format("[EventBus] emit: %s", event))
    end

    -- 收集参数
    local args = {...}

    -- 立即处理
    if not self.async or self.processing then
        return self:_process_event(event, args)
    end

    -- 加入队列异步处理
    table.insert(self.queue, { event = event, args = args })
    return true
end

-- 处理事件
function EventBus:_process_event(event, args)
    if not self.subscribers[event] then
        return false
    end

    local to_remove = {}

    for id, subscriber in ipairs(self.subscribers[event]) do
        local callback = subscriber.callback
        local context = subscriber.context or self

        -- 调用回调
        local ok, result
        if subscriber.async then
            -- 使用协程异步执行
            local co = coroutine.create(function()
                callback(context, unpack(args))
            end)
            ok, result = coroutine.resume(co)
            if not ok then
                self:_handle_error(event, result)
            end
        else
            -- 同步调用
            ok, result = pcall(callback, context, unpack(args))
            if not ok then
                self:_handle_error(event, result)
            end
        end

        -- 一次性订阅
        if subscriber.once then
            table.insert(to_remove, id)
        end
    end

    -- 移除一次性订阅
    for _, rem_id in ipairs(to_remove) do
        self.subscribers[event][rem_id] = nil
    end

    return true
end

-- 处理错误
function EventBus:_handle_error(event, err)
    if self.debug then
        print(string.format("[EventBus] Error in %s: %s", event, err))
    end

    -- 发布错误事件
    self:emit("error", { event = event, error = err })
end

-- 清空队列
function EventBus:process_queue()
    self.processing = true

    while #self.queue > 0 do
        local item = table.remove(self.queue, 1)
        self:_process_event(item.event, item.args)
    end

    self.processing = false
end

-- 获取订阅者数量
function EventBus:get_subscriber_count(event)
    if event then
        local count = 0
        if self.subscribers[event] then
            for _ in pairs(self.subscribers[event]) do
                count = count + 1
            end
        end
        return count
    end

    local total = 0
    for _, subscribers in pairs(self.subscribers) do
        for _ in pairs(subscribers) do
            total = total + 1
        end
    end
    return total
end

-- 获取所有事件
function EventBus:get_events()
    local events = {}
    for event in pairs(self.subscribers) do
        table.insert(events, event)
    end
    return events
end

-- 清空
function EventBus:clear()
    self.subscribers = {}
    self.queue = {}
end

-- 创建命名空间
function EventBus:namespace(prefix)
    local ns = {}
    local parent = self

    function ns:on(event, callback, options)
        return parent:on(prefix .. ":" .. event, callback, options)
    end

    function ns:once(event, callback, options)
        return parent:once(prefix .. ":" .. event, callback, options)
    end

    function ns:off(event, id)
        return parent:off(prefix .. ":" .. event, id)
    end

    function ns:emit(event, ...)
        return parent:emit(prefix .. ":" .. event, ...)
    end

    return ns
end

-- 调试模式
function EventBus:set_debug(enabled)
    self.debug = enabled
end

-- 导出
return EventBus
