--[[
    任务模块
    统一的任务抽象

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {}
_M.__index = _M
--[[
    创建新任务
    @param fn function 任务函数
    @param opts table 可选参数
    @return table 任务对象
]]
function _M.new(fn, opts)
    opts = opts or {}

    local self = setmetatable({
        fn = fn,
        id = _M._generate_id(),
        name = opts.name,
        type = opts.type or "normal",
        cpu_intensive = opts.cpu_intensive or false,
        timeout = opts.timeout,
        retries = opts.retries or 0,
        priority = opts.priority or 0,
        metadata = opts.metadata or {},
        state = "pending",  -- pending, running, completed, failed
        result = nil,
        error = nil,
        start_time = nil,
        end_time = nil,
    }, task)

    return self
end
--[[
    生成唯一ID
]]
local id_counter = 0
function _M._generate_id()
    id_counter = id_counter + 1
    return string.format("task_%s_%d", os.date("%Y%m%d%H%M%S"), id_counter)
end
--[[
    获取任务ID
    @return string
]]
function _M:id()
    return self.id
end
--[[
    获取任务名称
    @return string
]]
function _M:name()
    return self.name or self.id
end
--[[
    获取任务类型
    @return string
]]
function _M:type()
    return self.type
end
--[[
    检查是否为CPU密集型任务
    @return boolean
]]
function _M:is_cpu_intensive()
    return self.cpu_intensive
end
--[[
    检查是否为IO密集型任务
    @return boolean
]]
function _M:is_io_intensive()
    return not self.cpu_intensive
end
--[[
    获取任务状态
    @return string
]]
function _M:status()
    return self.state
end
--[[
    获取任务结果
    @return any
]]
function _M:result()
    return self.result
end
--[[
    获取任务错误
    @return string
]]
function _M:error()
    return self.error
end
--[[
    获取执行时间（秒）
    @return number|nil
]]
function _M:duration()
    if self.start_time and self.end_time then
        return self.end_time - self.start_time
    elseif self.start_time then
        return os.time() - self.start_time
    end
    return nil
end
--[[
    获取元数据
    @param key string 键名
    @return any
]]
function _M:metadata(key)
    if key then
        return self.metadata[key]
    end
    return self.metadata
end
--[[
    设置元数据
    @param key string 键名
    @param value any 值
    @return self
]]
function _M:set_metadata(key, value)
    self.metadata[key] = value
    return self
end
--[[
    标记任务开始执行
]]
function _M:_start()
    self.state = "running"
    self.start_time = os.time()
end
--[[
    标记任务完成
    @param result any 结果
]]
function _M:_complete(result)
    self.state = "completed"
    self.result = result
    self.end_time = os.time()
end
--[[
    标记任务失败
    @param err string 错误信息
]]
function _M:_fail(err)
    self.state = "failed"
    self.error = err
    self.end_time = os.time()
end
--[[
    重置任务状态
]]
function _M:_reset()
    self.state = "pending"
    self.result = nil
    self.error = nil
    self.start_time = nil
    self.end_time = nil
end
--[[
    检查是否已完成
    @return boolean
]]
function _M:is_completed()
    return self.state == "completed"
end
--[[
    检查是否失败
    @return boolean
]]
function _M:is_failed()
    return self.state == "failed"
end
--[[
    检查是否正在运行
    @return boolean
]]
function _M:is_running()
    return self.state == "running"
end
--[[
    检查是否等待执行
    @return boolean
]]
function _M:is_pending()
    return self.state == "pending"
end
--[[
    转换为可序列化的表
    @return table
]]
function _M:serialize()
    return {
        id = self.id,
        name = self.name,
        type = self.type,
        cpu_intensive = self.cpu_intensive,
        timeout = self.timeout,
        retries = self.retries,
        priority = self.priority,
        metadata = self.metadata,
        state = self.state,
        result = self.result,
        error = self.error,
        start_time = self.start_time,
        end_time = self.end_time,
    }
end
--[[
    从序列化数据恢复任务
    @param data table 序列化数据
    @param fn function 任务函数（可选）
    @return table 任务对象
]]
function _M.deserialize(data, fn)
    local self = _M.new(fn or function() end, {
        name = data.name,
        type = data.type,
        cpu_intensive = data.cpu_intensive,
        timeout = data.timeout,
        retries = data.retries,
        priority = data.priority,
        metadata = data.metadata,
    })

    self.id = data.id
    self.state = data.state
    self.result = data.result
    self.error = data.error
    self.start_time = data.start_time
    self.end_time = data.end_time

    return self
end
--[[
    创建IO密集型任务（快捷方式）
    @param fn function 任务函数
    @param opts table 可选参数
    @return table 任务对象
]]
function _M.io(fn, opts)
    opts = opts or {}
    opts.cpu_intensive = false
    opts.type = "io"
    return _M.new(fn, opts)
end
--[[
    创建CPU密集型任务（快捷方式）
    @param fn function 任务函数
    @param opts table 可选参数
    @return table 任务对象
]]
function _M.cpu(fn, opts)
    opts = opts or {}
    opts.cpu_intensive = true
    opts.type = "cpu"
    return _M.new(fn, opts)
end
--[[
    创建延迟任务
    @param fn function 任务函数
    @param delay number 延迟时间（秒）
    @param opts table 可选参数
    @return table 任务对象
]]
function _M.delayed(fn, delay, opts)
    opts = opts or {}
    opts.timeout = delay
    return _M.new(fn, opts)
end
--[[
    创建可重试的任务
    @param fn function 任务函数
    @param retries number 重试次数
    @param opts table 可选参数
    @return table 任务对象
]]
function _M.retry(fn, retries, opts)
    opts = opts or {}
    opts.retries = retries
    return _M.new(fn, opts)
end
--[[
    组合多个任务
    @param tasks table 任务列表
    @return table 组合任务
]]
function _M.sequence(tasks)
    return _M.new(function()
        local results = {}
        for i, t in ipairs(tasks) do
            if _M.is(t) then
                results[i] = t.fn()
            elseif type(t) == "function" then
                results[i] = t()
            end
        end
        return results
    end, { name = "sequence" })
end
--[[
    检查对象是否为任务
    @param obj any 对象
    @return boolean
]]
function _M.is(obj)
    return getmetatable(obj) == task
end
return _M
