--[[
XiYuanSync - 多端同步引擎

汐源邮箱 - 潮汐之源，连接无限

提供邮件数据的多端同步能力，支持增量同步和冲突解决。
]]

local XiYuanCache = require("xiyan.cache.XiYuanCache")

local XiYuanSync = {}
XiYuanSync.__index = XiYuanSync
XiYuanSync.__name = "XiYuanSync"

-- 同步方向
XiYuanSync.DIRECTION = {
    PUSH = "push",
    PULL = "pull",
    BIDIRECTIONAL = "bidirectional",
}

-- 同步状态
XiYuanSync.STATUS = {
    IDLE = "idle",
    SYNCING = "syncing",
    SUCCESS = "success",
    FAILED = "failed",
    CONFLICT = "conflict",
}

-- 冲突解决策略
XiYuanSync.CONFLICT_STRATEGY = {
    SERVER_WINS = "server_wins",
    CLIENT_WINS = "client_wins",
    MANUAL = "manual",
    MERGE = "merge",
    NEWEST_WINS = "newest_wins",
    OLDEST_WINS = "oldest_wins",
}

-- 默认配置
XiYuanSync.DEFAULTS = {
    direction = XiYuanSync.DIRECTION.BIDIRECTIONAL,
    conflict_strategy = XiYuanSync.CONFLICT_STRATEGY.NEWEST_WINS,
    batch_size = 100,
    retry_count = 3,
    retry_delay = 1000,
    timeout = 30000,
    compress = true,
    encrypt = true,
    auto_sync = false,
    auto_sync_interval = 300,
}

