--[[
    协程调度器
    管理协程的执行和调度

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local scheduler = {
    running = false,
    coroutines = {},
    timers = {},
    next_id = 1,
}
--[[
    启动调度器
]]
function _M.start()
    if _M.running then
        return
    end

    _M.running = true

    -- 创建调度循环
    local main_co = coroutine.create(function()
        while _M.running do
            scheduler:_tick()
            coroutine.yield()
        end
    end)

    _M.main = main_co
end
--[[
    停止调度器
]]
function _M.stop()
    _M.running = false
    _M.coroutines = {}
    _M.timers = {}
end
--[[
    调度协程
    @param co thread 协程
]]
function _M.schedule(co)
    table.insert(_M.coroutines, co)
end
--[[
    调度延迟任务
    @param fn function 任务函数
    @param delay number 延迟时间（秒）
    @param callback function 回调函数
    @return number 定时器ID
]]
function _M.schedule_delay(fn, delay, callback)
    local id = _M.next_id
    _M.next_id = _M.next_id + 1

    _M.timers[id] = {
        fn = fn,
        callback = callback,
        delay = delay,
        start_time = os.clock(),
        type = "delay",
    }

    return id
end
--[[
    调度间隔任务
    @param fn function 任务函数
    @param interval number 间隔时间（秒）
    @param callback function 回调函数
    @return number 定时器ID
]]
function _M.schedule_interval(fn, interval, callback)
    local id = _M.next_id
    _M.next_id = _M.next_id + 1

    _M.timers[id] = {
        fn = fn,
        callback = callback,
        interval = interval,
        last_time = os.clock(),
        type = "interval",
    }

    return id
end
--[[
    取消定时器
    @param id number 定时器ID
    @return boolean 是否成功
]]
function _M.cancel(id)
    if _M.timers[id] then
        _M.timers[id] = nil
        return true
    end
    return false
end
--[[
    每帧更新
]]
function _M._tick()
    -- 处理定时器
    local current_time = os.clock()
    local to_remove = {}

    for id, timer in pairs(_M.timers) do
        if timer.type == "delay" then
            if current_time - timer.start_time >= timer.delay then
                local ok, err = pcall(timer.fn)
                if timer.callback then
                    timer.callback(ok, err)
                end
                table.insert(to_remove, id)
            end
        elseif timer.type == "interval" then
            if current_time - timer.last_time >= timer.interval then
                timer.last_time = current_time
                local ok, err = pcall(timer.fn)
                if timer.callback then
                    timer.callback(ok, err)
                end
            end
        end
    end

    -- 移除已完成的定时器
    for _, id in ipairs(to_remove) do
        _M.timers[id] = nil
    end

    -- 处理协程
    local to_remove_co = {}

    for i, co in ipairs(_M.coroutines) do
        if coroutine.status(co) == "dead" then
            table.insert(to_remove_co, i)
        elseif coroutine.status(co) == "suspended" then
            local ok, err = coroutine.resume(co)
            if not ok then
                print("协程执行错误: " .. tostring(err))
                table.insert(to_remove_co, i)
            end
        end
    end

    -- 移除已完成的协程
    for i = #to_remove_co, 1, -1 do
        table.remove(_M.coroutines, to_remove_co[i])
    end
end
--[[
    创建睡眠函数
    @param seconds number 睡眠时间
]]
function _M.sleep(seconds)
    local start = os.clock()
    while os.clock() - start < seconds do
        coroutine.yield()
    end
end
--[[
    创建异步等待函数
    @param condition function 条件函数
    @param timeout number 超时时间
    @return boolean, err 是否成功
]]
function _M.wait_for(condition, timeout)
    local start = os.time()

    while not condition() do
        if timeout and os.time() - start >= timeout then
            return false, "等待超时"
        end
        coroutine.yield()
    end

    return true
end
--[[
    让出执行权
]]
function _M.yield()
    coroutine.yield()
end
--[[
    获取调度器状态
    @return table 状态信息
]]
function _M.status()
    return {
        running = _M.running,
        coroutines = #_M.coroutines,
        timers = #(_M.timers),
    }
end
--[[
    等待所有协程完成
]]
function _M.wait_all()
    while #_M.coroutines > 0 do
        coroutine.yield()
    end
end
--[[
    创建信号量
    @param count number 初始计数
    @return table 信号量对象
]]
function _M.semaphore(count)
    local sem = {
        count = count,
        waiting = {},
    }

    function sem:acquire()
        if self.count > 0 then
            self.count = self.count - 1
            return true
        end

        -- 加入等待队列
        table.insert(self.waiting, coroutine.running())
        coroutine.yield()
        return true
    end

    function sem:release()
        self.count = self.count + 1

        if #self.waiting > 0 then
            local co = table.remove(self.waiting, 1)
            self.count = self.count - 1
            _M.schedule(co)
        end
    end

    return sem
end
--[[
    创建互斥锁
    @return table 互斥锁对象
]]
function _M.mutex()
    local mutex = {
        locked = false,
        owner = nil,
        waiting = {},
    }

    function mutex:lock()
        if not self.locked then
            self.locked = true
            self.owner = coroutine.running()
            return true
        end

        table.insert(self.waiting, coroutine.running())
        coroutine.yield()
        return true
    end

    function mutex:unlock()
        if self.owner == coroutine.running() then
            self.locked = false
            self.owner = nil

            if #self.waiting > 0 then
                local co = table.remove(self.waiting, 1)
                self.locked = true
                self.owner = co
                _M.schedule(co)
            end
        end
    end

    function mutex:try_lock()
        if not self.locked then
            self.locked = true
            self.owner = coroutine.running()
            return true
        end
        return false
    end

    return mutex
end
--[[
    创建屏障
    @param count number 等待数量
    @return table 屏障对象
]]
function _M.barrier(count)
    local barrier = {
        count = count,
        waiting = 0,
        waiting_list = {},
    }

    function barrier:wait()
        self.waiting = self.waiting + 1

        if self.waiting >= self.count then
            -- 唤醒所有等待的协程
            for _, co in ipairs(self.waiting_list) do
                _M.schedule(co)
            end
            self.waiting = 0
            self.waiting_list = {}
        else
            table.insert(self.waiting_list, coroutine.running())
            coroutine.yield()
        end

        return true
    end

    return barrier
end
return _M
