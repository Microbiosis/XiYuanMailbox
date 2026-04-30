---
--- 汐源邮箱线程管理入口
--- 整合 pool, worker, queue 模块
---

local xiyuan_thread = {}

-- 加载子模块
local pool = require("xiyuan.xiyuan_thread.pool")
local worker = require("xiyuan.xiyuan_thread.worker")
local queue = require("xiyuan.xiyuan_thread.queue")

-- 导出子模块
xiyuan_thread.pool = pool
xiyuan_thread.worker = worker
xiyuan_thread.queue = queue

-- 导出常量
xiyuan_thread.STATUS = pool.STATUS
xiyuan_thread.WORKER_STATUS = worker.STATUS
xiyuan_thread.QUEUE_TYPES = queue.QUEUE_TYPES

-- ============================================
-- 全局线程池
-- ============================================

local global_pool = nil

--- 获取全局线程池
function xiyuan_thread.get_global_pool()
    if not global_pool then
        global_pool = pool.new({
            min_size = 1,
            max_size = 5,
            max_queue_size = 100,
            name = "xiyuan-global",
        })
    end
    return global_pool
end

--- 设置全局线程池
function xiyuan_thread.set_global_pool(new_pool)
    global_pool = new_pool
end

-- ============================================
-- 线程池快捷方法
-- ============================================

--- 创建线程池
function xiyuan_thread.create_pool(options)
    return pool.new(options)
end

--- 提交任务到全局线程池
function xiyuan_thread.submit(task, ...)
    return xiyuan_thread.get_global_pool():submit(task, ...)
end

--- 等待所有任务完成
function xiyuan_thread.wait_all()
    return xiyuan_thread.get_global_pool():wait_all()
end

-- ============================================
-- 工作线程快捷方法
-- ============================================

--- 创建工作线程
function xiyuan_thread.create_worker(options)
    return worker.new(options)
end

--- 创建并启动工作线程
function xiyuan_thread.start_worker(task, ...)
    local w = worker.new({ task = task })
    w:start(...)
    return w
end

-- ============================================
-- 队列快捷方法
-- ============================================

--- 创建队列
function xiyuan_thread.create_queue(options)
    return queue.new(options)
end

--- 创建 FIFO 队列
function xiyuan_thread.create_fifo_queue(max_size)
    return queue.new({
        type = queue.QUEUE_TYPES.FIFO,
        max_size = max_size or 0,
    })
end

--- 创建 LIFO 队列
function xiyuan_thread.create_lifo_queue(max_size)
    return queue.new({
        type = queue.QUEUE_TYPES.LIFO,
        max_size = max_size or 0,
    })
end

--- 创建优先级队列
function xiyuan_thread.create_priority_queue(max_size)
    return queue.new({
        type = queue.QUEUE_TYPES.PRIORITY,
        max_size = max_size or 0,
    })
end

-- ============================================
-- 协程工具
-- ============================================

--- 当前是否在协程中
function xiyuan_thread.is_coroutine()
    return coroutine.running() ~= nil
end

--- 创建异步任务
function xiyuan_thread.async(task, callback)
    local co = coroutine.create(function(...)
        local ok, result = pcall(task, ...)
        if callback then
            if ok then
                callback(nil, result)
            else
                callback(result, nil)
            end
        end
    end)
    coroutine.resume(co, unpack({...}))
    return co
end

--- 等待指定时间
function xiyuan_thread.sleep(seconds)
    require("xiyuan.xiyuan_utils").time.sleep(seconds)
end

--- 并行执行多个任务
function xiyuan_thread.parallel(tasks, callback)
    local results = {}
    local completed = 0
    local total = #tasks

    local function check_complete()
        completed = completed + 1
        if callback and completed == total then
            callback(results)
        end
    end

    for i, task in ipairs(tasks) do
        xiyuan_thread.async(function()
            local ok, result = pcall(task.fn, unpack(task.args or {}))
            if ok then
                results[i] = { ok = true, result = result }
            else
                results[i] = { ok = false, error = result }
            end
            check_complete()
        end)
    end

    return results
end

--- 顺序执行多个任务
function xiyuan_thread.sequence(tasks, callback)
    local results = {}
    local index = 1

    local function next_task()
        if index > #tasks then
            if callback then
                callback(results)
            end
            return
        end

        local task = tasks[index]
        xiyuan_thread.async(function()
            local ok, result = pcall(task.fn, unpack(task.args or {}))
            if ok then
                results[index] = { ok = true, result = result }
            else
                results[index] = { ok = false, error = result }
            end
            index = index + 1
            next_task()
        end)
    end

    next_task()
    return results
end

-- ============================================
-- 初始化全局线程池
-- ============================================

-- 延迟初始化，不在模块加载时创建
setmetatable(xiyuan_thread, {
    __index = function(t, k)
        if k == "global" then
            return xiyuan_thread.get_global_pool()
        end
    end
})

return xiyuan_thread
