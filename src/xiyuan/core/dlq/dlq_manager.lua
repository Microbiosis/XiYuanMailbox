--[[
    DLQ Manager Module - Business Logic & Public API
    死信队列管理器模块 - 业务逻辑与公共API

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Contains all public API functions for DLQ operations.
    包含所有死信队列操作的公共API函数。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local constants = require("xiyuan.core.dlq.dlq_constants")
local DLQStatus = constants.DLQStatus
local FailureReason = constants.FailureReason
local default_config = constants.default_config
local storage = require("xiyuan.core.dlq.dlq_storage")
local notifier = require("xiyuan.core.dlq.dlq_notifier")
local error_codes_ok, error_codes = pcall(require, "xiyuan.core.error_codes")
if not error_codes_ok then
    error_codes = {
        new = function(code, msg, ctx)
            return {code = code, message = msg or code, context = ctx or {}}
        end
    }
end
local logger_ok, logger = pcall(require, "xiyuan.core.logger")
if not logger_ok then
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end,
    }
end
-- ============================================================================
-- Config & State / 配置与状态
-- ============================================================================
local config = {}
local state = {}
-- ============================================================================
-- Config Merge / 配置合并
-- ============================================================================
local function merge_smtp_config(user_config)
    if not user_config.smtp or type(user_config.smtp) ~= "table" then
        return
    end
    config.smtp = config.smtp or {}
    for sk, sv in pairs(user_config.smtp) do
        config.smtp[sk] = sv
    end
end
local function merge_templates_config(user_config)
    if not user_config.templates or type(user_config.templates) ~= "table" then
        return
    end
    config.templates = config.templates or {}
    for tk, tv in pairs(user_config.templates) do
        config.templates[tk] = tv
    end
end
local function merge_notification_config(user_config)
    if not user_config.notification or type(user_config.notification) ~= "table" then
        return
    end
    config.notification = config.notification or {}
    for nk, nv in pairs(user_config.notification) do
        if type(nv) == "table" then
            config.notification[nk] = config.notification[nk] or {}
            for sk, sv in pairs(nv) do
                config.notification[nk][sk] = sv
            end
        else
            config.notification[nk] = nv
        end
    end
end
local function merge_user_config(user_config)
    for k, v in pairs(user_config) do
        if k == "smtp" then
            merge_smtp_config(user_config)
        elseif k == "templates" then
            merge_templates_config(user_config)
        elseif k == "notification" then
            merge_notification_config(user_config)
        else
            config[k] = v
        end
    end
end
-- ============================================================================
-- Internal Functions / 内部函数
-- ============================================================================
local function count_total_entries()
    local total = 0
    for _, entries in pairs(state.status_index) do
        total = total + #entries
    end
    return total
end
local function is_capacity_exceeded()
    return count_total_entries() >= (config.max_entries or 50000)
end
local function build_dlq_entry(mail_data, failure_info, dlq_id)
    return {
        dlq_id = dlq_id,
        mail_data = {
            mail_id = mail_data.mail_id or "",
            user_id = mail_data.user_id or "",
            from = mail_data.from or "",
            to = mail_data.to or {},
            subject = mail_data.subject or "",
            body = mail_data.body or "",
            headers = mail_data.headers or {},
            attachments = mail_data.attachments or {}
        },
        failure_info = {
            reason = failure_info.reason or FailureReason.UNKNOWN,
            error_code = failure_info.error_code or "UNKNOWN",
            error_message = failure_info.error_message or "",
            retry_count = failure_info.retry_count or 0,
            last_attempt = failure_info.last_attempt or os.time()
        },
        status = DLQStatus.PENDING,
        created_at = os.time(),
        updated_at = os.time(),
        processed_at = nil,
        reprocess_count = 0,
        last_error = nil
    }
end
local function update_stats_for_new_entry(failure_info)
    state.stats.total_received = state.stats.total_received + 1
    local reason = failure_info.reason or FailureReason.UNKNOWN
    state.stats.by_reason[reason] = (state.stats.by_reason[reason] or 0) + 1
end
local function should_notify(new_entry_count)
    return notifier.should_notify(new_entry_count)
end
-- ============================================================================
-- Public API / 公共接口
-- ============================================================================
local _M = {
    _VERSION = "2.0.0",
    _AUTHOR = "Microbiosis",
    Status = DLQStatus,
    Reason = FailureReason
}
function _M.init(user_config)
    -- Reset config / 重置配置
    for k, v in pairs(default_config) do
        config[k] = v
    end

    -- Merge user config / 合并用户配置
    if user_config then
        merge_user_config(user_config)
    end

    -- Ensure storage directory / 确保存储目录存在
    if not storage.ensure_storage_dir() then
        logger.error("[DLQ] Failed to create storage directory")
        return false, "Failed to create storage directory"
    end

    -- Initialize storage / 初始化存储
    storage.set_config(config)
    storage.init_state()
    storage.load()

    -- Sync state from storage / 从存储同步状态
    storage.get_state()

    -- Initialize notifier / 初始化通知器
    notifier.set_config(config)
    notifier.init_state()

    state.initialized = true

    logger.info(string.format(
        "[DLQ] DLQ manager initialized v%s, max_retry: %d, notify: %s",
        _M._VERSION, config.max_retry_count, tostring(config.notify_enabled)
    ))
    return true
end
function _M.add(mail_data, failure_info)
    if not state.initialized then
        return false, error_codes.new("SYS_001", "DLQ module not initialized")
    end

    if not mail_data or not failure_info then
        return false, error_codes.new("VAL_001", "Mail data and failure info are required")
    end

    if is_capacity_exceeded() then
        return false, error_codes.new("DLQ_001", "DLQ capacity exceeded")
    end

    local dlq_id = storage.generate_dlq_id()
    local entry = build_dlq_entry(mail_data, failure_info, dlq_id)

    state.dlq_db[dlq_id] = entry
    storage.update_user_index(mail_data.user_id, dlq_id)
    storage.update_status_index(dlq_id, nil, DLQStatus.PENDING)
    update_stats_for_new_entry(failure_info)
    storage.save()

    if should_notify(1) then
        notifier.queue_entry(entry)
    end

    logger.warn(string.format(
        "[DLQ] Mail %s added to DLQ, reason: %s",
        mail_data.mail_id or "unknown", failure_info.reason or FailureReason.UNKNOWN
    ))

    return true, nil, dlq_id
end
function _M.queue_notification(entry)
    notifier.queue_entry(entry)
end
function _M.flush_notification_queue()
    return notifier.flush_queue()
end
function _M.get(dlq_id)
    return state.dlq_db[dlq_id]
end
function _M.list(filters)
    local results = {}
    filters = filters or {}

    for _, entry in pairs(state.dlq_db) do
        local match = true

        if filters.status and entry.status ~= filters.status then
            match = false
        end

        if filters.user_id and entry.mail_data.user_id ~= filters.user_id then
            match = false
        end

        if filters.reason and entry.failure_info.reason ~= filters.reason then
            match = false
        end

        if match then
            table.insert(results, entry)
        end
    end

    return results
end
function _M.reprocess(dlq_id,_)
    local entry = state.dlq_db[dlq_id]
    if not entry then
        return false, error_codes.new("DLQ_002", "Entry not found")
    end

    if entry.status == DLQStatus.PROCESSING then
        return false, error_codes.new("DLQ_003", "Entry already being processed")
    end

    -- Update status / 更新状态
    storage.update_status_index(dlq_id, entry.status, DLQStatus.PROCESSING)
    entry.status = DLQStatus.PROCESSING
    entry.updated_at = os.time()
    entry.reprocess_count = entry.reprocess_count + 1

    storage.save()

    -- Actual reprocessing logic / 实际的重投处理逻辑
    local error_msg = nil
    local success

    -- Check retry count limit / 检查重试次数限制
    local max_retries = config.max_retry_count or 5
    if entry.reprocess_count > max_retries then
        logger.error(string.format(
            "[DLQ] Entry %s exceeded max retries (%d), marking as permanent failure",
            dlq_id, max_retries
        ))
        entry.status = DLQStatus.FAILED
        storage.save()
        return false, error_codes.new("DLQ_004", "Exceeded maximum retry attempts")
    end

    -- Get SMTP config for retry / 获取SMTP配置用于重试
    local smtp_config = config.smtp or {}
    if smtp_config.host and smtp_config.port then
        -- Attempt to resend via SMTP / 尝试通过SMTP重新发送
        local smtp_ok, smtp_err = pcall(function()
            -- Load SMTP module / 加载SMTP模块
            local smtp = require("xiyuan.lib.net.smtp")
            local mail = {
                from = entry.mail_data.from,
                to = entry.mail_data.to,
                subject = entry.mail_data.subject,
                body = entry.mail_data.body,
                headers = entry.mail_data.headers,
                attachments = entry.mail_data.attachments
            }
            return smtp.send(smtp_config, mail)
        end)

        if smtp_ok then
            success = true
            logger.info(string.format("[DLQ] Entry %s reprocessed successfully", dlq_id))
        else
            success = false
            error_msg = tostring(smtp_err)
            logger.warn(string.format(
                "[DLQ] Entry %s reprocess failed: %s",
                dlq_id, error_msg or "unknown error"
            ))
        end
    else
        -- No SMTP config available / 没有可用的SMTP配置
        success = false
        error_msg = "No SMTP configuration available for retry"
        logger.warn(string.format("[DLQ] Entry %s skipped: %s", dlq_id, error_msg))
    end

    if success then
        return _M.mark_completed(dlq_id, {success = true})
    else
        return _M.mark_failed(dlq_id, error_msg)
    end
end
function _M.mark_completed(dlq_id,_)
    local entry = state.dlq_db[dlq_id]
    if not entry then
        return false
    end

    storage.update_status_index(dlq_id, entry.status, DLQStatus.COMPLETED)
    entry.status = DLQStatus.COMPLETED
    entry.processed_at = os.time()
    entry.updated_at = os.time()

    state.stats.total_processed = state.stats.total_processed + 1
    storage.save()

    return true
end
function _M.mark_failed(dlq_id, error_message)
    local entry = state.dlq_db[dlq_id]
    if not entry then
        return false
    end

    storage.update_status_index(dlq_id, entry.status, DLQStatus.RETRYING)
    entry.status = DLQStatus.RETRYING
    entry.last_error = error_message
    entry.updated_at = os.time()

    storage.save()

    return true
end
function _M.discard(dlq_ids, user_id)
    if type(dlq_ids) == "string" then
        dlq_ids = {dlq_ids}
    end

    local discarded = 0
    for _, dlq_id in ipairs(dlq_ids) do
        local entry = state.dlq_db[dlq_id]
        if entry then
            if user_id and entry.mail_data.user_id ~= user_id then
                goto continue
            end

            storage.update_status_index(dlq_id, entry.status, DLQStatus.DISCARDED)
            entry.status = DLQStatus.DISCARDED
            entry.updated_at = os.time()
            discarded = discarded + 1

            ::continue::
        end
    end

    state.stats.total_discarded = state.stats.total_discarded + discarded
    storage.save()

    return discarded
end
function _M.discard_all(user_id, filters)
    local to_discard = _M.list(filters or {})
    local dlq_ids = {}
    for _, entry in ipairs(to_discard) do
        table.insert(dlq_ids, entry.dlq_id)
    end
    return _M.discard(dlq_ids, user_id)
end
function _M.save()
    return storage.save()
end
function _M.load()
    storage.load()
    storage.get_state()
end
function _M.get_stats(user_id)
    local stats = {
        total = 0,
        by_status = {},
        by_reason = {}
    }

    for _, entry in pairs(state.dlq_db) do
        if user_id and entry.mail_data.user_id ~= user_id then
            goto continue
        end

        stats.total = stats.total + 1
        stats.by_status[entry.status] = (stats.by_status[entry.status] or 0) + 1

        local reason = entry.failure_info.reason
        stats.by_reason[reason] = (stats.by_reason[reason] or 0) + 1

        ::continue::
    end

    return stats
end
function _M.get_monitor_summary()
    return {
        total_entries = count_total_entries(),
        by_status = state.stats and {
            pending = #(state.status_index[DLQStatus.PENDING] or {}),
            processing = #(state.status_index[DLQStatus.PROCESSING] or {}),
            completed = #(state.status_index[DLQStatus.COMPLETED] or {}),
            discarded = #(state.status_index[DLQStatus.DISCARDED] or {})
        } or {},
        by_reason = state.stats and state.stats.by_reason or {},
        notification = notifier.get_notification_state()
    }
end
function _M.get_notification_status()
    return notifier.get_notification_state()
end
function _M.cleanup_old_entries(before_timestamp, keep_statuses)
    before_timestamp = before_timestamp or (os.time() - 90 * 86400)
    keep_statuses = keep_statuses or {DLQStatus.PENDING, DLQStatus.PROCESSING}

    local cleaned = 0
    for dlq_id, entry in pairs(state.dlq_db) do
        if entry.created_at < before_timestamp then
            local should_keep = false
            for _, status in ipairs(keep_statuses) do
                if entry.status == status then
                    should_keep = true
                    break
                end
            end

            if not should_keep then
                storage.update_status_index(dlq_id, entry.status, DLQStatus.DISCARDED)
                entry.status = DLQStatus.DISCARDED
                entry.updated_at = os.time()
                cleaned = cleaned + 1
            end
        end
    end

    storage.save()
    return cleaned
end
function _M.set_config(new_config)
    merge_user_config(new_config)
    storage.set_config(config)
    notifier.set_config(config)
end
function _M.get_config()
    return config
end
function _M.shutdown()
    storage.save()
    logger.info("[DLQ] DLQ manager shutdown")
end
return _M
