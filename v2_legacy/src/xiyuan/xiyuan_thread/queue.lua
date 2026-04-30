---
--- 汐源邮箱任务队列
--- 线程安全的 FIFO/LIFO 队列实现
---

local xiyuan_thread_queue = {}
local xiyuan_thread_queue_mt = { __name = "xiyuan_thread_queue" }

-- ============================================
-- 队列类型
-- ============================================

local QUEUE_TYPES = {
    FIFO = "fifo",  -- 先进先出
    LIFO = "lifo",  -- 后进先出
    PRIORITY = "priority",  -- 优先级队列
}

xiyuan_thread_queue.QUEUE_TYPES = QUEUE_TYPES

-- ============================================
-- 队列状态
-- ============================================

local STATUS = {
    RUNNING = "running",
    PAUSED = "paused",
    STOPPED = "stopped",
}

-- ============================================
-- 队列创建
-- ============================================

function xiyuan_thread_queue.new(options)
    local self = setmetatable({}, xiyuan_thread_queue_mt)

    options = options or {}

    self.type = options.type or QUEUE_TYPES.FIFO
    self.max_size = options.max_size or 0  -- 0 表示无限制
    self.items = {}
    self.waiting = {}  -- 等待获取的协程
    self.status = STATUS.RUNNING
    self.stats = {
        enqueued = 0,
        dequeued = 0,
        rejected = 0,
    }

    return self
end

-- ============================================
-- 队列方法
-- ============================================

--- 入队
function xiyuan_thread_queue:enqueue(item, priority)
    if self.status == STATUS.STOPPED then
        return false, "Queue is stopped"
    end

    if self.max_size > 0 and #self.items >= self.max_size then
        self.stats.rejected = self.stats.rejected + 1
        return false, "Queue is full"
    end

    if self.type == QUEUE_TYPES.PRIORITY then
        priority = priority or 0
        local inserted = false
        for i, entry in ipairs(self.items) do
            if priority > entry.priority then
                table.insert(self.items, i, { value = item, priority = priority })
                inserted = true
                break
            end
        end
        if not inserted then
            table.insert(self.items, { value = item, priority = priority })
        end
    else
        table.insert(self.items, item)
    end

    self.stats.enqueued = self.stats.enqueued + 1

    -- 唤醒等待的协程
    self:wake_one()

    return true
end

--- 出队
function xiyuan_thread_queue:dequeue()
    if #self.items == 0 then
        return nil, "Queue is empty"
    end

    local item
    if self.type == QUEUE_TYPES.LIFO then
        item = table.remove(self.items)
    else  -- FIFO 和 PRIORITY
        if self.type == QUEUE_TYPES.PRIORITY then
            item = table.remove(self.items, 1).value
        else
            item = table.remove(self.items, 1)
        end
    end

    self.stats.dequeued = self.stats.dequeued + 1
    return item
end

--- 查看队首（不移除）
function xiyuan_thread_queue:peek()
    if #self.items == 0 then
        return nil, "Queue is empty"
    end

    if self.type == QUEUE_TYPES.PRIORITY then
        return self.items[1].value, self.items[1].priority
    else
        return self.items[1]
    end
end

--- 阻塞获取
function xiyuan_thread_queue:get(timeout)
    -- 如果有数据，立即返回
    local item = self:dequeue()
    if item then
        return true, item
    end

    -- 如果队列已停止
    if self.status == STATUS.STOPPED then
        return false, nil, "Queue is stopped"
    end

    -- 如果有超时
    if timeout and timeout > 0 then
        local deadline = os.time() + timeout
        while os.time() < deadline do
            if #self.items > 0 then
                return true, self:dequeue()
            end
            -- 等待一段时间
            require("xiyuan.xiyuan_utils").time.sleep(0.01)
        end
        return false, nil, "Timeout"
    end

    -- 无限等待（使用协程实现）
    return self:wait_for_item()
end

--- 等待数据
function xiyuan_thread_queue:wait_for_item()
    local co = coroutine.running()

    if co then
        table.insert(self.waiting, {
            coroutine = co,
            timeout = nil,
        })

        -- 挂起协程
        local _, item = coroutine.yield()

        -- 唤醒后重新入队（如果队列不为空）
        return true, item
    else
        -- 非协程环境，轮询
        while #self.items == 0 and self.status == STATUS.RUNNING do
            require("xiyuan.xiyuan_utils").time.sleep(0.01)
        end

        if #self.items > 0 then
            return true, self:dequeue()
        else
            return false, nil, "Queue stopped"
        end
    end
end

--- 唤醒一个等待者
function xiyuan_thread_queue:wake_one()
    if #self.waiting > 0 then
        local waiter = table.remove(self.waiting, 1)
        local item = self:dequeue()
        if item then
            -- 恢复协程
            if coroutine.status(waiter.coroutine) == "suspended" then
                -- 注意：这里需要调度器支持
                -- 简化实现，延迟到调度器
                return true
            end
        end
    end
    return false
end

--- 唤醒所有等待者
function xiyuan_thread_queue:wake_all()
    while #self.waiting > 0 do
        self:wake_one()
    end
end

--- 清空队列
function xiyuan_thread_queue:clear()
    self.items = {}
    self.stats.rejected = 0
end

--- 停止队列
function xiyuan_thread_queue:stop()
    self.status = STATUS.STOPPED
    self:wake_all()
end

--- 暂停队列
function xiyuan_thread_queue:pause()
    self.status = STATUS.PAUSED
end

--- 恢复队列
function xiyuan_thread_queue:resume()
    self.status = STATUS.RUNNING
end

-- ============================================
-- 队列属性
-- ============================================

--- 获取队列大小
function xiyuan_thread_queue:size()
    return #self.items
end

--- 检查队列是否为空
function xiyuan_thread_queue:is_empty()
    return #self.items == 0
end

--- 检查队列是否已满
function xiyuan_thread_queue:is_full()
    if self.max_size == 0 then
        return false
    end
    return #self.items >= self.max_size
end

--- 获取队列状态
function xiyuan_thread_queue:get_status()
    return self.status
end

--- 获取统计信息
function xiyuan_thread_queue:get_stats()
    return {
        size = #self.items,
        max_size = self.max_size,
        waiting = #self.waiting,
        status = self.status,
        stats = self.stats,
    }
end

-- ============================================
-- 批量操作
-- ============================================

--- 批量入队
function xiyuan_thread_queue:enqueue_all(items)
    local results = {}
    for _, item in ipairs(items) do
        local ok, err = self:enqueue(item)
        if not ok then
            table.insert(results, { item = item, ok = false, error = err })
        else
            table.insert(results, { item = item, ok = true })
        end
    end
    return results
end

--- 批量出队
function xiyuan_thread_queue:dequeue_all(count)
    count = count or #self.items
    local items = {}
    for i = 1, math.min(count, #self.items) do
        local item, err = self:dequeue()
        if item then
            table.insert(items, item)
        else
            break
        end
    end
    return items
end

-- ============================================
-- 工具方法
-- ============================================

--- 转换为列表
function xiyuan_thread_queue:to_list()
    local list = {}
    for _, item in ipairs(self.items) do
        if self.type == QUEUE_TYPES.PRIORITY then
            table.insert(list, item.value)
        else
            table.insert(list, item)
        end
    end
    return list
end

--- 从列表创建队列
function xiyuan_thread_queue.from_list(list, options)
    local queue = xiyuan_thread_queue.new(options)
    queue:enqueue_all(list)
    return queue
end

return xiyuan_thread_queue
