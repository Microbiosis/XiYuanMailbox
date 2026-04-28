--[[
    跨平台异步/并发模块 / Cross-Platform Async/Concurrency Module

    三合一方案：
    1. LuaLanes (优先) - 真正的多线程（仅在 LuaJIT 或 PUC-Lua 5.1-5.3 下可用）
    2. 协程 (回退) - 协作式多任务
    3. 纯 Lua (兜底) - 单线程模拟

    注意：LuaLanes 目前不支持 Lua 5.5
    - 如果使用 LuaJIT：LuaLanes 需要 LuaJIT 2.1+
    - 如果使用 PUC-Lua：LuaLanes 支持 5.1-5.3

    特性：
    - 任务队列
    - 延迟执行
    - 并行执行
    - 超时控制
    - 优雅降级

    @module xiyuan.platform.async
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 内部引用
--------------------------------------------------------------------------------

local runtime = require("xiyuan.platform.runtime")

--------------------------------------------------------------------------------
-- Lua 5.5 兼容：unpack 移到了 table.unpack
--------------------------------------------------------------------------------

local unpack = unpack or table.unpack

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

local DEFAULT_TIMEOUT = 30      -- 默认超时（秒）
local MAX_CONCURRENT = 10        -- 最大并发数

--------------------------------------------------------------------------------
-- 状态
--------------------------------------------------------------------------------

local backend = nil              -- "lanes" | "coroutine" | "lua"
local lanes = nil                -- LuaLanes 模块
local initialized = false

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
-- LuaLanes 后端
--------------------------------------------------------------------------------

local lanes_backend = {}

function lanes_backend.init()
    local ok, l = pcall(require, "lanes")
    if not ok or not l then
        return false
    end

    lanes = l

    -- 配置 LuaLanes
    if lanes.configure then
        local ok_config = pcall(function()
            lanes.configure({
                on_state_create = nil,
                package = {
                    -- 预加载必要的包
                    loaded = {
                        -- 只复制基础包，不复制调试包
                        ["_G"] = _G,
                    }
                }
            })
        end)

        if not ok_config then
            return false
        end
    end

    return true
end

function lanes_backend.create_task(fn, ...)
    local args = {...}
    local task = {
        lane = nil,
        status = STATUS.PENDING,
        result = nil,
        error = nil
    }

    -- 创建 lane
    task.lane = lanes.linda()
    task.thread = lanes.gen({
        package = {
            loaded = {
                ["xiyuan.platform.runtime"] = runtime,
            }
        }
    }, function(linda, ...)
        local result = {pcall(fn, unpack(args, 1, #args))}
        linda:set("result", result)
        linda:set("done", true)
        return unpack(result, 1, #result)
    end)(task.lane)

    return task
end

function lanes_backend.join(task, timeout)
    timeout = timeout or DEFAULT_TIMEOUT

    local start_time = os.time()
    while not task.lane:get("done") do
        if os.time() - start_time > timeout then
            return false, "timeout"
        end
        -- 让出 CPU
        local ok, err = pcall(function()
            -- 在 LuaLanes 中我们需要轮询
        end)
        if not ok then break end
    end

    if task.lane:get("done") then
        task.status = STATUS.DONE
        local result = task.lane:get("result")
        if result and result[1] then
            return true, unpack(result, 2, #result)
        else
            return false, result and result[2]
        end
    end

    return false, "not completed"
end

function lanes_backend.cancel(task)
    task.status = STATUS.CANCELLED
    -- LuaLanes 任务无法真正取消
    return true
end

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
            -- 使用 socket.sleep 或简单的循环
            local sleep_time = 0.01
            if package.loaded["socket"] and package.loaded["socket"].sleep then
                package.loaded["socket"].sleep(sleep_time)
            else
                -- 忙等待
                local end_time = os.clock() + sleep_time
                while os.clock() < end_time do end
            end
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

function coroutine_backend.yield()
    coroutine.yield()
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
-- 初始化
--------------------------------------------------------------------------------

--[[
    初始化异步模块

    @param options table 配置选项
        - backend: string "lanes" | "coroutine" | "auto"
        - verbose: boolean 是否输出详细信息
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.init(options)
    options = options or {}
    options.backend = options.backend or "auto"
    options.verbose = options.verbose or false

    if initialized then
        return true
    end

    local backend_choice = options.backend

    -- 自动检测
    if backend_choice == "auto" then
        if runtime.has_lanes() then
            backend_choice = "lanes"
        else
            backend_choice = "coroutine"
        end
    end

    -- 初始化后端
    local ok = false
    local err = nil

    if backend_choice == "lanes" then
        ok, err = lanes_backend.init()
        if ok then
            backend = "lanes"
            if options.verbose then
                print("[async] Using LuaLanes backend")
            end
        else
            if options.verbose then
                print("[async] LuaLanes init failed, falling back to coroutine")
            end
        end
    end

    if not ok then
        backend = "coroutine"
        ok, err = coroutine_backend.init()
        if options.verbose then
            print("[async] Using coroutine backend")
        end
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

    if backend == "lanes" then
        return lanes_backend.create_task(fn, ...)
    elseif backend == "coroutine" then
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
        -- LuaLanes 和纯 Lua 后端会立即执行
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

    if backend == "lanes" then
        local results = {lanes_backend.join(task, timeout)}
        local ok = results[1]
        if ok then
            return true, results[2]
        else
            return false, nil, results[2]
        end
    elseif backend == "coroutine" then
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

    if backend == "lanes" then
        return lanes_backend.cancel(task)
    elseif backend == "coroutine" then
        return coroutine_backend.cancel(task)
    else
        return lua_backend.cancel(task)
    end
end

--[[
    让出执行权（协程后端）
]]
function _M.yield()
    if backend == "coroutine" then
        coroutine_backend.yield()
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
-- 模块导出
--------------------------------------------------------------------------------

return _M
