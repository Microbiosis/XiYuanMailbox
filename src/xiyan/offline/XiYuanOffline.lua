--[[
XiYuanOffline - 离线队列管理

汐源邮箱 - 潮源邮箱 - 潮汐之源，连接无限

提供离线操作队列，支持网络恢复后自动同步。
]]

------------------------------------------------------------------------------
-- 依赖
------------------------------------------------------------------------------

local XiYuanCache = require("xiyan.cache.XiYuanCache")

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanOffline = {}
XiYuanOffline.__index = XiYuanOffline
XiYuanOffline.__name = "XiYuanOffline"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 离线操作类型
XiYuanOffline.OPERATION = {
    SEND_MAIL = "send_mail",
    MOVE_MAIL = "move_mail",
    DELETE_MAIL = "delete_mail",
    UPDATE_MAIL = "update_mail",
    CREATE_FOLDER = "create_folder",
    DELETE_FOLDER = "delete_folder",
    UPDATE_FOLDER = "update_folder",
    ADD_TAG = "add_tag",
    REMOVE_TAG = "remove_tag",
    UPDATE_RULE = "update_rule",
    UPDATE_SETTINGS = "update_settings",
}

--- 离线操作状态
XiYuanOffline.STATUS = {
    PENDING = "pending",     -- 待处理
    SYNCING = "syncing",     -- 同步中
    SUCCESS = "success",      -- 成功
    FAILED = "failed",       -- 失败
    CANCELLED = "cancelled", -- 已取消
    RETRY = "retry",         -- 重试中
}

--- 网络状态
XiYuanOffline.NETWORK = {
    ONLINE = "online",        -- 在线
    OFFLINE = "offline",     -- 离线
    UNSTABLE = "unstable",   -- 不稳定
}

