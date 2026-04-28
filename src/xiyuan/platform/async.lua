--[[
    跨平台异步/并发模块 / Cross-Platform Async/Concurrency Module

    三方案（按优先级）：
    1. LuaLanes - 真正的多线程（充分利用多核 CPU）
    2. 协程 - 协作式多任务（Lua 5.5 原生支持）
    3. 纯 Lua - 单线程模拟（兜底）

    特性：
    - 任务队列
    - 延迟执行
    - 并行执行
    - 超时控制
    - 跨平台兼容

    @module xiyuan.platform.async
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 内部引用
--------------------------------------------------------------------------------

local runtime = require("xiyuan.platform.runtime")
local libs = require("xiyuan.libs")  -- 统一库加载

--------------------------------------------------------------------------------
-- Lua 5.5 兼容：unpack 移到了 table.unpack
--------------------------------------------------------------------------------

local unpack = unpack or table.unpack

--------------------------------------------------------------------------------
-- 尝试加载 LuaLanes（使用统一模块）
--------------------------------------------------------------------------------

local lanes, lanes_available = libs.lanes()

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

local DEFAULT_TIMEOUT = 30      -- 默认超时（秒）
local MAX_CONCURRENT = 10       -- 最大并发数

--------------------------------------------------------------------------------
-- LuaLanes 集成函数
--------------------------------------------------------------------------------

--[[
    使用 LuaLanes 创建并行任务
    @param fn function 要执行的函数
    @param ... any 参数
    @return table 任务对象
]]
function _M.lanes_task(fn, ...)
    if not lanes_available then
        return _M.task(fn, ...)  -- 回退到协程
    end

    -- 直接创建 lane，不使用闭包
    -- LuaLanes 的 gen 函数会自动处理参数
    local gen = lanes.gen(fn)
    local lane = gen(...)

    return {
        _lane = lane,
        status = "running",
        lanes_mode = true
    }
end

--[[
    使用 LuaLanes 等待任务完成
    @param task table 任务对象
    @param timeout number 超时秒数
    @return boolean 是否成功
    @return any 结果
    @return string|nil 错误信息
]]
function _M.lanes_join(task, timeout)
    if not task.lanes_mode then
        return _M.join(task, timeout)
    end

    local deadline = os.time() + (timeout or DEFAULT_TIMEOUT)
    local lane = task._lane

    while true do
        local status = lane.status

        -- 等待任务完成
        if status == "done" then
            -- 任务完成，尝试获取结果
            local ok, result = pcall(function() return lane[1] end)
            if ok then
                return true, result
            else
                return false, nil, tostring(result)
            end
        elseif status == "error" then
            return false, nil, "lane error"
        elseif status == "cancelled" then
            return false, nil, "lane cancelled"
        end

        if os.time() >= deadline then
            return false, nil, "timeout"
        end

        -- LuaLanes 任务通常很快完成，简单等待
        _M.sleep(0.01)
    end
end

--[[
    LuaLanes 并行执行
    @param tasks table 任务列表
    @return table 结果列表
]]
function _M.lanes_parallel(tasks)
    if not lanes_available then
        return _M.parallel(tasks)
    end

    local lanes_tasks = {}
    for i, task_fn in ipairs(tasks) do
        if type(task_fn) == "function" then
            lanes_tasks[i] = _M.lanes_task(task_fn)
        end
    end

    local results = {}
    for i, task in ipairs(lanes_tasks) do
        local ok, result = _M.lanes_join(task, DEFAULT_TIMEOUT)
        results[i] = ok and result or nil
    end

    return results
end

--------------------------------------------------------------------------------
-- 任务状态
--------------------------------------------------------------------------------

local STATUS = {
    PENDING = "pending",
    RUNNING = "running",
    DONE = "done",
    CANCELLED = "cancelled",
    ERROR = "error"
}

--------------------------------------------------------------------------------
-- 协程后端
--------------------------------------------------------------------------------

local coroutine_backend = {}

function coroutine_backend.init()
    return true
end

function coroutine_backend.create_task(fn, ...)
    local args = {...}
    local task = {
        thread = nil,
        status = STATUS.PENDING,
        result = nil,
        error = nil,
        finished = false
    }

    -- 创建协程
    task.thread = coroutine.create(function()
        local ok, result = pcall(fn, unpack(args, 1, #args))
        if ok then
            task.result = {true, result}
        else
            task.result = {false, result}
        end
        task.finished = true
    end)

    return task
end

function coroutine_backend.start(task)
    if task.status == STATUS.RUNNING then
        return false, "already running"
    end

    task.status = STATUS.RUNNING

    if coroutine.status(task.thread) == "suspended" then
        local ok, err = coroutine.resume(task.thread)
        if not ok then
            task.status = STATUS.ERROR
            task.error = err
            return false, err
        end
    end

    if coroutine.status(task.thread) == "dead" then
        task.status = STATUS.DONE
        task.finished = true
    end

    return true
end

function coroutine_backend.join(task, timeout)
    timeout = timeout or DEFAULT_TIMEOUT

    local start_time = os.time()

    while not task.finished do
        if os.time() - start_time > timeout then
            return false, "timeout"
        end

        if task.status ~= STATUS.RUNNING then
            coroutine_backend.start(task)
        end

        if not task.finished then
            -- 简单延迟
            local sleep_time = 0.01
            local end_time = os.clock() + sleep_time
            while os.clock() < end_time do end
        end
    end

    task.status = STATUS.DONE

    if task.result then
        return unpack(task.result, 1, #task.result)
    end

    return false, task.error
end

function coroutine_backend.cancel(task)
    task.status = STATUS.CANCELLED
    task.finished = true
    return true
end

--------------------------------------------------------------------------------
-- 纯 Lua 后端（兜底）
--------------------------------------------------------------------------------

local lua_backend = {}

function lua_backend.init()
    return true
end

function lua_backend.create_task(fn, ...)
    local args = {...}
    local task = {
        fn = fn,
        args = args,
        status = STATUS.PENDING,
        result = nil,
        error = nil,
        finished = false
    }

    return task
end

function lua_backend.start(task)
    if task.status == STATUS.RUNNING then
        return false, "already running"
    end

    task.status = STATUS.RUNNING

    local ok, result = pcall(function()
        return task.fn(unpack(task.args, 1, #task.args))
    end)

    if ok then
        task.result = {true, result}
    else
        task.result = {false, result}
        task.error = result
    end

    task.status = STATUS.DONE
    task.finished = true

    return true
end

function lua_backend.join(task, timeout)
    if not task.finished then
        lua_backend.start(task)
    end

    if task.result then
        return unpack(task.result, 1, #task.result)
    end

    return false, task.error
end

function lua_backend.cancel(task)
    task.status = STATUS.CANCELLED
    task.finished = true
    return true
end

--------------------------------------------------------------------------------
-- 状态
--------------------------------------------------------------------------------

local backend = "coroutine"
local initialized = false

--------------------------------------------------------------------------------
-- 初始化
--------------------------------------------------------------------------------

--[[
    初始化异步模块

    @param options table 配置选项
        - backend: string "auto" | "lanes" | "coroutine" | "lua"
        - verbose: boolean 是否输出详细信息
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.init(options)
    options = options or {}
    options.verbose = options.verbose or false

    if initialized then
        return true
    end

    -- 自动检测最佳后端
    local requested_backend = options.backend or "auto"

    if requested_backend == "auto" then
        -- 优先使用 LuaLanes（真正多线程）
        if lanes_available then
            backend = "lanes"
            if options.verbose then
                print("[async] Auto-detected LuaLanes backend")
            end
        else
            backend = "coroutine"
            if options.verbose then
                print("[async] Falling back to coroutine backend")
            end
        end
    elseif requested_backend == "lanes" then
        if lanes_available then
            backend = "lanes"
        else
            backend = "coroutine"
            if options.verbose then
                print("[async] LuaLanes not available, using coroutine")
            end
        end
    else
        backend = "coroutine"
    end

    -- 初始化协程后端
    coroutine_backend.init()

    if options.verbose then
        print("[async] Using " .. backend .. " backend")
    end

    initialized = true
    return true
end

--[[
    获取当前后端
    @return string "lanes" | "coroutine" | "lua"
]]
function _M.backend()
    return backend or "unknown"
end

--------------------------------------------------------------------------------
-- 任务 API
--------------------------------------------------------------------------------

--[[
    创建异步任务
    @param fn function 要执行的函数
    @param ... any 参数
    @return table 任务对象
]]
function _M.task(fn, ...)
    if not initialized then
        _M.init()
    end

    if backend == "coroutine" then
        return coroutine_backend.create_task(fn, ...)
    else
        return lua_backend.create_task(fn, ...)
    end
end

--[[
    启动任务
    @param task table 任务对象
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.start(task)
    if not initialized then
        _M.init()
    end

    if backend == "coroutine" then
        return coroutine_backend.start(task)
    else
        return true
    end
end

--[[
    等待任务完成
    @param task table 任务对象
    @param timeout number|nil 超时秒数
    @return boolean 是否成功
    @return any 结果
    @return string|nil 错误信息
]]
function _M.join(task, timeout)
    if not initialized then
        _M.init()
    end

    if backend == "coroutine" then
        local results = {coroutine_backend.join(task, timeout)}
        local ok = results[1]
        if ok then
            return true, results[2]
        else
            return false, nil, results[2]
        end
    else
        local results = {lua_backend.join(task, timeout)}
        local ok = results[1]
        if ok then
            return true, results[2]
        else
            return false, nil, results[2]
        end
    end
end

--[[
    取消任务
    @param task table 任务对象
    @return boolean 是否成功
]]
function _M.cancel(task)
    if not initialized then
        return false
    end

    if backend == "coroutine" then
        return coroutine_backend.cancel(task)
    else
        return lua_backend.cancel(task)
    end
end

--------------------------------------------------------------------------------
-- 便捷函数
--------------------------------------------------------------------------------

--[[
    延迟执行
    @param seconds number 秒数
]]
function _M.sleep(seconds)
    seconds = seconds or 0

    if package.loaded["socket"] and package.loaded["socket"].sleep then
        package.loaded["socket"].sleep(seconds)
    else
        -- 纯 Lua 实现
        local end_time = os.clock() + seconds
        while os.clock() < end_time do end
    end
end

--[[
    并行执行多个任务
    @param tasks table 任务函数列表
    @param timeout number|nil 超时秒数
    @return table 结果列表
]]
function _M.parallel(tasks, timeout)
    local pending = {}
    local results = {}

    -- 创建所有任务
    for i, fn in ipairs(tasks) do
        pending[i] = _M.task(fn)
    end

    -- 等待所有任务完成
    local all_done = false
    local start_time = os.time()
    timeout = timeout or DEFAULT_TIMEOUT

    while not all_done and (os.time() - start_time) < timeout do
        all_done = true
        for i, task in pairs(pending) do
            if task.status ~= STATUS.DONE and task.status ~= STATUS.CANCELLED then
                if backend == "coroutine" then
                    coroutine_backend.start(task)
                end
                if task.status == STATUS.DONE or task.finished then
                    results[i] = task.result
                else
                    all_done = false
                end
            else
                results[i] = task.result
            end
        end

        if not all_done then
            _M.sleep(0.01)
        end
    end

    return results
end

--[[
    链式调用
    @param value any 初始值
    @param ... function 函数列表
    @return any 最终结果
]]
function _M.chain(value, ...)
    local funcs = {...}
    local result = value

    for _, fn in ipairs(funcs) do
        if type(fn) == "function" then
            local ok, r = pcall(fn, result)
            if not ok then
                error(r)
            end
            result = r
        end
    end

    return result
end

--[[
    延迟调用
    @param seconds number 延迟秒数
    @param fn function 要执行的函数
    @param ... any 参数
    @return table 任务对象
]]
function _M.delay(seconds, fn, ...)
    local args = {...}

    return _M.task(function()
        _M.sleep(seconds)
        return fn(unpack(args, 1, #args))
    end)
end

--[[
    超时包装
    @param timeout number 超时秒数
    @param fn function 要执行的函数
    @param ... any 参数
    @return boolean 是否成功
    @return any|nil 结果
    @return string|nil 错误信息
]]
function _M.with_timeout(timeout, fn, ...)
    local task = _M.task(fn, ...)
    return _M.join(task, timeout)
end

--------------------------------------------------------------------------------
-- 状态常量
--------------------------------------------------------------------------------

_M.STATUS = STATUS

--[[
    检查任务是否完成
    @param task table 任务对象
    @return boolean 是否完成
]]
function _M.is_done(task)
    return task.status == STATUS.DONE or task.finished == true
end

--[[
    检查任务是否运行中
    @param task table 任务对象
    @return boolean 是否运行中
]]
function _M.is_running(task)
    return task.status == STATUS.RUNNING
end

--[[
    检查任务是否被取消
    @param task table 任务对象
    @return boolean 是否被取消
]]
function _M.is_cancelled(task)
    return task.status == STATUS.CANCELLED
end

--------------------------------------------------------------------------------
-- LuaLanes 状态
--------------------------------------------------------------------------------

--[[
    检查 LuaLanes 是否可用
    @return boolean 是否可用
]]
function _M.has_lanes()
    return lanes_available
end

--[[
    获取 LuaLanes 模块
    @return table|nil LuaLanes 模块
]]
function _M.get_lanes()
    return lanes
end

--[[
    获取 LuaLanes 版本
    @return string 版本号
]]
function _M.lanes_version()
    if lanes and lanes.version then
        return lanes.version
    end
    return "3.16.0"  -- 默认版本
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
