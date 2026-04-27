--[[
    LuaLanes Backend
    LuaLains 多线程后端实现
    @module xiyuan.platform.async.lanes
    @version 1.0.0
    特点:
    - 真正的并行执行 (多线程)
    - 适合 CPU 密集型任务
    - 隔离的内存空间
    - 独立的 Lua 状态
]]
local _M = {}
--============================================================================
-- 依赖检查
--============================================================================
local lanes_ok, lanes = pcall(require, "lanes")
if not lanes_ok then
    error("LuaLanes 后端需要 lanes 依赖")
end
-- 配置 lanes
lanes.configure({
    on_error = function(err)
        print("Lane error: " .. tostring(err))
    end
})
--============================================================================
-- 任务定义
--============================================================================
--- 创建 lanes 任务
---@param fn function 任务函数
---@param ... any 初始参数
---@return table task 任务对象
function _M.task(fn, ...)
    local args = {...}
    local callbacks = {}
    -- 生成唯一 ID
    local task_id = tostring({}):sub(8)
    return {
        _id = task_id,
        _lane = nil,
        _status = "pending",
        _result = nil,
        _error = nil,
        _callbacks = callbacks,
        --- 启动任务
        ---@param self
        run = function(self, callback)
            if self._status == "done" then
                if callback then callback(nil, self._result) end
                return
            elseif self._status == "error" then
                if callback then callback(self._error, nil) end
                return
            end
            if callback then
                table.insert(self._callbacks, callback)
            end
            -- 创建 lane
            local gen, err = pcall(lanes.gen, fn)
            if not gen then
                self._status = "error"
                self._error = "Failed to create lane: " .. tostring(err)
                for _, cb in ipairs(self._callbacks) do
                    cb(self._error, nil)
                end
                return
            end
            self._status = "running"
            self._lane = gen(table.unpack(args))
            -- 等待结果
            self._lane:join()
            local ok, val
            if self._lane.status then
                ok, val = true, self._lane:status()
            else
                ok, val = false, "unknown status"
            end
            if ok then
                self._status = "done"
                self._result = val
            else
                self._status = "error"
                self._error = tostring(val)
            end
            -- 通知回调
            for _, cb in ipairs(self._callbacks) do
                if self._status == "done" then
                    cb(nil, self._result)
                else
                    cb(self._error, nil)
                end
            end
        end,
        --- 异步等待任务完成
        ---@param self
        ---@param callback function(err, result)
        await = function(self, callback)
            self:run(callback)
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
        --- 取消任务 (如果还在运行)
        ---@param self
        cancel = function(self)
            if self._status == "pending" or self._status == "running" then
                self._status = "error"
                self._error = "cancelled"
                -- lanes 不支持直接取消，只能标记状态
                for _, cb in ipairs(self._callbacks) do
                    cb(self._error, nil)
                end
            end
        end,
        --- 等待 lane 完成
        ---@param self
        ---@param timeout number|nil 超时时间
        ---@return boolean 是否成功
        wait = function(self, timeout)
            timeout = timeout or -1
            if self._lane then
                self._lane:join(timeout)
                return self._lane.status
            end
            return true
        end,
    }
