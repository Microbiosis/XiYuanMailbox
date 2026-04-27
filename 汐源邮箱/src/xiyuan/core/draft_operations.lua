--[[
    Draft Manager - 草稿操作模块
    Draft Manager Module - Draft Operations
    包含：自动保存、清理、统计、导入导出、关闭
]]
local defines = require("xiyuan.core.draft_defines")
local DraftStatus = defines.DraftStatus
local config = defines.config
local state = defines.state
local serialize = defines.serialize
local deep_copy = defines.deep_copy
local get_expiration_time = defines.get_expiration_time
local logger = defines.logger

local _M = {}

-- ============================================================================
-- Auto-Save Functions / 自动保存功能
-- ============================================================================
function _M.start_auto_save(draft_id)
    if not config.auto_save_enabled then
        return
    end
    state.auto_save_timers[draft_id] = {
        started_at = os.time(),
        interval = config.auto_save_interval
    }
    logger.debug("Auto-save started", {draft_id = draft_id})
end

function _M.stop_auto_save(draft_id)
    state.auto_save_timers[draft_id] = nil
    logger.debug("Auto-save stopped", {draft_id = draft_id})
end

function _M.is_auto_save_due(draft_id)
    local timer = state.auto_save_timers[draft_id]
    if not timer then
        return false
    end
    local elapsed = os.time() - timer.started_at
    return elapsed >= timer.interval
end

function _M.reset_auto_save_timer(draft_id)
    if state.auto_save_timers[draft_id] then
        state.auto_save_timers[draft_id].started_at = os.time()
    end
end

-- ============================================================================
-- Cleanup Functions / 清理功能
-- ============================================================================
function _M.cleanup_expired()
    if not state.initialized then
        return 0
    end

    local now = os.time()
    local cleaned = 0

    for draft_id, draft in pairs(state.draft_db) do
        local expiration_time = get_expiration_time(draft_id)
        if now > expiration_time then
            if draft.status == DraftStatus.DRAFT then
                cleaned = cleaned + 1
            elseif draft.status == DraftStatus.SENT then
                local age = now - (draft.sent_at or draft.updated_at)
                if age > (config.expiration_days * 86400) then
                    state.draft_db[draft_id] = nil
                    state.draft_versions[draft_id] = nil
                    cleaned = cleaned + 1
                end
            end
        end
    end

    state.last_cleanup = now
    if cleaned > 0 then
        logger.info("Expired drafts cleaned up", {count = cleaned})
    end
    return cleaned
end

function _M.run_scheduled_cleanup()
    if not config.auto_cleanup_enabled then
        return
    end
    local now = os.time()
    local elapsed = now - state.last_cleanup
    if elapsed >= config.cleanup_interval then
        _M.cleanup_expired()
    end
end

-- ============================================================================
-- Status & Stats Functions / 状态与统计功能
-- ============================================================================
function _M.get_stats(user_id)
    local draft_ids = state.user_drafts[user_id] or {}
    local stats = {
        total = 0,
        drafts = 0,
        sending = 0,
        sent = 0,
        failed = 0
    }

    for _, draft_id in ipairs(draft_ids) do
        local draft = state.draft_db[draft_id]
        if draft then
            stats.total = stats.total + 1
            if draft.status == DraftStatus.DRAFT then
                stats.drafts = stats.drafts + 1
            elseif draft.status == DraftStatus.SENDING then
                stats.sending = stats.sending + 1
            elseif draft.status == DraftStatus.SENT then
                stats.sent = stats.sent + 1
            elseif draft.status == DraftStatus.FAILED then
                stats.failed = stats.failed + 1
            end
        end
    end
    return stats
end

function _M.get_config()
    return deep_copy(config)
end

function _M.update_config(cfg)
    if not cfg then
        return false
    end
    for k, v in pairs(cfg) do
        if defines.default_config[k] ~= nil then
            config[k] = v
        end
    end
    return true
end

-- ============================================================================
-- Import/Export Functions / 导入导出功能
-- ============================================================================
function _M.export_draft(draft_id, filepath, format)
    local draft = state.draft_db[draft_id]
    if not draft then
        return false, "Draft not found"
    end

    format = format or "json"
    local content
    if format == "json" then
        content = serialize(draft)
    else
        return false, "Unsupported format"
    end

    local file = io.open(filepath, "w")
    if not file then
        return false, "Cannot create file"
    end
    file:write(content)
    file:close()
    return true
end

function _M.import_draft(_, filepath, format)
    format = format or "json"
    local file = io.open(filepath, "r")
    if not file then
        return nil, "Cannot open file"
    end
    file:close()

    if format == "json" then
        return nil, "JSON parsing not implemented - use external library"
    else
        return nil, "Unsupported format"
    end
end

-- ============================================================================
-- Shutdown / 关闭
-- ============================================================================
function _M.shutdown()
    for draft_id, _ in pairs(state.auto_save_timers) do
        _M.stop_auto_save(draft_id)
    end
    if state.cleanup_timer then
        state.cleanup_timer = nil
    end
    state.initialized = false
    logger.info("Draft manager shutdown")
    return true
end

return _M
