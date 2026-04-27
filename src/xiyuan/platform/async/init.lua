--[[
    异步执行层统一入口
    整合协程池和LuaLanes线程池

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local runtime = require("xiyuan.platform.runtime")
local task = require("xiyuan.platform._M.task")
local _M = {}
-- 后端实例
local backends = {
    coroutine = nil,
    lanes = nil,
}
--[[
    初始化异步模块
]]
function _M.init()
    -- 检测可用的异步后端
    runtime.detect()

    -- 加载协程后端
    if runtime.has("coroutine") then
        backends.coroutine = require("xiyuan.platform._M.coroutine.pool")
    end

    -- 加载Lanes后端
    if runtime.has("lanes") then
        backends.lanes = require("xiyuan.platform._M.lanes.pool")
    end

    return _M
end
--[[
    创建任务池
    @param backend string 后端类型 "coroutine" | "lanes"
    @param size number 池大小
    @return table|nil 池对象
]]
function _M.pool(backend, size)
    backend = backend or "auto"

    if backend == "auto" then
        -- 自动选择后端
        backend = runtime.async_backend() or "coroutine"
    end

    if backend == "coroutine" then
        if not backends.coroutine then
            backends.coroutine = require("xiyuan.platform._M.coroutine.pool")
        end
        return backends.coroutine.new(size)
    elseif backend == "lanes" then
        if not backends.lanes then
            backends.lanes = require("xiyuan.platform._M.lanes.pool")
        end
        return backends.lanes.new(size)
    else
        error("不支持的后端类型: " .. tostring(backend))
    end
end
--[[
    提交任务
    @param task_obj table 任务对象
    @param callback function 回调函数
    @param backend string 可选后端
]]
function _M.submit(task_obj, callback, backend)
    backend = backend or "auto"

    if backend == "auto" then
        -- 根据任务类型自动选择
        if task_obj.cpu_intensive then
            backend = "lanes"
        else
            backend = "coroutine"
        end
    end

    local pool = _M.pool(backend)
    pool:submit(task_obj, callback)
end
--[[
    创建任务
    @param fn function 任务函数
    @param opts table 可选参数
    @return table 任务对象
]]
function _M.task(fn, opts)
    return task.new(fn, opts)
end
--[[
    创建IO密集型任务
    @param fn function 任务函数
    @return table 任务对象
]]
function _M.io_task(fn)
    return task.new(fn, { type = "io", cpu_intensive = false })
end
--[[
    创建CPU密集型任务
    @param fn function 任务函数
    @return table 任务对象
]]
function _M.cpu_task(fn)
    return task.new(fn, { type = "cpu", cpu_intensive = true })
end
--[[
    并行执行多个任务
    @param tasks table 任务列表
    @param callback function 所有任务完成后的回调
    @param backend string 后端类型
]]
function _M.parallel(tasks, callback, backend)
    local pool = _M.pool(backend, #tasks)
    local results = {}
    local completed = 0
    local total = #tasks

    for i, task_obj in ipairs(tasks) do
        pool:submit(task_obj, function(err, result)
            results[i] = { err = err, result = result }
            completed = completed + 1

            if completed >= total and callback then
                callback(results)
            end
        end)
    end
end
--[[
    串行执行多个任务
    @param tasks table 任务列表
    @param callback function 每个任务完成后的回调
    @param done function 所有任务完成后的回调
]]
function _M.series(tasks, callback, done)
    local index = 1
    local results = {}

    local function run_next()
        if index > #tasks then
            if done then
                done(results)
            end
            return
        end

        local task_obj = tasks[index]
        _M.submit(task_obj, function(err, result)
            results[index] = { err = err, result = result }

            if callback then
                callback(err, result, index)
            end

            index = index + 1
            run_next()
        end)
    end

    run_next()
end
--[[
    等待任务完成
    @param task_obj table 任务对象
    @param timeout number 超时时间（秒）
    @return any, err 结果或错误
]]
function _M.wait(task_obj, timeout)
    -- Create coroutine to wait for task
    -- 创建协程等待任务
    local co = coroutine.create(function()
        _M.submit(task_obj, function(err, result)
            _M._last_result = { err = err, result = result }
        end)
    end)

    -- Resume the coroutine
    coroutine.resume(co)

    local start_time = os.time()

    while true do
        if _M._last_result then
            local result = _M._last_result
            _M._last_result = nil
            return result.result, result.err
        end

        if timeout and os.time() - start_time >= timeout then
            return nil, "任务执行超时"
        end

        -- 让出执行权
        coroutine.yield()
    end
end
--[[
    创建定时任务
    @param fn function 要执行的函数
    @param delay number 延迟时间（秒）
    @return table 定时器对象
]]
function _M.timer(fn, delay)
    local timer_obj = {
        running = false,
        delay = delay,
        fn = fn,
    }

    function timer_obj:start()
        self.running = true

        local co = coroutine.create(function()
            while self.running do
                local start = os.clock()
                while os.clock() - start < self.delay do
                    coroutine.yield()
                end

                if self.running then
                    pcall(self.fn)
                end
            end
        end)

        self.co = co
        return self
    end

    function timer_obj:stop()
        self.running = false
        self.co = nil
    end

    function timer_obj:reset(new_delay)
        self:stop()
        if new_delay then
            self.delay = new_delay
        end
    end

    return timer_obj
end
--[[
    创建间隔任务
    @param fn function 要执行的函数
    @param interval number 间隔时间（秒）
    @return table 定时器对象
]]
function _M.interval(fn, interval)
    return _M.timer(fn, interval)
end
--[[
    创建延迟任务
    @param fn function 要执行的函数
    @param delay number 延迟时间（秒）
    @param callback function 完成回调
    @return table 定时器对象
]]
function _M.delay(fn, delay, callback)
    local timer
    timer = _M.timer(function()
        local ok, err = pcall(fn)
        if callback then
            callback(ok, err)
        end
        timer:stop()
    end, delay)

    return timer:start()
end
--[[
    获取调度器
    @return table 调度器对象
]]
function _M.scheduler()
    return require("xiyuan.platform._M.coroutine.scheduler")
end
--[[
    获取通道
    @return table 通道对象
]]
function _M.channel()
    return require("xiyuan.platform._M.coroutine.channel")
end
--[[
    获取Linda（进程间通信）
    @return table Linda对象
]]
function _M.linda()
    if backends.lanes then
        return require("xiyuan.platform._M.lanes.linda")
    end
    return require("xiyuan.platform._M.coroutine.channel")
end
--[[
    检查后端是否可用
    @param backend string 后端类型
    @return boolean
]]
function _M.is_available(backend)
    if backend == "coroutine" then
        return backends.coroutine ~= nil
    elseif backend == "lanes" then
        return backends.lanes ~= nil
    elseif backend == "auto" then
        return backends.coroutine ~= nil or backends.lanes ~= nil
    end
    return false
end
--[[
    获取默认后端
    @return string 后端名称
]]
function _M.default_backend()
    return runtime.async_backend() or "coroutine"
end
return _M
