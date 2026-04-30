---
--- 汐源邮箱工作线程
--- 协程实现的轻量级工作单元
---

local xiyuan_thread_worker = {}
local xiyuan_thread_worker_mt = { __name = "xiyuan_thread_worker" }

-- ============================================
-- 工作线程状态
-- ============================================

local STATUS = {
    IDLE = "idle",
    RUNNING = "running",
    WAITING = "waiting",
    STOPPED = "stopped",
}

xiyuan_thread_worker.STATUS = STATUS

-- ============================================
-- 工作线程创建
-- ============================================

function xiyuan_thread_worker.new(options)
    local self = setmetatable({}, xiyuan_thread_worker_mt)

    options = options or {}

    self.id = options.id or tostring({}):sub(8)
    self.name = options.name or ("worker-" .. self.id)
    self.task = options.task
    self.args = options.args or {}
    self.callback = options.callback
    self.on_start = options.on_start
    self.on_complete = options.on_complete
    self.on_error = options.on_error

    self.coroutine = nil
    self.status = STATUS.IDLE
    self.result = nil
    self.error = nil
    self.start_time = nil
    self.end_time = nil
    self.elapsed = nil
    self.created_at = os.time()

    return self
end

-- ============================================
-- 工作线程方法
-- ============================================

--- 启动工作线程
function xiyuan_thread_worker:start(...)
    if self.status == STATUS.RUNNING then
        return false, "Already running"
    end

    self.args = {...}
    self.status = STATUS.RUNNING
    self.start_time = os.time()
    self.result = nil
    self.error = nil

    -- 创建协程
    self.coroutine = coroutine.create(function(...)
        local result

        -- 调用任务函数
        if self.task then
            local ok, r = pcall(self.task, unpack(self.args))
            if not ok then
                self.error = r
                self.status = STATUS.STOPPED
                self:end_time()
                if self.on_error then
                    self:on_error(self.error)
                end
                return
            end
            result = r
        end

        self.result = result
        self.status = STATUS.STOPPED
        self:end_time()

        if self.on_complete then
            self:on_complete(self.result)
        end

        return result
    end)

    -- 执行 on_start 回调
    if self.on_start then
        self:on_start(self)
    end

    -- 恢复协程
    local ok, err = coroutine.resume(self.coroutine, unpack(self.args))
    if not ok then
        self.error = err
        self.status = STATUS.STOPPED
        self:end_time()
        if self.on_error then
            self:on_error(self.error)
        end
        return false, err
    end

    -- 如果协程已经完成
    if coroutine.status(self.coroutine) == "dead" then
        self.status = STATUS.STOPPED
        self:end_time()
    end

    return true
end

--- 恢复工作线程（当协程挂起时）
function xiyuan_thread_worker:resume(...)
    if self.status ~= STATUS.RUNNING and self.status ~= STATUS.WAITING then
        return false, "Not running"
    end

    if not self.coroutine or coroutine.status(self.coroutine) == "dead" then
        self.status = STATUS.STOPPED
        return false, "Coroutine dead"
    end

    local args = {...}
    local ok, err = coroutine.resume(self.coroutine, unpack(args))

    if not ok then
        self.error = err
        self.status = STATUS.STOPPED
        self:end_time()
        if self.on_error then
            self:on_error(self.error)
        end
        return false, err
    end

    -- 检查状态
    if coroutine.status(self.coroutine) == "dead" then
        self.status = STATUS.STOPPED
        self:end_time()
    end

    return true
end

--- 挂起工作线程
function xiyuan_thread_worker:yield(...)
    if self.status ~= STATUS.RUNNING then
        return false, "Not running"
    end

    self.status = STATUS.WAITING
    return coroutine.yield(...)
end

--- 停止工作线程
function xiyuan_thread_worker:stop()
    if self.status == STATUS.STOPPED then
        return true
    end

    self.status = STATUS.STOPPED
    self:end_time()

    -- 协程无法强制停止，这里标记状态
    return true
end

--- 记录结束时间
function xiyuan_thread_worker:end_time()
    self.end_time = os.time()
    if self.start_time then
        self.elapsed = self.end_time - self.start_time
    end
end

-- ============================================
-- 工作线程属性
-- ============================================

--- 是否正在运行
function xiyuan_thread_worker:is_running()
    return self.status == STATUS.RUNNING
end

--- 是否空闲
function xiyuan_thread_worker:is_idle()
    return self.status == STATUS.IDLE
end

--- 是否已停止
function xiyuan_thread_worker:is_stopped()
    return self.status == STATUS.STOPPED
end

--- 是否在等待
function xiyuan_thread_worker:is_waiting()
    return self.status == STATUS.WAITING
end

--- 获取状态
function xiyuan_thread_worker:get_status()
    return self.status
end

--- 获取结果
function xiyuan_thread_worker:get_result()
    return self.result, self.error
end

--- 获取耗时
function xiyuan_thread_worker:get_elapsed()
    return self.elapsed
end

--- 获取信息
function xiyuan_thread_worker:get_info()
    return {
        id = self.id,
        name = self.name,
        status = self.status,
        result = self.result,
        error = self.error,
        start_time = self.start_time,
        end_time = self.end_time,
        elapsed = self.elapsed,
        created_at = self.created_at,
    }
end

-- ============================================
-- 工厂函数
-- ============================================

--- 创建简单的工作线程
function xiyuan_thread_worker.create_simple(task, args, callbacks)
    return xiyuan_thread_worker.new({
        task = task,
        args = args,
        on_start = callbacks and callbacks.on_start,
        on_complete = callbacks and callbacks.on_complete,
        on_error = callbacks and callbacks.on_error,
    })
end

--- 创建延迟执行的工作线程
function xiyuan_thread_worker.create_delayed(task, delay, args, callbacks)
    local worker = xiyuan_thread_worker.new({
        task = function(...)
            require("xiyuan.xiyuan_utils").time.sleep(delay)
            return task(...)
        end,
        args = args,
        on_start = callbacks and callbacks.on_start,
        on_complete = callbacks and callbacks.on_complete,
        on_error = callbacks and callbacks.on_error,
    })
    return worker
end

--- 创建定期执行的工作线程
function xiyuan_thread_worker.create_periodic(task, interval, callbacks)
    local worker = xiyuan_thread_worker.new({
        task = function()
            while true do
                task()
                require("xiyuan.xiyuan_utils").time.sleep(interval)
            end
        end,
    })
    return worker
end

return xiyuan_thread_worker
