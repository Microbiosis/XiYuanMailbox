--[[
    Coroutine Backend
    Lua 协程后端实现
    @module xiyuan.platform.async.coroutine
    @version 1.0.0
    特点:
    - 始终可用，无需额外依赖
    - 适合 IO 密集型任务
    - 轻量级上下文切换
    - 共享内存，通信开销小
]]
local _M = {}
--============================================================================
-- 任务定义
--============================================================================
--- 创建协程任务
---@param fn function 任务函数
---@param ... any 初始参数
---@return table task 任务对象
function _M.task(fn, ...)
    local args = {...}
    local status = "pending"  -- pending, running, done, error
    local result = nil
    local error_msg = nil
    local callbacks = {}
    -- 创建协程
    local co = coroutine.create(function()
        local ok, val = pcall(fn, unpack(args))
        if ok then
            result = val
            status = "done"
        else
            error_msg = val
            status = "error"
        end
        -- 通知所有回调
        for _, cb in ipairs(callbacks) do
            if status == "done" then
                cb(nil, result)
            else
                cb(error_msg, nil)
            end
        end
    end)
    return {
        _coroutine = co,
        _status = status,
        _result = nil,
        _error = nil,
        _callbacks = callbacks,
        --- 执行任务
        ---@param self
        ---@param callback function(err, result) 完成回调
        run = function(self, callback)
            if self._status == "done" then
                if callback then
                    callback(self._error, self._result)
                end
                return
            elseif self._status == "error" then
                if callback then
                    callback(self._error, nil)
                end
                return
            end
            if callback then
                table.insert(self._callbacks, callback)
            end
            if self._status == "pending" then
                self._status = "running"
                local ok, err = coroutine.resume(self._coroutine)
                if not ok then
                    self._status = "error"
                    self._error = err
                    for _, cb in ipairs(self._callbacks) do
                        cb(err, nil)
                    end
                end
            end
        end,
        --- 异步等待任务完成
        ---@param self
        ---@param callback function(err, result)
        await = function(self, callback)
            if self._status == "done" then
                if callback then
                    callback(nil, self._result)
                end
            elseif self._status == "error" then
                if callback then
                    callback(self._error, nil)
                end
            else
                if callback then
                    table.insert(self._callbacks, callback)
                end
                self:run()
            end
        end,
        --- 暂停任务 (yield)
        ---@param self
        yield = function(self)
            if self._status == "running" then
                local ok, err = coroutine.resume(self._coroutine)
                if not ok then
                    self._status = "error"
                    self._error = err
                end
            end
        end,
        --- 获取任务状态
        ---@param self
        ---@return string
        status = function(self)
            return self._status
        end,
        --- 获取结果
        ---@param self
        ---@return any
        result = function(self)
            return self._result
        end,
        --- 获取错误
        ---@param self
        ---@return string|nil
        error = function(self)
            return self._error
        end,
        --- 取消任务
        ---@param self
        cancel = function(self)
            if self._status == "pending" or self._status == "running" then
                self._status = "error"
                self._error = "cancelled"
                for _, cb in ipairs(self._callbacks) do
                    cb(self._error, nil)
                end
            end
        end,
    }
