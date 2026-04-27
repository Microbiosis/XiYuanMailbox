--[[
    协程通道
    用于协程间的通信和同步

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {}
local channel = _M
--[[
    创建通道
    @param buffer_size number 缓冲区大小，0表示无缓冲
    @return table 通道对象
]]
function _M.new(buffer_size)
    buffer_size = buffer_size or 0

    local ch = {
        buffer = {},
        buffer_size = buffer_size,
        senders = {},
        receivers = {},
        closed = false,
    }

    setmetatable(ch, { __index = channel })

    return ch
end
--[[
    发送数据
    @param value any 要发送的值
    @param timeout number 超时时间（秒）
    @return boolean, err 是否成功
]]
function channel:send(value, timeout)
    if self.closed then
        return false, "通道已关闭"
    end

    -- 如果有等待的接收者，直接传递
    if #self.receivers > 0 then
        local receiver = table.remove(self.receivers, 1)
        receiver.value = value
        -- 恢复接收者协程
        local ok, err = coroutine.resume(receiver.co)
        if not ok then
            return false, err
        end
        return true
    end

    -- 如果缓冲区未满，添加到缓冲区
    if #self.buffer < self.buffer_size then
        table.insert(self.buffer, value)
        return true
    end

    -- 如果是无缓冲通道，需要等待接收者
    if self.buffer_size == 0 then
        local current = coroutine.running()
        table.insert(self.senders, {
            co = current,
            value = value,
        })

        if timeout then
            local start = os.time()
            while #self.receivers == 0 do
                if os.time() - start >= timeout then
                    -- 超时，从发送队列移除
                    for i, sender in ipairs(self.senders) do
                        if sender.co == current then
                            table.remove(self.senders, i)
                            break
                        end
                    end
                    return false, "发送超时"
                end
                coroutine.yield()
            end
        else
            coroutine.yield()
        end

        return true
    end

    -- 缓冲区已满，等待
    local current = coroutine.running()
    table.insert(self.senders, {
        co = current,
        value = value,
    })

    if timeout then
        local start = os.time()
        while #self.buffer >= self.buffer_size do
            if os.time() - start >= timeout then
                for i, sender in ipairs(self.senders) do
                    if sender.co == current then
                        table.remove(self.senders, i)
                        break
                    end
                end
                return false, "发送超时"
            end
            coroutine.yield()
        end
    else
        coroutine.yield()
    end

    return true
end
--[[
    接收数据
    @param timeout number 超时时间（秒）
    @return any, err 接收到的值
]]
function channel:recv(timeout)
    if #self.buffer > 0 then
        return table.remove(self.buffer, 1)
    end

    if self.closed and #self.buffer == 0 then
        return nil, "通道已关闭"
    end

    -- 如果有等待的发送者，直接获取值
    if #self.senders > 0 then
        local sender = table.remove(self.senders, 1)
        -- 恢复发送者协程
        if coroutine.status(sender.co) ~= "dead" then
            coroutine.resume(sender.co)
        end
        return sender.value
    end

    -- 等待数据
    local current = coroutine.running()
    table.insert(self.receivers, {
        co = current,
        value = nil,
    })

    if timeout then
        local start = os.time()
        while #self.buffer == 0 and #self.senders == 0 do
            if self.closed then
                -- 从接收队列移除
                for i, receiver in ipairs(self.receivers) do
                    if receiver.co == current then
                        table.remove(self.receivers, i)
                        break
                    end
                end
                return nil, "通道已关闭"
            end

            if os.time() - start >= timeout then
                for i, receiver in ipairs(self.receivers) do
                    if receiver.co == current then
                        table.remove(self.receivers, i)
                        break
                    end
                end
                return nil, "接收超时"
            end
            coroutine.yield()
        end
    else
        coroutine.yield()
    end

    -- 再次尝试获取数据
    if #self.buffer > 0 then
        return table.remove(self.buffer, 1)
    end

    if #self.senders > 0 then
        local sender = table.remove(self.senders, 1)
        if coroutine.status(sender.co) ~= "dead" then
            coroutine.resume(sender.co)
        end
        return sender.value
    end

    return nil, "未知错误"
end
--[[
    非阻塞发送
    @param value any 要发送的值
    @return boolean, err 是否成功
]]
function channel:try_send(value)
    return self:send(value, 0)
end
--[[
    非阻塞接收
    @return any, err 接收到的值
]]
function channel:try_recv()
    return self:recv(0)
end
--[[
    关闭通道
]]
function channel:close()
    self.closed = true

    -- 唤醒所有等待的协程
    for _, sender in ipairs(self.senders) do
        if coroutine.status(sender.co) ~= "dead" then
            coroutine.resume(sender.co)
        end
    end
    self.senders = {}

    for _, receiver in ipairs(self.receivers) do
        if coroutine.status(receiver.co) ~= "dead" then
            coroutine.resume(receiver.co)
        end
    end
    self.receivers = {}
end
--[[
    检查通道是否为空
    @return boolean
]]
function channel:is_empty()
    return #self.buffer == 0 and #self.senders == 0
end
--[[
    检查通道是否已关闭
    @return boolean
]]
function channel:is_closed()
    return self.closed
end
--[[
    获取缓冲区大小
    @return number
]]
function channel:size()
    return #self.buffer
end
--[[
    获取等待的发送者数量
    @return number
]]
function channel:pending_senders()
    return #self.senders
end
--[[
    获取等待的接收者数量
    @return number
]]
function channel:pending_receivers()
    return #self.receivers
end
--[[
    创建选择器（类似Go的select）
    @param cases table 案例列表 {{send = {channel, value}} 或 {recv = channel}}
    @param default function 默认处理函数
    @return any, err 执行结果
]]
function _M.select(cases, default)
    -- 收集可用的操作
    local available = {}

    for i, case in ipairs(cases) do
        if case.send then
            local ch = case.send[1]
            if not ch.closed and (#ch.buffer < ch.buffer_size or ch.buffer_size == 0) then
                table.insert(available, { type = "send", index = i, channel = ch, value = case.send[2] })
            end
        elseif case.recv then
            local ch = case.recv
            if not ch:is_empty() then
                table.insert(available, { type = "recv", index = i, channel = ch })
            end
        end
    end

    -- 如果有可用操作，随机选择一个执行
    if #available > 0 then
        local chosen = available[math.random(1, #available)]

        if chosen.type == "send" then
            local ok, err = chosen.channel:send(chosen.value)
            return chosen.index, ok, err
        else
            local value, err = chosen.channel:recv()
            return chosen.index, value, err
        end
    end

    -- 如果有默认处理，执行默认
    if default then
        default()
        return 0, nil, nil
    end

    -- 等待任意一个操作可用
    local current = coroutine.running()
    local wait_list = {}

    for i, case in ipairs(cases) do
        if case.send then
            table.insert(case.send[1].senders, { co = current, value = case.send[2], index = i })
            table.insert(wait_list, case.send[1])
        elseif case.recv then
            table.insert(case.recv.receivers, { co = current, index = i })
            table.insert(wait_list, case.recv)
        end
    end

    coroutine.yield()

    -- 检查哪个操作成功了
    for _, case in ipairs(cases) do
        if case.send then
            for i, sender in ipairs(case.send[1].senders) do
                if sender.co == current then
                    table.remove(case.send[1].senders, i)
                    return sender.index, true, nil
                end
            end
        elseif case.recv then
            for _, receiver in ipairs(case.recv.receivers) do
                if receiver.co == current then
                    if #case.recv.buffer > 0 then
                        return receiver.index, table.remove(case.recv.buffer, 1), nil
                    end
                end
            end
        end
    end

    return nil, nil, "选择失败"
end
--[[
    创建通道对（用于两个协程间的双向通信）
    @param buffer_size number 缓冲区大小
    @return table, table 两个通道对象
]]
function _M.pair(buffer_size)
    local ch1 = _M.new(buffer_size)
    local ch2 = _M.new(buffer_size)
    return ch1, ch2
end
--[[
    创建广播通道（一个发送者，多个接收者）
    @param buffer_size number 每个接收者的缓冲区大小
    @return table 广播通道
]]
function _M.broadcast(buffer_size)
    local bc = {
        subscribers = {},
        buffer_size = buffer_size or 1,
        closed = false,
    }

    function bc:subscribe()
        local ch = _M.new(self.buffer_size)
        table.insert(self.subscribers, ch)
        return ch
    end

    function bc:unsubscribe(ch)
        for i, sub in ipairs(self.subscribers) do
            if sub == ch then
                table.remove(self.subscribers, i)
                return true
            end
        end
        return false
    end

    function bc:broadcast(value)
        for _, sub in ipairs(self.subscribers) do
            sub:send(value)
        end
    end

    function bc:close()
        self.closed = true
        for _, sub in ipairs(self.subscribers) do
            sub:close()
        end
    end

    function bc:subscriber_count()
        return #self.subscribers
    end

    return bc
end
return _M
