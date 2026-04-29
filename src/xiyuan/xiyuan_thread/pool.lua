---
--- 汐源邮箱线程池
--- 基于协程的轻量级并发池
---

local xiyuan_thread_pool = {}
local xiyuan_thread_pool_mt = { __name = "xiyuan_thread_pool" }

-- ============================================
-- 线程池状态
-- ============================================

local STATUS = {
    RUNNING = "running",
    PAUSED = "paused",
    STOPPED = "stopped",
}

xiyuan_thread_pool.STATUS = STATUS

-- ============================================
-- 线程池创建
-- ============================================

function xiyuan_thread_pool.new(options)
    local self = setmetatable({}, xiyuan_thread_pool_mt)

    options = options or {}

    self.min_size = options.min_size or 1
    self.max_size = options.max_size or 10
    self.max_queue_size = options.max_queue_size or 0  -- 0 表示无限制
    self.idle_timeout = options.idle_timeout or 60  -- 秒
    self.name = options.name or "thread-pool"

    self.workers = {}
    self.idle_workers = {}
    self.busy_workers = {}
    self.task_queue = {}
    self.running_tasks = {}

    self.status = STATUS.RUNNING
    self.next_worker_id = 1

    self.stats = {
        submitted = 0,
        completed = 0,
        failed = 0,
        rejected = 0,
    }

    -- 调度器协程
    self.scheduler_co = nil
    self.scheduler_running = false

    -- 回调
    self.on_worker_start = options.on_worker_start
    self.on_worker_stop = options.on_worker_stop
    self.on_task_submit = options.on_task_submit
    self.on_task_complete = options.on_task_complete
    self.on_task_error = options.on_task_error

    -- 启动调度器
    self:start_scheduler()

    return self
end

-- ============================================
-- 工作线程管理
-- ============================================

--- 创建工作线程
function xiyuan_thread_pool:create_worker()
    if #self.workers >= self.max_size then
        return nil
    end

    local worker_id = self.next_worker_id
    self.next_worker_id = self.next_worker_id + 1

    local worker = require("xiyuan.xiyuan_thread.worker").new({
        id = worker_id,
        name = self.name .. "-worker-" .. worker_id,
        on_complete = function(result)
            self:on_worker_complete(worker_id, result)
        end,
        on_error = function(error)
            self:on_worker_error(worker_id, error)
        end,
    })

    self.workers[worker_id] = worker

    if self.on_worker_start then
        self:on_worker_start(worker)
    end

    return worker
end

--- 销毁工作线程
function xiyuan_thread_pool:destroy_worker(worker_id)
    local worker = self.workers[worker_id]
    if not worker then
        return false
    end

    worker:stop()

    self.workers[worker_id] = nil
    self.idle_workers[worker_id] = nil
    self.busy_workers[worker_id] = nil

    if self.on_worker_stop then
        self.on_worker_stop(worker)
    end

    return true
end

--- 获取空闲工作线程
function xiyuan_thread_pool:get_idle_worker()
    -- 如果有空闲的工作线程
    for worker_id, _ in pairs(self.idle_workers) do
        return self.workers[worker_id]
    end

    -- 如果可以创建新的工作线程
    if #self.workers < self.max_size then
        local worker = self:create_worker()
        if worker then
            self.idle_workers[worker.id] = true
            return worker
        end
    end

    return nil
end

--- 工作线程完成回调
function xiyuan_thread_pool:on_worker_complete(worker_id, result)
    self.busy_workers[worker_id] = nil
    self.idle_workers[worker_id] = true

    self.stats.completed = self.stats.completed + 1

    if self.on_task_complete then
        self.on_task_complete(result)
    end

    -- 触发任务完成事件
    local task_id = self.running_tasks[worker_id]
    if task_id then
        self.running_tasks[worker_id] = nil
    end

    -- 尝试处理队列中的下一个任务
    self:schedule_next()
end

--- 工作线程错误回调
function xiyuan_thread_pool:on_worker_error(worker_id, error)
    self.busy_workers[worker_id] = nil
    self.idle_workers[worker_id] = true

    self.stats.failed = self.stats.failed + 1

    if self.on_task_error then
        self.on_task_error(error)
    end

    -- 尝试处理队列中的下一个任务
    self:schedule_next()
end

-- ============================================
-- 任务调度
-- ============================================

--- 提交任务
function xiyuan_thread_pool:submit(task, ...)
    if self.status == STATUS.STOPPED then
        self.stats.rejected = self.stats.rejected + 1
        return nil, "Pool is stopped"
    end

    if self.max_queue_size > 0 and #self.task_queue >= self.max_queue_size then
        self.stats.rejected = self.stats.rejected + 1
        return nil, "Queue is full"
    end

    local task_id = self.stats.submitted + 1
    self.stats.submitted = self.stats.submitted + 1

    local task_entry = {
        id = task_id,
        task = task,
        args = {...},
        submitted_at = os.time(),
    }

    table.insert(self.task_queue, task_entry)

    if self.on_task_submit then
        self.on_task_submit(task_entry)
    end

    -- 尝试立即调度
    self:schedule_next()

    return task_id