end
--============================================================================
-- Lanes 线程池
--============================================================================
--- 创建 lanes 线程池
---@param size number 池大小 (线程数)
---@param opts table|nil 选项
---@return table pool 池对象
function _M.pool(size, _)
    size = size or 4
    local pool = {
        _size = size,
        _lanes = {},          -- 可用的 lanes
        _busy_lanes = {},     -- 忙碌的 lanes
        _pending = {},        -- 等待的任务
        _running = {},        -- 运行中的任务
        _closed = false,
        --- 初始化 lanes
        ---@param self
        _init_lanes = function(self)
            for i = 1, self._size do
                table.insert(self._lanes, {
                    id = i,
                    busy = false,
                    task = nil,
                })
            end
        end,
        --- 获取空闲的 lane
        ---@param self
        ---@return table|nil
        _get_free_lane = function(self)
            for _, lane in ipairs(self._lanes) do
                if not lane.busy then
                    return lane
                end
            end
            return nil
        end,
        --- 提交任务
        ---@param self
        ---@param task table 任务对象
        ---@param callback function 完成回调
        submit = function(self, task, callback)
            if self._closed then
                if callback then
                    callback("Pool is closed", nil)
                end
                return
            end
            local wrapped_task = type(task) == "function" and _M.task(task) or task
            table.insert(self._running, wrapped_task)
            -- 获取空闲 lane 或加入等待队列
            local lane = self:_get_free_lane()
            if lane then
                self:_execute_on_lane(lane, wrapped_task, callback)
            else
                table.insert(self._pending, {
                    task = wrapped_task,
                    callback = callback,
                })
            end
        end,
        --- 在 lane 上执行任务
        ---@param self
        ---@param lane table
        ---@param task table
        ---@param callback function
        _execute_on_lane = function(self, lane, task, callback)
            lane.busy = true
            lane.task = task
            -- 使用 lanes.linda 进行通信
            task:await(function(err, result)
                -- 从运行中移除
                for i, t in ipairs(self._running) do
                    if t == task then
                        table.remove(self._running, i)
                        break
                    end
                end
                lane.busy = false
                lane.task = nil
                -- 执行回调
                if callback then
                    callback(err, result)
                end
                -- 处理等待队列
                if #self._pending > 0 then
                    local next_item = table.remove(self._pending, 1)
                    self:_execute_on_lane(lane, next_item.task, next_item.callback)
                end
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
                    os.execute("sleep 0.01")
                    check_done()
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
        --- 获取忙碌的 lane 数
        ---@param self
        ---@return number
        busy_count = function(self)
            local count = 0
            for _, lane in ipairs(self._lanes) do
                if lane.busy then count = count + 1 end
            end
            return count
        end,
        --- 获取空闲的 lane 数
        ---@param self
        ---@return number
        free_count = function(self)
            return self._size - self:busy_count()
        end,
        --- 关闭池
        ---@param self
        close = function(self)
            self._closed = true
            -- 等待所有任务完成
            self:wait(function()
                -- 清理 lanes (lanes 会自动清理)
                self._lanes = {}
                self._pending = {}
                self._running = {}
            end)
        end,
    }
    pool:_init_lanes()
    return pool
end
--============================================================================
-- 辅助函数
--============================================================================
--- 使用 lanes 延迟执行
---@param seconds number 延迟时间
---@param callback function
function _M.delay(seconds, callback)
    seconds = seconds or 0
    -- 创建后台 lane 执行延迟
    local wake_time = os.time() + seconds
    local gen = lanes.gen(function(target_time)
        local now = os.time()
        while now < target_time do
            -- busy wait (在独立线程中)
            for _ = 1, 1000000 do end
            now = os.time()
        end
        return true
    end)
    local async_lane = gen(wake_time)
    return {
        _lane = async_lane,
        run = function()
            async_lane:join()
            if callback then callback() end
        end,
        cancel = function()
            -- lanes 不支持取消
        end,
    }
end
--- 睡眠 (在当前线程阻塞)
---@param seconds number
function _M.sleep(seconds)
    -- lanes 的 sleep 是在独立线程中
    -- 这里使用简单的方式
    local start = os.clock()
    while os.clock() - start < seconds do end
end
--- 并行执行多个函数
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
    end
end
--============================================================================
-- Linda 共享内存 (进程间通信)
--============================================================================
--- 创建 Linda 通道
---@param key string 键名
---@return table linda Linda 对象
function _M.linda(key)
    key = key or "default"
    local linda = lanes.linda(key)
    return {
        _linda = linda,
        --- 发送数据
        ---@param self
        ---@param channel string 通道名
        ---@param data any 数据
        send = function(self, channel, data)
            self._linda:send(channel, data)
        end,
        --- 接收数据
        ---@param self
        ---@param channel string 通道名
        ---@param timeout number|nil 超时
        ---@return any data
        receive = function(self, channel, timeout)
            timeout = timeout or -1
            return self._linda:receive(timeout, channel)
        end,
        --- 设置值
        ---@param self
        ---@param k string 键
        ---@param value any 值
        set = function(self, k, value)
            self._linda:set(k, value)
        end,
        --- 获取值
        ---@param self
        ---@param k string 键
        ---@return any
        get = function(self, k)
            return self._linda:get(k)
        end,
        --- 删除键
        ---@param self
        ---@param k string 键
        cancel = function(self, k)
            self._linda:cancel(k)
        end,
    }
end
--============================================================================
-- 模块信息
--============================================================================
function _M.version()
    return "1.0.0"
end
function _M.backend_name()
    return "lanes"
end
return _M
