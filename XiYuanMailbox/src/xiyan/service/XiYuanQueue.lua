--[[
XiYuanQueue - 发送队列

汐源邮箱 - 潮汐之源，连接无限

管理邮件发送队列，支持延迟发送、重试、死信处理。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local setmetatable = setmetatable
local XiYuanQueue = {}
XiYuanQueue.__index = XiYuanQueue
XiYuanQueue.__name = "XiYuanQueue"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 队列类型
XiYuanQueue.TYPE = {
    OUTBOX = "outbox",         -- 发件箱
    DRAFT = "draft",           -- 草稿箱
    SCHEDULED = "scheduled",   -- 定时发送
    FAILED = "failed",         -- 失败队列
    DEAD_LETTER = "dead_letter", -- 死信队列
}

--- 状态
XiYuanQueue.STATUS = {
    PENDING = "pending",       -- 等待发送
    PROCESSING = "processing", -- 发送中
    SENT = "sent",             -- 已发送
    FAILED = "failed",         -- 发送失败
    CANCELLED = "cancelled",   -- 已取消
    DRAFT = "draft",           -- 草稿
}

--- 优先级
XiYuanQueue.PRIORITY = {
    LOW = 1,
    NORMAL = 5,
    HIGH = 8,
    URGENT = 10,
}

--- 默认配置
XiYuanQueue.DEFAULTS = {
    max_queue_size = 1000,
    max_retries = 3,
    retry_delay = 60,
    process_interval = 5,
    enable_dead_letter = true,
    dead_letter_after_retries = 3,
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class QueueItem
---@field id string 项目 ID
---@field queue_type string 队列类型
---@field status string 状态
---@field priority number 优先级
---@field mail table 邮件内容
---@field created_at number 创建时间
---@field updated_at number 更新时间
---@field scheduled_at number 计划发送时间
---@field processed_at number 处理时间
---@field retry_count number 重试次数
---@field last_error string|null 最后错误信息
---@field metadata table 元数据

---@class SendResult
---@field success boolean 是否成功
---@field message_id string|null 发送后的消息 ID
---@field error string|null 错误信息
---@field duration number 耗时

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建队列管理器 @en Create new instance
-- @tparam[opt] table options 配置 @en Create new instance
-- @treturn XiYuanQueue 队列管理器 @en Create new instance
--- 初始化队列 @en Initialize queue
function XiYuanQueue.new(options)
    local self = setmetatable({}, XiYuanQueue)

    self._options = {}
    for k, v in pairs(XiYuanQueue.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 各类型队列
    self._queues = {
        [XiYuanQueue.TYPE.OUTBOX] = {},
        [XiYuanQueue.TYPE.DRAFT] = {},
        [XiYuanQueue.TYPE.SCHEDULED] = {},
        [XiYuanQueue.TYPE.FAILED] = {},
        [XiYuanQueue.TYPE.DEAD_LETTER] = {},
    }

    -- 邮件发送器
    self._sender = nil

    -- 回调函数
    self._callbacks = {
        on_item_added = nil,
        on_item_sent = nil,
        on_item_failed = nil,
        on_item_cancelled = nil,
    }

    -- 统计
    self._stats = {
        total_sent = 0,
        total_failed = 0,
        total_cancelled = 0,
    }

    return self
end

------------------------------------------------------------------------------
-- 项目管理
------------------------------------------------------------------------------

--- 添加邮件到队列 @en Add
-- @tparam table mail 邮件 @en Add
-- @tparam string queue_type 队列类型 @en Add
-- @tparam[opt] table options 选项 @en Add
-- @treturn string 项目 ID @en Add
--- 添加到队列 @en Add to queue
function XiYuanQueue:add(mail, queue_type, options)
    queue_type = queue_type or XiYuanQueue.TYPE.OUTBOX
    options = options or {}

    -- 检查队列大小
    if #self._queues[queue_type] >= self._options.max_queue_size then
        return nil, "Queue is full"
    end

    local item = {
        id = options.id or self:_generate_id(),
        queue_type = queue_type,
        status = XiYuanQueue.STATUS.PENDING,
        priority = options.priority or XiYuanQueue.PRIORITY.NORMAL,
        mail = self:_normalize_mail(mail),
        created_at = os.time(),
        updated_at = os.time(),
        scheduled_at = options.scheduled_at or 0,
        processed_at = 0,
        retry_count = 0,
        last_error = nil,
        metadata = options.metadata or {},
    }

    -- 草稿默认状态
    if queue_type == XiYuanQueue.TYPE.DRAFT then
        item.status = XiYuanQueue.STATUS.DRAFT
    end

    -- 定时发送默认状态
    if queue_type == XiYuanQueue.TYPE.SCHEDULED and item.scheduled_at > os.time() then
        item.status = XiYuanQueue.STATUS.PENDING
    end

    table.insert(self._queues[queue_type], item)

    -- 回调
    if self._callbacks.on_item_added then
        self._callbacks.on_item_added(item)
    end

    -- 按优先级排序
    self:_sort_queue(queue_type)

    return item.id
end

--- 规范化邮件格式
--- 规范化邮件 @en Normalize mail
function XiYuanQueue:_normalize_mail(mail)
    return {
        id = mail.id,
        to = mail.to,
        cc = mail.cc,
        bcc = mail.bcc,
        subject = mail.subject or "",
        body = mail.body or "",
        body_html = mail.body_html,
        from = mail.from,
        reply_to = mail.reply_to,
        attachments = mail.attachments or {},
        headers = mail.headers or {},
        priority = mail.priority,
        importance = mail.importance,
    }
end

--- 获取项目 @en Get
-- @tparam string item_id 项目 ID @en GET request
-- @tparam[opt] string queue_type 队列类型 @en Get
-- @treturn QueueItem|nil 项目 @en Get
--- 获取队列项 @en Get queue item
function XiYuanQueue:get(item_id, queue_type)
    if queue_type then
        return self:_find_in_queue(item_id, queue_type)
    end

    -- 在所有队列中查找
    for qtype, queue in pairs(self._queues) do
        local item = self:_find_in_queue(item_id, qtype)
        if item then
            return item
        end
    end

    return nil
end

--- 在队列中查找 @en Find in queue
function XiYuanQueue:_find_in_queue(item_id, queue_type)
    local queue = self._queues[queue_type]
    if not queue then
        return nil
    end

    for _, item in ipairs(queue) do
        if item.id == item_id then
            return item
        end
    end

    return nil
end

--- 获取队列
-- @tparam string queue_type 队列类型
-- @tparam[opt] table filter 过滤条件
-- @treturn QueueItem[] 项目列表
--- 获取队列 @en Get queue
function XiYuanQueue:get_queue(queue_type, filter)
    filter = filter or {}

    local queue = self._queues[queue_type]
    if not queue then
        return {}
    end

    local items = {}
    for _, item in ipairs(queue) do
        if self:_item_matches_filter(item, filter) then
            table.insert(items, item)
        end
    end

    return items
end

--- 检查过滤器匹配 @en Check filter match
function XiYuanQueue:_item_matches_filter(item, filter)
    if filter.status and item.status ~= filter.status then
        return false
    end

    if filter.priority and item.priority < filter.priority then
        return false
    end

    if filter.scheduled_before and item.scheduled_at > filter.scheduled_before then
        return false
    end

    if filter.scheduled_after and item.scheduled_at < filter.scheduled_after then
        return false
    end

    return true
end

--- 更新项目 @en Update
-- @tparam string item_id 项目 ID @en Update
-- @tparam table updates 更新内容 @en Update
-- @treturn boolean 是否成功 @en Update
--- 更新队列项 @en Update queue item
function XiYuanQueue:update(item_id, updates)
    local item = self:get(item_id)

    if not item then
        return false, "Item not found"
    end

    -- 更新邮件内容
    if updates.mail then
        for k, v in pairs(updates.mail) do
            item.mail[k] = v
        end
    end

    -- 更新状态
    if updates.status then
        item.status = updates.status
    end

    -- 更新优先级
    if updates.priority then
        item.priority = updates.priority
        self:_sort_queue(item.queue_type)
    end

    -- 更新计划时间
    if updates.scheduled_at then
        item.scheduled_at = updates.scheduled_at
    end

    -- 更新元数据
    if updates.metadata then
        for k, v in pairs(updates.metadata) do
            item.metadata[k] = v
        end
    end

    item.updated_at = os.time()

    return true
end

--- 删除项目 @en Remove
-- @tparam string item_id 项目 ID @en Remove
-- @tparam[opt] string queue_type 队列类型 @en Remove
-- @treturn boolean 是否成功 @en Remove
--- 从队列移除 @en Remove from queue
function XiYuanQueue:remove(item_id, queue_type)
    if queue_type then
        return self:_remove_from_queue(item_id, queue_type)
    end

    -- 从所有队列中删除
    for qtype, _ in pairs(self._queues) do
        if self:_remove_from_queue(item_id, qtype) then
            return true
        end
    end

    return false
end

function XiYuanQueue:_remove_from_queue(item_id, queue_type)
    local queue = self._queues[queue_type]
    if not queue then
        return false
    end

    for i, item in ipairs(queue) do
        if item.id == item_id then
            table.remove(queue, i)
            return true
        end
    end

    return false
end

--- 清空队列 @en Clear queue
-- @tparam string queue_type 队列类型
--- 清空队列 @en Clear queue
function XiYuanQueue:clear(queue_type)
    self._queues[queue_type] = {}
end

------------------------------------------------------------------------------
-- 操作
------------------------------------------------------------------------------

--- 发送邮件
-- @tparam string item_id 项目 ID @en Send mail
-- @tparam[opt] function callback 回调函数
-- @treturn SendResult 发送结果
--- 发送 @en Send item
function XiYuanQueue:send(item_id, callback)
    local item = self:get(item_id)

    if not item then
        return {success = false, error = "Item not found"}
    end

    if item.status == XiYuanQueue.STATUS.SENT then
        return {success = false, error = "Already sent"}
    end

    if item.status == XiYuanQueue.STATUS.CANCELLED then
        return {success = false, error = "Cancelled"}
    end

    -- 更新状态
    item.status = XiYuanQueue.STATUS.PROCESSING
    item.updated_at = os.time()

    -- 执行发送
    local result = self:_do_send(item)

    if result.success then
        item.status = XiYuanQueue.STATUS.SENT
        item.processed_at = os.time()
        self._stats.total_sent = self._stats.total_sent + 1

        -- 从发送队列移除（保留在历史中）
        self:_move_to_history(item)

        -- 回调
        if self._callbacks.on_item_sent then
            self._callbacks.on_item_sent(item, result)
        end
    else
        item.retry_count = item.retry_count + 1
        item.last_error = result.error

        if item.retry_count >= self._options.max_retries then
            -- 超过重试次数，移入死信队列或失败队列
            if self._options.enable_dead_letter then
                self:_move_to_dead_letter(item)
            else
                self:_move_to_failed(item)
            end
            item.status = XiYuanQueue.STATUS.FAILED
            self._stats.total_failed = self._stats.total_failed + 1

            -- 回调
            if self._callbacks.on_item_failed then
                self._callbacks.on_item_failed(item, result)
            end
        else
            -- 准备重试
            item.status = XiYuanQueue.STATUS.PENDING
            item.scheduled_at = os.time() + (self._options.retry_delay * item.retry_count)
        end
    end

    item.updated_at = os.time()

    if callback then
        callback(result)
    end

    return result
end

--- 执行发送
--- 执行发送 @en Execute send
function XiYuanQueue:_do_send(item)
    local start_time = os.clock()

    if not self._sender then
        return {
            success = false,
            error = "No sender configured",
            duration = os.clock() - start_time,
        }
    end

    local ok, result = pcall(self._sender, item.mail)

    if ok then
        return {
            success = true,
            message_id = result and result.message_id,
            duration = os.clock() - start_time,
        }
    else
        return {
            success = false,
            error = tostring(result),
            duration = os.clock() - start_time,
        }
    end
end

--- 取消邮件 @en Cancel scheduled task
-- @tparam string item_id 项目 ID @en Cancel
-- @treturn boolean 是否成功 @en Cancel
--- 取消 @en Cancel item
function XiYuanQueue:cancel(item_id)
    local item = self:get(item_id)

    if not item then
        return false, "Item not found"
    end

    if item.status == XiYuanQueue.STATUS.SENT then
        return false, "Cannot cancel sent mail"
    end

    item.status = XiYuanQueue.STATUS.CANCELLED
    item.updated_at = os.time()
    self._stats.total_cancelled = self._stats.total_cancelled + 1

    -- 回调
    if self._callbacks.on_item_cancelled then
        self._callbacks.on_item_cancelled(item)
    end

    return true
end

--- 保存为草稿
-- @tparam table mail 邮件
-- @tparam[opt] table options 选项
-- @treturn string 项目 ID
--- 保存草稿 @en Save draft
function XiYuanQueue:save_draft(mail, options)
    return self:add(mail, XiYuanQueue.TYPE.DRAFT, options)
end

--- 更新草稿
-- @tparam string item_id 项目 ID
-- @tparam table mail 邮件内容
-- @treturn boolean 是否成功
--- 更新草稿 @en Update draft
function XiYuanQueue:update_draft(item_id, mail)
    return self:update(item_id, {mail = mail})
end

--- 定时发送
-- @tparam table mail 邮件
-- @tparam number send_at 发送时间
-- @tparam[opt] table options 选项
-- @treturn string 项目 ID
--- 定时发送 @en Schedule send
function XiYuanQueue:schedule_send(mail, send_at, options)
    options = options or {}
    options.scheduled_at = send_at
    return self:add(mail, XiYuanQueue.TYPE.SCHEDULED, options)
end

--- 重试失败的项目
-- @tparam string item_id 项目 ID
-- @treturn boolean 是否成功
--- 重试 @en Retry item
function XiYuanQueue:retry(item_id)
    local item = self:get(item_id)

    if not item then
        return false, "Item not found"
    end

    if item.status ~= XiYuanQueue.STATUS.FAILED then
        return false, "Item is not in failed state"
    end

    item.status = XiYuanQueue.STATUS.PENDING
    item.retry_count = 0
    item.last_error = nil
    item.updated_at = os.time()

    return true
end

--- 将项目移入失败队列
function XiYuanQueue:_move_to_failed(item)
    self:_remove_from_queue(item.id, item.queue_type)
    item.queue_type = XiYuanQueue.TYPE.FAILED
    table.insert(self._queues[XiYuanQueue.TYPE.FAILED], item)
end

--- 将项目移入死信队列
function XiYuanQueue:_move_to_dead_letter(item)
    self:_remove_from_queue(item.id, item.queue_type)
    item.queue_type = XiYuanQueue.TYPE.DEAD_LETTER
    table.insert(self._queues[XiYuanQueue.TYPE.DEAD_LETTER], item)
end

--- 将项目移入历史
function XiYuanQueue:_move_to_history(item)
    -- 简化实现，可以存储到单独的表中
end

--- 按优先级排序队列
function XiYuanQueue:_sort_queue(queue_type)
    local queue = self._queues[queue_type]
    if not queue then
        return
    end

    table.sort(queue, function(a, b)
        if a.priority ~= b.priority then
            return a.priority > b.priority
        end
        return a.created_at < b.created_at
    end)
end

--- 生成项目 ID
function XiYuanQueue:_generate_id()
    return "q_" .. os.time() .. "_" .. math.random(1000, 9999)
end

------------------------------------------------------------------------------
-- 批量处理
------------------------------------------------------------------------------

--- 处理待发送队列
-- @tparam[opt] number limit 处理数量限制
-- @tparam[opt] function progress_callback 进度回调
-- @treturn table 处理结果统计
function XiYuanQueue:process_pending(limit, progress_callback)
    limit = limit or 100

    local result = {
        processed = 0,
        succeeded = 0,
        failed = 0,
        skipped = 0,
    }

    local now = os.time()

    -- 处理发件箱
    result.processed = result.processed + self:_process_queue(
        XiYuanQueue.TYPE.OUTBOX,
        limit - result.processed,
        now,
        progress_callback,
        result
    )

    -- 处理定时发送队列
    result.processed = result.processed + self:_process_queue(
        XiYuanQueue.TYPE.SCHEDULED,
        limit - result.processed,
        now,
        progress_callback,
        result
    )

    return result
end

function XiYuanQueue:_process_queue(queue_type, limit, now, progress_callback, result)
    result = result or {processed = 0, succeeded = 0, failed = 0, skipped = 0}
    local processed = 0

    local queue = self._queues[queue_type]
    local i = 1

    while i <= #queue and processed < limit do
        local item = queue[i]

        -- 跳过非待处理状态
        if item.status ~= XiYuanQueue.STATUS.PENDING then
            i = i + 1
        -- 跳过未到时间的定时项目
        elseif queue_type == XiYuanQueue.TYPE.SCHEDULED and item.scheduled_at > now then
            i = i + 1
        else
            local send_result = self:send(item.id)

            if send_result.success then
                result.succeeded = result.succeeded + 1
            else
                result.failed = result.failed + 1
            end

            processed = processed + 1

            if progress_callback then
                progress_callback(processed, limit, item)
            end
        end
    end

    result.processed = result.processed + processed
    return processed
end

--- 清空失败队列
-- @tparam boolean retry_first 是否先重试
function XiYuanQueue:clear_failed(retry_first)
    if retry_first then
        local failed = self:get_queue(XiYuanQueue.TYPE.FAILED)
        for _, item in ipairs(failed) do
            self:retry(item.id)
        end
    end

    self:clear(XiYuanQueue.TYPE.FAILED)
end

--- 清空死信队列
function XiYuanQueue:clear_dead_letter()
    self:clear(XiYuanQueue.TYPE.DEAD_LETTER)
end

------------------------------------------------------------------------------
-- 发送器配置
------------------------------------------------------------------------------

--- 设置邮件发送器
-- @tparam function sender 发送函数 (mail) -> result
function XiYuanQueue:set_sender(sender)
    self._sender = sender
end

--- 获取邮件发送器
-- @treturn function 发送函数
function XiYuanQueue:get_sender()
    return self._sender
end

------------------------------------------------------------------------------
-- 回调
------------------------------------------------------------------------------

function XiYuanQueue:on_item_added(callback)
    self._callbacks.on_item_added = callback
end

function XiYuanQueue:on_item_sent(callback)
    self._callbacks.on_item_sent = callback
end

function XiYuanQueue:on_item_failed(callback)
    self._callbacks.on_item_failed = callback
end

function XiYuanQueue:on_item_cancelled(callback)
    self._callbacks.on_item_cancelled = callback
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

function XiYuanQueue:get_stats()
    local queue_stats = {}
    for qtype, queue in pairs(self._queues) do
        local by_status = {}
        for _, item in ipairs(queue) do
            by_status[item.status] = (by_status[item.status] or 0) + 1
        end

        queue_stats[qtype] = {
            total = #queue,
            by_status = by_status,
        }
    end

    return {
        total_sent = self._stats.total_sent,
        total_failed = self._stats.total_failed,
        total_cancelled = self._stats.total_cancelled,
        queues = queue_stats,
    }
end

--- 获取队列大小 @en Get queue size
-- @tparam[opt] string queue_type 队列类型
-- @treturn number 大小
function XiYuanQueue:size(queue_type)
    if queue_type then
        return #self._queues[queue_type] or 0
    end

    local total = 0
    for _, queue in pairs(self._queues) do
        total = total + #queue
    end
    return total
end

--- 检查队列是否为空 @en Check if empty
-- @tparam[opt] string queue_type 队列类型
-- @treturn boolean 是否为空
function XiYuanQueue:is_empty(queue_type)
    return self:size(queue_type) == 0
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

function XiYuanQueue:set_option(key, value)
    self._options[key] = value
end

function XiYuanQueue:get_option(key)
    return self._options[key]
end

------------------------------------------------------------------------------ @en Serialize
-- 序列化 @en Serialize
------------------------------------------------------------------------------ @en Serialize

function XiYuanQueue:serialize()
    return {
        options = self._options,
        stats = self:get_stats(),
    }
end

------------------------------------------------------------------------------
-- 便捷函数
------------------------------------------------------------------------------

--- 创建发送队列的便捷方法
-- @tparam table options 配置
-- @treturn XiYuanQueue 队列管理器
function XiYuanQueue.create_send_queue(options)
    local queue = XiYuanQueue.new(options)

    -- 设置默认发送函数
    queue:set_sender(function(mail)
        -- 实际发送逻辑由邮件服务处理
        return {
            message_id = "msg_" .. os.time() .. "_" .. math.random(1000, 9999),
            timestamp = os.time(),
        }
    end)

    return queue
end

return XiYuanQueue
