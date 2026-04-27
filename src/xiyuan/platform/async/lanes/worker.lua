--[[
    LuaLanes Worker
    线程工作器封装

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local lanes_available, lanes = pcall(require, "lanes")
if not lanes_available then
    error("LuaLanes 未安装，请运行: luarocks install lanes")
end
local _M = {}
_M.__index = _M
-- 默认工作器函数模板
local worker_template = [[
    local function worker_func(config)
        local linda = lanes.linda()
        local worker_id = config.worker_id
        local task_queue = config.task_queue
        local result_queue = config.result_queue
        local shutdown_key = config.shutdown_key

        -- 任务循环
        while true do
            -- 等待任务
            local _, task = linda:timed_get(-1, task_queue)

            if task then
                if task.type == "shutdown" then
                    break
                end

                -- 执行任务
                local start_time = os.time()
                local ok, result = pcall(task.fn, unpack(task.args or {}))
                local end_time = os.time()

                -- 发送结果
                linda:set(result_queue, {
                    worker_id = worker_id,
                    task_id = task.id,
                    ok = ok,
                    result = result,
                    duration = end_time - start_time,
                })
            end

            -- 检查是否需要关闭
            local should_shutdown = linda:get(shutdown_key)
            if should_shutdown then
                break
            end
        end

        return worker_id
    end

    return worker_func
]]
--[[
    创建工作器管理器
    @param size number 工作器数量
    @param config table 配置
    @return table 工作器管理器
]]
function _M.manager(size, config)
    size = size or 4
    config = config or {}

    local self = setmetatable({
        size = size,
        workers = {},
        linda = lanes.linda(),
        task_queue = "task_queue_" .. tostring({}):sub(8),
        result_queue = "result_queue_" .. tostring({}):sub(8),
        shutdown_key = "shutdown_" .. tostring({}):sub(8),
        started = false,
        config = config,
    }, worker)

    return self
end
--[[
    启动工作器
]]
function _M:start()
    if self.started then
        return
    end

    -- 启动工作线程
    for i = 1, self.size do
        local worker_config = {
            worker_id = i,
            task_queue = self.task_queue,
            result_queue = self.result_queue,
            shutdown_key = self.shutdown_key,
        }

        local gen, err = lanes.genstring(worker_template)
        if not gen then
            print("创建工作器失败: " .. tostring(err))
            return false, err
        end

        local thread, _ = lanes.lanes_create(gen, worker_config)
        if thread then
            table.insert(self.workers, {
                thread = thread,
                id = i,
                busy = false,
                current_task = nil,
            })
        else
            print("启动工作器 " .. i .. " 失败: " .. tostring(err))
        end
    end

    self.started = true
    return true
end
--[[
    提交任务
    @param fn function 任务函数
    @param args table 参数列表
    @param callback function 回调函数
    @return string 任务ID
]]
function _M:submit(fn, args, callback)
    local task_id = "task_" .. os.time() .. "_" .. math.random(1000, 9999)

    local task = {
        id = task_id,
        fn = fn,
        args = args or {},
    }

    self.linda:set(self.task_queue, task)

    -- 注册回调
    if callback then
        self.pending_callbacks = self.pending_callbacks or {}
        self.pending_callbacks[task_id] = callback
    end

    return task_id
end
--[[
    获取结果
    @param timeout number 超时时间
    @return table|nil 结果
]]
function _M:result(timeout)
    timeout = timeout or 0
    if timeout == 0 then
        return self.linda:get(self.result_queue)
    end

    local result = self.linda:timed_get(timeout, self.result_queue)
    return result
end
--[[
    处理结果
    @param callback function 处理函数
]]
function _M:process_results(callback)
    while true do
        local result = self:result(0.01)  -- 非阻塞检查
        if result then
            -- 调用回调
            if self.pending_callbacks and self.pending_callbacks[result.task_id] then
                local cb = self.pending_callbacks[result.task_id]
                self.pending_callbacks[result.task_id] = nil
                if callback then
                    callback(result)
                end
                cb(result.ok, result.result)
            elseif callback then
                callback(result)
            end
        else
            break
        end
    end
end
--[[
    等待所有任务完成
]]
function _M:wait_all()
    while true do
        local result = self:result(0.1)
        if not result then
            -- 检查是否有工作器还在运行
            local has_busy = false
            for _, w in ipairs(self.workers) do
                local ok, status = pcall(lanes.status, w.thread)
                if ok and status == "running" then
                    has_busy = true
                    break
                end
            end
            if not has_busy then
                break
            end
        end
    end
end
--[[
    关闭所有工作器
]]
function _M:shutdown()
    -- 发送关闭信号
    self.linda:set(self.shutdown_key, true)

    -- 发送关闭任务到队列
    for _ = 1, #self.workers do
        self.linda:set(self.task_queue, { type = "shutdown" })
    end

    -- 等待所有工作器结束
    for _, w in ipairs(self.workers) do
        pcall(lanes.join, w.thread)
    end

    self.workers = {}
    self.started = false
end
--[[
    获取工作器状态
    @return table 状态信息
]]
function _M:status()
    local workers_info = {}
    for _, w in ipairs(self.workers) do
        local ok, status = pcall(lanes.status, w.thread)
        workers_info[w.id] = {
            status = ok and status or "unknown",
            busy = w.busy,
            current_task = w.current_task,
        }
    end

    return {
        size = self.size,
        running = #self.workers,
        started = self.started,
        pending = self.pending_callbacks and #(self.pending_callbacks) or 0,
        workers = workers_info,
    }
end
--[[
    创建简单工作器（单个任务）
    @param fn function 工作函数
    @param ... any 参数
    @return thread, lanes.linda 工作线程和Linda对象
]]
function _M.simple(fn, ...)
    local args = {...}
    local linda = lanes.linda()
    local result_key = "result"

    local thread = lanes.lanes_create(function()
        local ok, result = pcall(fn, unpack(args))
        linda:set(result_key, { ok = ok, result = result })
    end)

    return thread, linda, result_key
end
--[[
    等待简单工作器完成
    @param thread thread 工作线程
    @param linda lanes.linda Linda对象
    @param result_key string 结果键
    @return boolean, any 是否成功和结果
]]
function _M.wait_simple(thread, linda, result_key)
    pcall(lanes.join, thread)
    local result = linda:get(result_key)
    if result then
        return result.ok, result.result
    end
    return false, nil
end
--[[
    创建并行映射工作器
    @param fn function 处理函数
    @param items table 数据项列表
    @param worker_count number 工作器数量
    @return function 完成回调
]]
function _M.parallel_map(fn, items, worker_count)
    worker_count = worker_count or 4
    local mgr = _M.manager(worker_count)
    mgr:start()

    local results = {}
    local completed = 0
    local total = #items

    local done_fn = nil

    -- 提交所有任务
    for i, item in ipairs(items) do
        mgr:submit(fn, { item }, function(_, result)
            results[i] = result
            completed = completed + 1

            if completed >= total and done_fn then
                done_fn(results)
            end
        end)
    end

    -- 返回设置完成回调的函数
    return function(callback)
        done_fn = callback
        if completed >= total then
            callback(results)
        end
    end
end
return _M
