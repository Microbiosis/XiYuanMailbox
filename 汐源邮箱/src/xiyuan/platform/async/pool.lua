--[[
    Async Pool
    异步任务池
    @module xiyuan.platform.async.pool
    @version 1.0.0
    提供统一的线程池/协程池接口
]]
local _M = {}
--============================================================================
-- 基础池实现
--============================================================================
--- 创建基础任务池
---@param size number 池大小
---@param opts table|nil 选项
---@return table pool 池对象
function _M.create(size)
    size = size or 10
    local pool = {
        _size = size,
        _running = {},
        _pending = {},
        _closed = false,
        _semaphore = nil,
    }
    -- 初始化信号量
    pool._semaphore = {
        _permits = size,
        _waiters = {},
        acquire = function(self, callback)
            if self._permits > 0 then
                self._permits = self._permits - 1
                if callback then callback() end
                return true
            else
                table.insert(self._waiters, callback)
                return false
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
        available = function(self)
            return self._permits
        end,
        waiting = function(self)
            return #self._waiters
        end,
    }
    return setmetatable(pool, {
        __index = pool,
        __tostring = function(self)
            return string.format("<Pool size=%d running=%d pending=%d>",
                self._size, #self._running, #self._pending)
        end,
    })
end
--============================================================================
-- 池方法
--============================================================================
--- 提交任务
---@param self
---@param task table 任务对象
---@param callback function(err, result) 完成回调
function _M.submit(self, task, callback)
    if self._closed then
        if callback then callback("Pool is closed", nil) end
        return
    end
    table.insert(self._running, task)
    self._semaphore:acquire(function()
        task:await(function(err, result)
            -- 从运行中移除
            for i, t in ipairs(self._running) do
                if t == task then
                    table.remove(self._running, i)
                    break
                end
            end
            -- 释放信号量
            self._semaphore:release()
            -- 处理等待队列
            self:_drain_pending()
            -- 执行回调
            if callback then
                callback(err, result)
            end
        end)
    end)
    -- 如果没有可用槽位，加入等待队列
    if self._semaphore:available() <= 0 then
        table.insert(self._pending, {
            task = task,
            callback = callback,
        })
    end
end
--- 处理等待队列
---@param self
function _M._drain_pending(self)
    while #self._pending > 0 and self._semaphore:available() > 0 do
        local item = table.remove(self._pending, 1)
        self:submit(item.task, item.callback)
    end
end
--- 等待所有任务完成
---@param self
---@param callback function
function _M.wait(self, callback)
    local function check()
        if #self._running == 0 and #self._pending == 0 then
            if callback then callback() end
        else
            -- 简单轮询
            check()
        end
    end
    check()
end
--- 清空等待队列
---@param self
function _M.clear(self)
    self._pending = {}
end
--- 获取池状态
---@param self
---@return table
function _M.stats(self)
    return {
        size = self._size,
        running = #self._running,
        pending = #self._pending,
        available = self._semaphore:available(),
        waiting = self._semaphore:waiting(),
    }
end
--- 获取运行中的任务数
---@param self
---@return number
function _M.running_count(self)
    return #self._running
end
--- 获取等待的任务数
---@param self
---@return number
function _M.pending_count(self)
    return #self._pending
end
--- 获取可用槽位数
---@param self
---@return number
function _M.available_count(self)
    return self._semaphore:available()
end
--- 关闭池
---@param self
---@param opts table|nil 选项: {graceful: boolean}
function _M.close(self, opts)
    opts = opts or {}
    self._closed = true
    if opts.graceful then
        -- 优雅关闭：等待所有任务完成
        self:wait(function()
            self._running = {}
            self._pending = {}
        end)
    else
        -- 强制关闭
        for _, task in ipairs(self._running) do
            task:cancel()
        end
        self._running = {}
        self._pending = {}
    end
end
--- 重置池
---@param self
function _M.reset(self)
    self:close({graceful = true})
    self._closed = false
    self._semaphore._permits = self._size
    self._semaphore._waiters = {}
end
--============================================================================
-- 批量操作
--============================================================================
--- 批量提交任务
---@param self
---@param tasks table 任务数组
---@param callback function(results) 所有任务完成回调
function _M.batch(self, tasks, callback)
    local results = {}
    local count = #tasks
    local completed = 0
    if count == 0 then
        if callback then callback({}) end
        return
    end
    for i, task in ipairs(tasks) do
        self:submit(task, function(err, result)
            results[i] = {err = err, result = result}
            completed = completed + 1
            if completed >= count and callback then
                callback(results)
            end
        end)
    end
end
--- 限流提交
---@param self
---@param tasks table 任务数组
---@param limit number 并发限制
---@param callback function(results) 完成回调
function _M.throttle(self, tasks, limit, callback)
    local results = {}
    local index = 1
    local completed = 0
    local total = #tasks
    local function run_next()
        if index > total then
            return
        end
        local current = index
        index = index + 1
        self:submit(tasks[current], function(err, result)
            results[current] = {err = err, result = result}
            completed = completed + 1
            if completed >= total and callback then
                callback(results)
            else
                run_next()
            end
        end)
    end
    -- 启动初始并发
    for _ = 1, math.min(limit, total) do
        run_next()
    end
end
--============================================================================
-- 模块信息
--============================================================================
function _M.version()
    return "1.0.0"
end
return _M
