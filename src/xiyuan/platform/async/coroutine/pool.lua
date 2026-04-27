--[[
    协程池
    用于IO密集型异步任务

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local scheduler = require("xiyuan.platform.async.coroutine.scheduler")
local _M = {}
_M.__index = _M
--[[
    创建新的协程池
    @param size number 最大并发数
    @return table 协程池对象
]]
function _M.new(size)
    size = size or 10

    local self = setmetatable({
        size = size,
        running = 0,
        waiting = {},
        tasks = {},
        paused = false,
    }, _M)

    -- 启动调度器
    scheduler.start()

    return self
end
--[[
    提交任务到协程池
    @param task_obj table 任务对象
    @param callback function 回调函数
]]
function _M:submit(task_obj, callback)
    -- 如果池已满，加入等待队列
    if self.running >= self.size and not self.paused then
        table.insert(self.waiting, {
            task = task_obj,
            callback = callback,
        })
        return
    end

    -- 执行任务
    self:_run_task(task_obj, callback)
end
--[[
    运行任务
]]
function _M:_run_task(task_obj, callback)
    self.running = self.running + 1

    local co = coroutine.create(function()
        local ok, result = pcall(task_obj.fn)

        -- 执行回调
        if callback then
            if ok then
                callback(nil, result)
            else
                callback(result, nil)
            end
        end

        -- 任务完成，处理下一个
        self.running = self.running - 1
        self:_process_next()
    end)

    -- 将协程注册到调度器
    scheduler.schedule(co)
end
--[[
    处理等待队列中的下一个任务
]]
function _M:_process_next()
    if #self.waiting > 0 and self.running < self.size then
        local item = table.remove(self.waiting, 1)
        self:_run_task(item.task, item.callback)
    end
end
--[[
    暂停协程池
]]
function _M:pause()
    self.paused = true
end
--[[
    恢复协程池
]]
function _M:resume()
    self.paused = false
    self:_process_next()
end
--[[
    清空等待队列
]]
function _M:clear()
    self.waiting = {}
end
--[[
    获取状态
    @return table 状态信息
]]
function _M:status()
    return {
        size = self.size,
        running = self.running,
        waiting = #self.waiting,
        paused = self.paused,
    }
end
--[[
    等待所有任务完成
    @param timeout number 超时时间
    @return boolean 是否全部完成
]]
function _M:wait(timeout)
    local start = os.time()

    while self.running > 0 or #self.waiting > 0 do
        if timeout and os.time() - start >= timeout then
            return false
        end
        coroutine.yield()
    end

    return true
end
--[[
    关闭协程池
]]
function _M:shutdown()
    self.paused = true
    self.waiting = {}

    -- 等待正在运行的任务完成
    while self.running > 0 do
        coroutine.yield()
    end

    scheduler.stop()
end
return _M