end

--- 提交带回调的任务
function xiyuan_thread_pool:submit_with_callback(task, callbacks, ...)
    return self:submit(task, ...)
end

--- 调度下一个任务
function xiyuan_thread_pool:schedule_next()
    if self.status ~= STATUS.RUNNING then
        return false
    end

    if #self.task_queue == 0 then
        return false
    end

    -- 获取空闲工作线程
    local worker = self:get_idle_worker()
    if not worker then
        return false
    end

    -- 获取任务
    local task_entry = table.remove(self.task_queue, 1)
    if not task_entry then
        return false
    end

    -- 标记工作线程为忙碌
    self.idle_workers[worker.id] = nil
    self.busy_workers[worker.id] = true
    self.running_tasks[worker.id] = task_entry.id

    -- 启动工作线程
    worker:start(unpack(task_entry.args))

    return true
end

-- ============================================
-- 调度器
-- ============================================

--- 启动调度器
function xiyuan_thread_pool:start_scheduler()
    if self.scheduler_running then
        return
    end

    self.scheduler_running = true

    self.scheduler_co = coroutine.create(function()
        while self.status == STATUS.RUNNING do
            -- 处理队列
            while self:schedule_next() do
                -- 继续调度
            end

            -- 等待一段时间
            require("xiyuan.xiyuan_utils").time.sleep(0.01)

            -- 清理空闲超时的工作线程
            self:cleanup_idle_workers()
        end
    end)

    coroutine.resume(self.scheduler_co)
end

--- 停止调度器
function xiyuan_thread_pool:stop_scheduler()
    self.scheduler_running = false
    if self.scheduler_co then
        -- 协程无法强制停止，标记状态即可
        self.scheduler_co = nil
    end
end

--- 清理空闲超时的工作线程
function xiyuan_thread_pool:cleanup_idle_workers()
    if #self.workers <= self.min_size then
        return
    end

    local now = os.time()
    local to_remove = {}

    for worker_id, worker in pairs(self.workers) do
        if self.idle_workers[worker_id] then
            local idle_time = now - (worker.last_used_at or worker.created_at)
            if idle_time > self.idle_timeout then
                table.insert(to_remove, worker_id)
            end
        end
    end

    for _, worker_id in ipairs(to_remove) do
        self:destroy_worker(worker_id)
    end
end

-- ============================================
-- 池控制
-- ============================================

--- 启动线程池
function xiyuan_thread_pool:start()
    if self.status == STATUS.RUNNING then
        return true
    end

    self.status = STATUS.RUNNING
    self:start_scheduler()

    return true
end

--- 停止线程池
function xiyuan_thread_pool:stop()
    if self.status == STATUS.STOPPED then
        return true
    end

    self.status = STATUS.STOPPED
    self:stop_scheduler()

    -- 停止所有工作线程
    for worker_id, _ in pairs(self.workers) do
        self:destroy_worker(worker_id)
    end

    -- 清空队列
    self.task_queue = {}

    return true
end

--- 暂停线程池
function xiyuan_thread_pool:pause()
    if self.status == STATUS.PAUSED then
        return true
    end

    self.status = STATUS.PAUSED
    return true
end

--- 恢复线程池
function xiyuan_thread_pool:resume()
    if self.status ~= STATUS.PAUSED then
        return false
    end

    self.status = STATUS.RUNNING
    self:start_scheduler()

    return true
end

-- ============================================
-- 池属性
-- ============================================

--- 获取工作线程数
function xiyuan_thread_pool:get_worker_count()
    return #self.workers
end

--- 获取忙碌工作线程数
function xiyuan_thread_pool:get_busy_count()
    local count = 0
    for _ in pairs(self.busy_workers) do
        count = count + 1
    end
    return count
end

--- 获取空闲工作线程数
function xiyuan_thread_pool:get_idle_count()
    local count = 0
    for _ in pairs(self.idle_workers) do
        count = count + 1
    end
    return count
end

--- 获取队列大小
function xiyuan_thread_pool:get_queue_size()
    return #self.task_queue
end

--- 获取状态
function xiyuan_thread_pool:get_status()
    return self.status
end

--- 获取统计
function xiyuan_thread_pool:get_stats()
    return {
        status = self.status,
        workers = {
            total = #self.workers,
            busy = self:get_busy_count(),
            idle = self:get_idle_count(),
        },
        queue = {
            size = #self.task_queue,
            max_size = self.max_queue_size,
        },
        stats = self.stats,
    }
end

-- ============================================
-- 快捷方法
-- ============================================

--- 等待所有任务完成
function xiyuan_thread_pool:wait_all()
    while #self.task_queue > 0 or self:get_busy_count() > 0 do
        require("xiyuan.xiyuan_utils").time.sleep(0.1)
    end
    return true
end

--- 清空队列
function xiyuan_thread_pool:clear_queue()
    self.task_queue = {}
    return true
end

return xiyuan_thread_pool
