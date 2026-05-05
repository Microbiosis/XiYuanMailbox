--[[
XiYuanBatchOptimizer - 批处理优化器

汐源邮箱 - 潮汐之源，连接无限

提供批处理操作的优化、调度和合并功能。
]]

local XiYuanBatchOptimizer = {}
XiYuanBatchOptimizer.__index = XiYuanBatchOptimizer
XiYuanBatchOptimizer.__name = "XiYuanBatchOptimizer"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 批处理模式
XiYuanBatchOptimizer.MODE = {
    EAGER = "eager",           -- 立即执行
    LAZY = "lazy",             -- 延迟执行
    ADAPTIVE = "adaptive",     -- 自适应
}

--- 合并策略
XiYuanBatchOptimizer.MERGE = {
    NONE = 0,                  -- 不合并
    SAME_TYPE = 1,             -- 同类型合并
    ADJACENT = 2,              -- 相邻操作合并
    SMART = 3,                 -- 智能合并
}

--- 操作类型
XiYuanBatchOptimizer.OP = {
    READ = "read",
    WRITE = "write",
    DELETE = "delete",
    UPDATE = "update",
}

--- 批处理状态
XiYuanBatchOptimizer.STATUS = {
    IDLE = "idle",
    BATCHING = "batching",
    EXECUTING = "executing",
    PAUSED = "paused",
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class BatchOperation
---@field id string 操作ID
---@field type string 操作类型
---@field key string 操作键
---@field value any 操作值
---@field priority number 优先级
---@field created_at number 创建时间
---@field callback function 回调函数
---@field context table 上下文数据

---@class BatchConfig
---@field max_size number 最大批次大小
---@field max_wait_ms number 最大等待时间（毫秒）
---@field mode string 批处理模式
---@field merge_strategy number 合并策略
---@field on_execute function 执行函数
---@field on_error function 错误处理函数

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建批处理优化器实例 @en Create new instance
---@param config BatchConfig 配置 @en Create new instance
---@return XiYuanBatchOptimizer @en Create new instance
--- 初始化批量优化器 @en Initialize batch optimizer
--- 创建批量优化器 @en Create batch optimizer
-- @tparam[opt] table config 配置 @en Configuration
-- @treturn XiYuanBatchOptimizer 优化器 @en Optimizer
function XiYuanBatchOptimizer.new(config)
    local self = setmetatable({}, XiYuanBatchOptimizer)

    -- 配置
    self._config = {
        max_size = config.max_size or 100,
        max_wait_ms = config.max_wait_ms or 100,
        mode = config.mode or XiYuanBatchOptimizer.MODE.LAZY,
        merge_strategy = config.merge_strategy or XiYuanBatchOptimizer.MERGE.SMART,
        on_execute = config.on_execute,
        on_error = config.on_error or function(err) end,
    }

    -- 操作队列
    self._pending_operations = {}
    self._operation_counter = 0

    -- 合并缓存
    self._merge_cache = {}

    -- 状态
    self._status = XiYuanBatchOptimizer.STATUS.IDLE
    self._last_execute_time = 0

    -- 统计
    self._stats = {
        total_operations = 0,
        total_batches = 0,
        total_executed = 0,
        total_errors = 0,
        total_merged = 0,
        avg_batch_size = 0,
        total_wait_time = 0,
        peak_queue_size = 0,
    }

    -- 监控数据
    self._latency_samples = {}
    self._max_latency_samples = 100

    return self
end

------------------------------------------------------------------------------
-- 操作管理
------------------------------------------------------------------------------ @en Add

--- 添加操作 @en Add
---@param operation BatchOperation 操作 @en Add
---@return string 操作ID @en Add
--- 添加操作 @en Add operation
--- 添加操作 @en Add operation to batch
-- @tparam table operation 操作 @en Operation
function XiYuanBatchOptimizer:add(operation)
    self._operation_counter = self._operation_counter + 1
    operation.id = tostring(self._operation_counter)
    operation.created_at = os.time()
    operation.priority = operation.priority or 0

    -- 应用合并策略
    local merged = self:_try_merge(operation)
    if merged then
        self._stats.total_merged = self._stats.total_merged + 1
        return merged.id
    end

    table.insert(self._pending_operations, operation)
    self._stats.total_operations = self._stats.total_operations + 1
    self._stats.peak_queue_size = math.max(self._stats.peak_queue_size, #self._pending_operations)

    -- 检查是否需要立即执行
    if self._config.mode == XiYuanBatchOptimizer.MODE.EAGER then
        if #self._pending_operations >= self._config.max_size then
            self:flush()
        end
    end

    return operation.id
end

--- 添加读取操作
---@param key string 键
---@param callback function 回调
---@return string 操作ID
--- 添加读操作 @en Add read operation
--- 添加读操作 @en Add read operation
-- @tparam string key 键 @en Key
-- @tparam[opt] function callback 回调 @en Callback
function XiYuanBatchOptimizer:add_read(key, callback)
    return self:add({
        type = XiYuanBatchOptimizer.OP.READ,
        key = key,
        callback = callback,
    })
end

--- 添加写入操作
---@param key string 键
---@param value any 值
---@param callback function 回调
---@return string 操作ID
--- 添加写操作 @en Add write operation
--- 添加写操作 @en Add write operation
-- @tparam string key 键 @en Key
-- @tparam mixed value 值 @en Value
-- @tparam[opt] function callback 回调 @en Callback
function XiYuanBatchOptimizer:add_write(key, value, callback)
    return self:add({
        type = XiYuanBatchOptimizer.OP.WRITE,
        key = key,
        value = value,
        callback = callback,
    })
end

--- 添加删除操作
---@param key string 键
---@param callback function 回调
---@return string 操作ID
--- 添加删除操作 @en Add delete operation
--- 添加删除操作 @en Add delete operation
-- @tparam string key 键 @en Key
-- @tparam[opt] function callback 回调 @en Callback
function XiYuanBatchOptimizer:add_delete(key, callback)
    return self:add({
        type = XiYuanBatchOptimizer.OP.DELETE,
        key = key,
        callback = callback,
    })
end

--- 添加更新操作
---@param key string 键
---@param updater function 更新函数
---@param callback function 回调
---@return string 操作ID
--- 添加更新操作 @en Add update operation
--- 添加更新操作 @en Add update operation
-- @tparam string key 键 @en Key
-- @tparam function updater 更新函数 @en Updater function
-- @tparam[opt] function callback 回调 @en Callback
function XiYuanBatchOptimizer:add_update(key, updater, callback)
    return self:add({
        type = XiYuanBatchOptimizer.OP.UPDATE,
        key = key,
        updater = updater,
        callback = callback,
    })
end

------------------------------------------------------------------------------
-- 合并逻辑
------------------------------------------------------------------------------

--- 尝试合并操作
---@param operation BatchOperation 操作
---@return BatchOperation|nil 如果合并成功返回被合并的操作
--- 尝试合并操作 @en Try merge operation
--- 尝试合并操作 @en Try to merge operation
-- @tparam table operation 操作 @en Operation
-- @treturn boolean 是否合并 @en Was merged
function XiYuanBatchOptimizer:_try_merge(operation)
    if self._config.merge_strategy == XiYuanBatchOptimizer.MERGE.NONE then
        return nil
    end

    local key = operation.key

    if self._config.merge_strategy >= XiYuanBatchOptimizer.MERGE.SAME_TYPE then
        -- 查找同键的待处理操作
        for i, op in ipairs(self._pending_operations) do
            if op.key == key then
                -- 相同键的操作合并
                if self:_can_merge(op, operation) then
                    -- 更新待处理操作的值
                    if operation.type == XiYuanBatchOptimizer.OP.WRITE then
                        op.value = operation.value
                    elseif operation.type == XiYuanBatchOptimizer.OP.UPDATE then
                        -- 组合更新函数
                        local old_updater = op.updater
                        op.updater = function(old)
                            old_updater(old)
                            operation.updater(old)
                        end
                    elseif operation.type == XiYuanBatchOptimizer.OP.DELETE then
                        -- DELETE 取消前面的操作
                        table.remove(self._pending_operations, i)
                        return nil
                    end
                    -- 保留原来的 ID
                    return op
                end
            end
        end
    end

    if self._config.merge_strategy >= XiYuanBatchOptimizer.MERGE.ADJACENT then
        -- 合并相邻的同类操作
        for i = #self._pending_operations, 1, -1 do
            local op = self._pending_operations[i]
            if self:_can_merge(op, operation) then
                if operation.type == XiYuanBatchOptimizer.OP.WRITE and op.type == XiYuanBatchOptimizer.OP.WRITE then
                    -- 批量写入
                    if not op.batch then
                        op.batch = {op.value}
                    end
                    table.insert(op.batch, operation.value)
                    return op
                end
            end
        end
    end

    return nil
end

--- 检查是否可以合并
--- 检查可合并 @en Check if can merge
--- 检查是否可合并 @en Check if operations can merge
-- @tparam table op1 操作1 @en Operation 1
-- @tparam table op2 操作2 @en Operation 2
-- @treturn boolean 是否可合并 @en Can merge
function XiYuanBatchOptimizer:_can_merge(op1, op2)
    -- 同类型操作可以合并
    if op1.type ~= op2.type then
        return false
    end

    -- 同一键的操作可以合并（写操作）
    if op1.key == op2.key and op1.type == XiYuanBatchOptimizer.OP.WRITE then
        return true
    end

    -- 删除操作可以取消写操作
    if op1.type == XiYuanBatchOptimizer.OP.WRITE and op2.type == XiYuanBatchOptimizer.OP.DELETE then
        return true
    end

    -- 更新操作可以合并
    if op1.type == XiYuanBatchOptimizer.OP.UPDATE and op2.type == XiYuanBatchOptimizer.OP.UPDATE then
        return true
    end

    return false
end

------------------------------------------------------------------------------
-- 执行逻辑
------------------------------------------------------------------------------

--- 刷新（执行所有待处理操作）
---@return number 执行的批次数
--- 刷新操作 @en Flush operations
--- 刷新操作 @en Flush pending operations
-- @treturn table 执行结果 @en Execution results
function XiYuanBatchOptimizer:flush()
    if #self._pending_operations == 0 then
        return 0
    end

    self._status = XiYuanBatchOptimizer.STATUS.EXECUTING

    local batches = self:_create_batches()
    local executed = 0

    for _, batch in ipairs(batches) do
        local ok, err = self:_execute_batch(batch)
        if ok then
            executed = executed + 1
        else
            self._stats.total_errors = self._stats.total_errors + 1
            pcall(self._config.on_error, err, batch)
        end
    end

    self._pending_operations = {}
    self._stats.total_batches = self._stats.total_batches + executed
    self._stats.total_executed = self._stats.total_executed + executed
    self._stats.avg_batch_size = self._stats.total_batches > 0
        and (self._stats.total_executed / self._stats.total_batches)
        or 0
    self._last_execute_time = os.time()
    self._status = XiYuanBatchOptimizer.STATUS.IDLE

    return executed
end

--- 创建批次
---@return table[] 批次列表
--- 创建批次 @en Create batches
--- 创建批次 @en Create operation batches
-- @treturn table 批次列表 @en Batch list
function XiYuanBatchOptimizer:_create_batches()
    local batches = {}

    if #self._pending_operations == 0 then
        return batches
    end

    -- 按类型分组
    local by_type = {}
    for _, op in ipairs(self._pending_operations) do
        by_type[op.type] = by_type[op.type] or {}
        table.insert(by_type[op.type], op)
    end

    -- 创建批次
    for op_type, ops in pairs(by_type) do
        local batch = {
            type = op_type,
            operations = {},
        }

        for _, op in ipairs(ops) do
            if #batch.operations >= self._config.max_size then
                table.insert(batches, batch)
                batch = {
                    type = op_type,
                    operations = {},
                }
            end
            table.insert(batch.operations, op)
        end

        if #batch.operations > 0 then
            table.insert(batches, batch)
        end
    end

    return batches
end

--- 执行单个批次
---@param batch table 批次
---@return boolean 是否成功
---@return string|nil 错误信息
--- 执行批次 @en Execute single batch
-- @tparam table batch 批次 @en Batch
-- @treturn table 执行结果 @en Results
function XiYuanBatchOptimizer:_execute_batch(batch)
    if not self._config.on_execute then
        return false, "no executor configured"
    end

    local start_time = os.clock()

    local ok, results = pcall(self._config.on_execute, batch)

    local latency = (os.clock() - start_time) * 1000
    self:record_latency(latency)
    self._stats.total_wait_time = self._stats.total_wait_time + latency

    if not ok then
        return false, results
    end

    -- 调用回调
    for i, op in ipairs(batch.operations) do
        if op.callback then
            local callback_ok, callback_err = pcall(op.callback, results[i])
            if not callback_ok then
                pcall(self._config.on_error, callback_err, op)
            end
        end
    end

    return true
end

------------------------------------------------------------------------------
-- 自适应调度
------------------------------------------------------------------------------

--- 自适应检查（根据负载决定是否执行）
--- 自适应检查 @en Adaptive flush check
function XiYuanBatchOptimizer:adaptive_check()
    if self._config.mode ~= XiYuanBatchOptimizer.MODE.ADAPTIVE then
        return
    end

    local queue_size = #self._pending_operations
    local wait_time = self:_get_wait_time()
    local avg_latency = self._stats.avg_batch_size > 0 and self._stats.total_wait_time / self._stats.total_batches or 0

    -- 根据队列大小和延迟决定是否执行
    if queue_size >= self._config.max_size then
        self:flush()
    elseif wait_time >= self._config.max_wait_ms then
        self:flush()
    elseif queue_size >= self._config.max_size / 2 and avg_latency > self._config.max_wait_ms then
        self:flush()
    end
end

--- 获取等待时间（毫秒）
--- 获取等待时间 @en Get wait time
-- @treturn number 等待时间（秒） @en Wait time in seconds
function XiYuanBatchOptimizer:_get_wait_time()
    if #self._pending_operations == 0 then
        return 0
    end

    local oldest = self._pending_operations[1]
    return (os.time() - oldest.created_at) * 1000
end

--- 记录延迟
--- 记录延迟 @en Record operation latency
-- @tparam number latency 延迟（毫秒） @en Latency in ms
function XiYuanBatchOptimizer:record_latency(latency)
    table.insert(self._latency_samples, latency)
    while #self._latency_samples > self._max_latency_samples do
        table.remove(self._latency_samples, 1)
    end
end

------------------------------------------------------------------------------ @en Pause
-- 状态管理 @en Pause
------------------------------------------------------------------------------ @en Pause

--- 暂停批处理 @en Pause
--- 暂停 @en Pause optimizer
function XiYuanBatchOptimizer:pause()
    self._status = XiYuanBatchOptimizer.STATUS.PAUSED
end

--- 恢复批处理 @en Resume
--- 恢复 @en Resume optimizer
function XiYuanBatchOptimizer:resume()
    if self._status == XiYuanBatchOptimizer.STATUS.PAUSED then
        self._status = XiYuanBatchOptimizer.STATUS.IDLE
        self:adaptive_check()
    end
end

--- 清空待处理操作 @en Clear
---@return number 清空的操作数
--- 清空 @en Clear pending operations
function XiYuanBatchOptimizer:clear()
    local count = #self._pending_operations
    self._pending_operations = {}
    return count
end

--- 取消操作 @en Cancel
---@param operation_id string 操作ID @en Cancel
---@return boolean 是否成功 @en Cancel
--- 取消操作 @en Cancel operation
-- @tparam string operation_id 操作 ID @en Operation ID
-- @treturn boolean 是否成功 @en Success
function XiYuanBatchOptimizer:cancel(operation_id)
    for i, op in ipairs(self._pending_operations) do
        if op.id == operation_id then
            table.remove(self._pending_operations, i)
            return true
        end
    end
    return false
end

------------------------------------------------------------------------------
-- 统计和监控
------------------------------------------------------------------------------

--- 获取统计信息
---@return table 统计信息
--- 获取统计 @en Get statistics
-- @treturn table 统计数据 @en Statistics
function XiYuanBatchOptimizer:get_stats()
    local avg_latency = 0
    if #self._latency_samples > 0 then
        local sum = 0
        for _, v in ipairs(self._latency_samples) do
            sum = sum + v
        end
        avg_latency = sum / #self._latency_samples
    end

    return {
        pending_count = #self._pending_operations,
        total_operations = self._stats.total_operations,
        total_batches = self._stats.total_batches,
        total_executed = self._stats.total_executed,
        total_errors = self._stats.total_errors,
        total_merged = self._stats.total_merged,
        avg_batch_size = self._stats.avg_batch_size,
        avg_latency_ms = avg_latency,
        peak_queue_size = self._stats.peak_queue_size,
        status = self._status,
        last_execute_time = self._last_execute_time,
    }
end

--- 获取待处理操作列表
---@param limit number 返回数量限制
---@return BatchOperation[] 操作列表
--- 获取待处理操作 @en Get pending operations
-- @tparam[opt] number limit 限制数量 @en Limit
-- @treturn table 待处理列表 @en Pending list
function XiYuanBatchOptimizer:get_pending(limit)
    limit = limit or #self._pending_operations
    local result = {}

    for i = 1, math.min(limit, #self._pending_operations) do
        table.insert(result, self._pending_operations[i])
    end

    return result
end

--- 获取效率评分 (0-100)
---@return number 效率评分
--- 获取效率分数 @en Get efficiency score
-- @treturn number 效率分数 @en Efficiency score
function XiYuanBatchOptimizer:get_efficiency_score()
    local stats = self:get_stats()

    -- 评分因子
    local merge_ratio = stats.total_operations > 0
        and (stats.total_merged / stats.total_operations) * 100
        or 0

    local batch_efficiency = stats.avg_batch_size > 1
        and math.min(100, (stats.avg_batch_size / self._config.max_size) * 100)
        or 0

    local error_rate = stats.total_executed > 0
        and ((stats.total_errors / stats.total_executed) * 100)
        or 0

    local latency_score = stats.avg_latency_ms < 10 and 100
        or math.max(0, 100 - (stats.avg_latency_ms - 10) / 2)

    -- 综合评分
    local score = (merge_ratio * 0.2) + (batch_efficiency * 0.3) + ((100 - error_rate) * 0.3) + (latency_score * 0.2)

    return math.floor(score + 0.5)
end

--- 获取优化建议
---@return table[] 建议列表
--- 获取建议 @en Get optimization recommendations
-- @treturn table 建议列表 @en Recommendations
function XiYuanBatchOptimizer:get_recommendations()
    local recommendations = {}
    local stats = self:get_stats()
    local score = self:get_efficiency_score()

    if score < 50 then
        table.insert(recommendations, {
            type = "efficiency",
            priority = "high",
            message = string.format("批处理效率较低 (评分: %d)，建议增加批次大小或减少等待时间", score),
        })
    end

    if stats.total_errors > stats.total_executed * 0.1 then
        table.insert(recommendations, {
            type = "errors",
            priority = "high",
            message = string.format("错误率较高 (%.1f%%)，建议检查执行函数", (stats.total_errors / stats.total_executed) * 100),
        })
    end

    if stats.avg_batch_size < self._config.max_size / 4 then
        table.insert(recommendations, {
            type = "batch_size",
            priority = "medium",
            message = "批次大小较小，建议增加 max_size 或减少 max_wait_ms",
        })
    end

    if stats.total_merged == 0 and self._config.merge_strategy == XiYuanBatchOptimizer.MERGE.NONE then
        table.insert(recommendations, {
            type = "merge",
            priority = "low",
            message = "未启用合并策略，建议启用以提高效率",
        })
    end

    return recommendations
end

return XiYuanBatchOptimizer