end
--============================================================================
-- 协程池
--============================================================================
--- 创建协程池
---@param size number 池大小
---@param opts table|nil 选项
---@return table pool 池对象
function _M.pool(size)
    size = size or 10
    local pool = {
        _size = size,
        _running = {},       -- 运行中的任务
        _pending = {},       -- 等待的任务
        _semaphore = {
            _permits = size,
            _waiters = {},
            acquire = function(self, cb)
                if self._permits > 0 then
                    self._permits = self._permits - 1
                    if cb then cb() end
                else
                    table.insert(self._waiters, cb)
                end
            end,
            release = function(self)
                self._permits = self._permits + 1
                if #self._waiters > 0 then
                    local waiter = table.remove(self._waiters, 1)
                    self._permits = self._permits - 1
                    if waiter then waiter() end
                end
            end,
        },
        --- 提交任务
        ---@param self
        ---@param task table 任务对象
        ---@param callback function 完成回调
        submit = function(self, task, callback)
            local wrapped_task = type(task) == "function" and _M.task(task) or task
            self._semaphore:acquire(function()
                table.insert(self._running, wrapped_task)
                wrapped_task:await(function(err, result)
                    -- 从运行中移除
                    for i, t in ipairs(self._running) do
                        if t == wrapped_task then
                            table.remove(self._running, i)
                            break
                        end
                    end
                    -- 释放信号量
                    self._semaphore:release()
                    -- 处理下一个等待的任务
                    if #self._pending > 0 then
                        local next_task = table.remove(self._pending, 1)
                        self:submit(next_task.task, next_task.callback)
                    end
                    -- 执行回调
                    if callback then
                        callback(err, result)
                    end
                end)
                -- 启动任务
                wrapped_task:run()
            end)
        end,
        --- 等待所有任务完成
        ---@param self
        ---@param callback function
        wait = function(self, callback)
            local function check_done()
                if #self._running == 0 and #self._pending == 0 then
                    if callback then callback() end
                else
                    -- 继续检查
                    _M.delay(0.01, function() end, check_done)
                end
            end
            check_done()
        end,
        --- 获取运行中的任务数
        ---@param self
        ---@return number
        running_count = function(self)
            return #self._running
        end,
        --- 获取等待的任务数
        ---@param self
        ---@return number
        pending_count = function(self)
            return #self._pending
        end,
        --- 关闭池
        ---@param self
        close = function(self)
            -- 取消所有运行中的任务
            for _, task in ipairs(self._running) do
                task:cancel()
            end
            self._running = {}
            self._pending = {}
        end,
    }
    return pool
end
--============================================================================
-- 辅助函数
--============================================================================
--- 延迟执行 (使用协程)
---@param seconds number 延迟时间
---@param callback function
function _M.delay(seconds, callback)
    seconds = seconds or 0
    local co = coroutine.create(function()
        local start = os.clock()
        while os.clock() - start < seconds do
            coroutine.yield()
        end
    end)
    local wrapper = {
        _co = co,
        _done = false,
        run = function(self)
            if self._done then return end
            local ok = coroutine.resume(self._co)
            if not ok or coroutine.status(self._co) == "dead" then
                self._done = true
                if callback then callback() end
            end
        end,
        cancel = function(self)
            self._done = true
        end,
    }
    return wrapper
end
--- 睡眠 (阻塞协程)
---@param seconds number 秒数
function _M.sleep(seconds)
    local start = os.clock()
    while os.clock() - start < seconds do
        coroutine.yield()
    end
end
--- 并发执行多个协程
---@param fns table 函数数组
---@param callback function(results)
function _M.wait_all(fns, callback)
    local results = {}
    local count = #fns
    local completed = 0
    if count == 0 then
        if callback then callback({}) end
        return
    end
    for i, fn in ipairs(fns) do
        local task = _M.task(fn)
        task:await(function(err, result)
            results[i] = {err = err, result = result}
            completed = completed + 1
            if completed >= count and callback then
                callback(results)
            end
        end)
    end
end
--- 等待任意一个完成
---@param fns table 函数数组
---@param callback function(index, err, result)
function _M.wait_any(fns, callback)
    local tasks = {}
    local done = false
    for i, fn in ipairs(fns) do
        local task = _M.task(fn)
        task:await(function(err, result)
            if not done then
                done = true
                if callback then
                    callback(i, err, result)
                end
            end
        end)
        tasks[i] = task
    end
    return tasks
end
--============================================================================
-- 模块信息
--============================================================================
function _M.version()
    return "1.0.0"
end
function _M.backend_name()
    return "coroutine"
end
return _M
