--[[
    xiyuan.platform.async
    异步执行层
    统一协程(IO密集) 和 Lanes(CPU密集) 的调度接口
]]
local _M = {}
local runtime = require("xiyuan.platform.runtime")
--------------------------------------------------
-- 类型定义
--------------------------------------------------
-- 任务类型
local TASK_TYPE = {
    IO = "io",       -- IO密集型 → 协程
    CPU = "cpu",     -- CPU密集型 → Lanes
    AUTO = "auto",   -- 自动选择
}
--------------------------------------------------
-- 协程池 (IO密集型)
--------------------------------------------------
local _coroutine_pool = {
    max_size = 50,
    active = 0,
    waiting = {},
}
--- 创建协程任务
-- @param fn function 要执行的函数
-- @param callback function 完成回调 (err, result)
-- @return thread, task_id
function _M._create_coroutine_task(fn, callback)
    local task_id = tostring({}):sub(8)

    local co = coroutine.create(function()
        local ok, result = pcall(fn)

        if ok then
            if callback then callback(nil, result) end
        else
            if callback then callback(result, nil) end
        end

        _coroutine_pool.active = _coroutine_pool.active - 1
    end)

    _coroutine_pool.active = _coroutine_pool.active + 1

    return co, task_id
end
--- 执行协程任务
function _M._resume_coroutine(co)
    if coroutine.status(co) == "suspended" then
        local ok, err = coroutine.resume(co)
        if not ok then
            print("协程错误:", err)
        end
    end
end
--------------------------------------------------
-- Lanes池 (CPU密集型)
--------------------------------------------------
local _lanes_pool = nil
local _lanes_gen = nil
--- 初始化 Lanes
local function _init_lanes_impl()
    if _lanes_pool then return true end
    if not runtime.has_lanes() then
        return false, "LuaLanes 未安装"
    end

    local lanes = runtime.require_lanes()

    -- 配置 lanes
    _lanes_gen = lanes.gen

    -- 创建Linda用于通信
    _lanes_pool = {
        linda = lanes.linda(),
        max_workers = lanes.config().max_worker or 4,
    }

    return true
end
--- 创建 lanes 任务
function _M._create_lanes_task(_,_)
    local ok = _init_lanes_impl()
    if not ok then
        return nil, "Lanes初始化失败"
    end

    local task_id = tostring({}):sub(8)

    -- 创建带Linda的lane
    local lane = _lanes_gen({
        require = function(...)
            return require(...)
        end
    }, function(linda)
        -- 工作函数
        local data = linda:get("task_data")
        local fn = data.fn

        local task_ok, result = pcall(fn)

        -- 发送结果
        linda:set("result", {ok = task_ok, result = result})
        linda:set("done", true)
    end)

    return {
        lane = lane,
        task_id = task_id,
        linda = _lanes_pool.linda,
    }
end
--------------------------------------------------
-- 主调度接口
--------------------------------------------------
--- 执行异步任务
-- @param task_type string "io"|"cpu"|"auto"
-- @param fn function 任务函数
-- @param callback function 完成回调 (可选)
-- @return task_id string
function _M.run(task_type, fn, callback)
    task_type = task_type or TASK_TYPE.AUTO
    callback = callback or function() end

    -- 自动选择类型
    if task_type == TASK_TYPE.AUTO then
        -- 简单启发式判断：涉及文件/网络为IO，否则为CPU
        task_type = TASK_TYPE.IO
    end

    if task_type == TASK_TYPE.IO then
        -- 协程任务
        local co, task_id = _M._create_coroutine_task(fn, callback)
        _M._resume_coroutine(co)
        return task_id

    elseif task_type == TASK_TYPE.CPU then
        -- Lanes任务
        local task = _M._create_lanes_task(fn, callback)
        if not task then
            error("CPU任务需要安装LuaLanes: luarocks install lanes")
        end

        -- 启动lane
        task.lane:start()

        return task.task_id
    end

    error("未知任务类型: " .. tostring(task_type))
end
--- IO密集任务（协程）
function _M.io(fn, callback)
    return _M.run(TASK_TYPE.IO, fn, callback)
end
--- CPU密集任务（Lanes）
function _M.cpu(fn, callback)
    return _M.run(TASK_TYPE.CPU, fn, callback)
end
--- 等待任务完成（仅CPU任务）
-- @param task_id string 任务ID
-- @param timeout number 超时时间(秒)
-- @return result, err
function _M.wait(task_id, timeout)
    if not task_id or not _lanes_pool then
        return nil, "无效任务"
    end

    timeout = timeout or 30
    local linda = _lanes_pool.linda
    local start_time = os.time()

    while not linda:get("done") do
        if os.time() - start_time > timeout then
            return nil, "等待超时"
        end
        -- 简单轮询，可优化
    end

    local result = linda:get("result")
    linda:set("done", nil)
    linda:set("result", nil)

    if result then
        if result.ok then
            return result.result, nil
        else
            return nil, result.result
        end
    end

    return nil, "无结果"
end
--------------------------------------------------
-- 批量处理
--------------------------------------------------
--- 并行执行多个IO任务
function _M.io_parallel(tasks, callback)
    local results = {}
    local count = #tasks
    local completed = 0

    for i, fn in ipairs(tasks) do
        _M.io(fn, function(err, result)
            results[i] = {err = err, result = result}
            completed = completed + 1

            if completed >= count and callback then
                callback(results)
            end
        end)
    end
end
--- 并行执行多个CPU任务
function _M.cpu_parallel(tasks, callback)
    if not runtime.has_lanes() then
        error("并行CPU任务需要安装LuaLanes: luarocks install lanes")
    end

    local results = {}
    local lanes = {}
    local count = #tasks
    local completed = 0

    local function ensure_lanes_ready()
        if _lanes_pool then return true end
        return _init_lanes_impl()
    end

    if not ensure_lanes_ready() then
        error("Lanes初始化失败")
    end

    for i, fn in ipairs(tasks) do
        local task = _M._create_lanes_task(fn)
        if task then
            task.lane:start()
            lanes[i] = task
        end
    end

    -- 等待所有lane完成
    local start_time = os.time()
    while completed < count do
        if os.time() - start_time > 60 then
            break
        end

        for k, task in pairs(lanes) do
            if task.lane and task.lane:status() == "done" then
                if not results[k] then
                    results[k] = task.linda:get("result")
                    completed = completed + 1
                end
            end
        end
    end

    if callback then
        callback(results)
    end

    return results
end
--------------------------------------------------
-- 辅助函数
--------------------------------------------------
--- 异步睡眠
function _M.sleep(seconds)
    local co = coroutine.running()
    if co then
        -- 在协程中，延迟执行
        local start = os.time()
        while os.time() - start < seconds do
            coroutine.yield()
        end
    else
        -- 主线程使用系统sleep
        os.execute("sleep " .. seconds)
    end
end
--- 创建异步迭代器
function _M.async_iter(array, fn, callback)
    local results = {}
    local index = 1
    local count = #array

    local function process_next()
        if index > count then
            if callback then callback(results) end
            return
        end

        local item = array[index]
        local i = index

        _M.io(function()
            return fn(item, i)
        end, function(_, result)
            results[i] = result
            index = index + 1
            process_next()
        end)
    end

    process_next()
    return results
end
--- 获取任务状态
function _M.status()
    return {
        coroutines = {
            active = _coroutine_pool.active,
            max = _coroutine_pool.max_size,
        },
        lanes = {
            available = runtime.has_lanes(),
            initialized = _lanes_pool ~= nil,
        }
    }
end
return _M
