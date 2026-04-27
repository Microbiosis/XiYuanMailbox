--[[
    Trash Operations Module
    回收站操作模块
    Provides core trash operations: delete, restore, list, stats, empty, purge
    提供核心回收站操作：删除、恢复、列出、统计、清空、清除
]]
-- ============================================================================
-- Import from core module / 从核心模块导入
-- ============================================================================
local core = require("xiyuan.core.trash_core")
local _M = core._M
local state = core.state
local config = core.config
local TrashStatus = core.TrashStatus
local _error_codes = core.error_codes
local __logger = core.logger
local get_storage_dir = core.get_storage_dir
local ensure_storage_dir = core.ensure_storage_dir
local generate_trash_id = core.generate_trash_id
local calculate_expiration = core.calculate_expiration
local is_expired = core.is_expired
local _serialize_table = core.serialize_table
local _deserialize_table = core.deserialize_table
-- ============================================================================
-- Async Cleanup Coroutine (Helper for operations) / 异步清理协程（操作辅助）
-- ============================================================================
local function async_cleanupCoroutine()
    local total_purged = 0
    local total_failed = 0
    local users = {}
    for user_id, _ in pairs(state.user_trashes) do
        table.insert(users, user_id)
    end
    state.cleanup_task.total_items = #users
    state.cleanup_task.progress = 0
    state.cleanup_task.start_time = os.time()
    logger.info(string.format("[TRASH] Starting async cleanup for %d users", #users))
    for user_idx, user_id in ipairs(users) do
        if user_idx % config.async_batch_size == 0 then
            core.update_cleanup_progress(user_idx - 1, total_failed)
            coroutine.yield(false)
            core.sleep_ms(config.async_batch_delay_ms)
        end
        state.cleanup_task.current_user = user_id
        local trash_ids = state.user_trashes[user_id] or {}
        local user_purged = 0
        local user_failed = 0
        for _, trash_id in ipairs(trash_ids) do
            local entry = state.trash_db[trash_id]
            if entry and is_expired(entry) then
                local success, err = pcall(function()
                    entry.status = TrashStatus.DELETED
                    entry.deleted_at = os.time()
                    state.trash_db[trash_id] = nil
                    for i, tid in ipairs(state.user_trashes[user_id]) do
                        if tid == trash_id then
                            table.remove(state.user_trashes[user_id], i)
                            break
                        end
                    end
                end)
                if success then
                    user_purged = user_purged + 1
                else
                    user_failed = user_failed + 1
                    logger.warn(string.format("[TRASH] Failed to purge item %s: %s", trash_id, tostring(err)))
                end
            end
        end
        total_purged = total_purged + user_purged
        total_failed = total_failed + user_failed
        core.update_cleanup_progress(user_idx, total_failed)
    end
    logger.info("[TRASH] Persisting cleanup changes...")
    local save_success = _M.save()
    if not save_success then
        total_failed = total_failed + 1
        state.cleanup_task.last_error = "Failed to persist cleanup changes"
    end
    state.cleanup_task.end_time = os.time()
    state.cleanup_task.processed_items = #users
    state.cleanup_task.progress = 100
    if total_failed > 0 and total_failed >= total_purged then
        state.cleanup_task.status = core.CleanupStatus.FAILED
        state.cleanup_task.last_error = "Cleanup completed with high failure rate"
    else
        state.cleanup_task.status = core.CleanupStatus.COMPLETED
    end
    local duration = state.cleanup_task.end_time - state.cleanup_task.start_time
    logger.info(string.format("[TRASH] Async cleanup completed: purged=%d, failed=%d, duration=%ds",
        total_purged, total_failed, duration))
    return true, total_purged, total_failed
end
-- Export for async module / 导出供异步模块使用
_M.async_cleanupCoroutine = async_cleanupCoroutine
-- ============================================================================
-- Trash Operations / 回收站操作
-- ============================================================================
function _M.init(user_config)
    for k, v in pairs(core.default_config) do
        config[k] = v
    end
    if user_config then
        for k, v in pairs(user_config) do
            config[k] = v
        end
    end
    if not ensure_storage_dir() then
        logger.error("[TRASH] Failed to create storage directory: " .. get_storage_dir())
        return false, "Failed to create storage directory"
    end
    local success = _M.load()
    if not success then
        logger.warn("[TRASH] Failed to load existing trash data, starting fresh")
    end
    state.cleanup_task = {
        status = core.CleanupStatus.IDLE,
        progress = 0,
        total_items = 0,
        processed_items = 0,
        failed_items = 0,
        current_user = nil,
        start_time = nil,
        end_time = nil,
        last_error = nil,
        retry_count = 0
    }
    if config.auto_cleanup_enabled then
        _M.start_auto_cleanup()
    end
    state.initialized = true
    logger.info("[TRASH] Trash module initialized v" .. _M._VERSION .. ", retention: " .. config.retention_days .. " days")
    return true
end
function _M.delete(mail_id, user_id, original_folder, metadata)
    if not state.initialized then
        return false, error_codes.new("SYS_001", "Trash module not initialized")
    end
    if not mail_id or not user_id then
        return false, error_codes.new("VAL_001", "Mail ID and User ID are required")
    end
    local current_count = 0
    if state.user_trashes[user_id] then
        current_count = #state.user_trashes[user_id]
    end
    if current_count >= config.max_capacity then
        if config.auto_purge_on_full then
            if state.cleanup_task.status ~= core.CleanupStatus.RUNNING then
                _M.trigger_async_cleanup()
            end
        else
            return false, error_codes.new("TRASH_001", "Trash capacity exceeded")
        end
    end
    local trash_id = generate_trash_id(mail_id, user_id)
    local entry = {
        trash_id = trash_id,
        mail_id = mail_id,
        user_id = user_id,
        original_folder = original_folder or "INBOX",
        status = TrashStatus.PENDING,
        deleted_at = os.time(),
        expired_at = calculate_expiration(),
        metadata = metadata or {}
    }
    state.trash_db[trash_id] = entry
    if not state.user_trashes[user_id] then
        state.user_trashes[user_id] = {}
    end
    table.insert(state.user_trashes[user_id], trash_id)
    _M.save()
    logger.debug(string.format("[TRASH] Mail %s moved to trash for user %s", mail_id, user_id))
    return true, nil, trash_id
end
function _M.restore(trash_id, user_id)
    if not state.initialized then
        return false, error_codes.new("SYS_001", "Trash module not initialized")
    end
    local entry = state.trash_db[trash_id]
    if not entry then
        return false, error_codes.new("TRASH_002", "Trash entry not found")
    end
    if entry.user_id ~= user_id then
        return false, error_codes.new("PERM_002", "Permission denied")
    end
    if is_expired(entry) then
        _M.permanent_delete(trash_id, user_id)
        return false, error_codes.new("TRASH_003", "Trash entry has expired")
    end
    entry.status = TrashStatus.ACTIVE
    entry.restored_at = os.time()
    if state.user_trashes[user_id] then
        for i, tid in ipairs(state.user_trashes[user_id]) do
            if tid == trash_id then
                table.remove(state.user_trashes[user_id], i)
                break
            end
        end
    end
    _M.save()
    logger.info(string.format("[TRASH] Mail %s restored from trash for user %s", entry.mail_id, user_id))
    return true, nil, {
        mail_id = entry.mail_id,
        original_folder = entry.original_folder,
        metadata = entry.metadata
    }
end
function _M.permanent_delete(trash_id, user_id)
    if not state.initialized then
        return false, error_codes.new("SYS_001", "Trash module not initialized")
    end
    local entry = state.trash_db[trash_id]
    if not entry then
        return false, error_codes.new("TRASH_002", "Trash entry not found")
    end
    if entry.user_id ~= user_id then
        return false, error_codes.new("PERM_002", "Permission denied")
    end
    entry.status = TrashStatus.DELETED
    entry.deleted_at = os.time()
    state.trash_db[trash_id] = nil
    if state.user_trashes[user_id] then
        for i, tid in ipairs(state.user_trashes[user_id]) do
            if tid == trash_id then
                table.remove(state.user_trashes[user_id], i)
                break
            end
        end
    end
    _M.save()
    logger.debug(string.format("[TRASH] Mail %s permanently deleted for user %s", entry.mail_id, user_id))
    return true
end
function _M.list(user_id, options)
    if not state.initialized then
        return {}
    end
    options = options or {}
    local entries = {}
    local trash_ids = state.user_trashes[user_id] or {}
    for _, trash_id in ipairs(trash_ids) do
        local entry = state.trash_db[trash_id]
        if entry and entry.status == TrashStatus.PENDING then
            if options.include_expired or not is_expired(entry) then
                if options.expired_only and is_expired(entry) then
                    table.insert(entries, entry)
                elseif not options.expired_only then
                    table.insert(entries, entry)
                end
            end
        end
    end
    table.sort(entries, function(a, b)
        return (a.deleted_at or 0) > (b.deleted_at or 0)
    end)
    if options.offset or options.limit then
        local offset = options.offset or 0
        local limit = options.limit or #entries
        local result = {}
        for i = offset + 1, math.min(offset + limit, #entries) do
            table.insert(result, entries[i])
        end
        return result
    end
    return entries
end
function _M.stats(user_id)
    if not state.initialized then
        return { total = 0, active = 0, expired = 0, capacity = config.max_capacity, usage_percent = 0 }
    end
    local trash_ids = state.user_trashes[user_id] or {}
    local total = 0
    local active = 0
    local expired = 0
    for _, trash_id in ipairs(trash_ids) do
        local entry = state.trash_db[trash_id]
        if entry and entry.status == TrashStatus.PENDING then
            total = total + 1
            if is_expired(entry) then
                expired = expired + 1
            else
                active = active + 1
            end
        end
    end
    return {
        total = total,
        active = active,
        expired = expired,
        capacity = config.max_capacity,
        usage_percent = ((total // config.max_capacity) * 100)
    }
end
function _M.empty(user_id, options)
    if not state.initialized then
        return 0
    end
    options = options or {}
    local count = 0
    local trash_ids = state.user_trashes[user_id] or {}
    local to_delete = {}
    for _, trash_id in ipairs(trash_ids) do
        local entry = state.trash_db[trash_id]
        if entry then
            if options.expired_only then
                if is_expired(entry) then
                    table.insert(to_delete, trash_id)
                end
            else
                table.insert(to_delete, trash_id)
            end
        end
    end
    for _, trash_id in ipairs(to_delete) do
        local success = _M.permanent_delete(trash_id, user_id)
        if success then
            count = count + 1
        end
    end
    logger.info(string.format("[TRASH] Emptied %d items from trash for user %s", count, user_id))
    return count
end
function _M.purge_expired(user_id)
    return _M.empty(user_id, {expired_only = true})
end
return _M
