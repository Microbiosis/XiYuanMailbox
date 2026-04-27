--[[
    LuaLanes 线程池
    用于CPU密集型并行任务

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local lanes_available, lanes = pcall(require, "lanes")
if not lanes_available then
    error("LuaLanes 未安装，请运行: luarocks install lanes")
end
local _M = {}
_M.__index = _M
-- 线程函数定义
local thread_func = [[
    local function thread_main(...)
        local args = {...}
        local fn = args[1]
        local task_id = args[2]
        local linda_key = args[3]

        -- 设置取消标记
        local cancelled = false

        -- 如果有 linda，设置取消检查
        if linda_key then
            local linda = lanes.linda()
            -- 在循环中检查取消标记
            local check_count = 0
            while not cancelled do
                check_count = check_count + 1
                if check_count > 1000 then
                    local val = linda:get(linda_key, "cancel")
                    if val == task_id then
                        cancelled = true
                    end
                    check_count = 0
                end
            end
        end

        if cancelled then
            return task_id, nil, "cancelled"
        end

        -- 执行任务
        local ok, result = pcall(fn, select(4, ...))
        return task_id, ok, result
    end

    return thread_main
]]
--[[
    创建新的线程池
    @param size number 线程数
    @return table 线程池对象
]]
function _M.new(size)
    size = size or 4

    -- 获取CPU核心数
    pcall(lanes.linda)

    local self = setmetatable({
        size = size,
        threads = {},
        tasks = {},
        running = 0,
        completed = 0,
        linda = lanes.linda(),
        linda_key = tostring({}):sub(8),
    }, pool)

    return self
end
--[[
    提交任务到线程池
    @param task_obj table 任务对象
    @param callback function 回调函数
]]
function _M:submit(task_obj, callback)
    local thread_id = self.linda_key .. "_" .. tostring(task_obj.id)

    -- 保存回调
    self.tasks[thread_id] = {
        task = task_obj,
        callback = callback,
        start_time = os.time(),
    }

    -- 创建线程
    local gen, err = lanes.genstring(thread_func)
    if not gen then
        if callback then
            callback("创建线程失败: " .. tostring(err), nil)
        end
        return
    end

    local thread, _ = lanes.lanes_create(
        gen,
        task_obj.fn,
        task_obj.id,
        self.linda_key
    )

    if not thread then
        if callback then
            callback("创建线程失败: " .. tostring(err), nil)
        end
        return
    end

    thread.state = "running"
    thread.task_id = thread_id
    thread.start_time = os.time()

    table.insert(self.threads, thread)
    self.running = self.running + 1

    -- 启动结果收集协程
    self:_monitor_thread(thread)
end
--[[
    监控线程执行结果
]]
function _M:_monitor_thread(thread)
    -- 使用协程异步等待结果
    local co = coroutine.create(function()
        -- 等待线程完成
        while lanes.status(thread) == "running" do
            coroutine.yield()
        end

        local thread_id = thread.task_id
        local task_info = self.tasks[thread_id]

        if task_info then
            -- 获取结果
            local status, task_id_ret, ok, result = pcall(lanes.join, thread)

            if status then
                if ok and result == "cancelled" then
                    if task_info.callback then
                        task_info.callback("任务已取消", nil)
                    end
                elseif ok then
                    task_info.task:_complete(result)
                    if task_info.callback then
                        task_info.callback(nil, result)
                    end
                else
                    task_info.task:_fail(task_id_ret)
                    if task_info.callback then
                        task_info.callback(task_id_ret, nil)
                    end
                end
            else
                if task_info.callback then
                    task_info.callback("线程执行错误: " .. tostring(task_id_ret), nil)
                end
            end

            -- 清理
            self.tasks[thread_id] = nil
            self.running = self.running - 1
            self.completed = self.completed + 1
        end
    end)

    coroutine.resume(co)
end
--[[
    等待任务完成
    @param task_id string 任务ID
    @param timeout number 超时时间
    @return any, err 结果或错误
]]
function _M:wait(task_id, timeout)
    local start = os.time()

    while self.tasks[task_id] do
        if timeout and os.time() - start >= timeout then
            return nil, "等待超时"
        end
        coroutine.yield()
    end

    local task_info = self.tasks[task_id]
    if task_info then
        return task_info.task:result(), task_info.task:error()
    end

    return nil, "任务不存在"
end
--[[
    取消任务
    @param task_id string 任务ID
    @return boolean 是否成功
]]
function _M:cancel(task_id)
    if self.tasks[task_id] then
        self.linda:set(self.linda_key, "cancel", task_id)
        return true
    end
    return false
end
--[[
    取消所有任务
]]
function _M:cancel_all()
    for task_id, _ in pairs(self.tasks) do
        self:cancel(task_id)
    end
end
--[[
    获取状态
    @return table 状态信息
]]
function _M:status()
    local threads_info = {}
    for _, thread in ipairs(self.threads) do
        local status = "unknown"
        local ok, s = pcall(lanes.status, thread)
        if ok then
            status = s
        end
        table.insert(threads_info, {
            id = thread.task_id,
            status = status,
            running_time = thread.start_time and os.time() - thread.start_time or 0,
        })
    end

    return {
        size = self.size,
        running = self.running,
        completed = self.completed,
        pending = #(self.tasks),
        threads = threads_info,
    }
end
--[[
    关闭线程池
    @param timeout number 等待线程结束的超时时间
]]
function _M:shutdown(timeout)
    -- 取消所有待处理任务
    self:cancel_all()

    -- 等待正在运行的任务
    local start = os.time()
    while self.running > 0 do
        if timeout and os.time() - start >= timeout then
            break
        end
        coroutine.yield()
    end

    -- 强制终止所有线程
    for _, thread in ipairs(self.threads) do
        pcall(lanes.cancel, thread)
    end

    self.threads = {}
end
--[[
    获取Linda对象
    @return lanes.linda
]]
function _M:get_linda()
    return self.linda
end
--[[
    创建并行映射
    @param fn function 要并行执行的函数
    @param items table 要处理的项列表
    @param callback function 每项完成后的回调
    @param done function 所有项完成后的回调
]]
function _M:map(fn, items, callback, done)
    local results = {}
    local completed = 0
    local total = #items

    for i, item in ipairs(items) do
        local task_obj = require("xiyuan.platform.async.task").new(function()
            return fn(item)
        end)

        self:submit(task_obj, function(err, result)
            results[i] = result
            completed = completed + 1

            if callback then
                callback(i, err, result)
            end

            if completed >= total and done then
                done(results)
            end
        end)
    end
end
--[[
    创建并行过滤
    @param fn function 过滤函数
    @param items table 要处理的项列表
    @param callback function 每项完成后的回调
    @param done function 所有项完成后的回调
]]
function _M:filter(fn, items, callback, done)
    self:map(fn, items, callback, function(results)
        local filtered = {}
        for i, result in ipairs(results) do
            if result then
                table.insert(filtered, items[i])
            end
        end
        if done then
            done(filtered)
        end
    end)
end
return _M