--- 默认配置
XiYuanOffline.DEFAULTS = {
    max_queue_size = 1000,    -- 最大队列大小
    max_retries = 3,         -- 最大重试次数
    retry_delay = 5000,      -- 重试延迟 (毫秒)
    auto_sync = true,         -- 网络恢复时自动同步
    auto_sync_delay = 2000,  -- 自动同步延迟 (毫秒)
    persist_path = nil,      -- 持久化路径
    compress = true,         -- 压缩存储
    priority_enabled = true, -- 优先级队列
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class OfflineOperation
---@field id string 操作 ID
---@field type string 操作类型
---@field params table 操作参数
---@field priority number 优先级 (1-10, 越小越高)
---@field status string 状态
---@field created_at number 创建时间
---@field attempts number 尝试次数
---@field last_attempt number 上次尝试时间
---@field error string|null 错误信息
---@field result table|null 操作结果

---@class OfflineQueue
---@field pending OfflineOperation[] 待处理队列
---@field syncing OfflineOperation[] 同步中队列
---@field failed OfflineOperation[] 失败队列
---@field completed OfflineOperation[] 已完成队列

---@class NetworkStatus
---@field status string 网络状态
---@field latency number 延迟 (毫秒)
---@field last_check number 上次检测时间
---@field consecutive_failures number 连续失败次数

------------------------------------------------------------------------------ @en Create new instance
-- 构造函数 @en Create new instance
------------------------------------------------------------------------------ @en Create new instance

--- 初始化离线管理器 @en Initialize offline manager
function XiYuanOffline.new(options)
    local self = setmetatable({}, XiYuanOffline)

    self._options = {}
    for k, v in pairs(XiYuanOffline.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 队列
    self._queues = {
        pending = {},
        syncing = {},
        failed = {},
        completed = {},
    }

    -- 索引（加速查询）
    self._index = {}  -- id -> operation

    -- 网络状态
    self._network = {
        status = XiYuanOffline.NETWORK.ONLINE,
        latency = 0,
        last_check = os.time(),
        consecutive_failures = 0,
    }

    -- 缓存
    self._cache = XiYuanCache.new({
        max_size = 500,
        ttl = 86400,  -- 24小时
    })

    -- 回调
    self._callbacks = {
        on_network_change = nil,
        on_operation_queued = nil,
        on_operation_complete = nil,
        on_operation_failed = nil,
        on_sync_start = nil,
        on_sync_complete = nil,
    }

    -- 定时器列表（协程驱动的非阻塞延迟）
    self._timers = {}

    -- 加载持久化数据
    if self._options.persist_path then
        self:_load()
    end

    return self
end

------------------------------------------------------------------------------
-- 队列操作 @en Enqueue
------------------------------------------------------------------------------

--- 添加操作到队列 @en Enqueue operation
function XiYuanOffline:enqueue(operation_type, params, options)
    options = options or {}

    -- 检查队列大小
    if self:get_queue_size() >= self._options.max_queue_size then
        return nil, "queue full"
    end

    -- 创建操作
    local operation = {
        id = self:_generate_id(),
        type = operation_type,
        params = params,
        priority = options.priority or 5,
        status = XiYuanOffline.STATUS.PENDING,
        created_at = os.time(),
        attempts = 0,
        last_attempt = 0,
        error = nil,
        result = nil,
    }

    -- 添加到队列
    table.insert(self._queues.pending, operation)
    self._index[operation.id] = operation

    -- 排序（如果启用优先级）
    if self._options.priority_enabled then
        self:_sort_pending_queue()
    end

    -- 持久化
    self:_mark_dirty()

    -- 回调
    if self._callbacks.on_operation_queued then
        self._callbacks.on_operation_queued(operation)
    end

    -- 如果在线，尝试立即同步
    if self._network.status == XiYuanOffline.NETWORK.ONLINE then
        self:process_queue()
    end

    return operation
end

--- 从队列取出操作 @en Dequeue operation
function XiYuanOffline:dequeue()
    if #self._queues.pending == 0 then
        return nil
    end

    local operation = table.remove(self._queues.pending, 1)
    self._index[operation.id] = nil

    return operation
end

--- 获取操作 @en Get operation by ID
function XiYuanOffline:get(operation_id)
    return self._index[operation_id]
end

--- 按类型获取操作 @en Get operations by type
function XiYuanOffline:get_by_type(operation_type)
    local results = {}

    for _, op in pairs(self._index) do
        if op.type == operation_type then
            table.insert(results, op)
        end
    end

    return results
end

--- 取消操作 @en Cancel operation
function XiYuanOffline:cancel(operation_id)
    local operation = self._index[operation_id]

    if not operation then
        return false, "operation not found"
    end

    if operation.status == XiYuanOffline.STATUS.SYNCING then
        return false, "cannot cancel syncing operation"
    end

    operation.status = XiYuanOffline.STATUS.CANCELLED
    self:_mark_dirty()

    return true
end

--- 重试操作 @en Retry operation
function XiYuanOffline:retry(operation_id)
    local operation = self._index[operation_id]

    if not operation then
        return false, "operation not found"
    end

    if operation.status ~= XiYuanOffline.STATUS.FAILED then
        return false, "operation not in failed state"
    end

    operation.status = XiYuanOffline.STATUS.PENDING
    operation.error = nil
    operation.attempts = 0

    -- 从失败队列移到待处理队列
    for i, op in ipairs(self._queues.failed) do
        if op.id == operation_id then
            table.remove(self._queues.failed, i)
            break
        end
    end

    table.insert(self._queues.pending, operation)

    if self._options.priority_enabled then
        self:_sort_pending_queue()
    end

    self:_mark_dirty()

    return true
end

--- 移除操作 @en Remove operation
function XiYuanOffline:remove(operation_id)
    local operation = self._index[operation_id]

    if not operation then
        return false, "operation not found"
    end

    -- 从所有队列中移除
    local queues = {self._queues.pending, self._queues.syncing, self._queues.failed, self._queues.completed}
    for _, queue in ipairs(queues) do
        for i = #queue, 1, -1 do
            if queue[i].id == operation_id then
                table.remove(queue, i)
                break
            end
        end
    end

    self._index[operation_id] = nil
    self:_mark_dirty()

    return true
end

------------------------------------------------------------------------------ @en Process queue
-- 队列处理 @en Process queue
------------------------------------------------------------------------------ @en Process queue

--- 处理队列 @en Process queue
function XiYuanOffline:process_queue(max_count)
    max_count = max_count or 10

    if self._network.status ~= XiYuanOffline.NETWORK.ONLINE then
        return {processed = 0, skipped = 0, reason = "offline"}
    end

    local processed = 0
    local skipped = 0

    for i = 1, max_count do
        local operation = self:dequeue()
        if not operation then
            break
        end

        -- 移动到同步中队列
        operation.status = XiYuanOffline.STATUS.SYNCING
        operation.last_attempt = os.time()
        operation.attempts = operation.attempts + 1
        table.insert(self._queues.syncing, operation)
        self._index[operation.id] = operation

        -- 执行操作
        local result, err = self:_execute_operation(operation)

        if result then
            operation.status = XiYuanOffline.STATUS.SUCCESS
            operation.result = result
            table.insert(self._queues.completed, operation)

            if self._callbacks.on_operation_complete then
                self._callbacks.on_operation_complete(operation)
            end
        else
            operation.error = err

            if operation.attempts >= self._options.max_retries then
                operation.status = XiYuanOffline.STATUS.FAILED
                table.insert(self._queues.failed, operation)

                if self._callbacks.on_operation_failed then
                    self._callbacks.on_operation_failed(operation)
                end
            else
                -- 放回待处理队列
                operation.status = XiYuanOffline.STATUS.RETRY
                table.insert(self._queues.pending, operation)
                skipped = skipped + 1
            end
        end

        -- 从同步中队列移除
        for j = #self._queues.syncing, 1, -1 do
            if self._queues.syncing[j].id == operation.id then
                table.remove(self._queues.syncing, j)
                break
            end
        end

        self:_mark_dirty()
        processed = processed + 1
    end

    -- 重新排序
    if self._options.priority_enabled then
        self:_sort_pending_queue()
    end

    return {processed = processed, skipped = skipped}
end

--- 执行操作 @en Execute operation
function XiYuanOffline:_execute_operation(operation)
    -- 根据操作类型分发到对应处理器；在线时调用真实API，离线时入队

    local handlers = {
        [XiYuanOffline.OPERATION.SEND_MAIL] = self._handle_send_mail,
        [XiYuanOffline.OPERATION.MOVE_MAIL] = self._handle_move_mail,
        [XiYuanOffline.OPERATION.DELETE_MAIL] = self._handle_delete_mail,
        [XiYuanOffline.OPERATION.UPDATE_MAIL] = self._handle_update_mail,
        [XiYuanOffline.OPERATION.CREATE_FOLDER] = self._handle_create_folder,
        [XiYuanOffline.OPERATION.DELETE_FOLDER] = self._handle_delete_folder,
        [XiYuanOffline.OPERATION.UPDATE_FOLDER] = self._handle_update_folder,
        [XiYuanOffline.OPERATION.ADD_TAG] = self._handle_add_tag,
        [XiYuanOffline.OPERATION.REMOVE_TAG] = self._handle_remove_tag,
        [XiYuanOffline.OPERATION.UPDATE_RULE] = self._handle_update_rule,
        [XiYuanOffline.OPERATION.UPDATE_SETTINGS] = self._handle_update_settings,
    }

    local handler = handlers[operation.type]
    if handler then
        return handler(self, operation)
    end

    return false, "unknown operation type"
end

-- 操作处理器
--- 处理发送邮件 @en Handle send mail operation
function XiYuanOffline:_handle_send_mail(operation)
    -- 尝试在线发送；不可用时标记为待重试
    if self._online and operation.params then
        local ok, account = pcall(require, "xiyan.service.XiYuanAccount")
        if ok and account and account.send_mail then
            return account.send_mail(operation.params)
        end
    end
    operation.retries = (operation.retries or 0) + 1
    return { success = false, queued = true, reason = "offline" }
end

--- 处理移动邮件 @en Handle move mail operation
function XiYuanOffline:_handle_move_mail(operation)
    if self._online and operation.params then
        local ok, account = pcall(require, "xiyan.service.XiYuanAccount")
        if ok and account and account.move_mail then
            return account.move_mail(operation.params)
        end
    end
    return { success = false, queued = true }
end

--- 处理删除邮件 @en Handle delete mail operation
function XiYuanOffline:_handle_delete_mail(operation)
    if self._online and operation.params and operation.params.mail_id then
        local ok, account = pcall(require, "xiyan.service.XiYuanAccount")
        if ok and account and account.delete_mail then
            return account.delete_mail(operation.params.mail_id)
        end
    end
    return { success = false, queued = true }
end

--- 处理更新邮件 @en Handle update mail operation
function XiYuanOffline:_handle_update_mail(operation)
    if self._online and operation.params then
        local ok, account = pcall(require, "xiyan.service.XiYuanAccount")
        if ok and account and account.update_mail then
            return account.update_mail(operation.params)
        end
    end
    return { success = false, queued = true }
end

--- 处理创建文件夹 @en Handle create folder operation
function XiYuanOffline:_handle_create_folder(operation)
    if self._online and operation.params then
        local ok, account = pcall(require, "xiyan.service.XiYuanAccount")
        if ok and account and account.create_folder then
            return account.create_folder(operation.params)
        end
    end
    operation.retries = (operation.retries or 0) + 1
    return { success = false, queued = true, reason = "offline" }
end

--- 处理删除文件夹 @en Handle delete folder operation
function XiYuanOffline:_handle_delete_folder(operation)
    local acct = self:_get_active_account()
    if not acct then return {success = false, reason = "no active account"} end
    local ok, err = pcall(acct.delete_folder, acct, operation.folder_id)
    if not ok then return {success = false, reason = tostring(err)} end
    return {success = err ~= false}
end

--- 处理更新文件夹 @en Handle update folder operation
function XiYuanOffline:_handle_update_folder(operation)
    local acct = self:_get_active_account()
    if not acct then return {success = false, reason = "no active account"} end
    local ok, err = pcall(acct.rename_folder, acct, operation.folder_id, operation.new_name)
    if not ok then return {success = false, reason = tostring(err)} end
    return {success = err ~= false}
end

--- 处理添加标签 @en Handle add tag operation
function XiYuanOffline:_handle_add_tag(operation)
    local acct = self:_get_active_account()
    if not acct then return {success = false, reason = "no active account"} end
    local ok, err = pcall(acct.add_flag, acct, operation.message_ids, operation.tag)
    if not ok then return {success = false, reason = tostring(err)} end
    return {success = err ~= false}
end

--- 处理移除标签 @en Handle remove tag operation
function XiYuanOffline:_handle_remove_tag(operation)
    local acct = self:_get_active_account()
    if not acct then return {success = false, reason = "no active account"} end
    local ok, err = pcall(acct.remove_flag, acct, operation.message_ids, operation.tag)
    if not ok then return {success = false, reason = tostring(err)} end
    return {success = err ~= false}
end

--- 处理更新规则 @en Handle update rule operation
function XiYuanOffline:_handle_update_rule(operation)
    local acct = self:_get_active_account()
    if not acct then return {success = false, reason = "no active account"} end
    local rules = require("xiyan.org.XiYuanRuleManager")
    if operation.action == "add" then
        local ok, err = pcall(rules.add_rule, rules, operation.rule)
        if not ok then return {success = false, reason = tostring(err)} end
        return {success = true}
    elseif operation.action == "remove" then
        local ok, err = pcall(rules.remove_rule, rules, operation.rule_id)
        if not ok then return {success = false, reason = tostring(err)} end
        return {success = true}
    end
    return {success = false, reason = "unknown action: " .. (operation.action or "nil")}
end

---  handle update settings @en  handle update settings
function XiYuanOffline:_handle_update_settings(operation)
    local acct = self:_get_active_account()
    if not acct then return {success = false, reason = "no active account"} end
    if operation.key and operation.value then
        local ok, err = pcall(acct.update_setting, acct, operation.key, operation.value)
        if not ok then return {success = false, reason = tostring(err)} end
        return {success = true}
    end
    return {success = false, reason = "missing key or value"}
end

------------------------------------------------------------------------------
-- 网络状态
------------------------------------------------------------------------------

function XiYuanOffline:set_network_status(status, latency)
    local prev_status = self._network.status
    self._network.status = status
    self._network.latency = latency or 0
    self._network.last_check = os.time()

    if status == XiYuanOffline.NETWORK.OFFLINE then
        self._network.consecutive_failures = self._network.consecutive_failures + 1
    else
        self._network.consecutive_failures = 0
    end

    -- 触发回调
    if self._callbacks.on_network_change then
        self._callbacks.on_network_change(status, prev_status)
    end

    -- 网络恢复时自动同步
    if prev_status == XiYuanOffline.NETWORK.OFFLINE and
       status == XiYuanOffline.NETWORK.ONLINE and
       self._options.auto_sync then
        -- 延迟执行，等待连接稳定
        self:_schedule_auto_sync()
    end

    return true
end

function XiYuanOffline:get_network_status()
    return self._network
end

function XiYuanOffline:is_online()
    return self._network.status == XiYuanOffline.NETWORK.ONLINE
end

function XiYuanOffline:_schedule_auto_sync()
    if self._options.auto_sync_delay <= 0 then
        return
    end
    self._auto_sync_scheduled = true

    -- 使用协程实现非阻塞延迟执行
    local delay = self._options.auto_sync_delay
    local co = coroutine.create(function()
        -- 分段 sleep（每 5 秒检查一次是否还需要执行）
        local elapsed = 0
        while elapsed < delay and self._auto_sync_scheduled do
            local step = math.min(5, delay - elapsed)
            coroutine.yield(step)
            elapsed = elapsed + step
        end
        if self._auto_sync_scheduled then
            self:process_queue()
            self._auto_sync_scheduled = false
            -- 重新调度下一次
            self:_schedule_auto_sync()
        end
    end)
    table.insert(self._timers, co)
    -- 立即执行一步以启动协程
    local ok, sleep_time = coroutine.resume(co)
    if ok and sleep_time then
        self:_run_timer_loop(sleep_time)
    end
end

--- 内部定时器循环（使用 socket.select 实现非阻塞 sleep）
function XiYuanOffline:_run_timer_loop(sleep_time)
    -- 使用 socket.select 实现非忙等待
    local socket = pcall(require, "socket")
    if socket then
        socket.select(nil, nil, sleep_time)
    end
    -- 恢复协程继续执行
    if #self._timers > 0 then
        local co = self._timers[1]
        local ok, next_sleep = coroutine.resume(co)
        if coroutine.status(co) == "dead" then
            table.remove(self._timers, 1)
        elseif ok and next_sleep then
            self:_run_timer_loop(next_sleep)
        end
    end
end

function XiYuanOffline:check_and_sync()
    if self._auto_sync_scheduled and self:is_online() then
        self._auto_sync_scheduled = false
        return self:process_queue()
    end
    return {processed = 0, skipped = 0, reason = "not scheduled"}
end

------------------------------------------------------------------------------
-- 队列管理
------------------------------------------------------------------------------

function XiYuanOffline:_sort_pending_queue()
    table.sort(self._queues.pending, function(a, b)
        if a.priority ~= b.priority then
            return a.priority < b.priority
        end
        return a.created_at < b.created_at
    end)
end

function XiYuanOffline:get_queue_size()
    return #self._queues.pending + #self._queues.syncing
end

function XiYuanOffline:get_pending_count()
    return #self._queues.pending
end

function XiYuanOffline:get_failed_count()
    return #self._queues.failed
end

function XiYuanOffline:get_stats()
    return {
        pending = #self._queues.pending,
        syncing = #self._queues.syncing,
        failed = #self._queues.failed,
        completed = #self._queues.completed,
        total = self:get_queue_size(),
        network = self._network.status,
    }
end

function XiYuanOffline:clear_completed()
    local count = #self._queues.completed
    self._queues.completed = {}
    self:_mark_dirty()
    return count
end

function XiYuanOffline:clear_failed()
    local count = #self._queues.failed
    for _, op in ipairs(self._queues.failed) do
        self._index[op.id] = nil
    end
    self._queues.failed = {}
    self:_mark_dirty()
    return count
end

function XiYuanOffline:clear_all()
    self._queues = {
        pending = {},
        syncing = {},
        failed = {},
        completed = {},
    }
    self._index = {}
    self:_mark_dirty()
end

------------------------------------------------------------------------------ @en Save
-- 持久化 @en Save
------------------------------------------------------------------------------ @en Save

function XiYuanOffline:save()
    if not self._options.persist_path then
        return false, "no persist path"
    end

    local data = {
        queues = self._queues,
        options = self._options,
        saved_at = os.time(),
    }

    -- 优先使用 JSON 安全序列化，降级到 Lua 格式
    local ok, content = pcall(function()
        return require("ext.bindings.json").encode(data)
    end)
    if not ok or not content then
        content = string.format("return %s", self:_serialize(data))
    end

    local file <close>, err = io.open(self._options.persist_path, "w")
    if not file then
        return false, err
    end

    file:write(content)

    self._dirty = false
    return true
end

function XiYuanOffline:_load()
    if not self._options.persist_path then
        return false
    end

    local file <close>, err = io.open(self._options.persist_path, "r")
    if not file then
        return false, err
    end

    local content = file:read("*a")

    -- 优先使用 JSON 解析（安全）；降级到 loadstring（兼容旧格式）
    local ok, data = pcall(function()
        return require("ext.bindings.json").decode(content)
    end)
    if not ok or not data then
        ok, data = pcall(function()
            local f, err = load("return " .. content, "offline_data", "t")
            if not f then return nil end
            return f()
        end)
        if not ok or not data then
            return false, "invalid data"
        end
    end

    self._queues = data.queues or self._queues
    self._options = data.options or self._options

    -- 重建索引
    self._index = {}
    local all_queues = {self._queues.pending, self._queues.syncing, self._queues.failed, self._queues.completed}
    for _, queue in ipairs(all_queues) do
        for _, op in ipairs(queue) do
            self._index[op.id] = op
        end
    end

    return true
end

function XiYuanOffline:_mark_dirty()
    self._dirty = true
end

function XiYuanOffline:_serialize(data, depth)
    depth = (depth or 0) + 1
    if depth > 32 then return "{}" end -- 防深层递归

    local count = 0
    for _ in pairs(data) do count = count + 1 end
    -- table.create 兼容性（Lua 5.4+，降级到手动创建）
    local parts = (table.create or function(n) local t = {}; for i=1,n do t[i]=nil end; return t end)(count + 2)
    parts[1] = "{"
    local n = 1

    for k, v in pairs(data) do
        if type(v) ~= "nil" then
            n = n + 1
            if type(k) == "string" then
                if type(v) == "string" then
                    parts[n] = "[\"" .. k .. "\"]=" .. string.format("%q", v) .. ","
                elseif type(v) == "table" then
                    parts[n] = "[\"" .. k .. "\"]=" .. self:_serialize(v, depth) .. ","
                else
                    parts[n] = "[\"" .. k .. "\"]=" .. tostring(v) .. ","
                end
            else
                if type(v) == "string" then
                    parts[n] = "[" .. k .. "]=" .. string.format("%q", v) .. ","
                elseif type(v) == "table" then
                    parts[n] = "[" .. k .. "]=" .. self:_serialize(v, depth) .. ","
                else
                    parts[n] = "[" .. k .. "]=" .. tostring(v) .. ","
                end
            end
        end
    end

    n = n + 1
    parts[n] = "}"
    return table.concat(parts, "", 1, n)
end

------------------------------------------------------------------------------
-- 回调
------------------------------------------------------------------------------

--- 网络变化回调 @en Network change callback
function XiYuanOffline:on_network_change(callback)
    self._callbacks.on_network_change = callback
end

--- 操作入队回调 @en Operation queued callback
function XiYuanOffline:on_operation_queued(callback)
    self._callbacks.on_operation_queued = callback
end

--- 操作完成回调 @en Operation complete callback
function XiYuanOffline:on_operation_complete(callback)
    self._callbacks.on_operation_complete = callback
end

--- 操作失败回调 @en Operation failed callback
function XiYuanOffline:on_operation_failed(callback)
    self._callbacks.on_operation_failed = callback
end

--- 同步开始回调 @en Sync start callback
function XiYuanOffline:on_sync_start(callback)
    self._callbacks.on_sync_start = callback
end

--- 同步完成回调 @en Sync complete callback
function XiYuanOffline:on_sync_complete(callback)
    self._callbacks.on_sync_complete = callback
end

------------------------------------------------------------------------------
-- 便捷方法
------------------------------------------------------------------------------

--- 队列发送邮件 @en Queue send mail operation
function XiYuanOffline:queue_send_mail(params, options)
    return self:enqueue(XiYuanOffline.OPERATION.SEND_MAIL, params, options)
end

--- 队列移动邮件 @en Queue move mail operation
function XiYuanOffline:queue_move_mail(mail_id, folder, options)
    return self:enqueue(XiYuanOffline.OPERATION.MOVE_MAIL, {
        mail_id = mail_id,
        folder = folder,
    }, options)
end

--- 队列删除邮件 @en Queue delete mail operation
function XiYuanOffline:queue_delete_mail(mail_id, options)
    return self:enqueue(XiYuanOffline.OPERATION.DELETE_MAIL, {
        mail_id = mail_id,
    }, options)
end

--- 队列更新设置 @en Queue update settings operation
function XiYuanOffline:queue_update_settings(settings, options)
    return self:enqueue(XiYuanOffline.OPERATION.UPDATE_SETTINGS, {
        settings = settings,
    }, options)
end

------------------------------------------------------------------------------
-- 辅助方法
------------------------------------------------------------------------------

--- 生成唯一 ID @en Generate unique ID
function XiYuanOffline:_generate_id()
    return string.format("offline_%d_%d", os.time(), math.random(1000, 9999))
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

--- 设置选项 @en Set option
function XiYuanOffline:set_option(key, value)
    self._options[key] = value
end

--- 获取选项 @en Get option
function XiYuanOffline:get_option(key)
    return self._options[key]
end

------------------------------------------------------------------------------
-- 便捷函数
------------------------------------------------------------------------------

--- 创建持久化实例 @en Create with persistence
function XiYuanOffline.create_with_persistence(path)
    return XiYuanOffline.new({
        persist_path = path,
        auto_sync = true,
    })
end

return XiYuanOffline