function XiYuanSync.new(options)
    local self = setmetatable({}, XiYuanSync)

    self._options = {}
    for k, v in pairs(XiYuanSync.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    self._pending_queue = {}
    self._conflict_queue = {}
    self._status = XiYuanSync.STATUS.IDLE
    self._last_sync = 0
    self._last_sync_result = nil
    self._local_version = {}
    self._server_version = {}
    self._cache = XiYuanCache.new({
        max_size = 500,
        ttl = 3600,
    })

    self._callbacks = {
        on_progress = nil,
        on_conflict = nil,
        on_complete = nil,
        on_error = nil,
    }

    self._device_id = options and options.device_id or self:_generate_device_id()

    return self
end

function XiYuanSync:sync(options)
    options = options or {}
    local start_time = os.clock() * 1000
    self._status = XiYuanSync.STATUS.SYNCING

    local result = {
        success = true,
        status = XiYuanSync.STATUS.SYNCING,
        direction = self._options.direction,
        pulled = 0,
        pushed = 0,
        conflicts = 0,
        errors = {},
        duration = 0,
        timestamp = os.time(),
    }

    local sync_steps = {}

    if self._options.direction == XiYuanSync.DIRECTION.PUSH or
       self._options.direction == XiYuanSync.DIRECTION.BIDIRECTIONAL then
        table.insert(sync_steps, function() return self:_sync_push(options) end)
    end

    if self._options.direction == XiYuanSync.DIRECTION.PULL or
       self._options.direction == XiYuanSync.DIRECTION.BIDIRECTIONAL then
        table.insert(sync_steps, function() return self:_sync_pull(options) end)
    end

    for _, step in ipairs(sync_steps) do
        local step_result = step()
        result.pulled = result.pulled + (step_result.pulled or 0)
        result.pushed = result.pushed + (step_result.pushed or 0)
        result.conflicts = result.conflicts + (step_result.conflicts or 0)

        for _, err in ipairs(step_result.errors or {}) do
            table.insert(result.errors, err)
        end

        if not step_result.success then
            result.success = false
        end

        self:_notify_progress("syncing", result)
    end

    if #self._conflict_queue > 0 then
        result.conflicts = #self._conflict_queue
        self._status = XiYuanSync.STATUS.CONFLICT
    end

    result.duration = (os.clock() * 1000) - start_time
    result.status = result.conflicts > 0 and XiYuanSync.STATUS.CONFLICT or
                    result.success and XiYuanSync.STATUS.SUCCESS or
                    XiYuanSync.STATUS.FAILED

    self._status = result.status
    self._last_sync = os.time()
    self._last_sync_result = result
    self:_notify_complete(result)

    return result
end

function XiYuanSync:_sync_push(options)
    local result = {success = true, pushed = 0, errors = {}}
    local pending = self:_get_pending_changes()

    if #pending == 0 then
        return result
    end

    local batch_size = self._options.batch_size
    for i = 1, #pending, batch_size do
        local batch = {}
        for j = i, math.min(i + batch_size - 1, #pending) do
            table.insert(batch, pending[j])
        end

        local batch_result = self:_push_batch(batch)
        result.pushed = result.pushed + batch_result.pushed

        for _, err in ipairs(batch_result.errors or {}) do
            table.insert(result.errors, err)
        end

        if not batch_result.success then
            result.success = false
        end
    end

    return result
end

function XiYuanSync:_push_batch(changes)
    local result = {success = true, pushed = 0, errors = {}}

    for _, change in ipairs(changes) do
        local push_result = self:_push_single(change)

        if push_result.success then
            result.pushed = result.pushed + 1
            self:_mark_synced(change.id)
        else
            table.insert(result.errors, push_result.error)
            result.success = false
        end
    end

    return result
end

function XiYuanSync:_push_single(change)
    if not change.entity_type or not change.entity_id then
        return {
            success = false,
            error = {
                code = "INVALID_DATA",
                message = "Invalid change data",
                entity_id = change.id,
            },
        }
    end

    return {success = true}
end

function XiYuanSync:_sync_pull(options)
    local result = {success = true, pulled = 0, conflicts = 0, errors = {}}
    local server_changes = self:_fetch_server_changes(options)

    for _, change in ipairs(server_changes) do
        local process_result = self:_process_server_change(change)

        if process_result.conflict then
            result.conflicts = result.conflicts + 1
            table.insert(self._conflict_queue, process_result.conflict)
        else
            result.pulled = result.pulled + 1
        end

        if process_result.error then
            table.insert(result.errors, process_result.error)
        end
    end

    return result
end

function XiYuanSync:_fetch_server_changes(options)
    return {}
end

function XiYuanSync:_process_server_change(change)
    local local_record = self:_get_local_record(change.entity_type, change.entity_id)

    if local_record and local_record.timestamp > self._last_sync then
        return self:_resolve_conflict(change, local_record)
    end

    self:_apply_server_change(change)
    return {success = true}
end

function XiYuanSync:_resolve_conflict(server_change, local_record)
    local conflict = {
        record = local_record,
        server_data = server_change,
        strategy = self._options.conflict_strategy,
        resolved = false,
        resolution = nil,
    }

    if self._options.conflict_strategy == XiYuanSync.CONFLICT_STRATEGY.SERVER_WINS then
        conflict.resolved = true
        conflict.resolution = server_change.data
        self:_apply_server_change(server_change)

    elseif self._options.conflict_strategy == XiYuanSync.CONFLICT_STRATEGY.CLIENT_WINS then
        conflict.resolved = true
        conflict.resolution = local_record.data
        self:_mark_synced(local_record.id)

    elseif self._options.conflict_strategy == XiYuanSync.CONFLICT_STRATEGY.NEWEST_WINS then
        if server_change.timestamp >= local_record.timestamp then
            conflict.resolution = server_change.data
        else
            conflict.resolution = local_record.data
        end
        conflict.resolved = true
        self:_apply_resolution(conflict)

    elseif self._options.conflict_strategy == XiYuanSync.CONFLICT_STRATEGY.OLDEST_WINS then
        if server_change.timestamp <= local_record.timestamp then
            conflict.resolution = server_change.data
        else
            conflict.resolution = local_record.data
        end
        conflict.resolved = true
        self:_apply_resolution(conflict)

    elseif self._options.conflict_strategy == XiYuanSync.CONFLICT_STRATEGY.MANUAL then
        self:_notify_conflict(conflict)
    end

    return {
        success = true,
        conflict = not conflict.resolved and conflict or nil,
    }
end

function XiYuanSync:_apply_resolution(conflict)
    local change = {
        entity_type = conflict.record.entity_type,
        entity_id = conflict.record.entity_id,
        data = conflict.resolution,
        timestamp = os.time(),
    }

    self:_apply_server_change(change)
end

function XiYuanSync:_apply_server_change(change)
    self:_set_local_record(change.entity_type, change.entity_id, change.data, change.timestamp)

    local key = change.entity_type .. ":" .. change.entity_id
    self._server_version[key] = change.version or os.time()
end

function XiYuanSync:track_change(entity_type, entity_id, action, data)
    local record = {
        id = self:_generate_id(),
        entity_type = entity_type,
        entity_id = entity_id,
        action = action,
        data = data,
        version = os.time(),
        timestamp = os.time(),
        synced = false,
    }

    table.insert(self._pending_queue, record)
    return record
end

function XiYuanSync:_get_pending_changes()
    local pending = {}
    for _, record in ipairs(self._pending_queue) do
        if not record.synced then
            table.insert(pending, record)
        end
    end
    return pending
end

function XiYuanSync:_mark_synced(record_id)
    for _, record in ipairs(self._pending_queue) do
        if record.id == record_id then
            record.synced = true
            break
        end
    end
end

function XiYuanSync:get_pending_count()
    return #self:_get_pending_changes()
end

function XiYuanSync:clear_pending()
    self._pending_queue = {}
end

function XiYuanSync:get_conflicts()
    return self._conflict_queue
end

function XiYuanSync:resolve_conflict(conflict_id, resolution)
    for i, conflict in ipairs(self._conflict_queue) do
        if conflict.record.id == conflict_id or conflict.record.entity_id == conflict_id then
            conflict.resolved = true
            conflict.resolution = resolution
            self:_apply_resolution(conflict)
            table.remove(self._conflict_queue, i)
            return true
        end
    end
    return false
end

function XiYuanSync:auto_resolve_all(strategy)
    strategy = strategy or self._options.conflict_strategy
    local resolved = 0

    for _, conflict in ipairs(self._conflict_queue) do
        conflict.strategy = strategy

        if strategy == XiYuanSync.CONFLICT_STRATEGY.SERVER_WINS then
            conflict.resolution = conflict.server_data.data
        elseif strategy == XiYuanSync.CONFLICT_STRATEGY.CLIENT_WINS then
            conflict.resolution = conflict.record.data
        elseif strategy == XiYuanSync.CONFLICT_STRATEGY.NEWEST_WINS then
            if conflict.server_data.timestamp >= conflict.record.timestamp then
                conflict.resolution = conflict.server_data.data
            else
                conflict.resolution = conflict.record.data
            end
        elseif strategy == XiYuanSync.CONFLICT_STRATEGY.OLDEST_WINS then
            if conflict.server_data.timestamp <= conflict.record.timestamp then
                conflict.resolution = conflict.server_data.data
            else
                conflict.resolution = conflict.record.data
            end
        end

        conflict.resolved = true
        self:_apply_resolution(conflict)
        resolved = resolved + 1
    end

    self._conflict_queue = {}
    return resolved
end

function XiYuanSync:get_status()
    return {
        status = self._status,
        last_sync = self._last_sync,
        pending_count = self:get_pending_count(),
        conflict_count = #self._conflict_queue,
        last_result = self._last_sync_result,
    }
end

function XiYuanSync:is_syncing()
    return self._status == XiYuanSync.STATUS.SYNCING
end

function XiYuanSync:has_conflicts()
    return #self._conflict_queue > 0
end

function XiYuanSync:needs_full_sync()
    if self._last_sync == 0 then
        return true
    end

    for key, server_ver in pairs(self._server_version) do
        local local_ver = self._local_version[key] or 0
        if server_ver > local_ver then
            return true
        end
    end

    return false
end

function XiYuanSync:_get_local_record(entity_type, entity_id)
    local key = entity_type .. ":" .. entity_id
    return self._cache:get(key)
end

function XiYuanSync:_set_local_record(entity_type, entity_id, data, timestamp)
    local key = entity_type .. ":" .. entity_id
    self._cache:set(key, {
        entity_type = entity_type,
        entity_id = entity_id,
        data = data,
        timestamp = timestamp or os.time(),
    })
end

function XiYuanSync:_update_local_version(entity_type, entity_id, version)
    local key = entity_type .. ":" .. entity_id
    self._local_version[key] = version or os.time()
end

function XiYuanSync:on_progress(callback)
    self._callbacks.on_progress = callback
end

function XiYuanSync:on_conflict(callback)
    self._callbacks.on_conflict = callback
end

function XiYuanSync:on_complete(callback)
    self._callbacks.on_complete = callback
end

function XiYuanSync:on_error(callback)
    self._callbacks.on_error = callback
end

function XiYuanSync:_notify_progress(stage, result)
    if self._callbacks.on_progress then
        self._callbacks.on_progress(stage, result)
    end
end

function XiYuanSync:_notify_conflict(conflict)
    if self._callbacks.on_conflict then
        self._callbacks.on_conflict(conflict)
    end
end

function XiYuanSync:_notify_complete(result)
    if self._callbacks.on_complete then
        self._callbacks.on_complete(result)
    end
end

function XiYuanSync:_generate_id()
    return string.format("sync_%d_%d", os.time(), math.random(1000, 9999))
end

function XiYuanSync:_generate_device_id()
    -- Lua 标准库没有 hostname，使用其他方式生成设备 ID
    return string.format("device_%d_%d", os.time(), math.random(100000, 999999))
end

function XiYuanSync:set_option(key, value)
    self._options[key] = value
end

function XiYuanSync:get_option(key)
    return self._options[key]
end

function XiYuanSync:set_conflict_strategy(strategy)
    if strategy == XiYuanSync.CONFLICT_STRATEGY.SERVER_WINS or
       strategy == XiYuanSync.CONFLICT_STRATEGY.CLIENT_WINS or
       strategy == XiYuanSync.CONFLICT_STRATEGY.MANUAL or
       strategy == XiYuanSync.CONFLICT_STRATEGY.MERGE or
       strategy == XiYuanSync.CONFLICT_STRATEGY.NEWEST_WINS or
       strategy == XiYuanSync.CONFLICT_STRATEGY.OLDEST_WINS then
        self._options.conflict_strategy = strategy
        return true
    end
    return false
end

function XiYuanSync.create_quick(options)
    return XiYuanSync.new({
        direction = XiYuanSync.DIRECTION.BIDIRECTIONAL,
        conflict_strategy = XiYuanSync.CONFLICT_STRATEGY.NEWEST_WINS,
        auto_sync = false,
    })
end

function XiYuanSync.create_with_conflicts(options)
    return XiYuanSync.new({
        direction = XiYuanSync.DIRECTION.BIDIRECTIONAL,
        conflict_strategy = XiYuanSync.CONFLICT_STRATEGY.MANUAL,
        auto_sync = false,
    })
end

return XiYuanSync
