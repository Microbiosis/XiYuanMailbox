--[[
    Queue Management Module (Lua 5.5)
    队列管理模块 (Lua 5.5)

    Provides task queue and message queue functionality
    提供任务队列和消息队列功能

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - goto 语句 - 简化控制流
]]
local _M = {}
-- 默认配置
local default_config = {
    max_size = 1000,
    retry_count = 3,
    retry_delay = 60,
    persist = false,
    persist_path = "./queue"
}
-- 队列存储
local queues = {}
--============================================
-- Queue Class / 队列类
--============================================
local Queue = {}
Queue.__index = Queue
--[[
    创建新的队列
    @param name string 队列名称
    @param opts table 配置选项
    @return table 队列对象
]]
function _M.new(name, opts)
    local instance = setmetatable({}, Queue)
    instance.name = name
    -- Lua 5.5: table.create 预分配
    instance.items = {}
    instance.config = {}

    for k, v in pairs(default_config) do
        instance.config[k] = v
    end

    if opts then
        for k, v in pairs(opts) do
            instance.config[k] = v
        end
    end

    instance.process_handler = nil
    instance.error_handler = nil
    instance.running = false
    instance.processed = 0
    instance.failed = 0

    return instance
end
--[[
    添加任务到队列
    @param task any 任务数据
    @return boolean 是否成功
]]
function Queue:push(task)
    if #self.items >= self.config.max_size then
        return false, "队列已满"
    end

    -- Lua 5.5: table.create 预分配
    local item = {}
    item.data = task
    item.attempts = 0
    item.added_at = os.time()
    item.last_attempt = nil
    item.id = _M.generate_id()

    self.items[#self.items + 1] = item

    if self.config.persist then
        _M.persist_queue(self)
    end

    return true
end
--[[
    获取任务
    @return any|nil 任务数据
]]
function Queue:pop()
    if #self.items == 0 then return nil end
    local item = table.remove(self.items, 1)
    return item.data, item
end
--[[
    查看任务 (不删除)
    @return any|nil 任务数据
]]
function Queue:peek()
    if #self.items == 0 then return nil end
    return self.items[1].data
end
--[[
    获取队列大小
    @return number 队列大小
]]
function Queue:size()
    return #self.items
end
--[[
    清空队列
]]
function Queue:clear()
    -- Lua 5.5: table.create 重置
    self.items = {}

    if self.config.persist then
        _M.persist_queue(self)
    end
end
--[[
    设置处理函数
    @param handler function 处理函数
]]
function Queue:process(handler)
    self.process_handler = handler
end
--[[
    设置错误处理函数
    @param handler function 错误处理函数
]]
function Queue:on_error(handler)
    self.error_handler = handler
end
--[[
    启动队列处理
]]
function Queue:start()
    self.running = true
end
--[[
    停止队列处理
]]
function Queue:stop()
    self.running = false
end
--[[
    检查项目是否应被跳过
    @param item table 队列项
    @param self table Queue实例
    @return boolean, string 是否跳过, 跳过原因
]]
local function should_skip_item(item, self)
    -- 检查重试次数
    if item.attempts >= self.config.retry_count then
        return true, "max_retries"
    end

    -- 检查重试延迟
    if item.last_attempt then
        local elapsed = os.time() - item.last_attempt
        if elapsed < self.config.retry_delay then
            return true, "retry_delay"
        end
    end

    return false, nil
end
--[[
    处理队列中的所有任务
    @return number 处理数量
    @return number 失败数量
]]
function Queue:process_all()
    if not self.process_handler then
        return 0, 0
    end

    local processed = 0
    local failed = 0

    while #self.items > 0 and self.running do
        local item = self.items[1]

        -- 检查是否应跳过
        local should_skip, skip_reason = should_skip_item(item, self)

        if should_skip then
            if skip_reason == "max_retries" then
                -- 处理超过最大重试次数的情况
                table.remove(self.items, 1)
                failed = failed + 1
                self.failed = self.failed + 1
                if self.error_handler then
                    self.error_handler(item.data, "超过最大重试次数")
                end
            end
            -- retry_delay 情况下直接 break
            break
        end

        -- 处理项目
        table.remove(self.items, 1)
        item.attempts = item.attempts + 1
        item.last_attempt = os.time()

        local success, result = pcall(self.process_handler, item.data)

        if success then
            processed = processed + 1
            self.processed = self.processed + 1
        else
            -- 处理失败，将项目重新放回队列
            table.insert(self.items, item)
            if self.error_handler then
                self.error_handler(item.data, result)
            end
        end
    end

    return processed, failed
end
--[[
    获取队列状态
    @return table 状态信息
]]
function Queue:get_status()
    return {
        name = self.name,
        size = #self.items,
        running = self.running,
        processed = self.processed,
        failed = self.failed
    }
end
--============================================
-- Utility Functions / 工具函数
--============================================
--[[
    生成唯一ID
    @return string 唯一ID
]]
function _M.generate_id()
    -- Lua 5.5: 使用 time 和随机数组合
    return string.format("%x-%x-%x",
        os.time(),
        math.random(0, 0xFFFF),
        math.random(0, 0xFFFF))
end
--[[
    持久化队列
    @param queue table 队列对象
]]
function _M.persist_queue(_)
    -- 简化实现
end
--[[
    注册队列
    @param name string 队列名称
    @param opts table 配置选项
    @return table 队列对象
]]
function _M.register(name, opts)
    local queue = _M.new(name, opts)
    queues[name] = queue
    return queue
end
--[[
    获取队列
    @param name string 队列名称
    @return table|nil 队列对象
]]
function _M.get(name)
    return queues[name]
end
--============================================
-- Module Export / 模块导出
--============================================
_M.Queue = Queue
return _M
