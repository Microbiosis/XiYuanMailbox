--[[
    Trash Async Cleanup Module
    回收站异步清理模块
    Provides async cleanup management: trigger, pause, resume, cancel, status
    提供异步清理管理：触发、暂停、恢复、取消、状态查询
]]
-- ============================================================================
-- Import from core and operations modules / 从核心和操作模块导入
-- ============================================================================
local core = require("xiyuan.core.trash_core")
local ops = require("xiyuan.core.trash_operations")
local _M = core._M
local state = core.state
local config = core.config
local CleanupStatus = core.CleanupStatus
local __logger = core.logger
local _sleep_ms = core.sleep_ms
local _update_cleanup_progress = core.update_cleanup_progress
-- ============================================================================
-- Async Cleanup Management / 异步清理管理
-- ============================================================================
function _M.trigger_async_cleanup()
    if state.cleanup_task.status == CleanupStatus.RUNNING then
        logger.warn("[TRASH] Async cleanup already running")
        return false
    end
    state.cleanup_task = {
        status = CleanupStatus.RUNNING,
        progress = 0,
        total_items = 0,
        processed_items = 0,
        failed_items = 0,
        current_user = nil,
        start_time = os.time(),
        end_time = nil,
        last_error = nil,
        retry_count = 0
    }
    state.cleanup_co = coroutine.create(ops.async_cleanupCoroutine)
    logger.info("[TRASH] Async cleanup task triggered")
    return true
end
function _M.resume_async_cleanup()
    if not state.cleanup_co then
        return false, 0
    end
    if state.cleanup_task.status ~= CleanupStatus.RUNNING then
        return false, state.cleanup_task.progress
    end
    if coroutine.status(state.cleanup_co) == "dead" then
        state.cleanup_co = nil
        return false, 100
    end
    return true, state.cleanup_task.progress
end
function _M.get_cleanup_status()
    return {
        status = state.cleanup_task.status,
        progress = state.cleanup_task.progress,
        total_items = state.cleanup_task.total_items,
        processed_items = state.cleanup_task.processed_items,
        failed_items = state.cleanup_task.failed_items,
        current_user = state.cleanup_task.current_user,
        start_time = state.cleanup_task.start_time,
        end_time = state.cleanup_task.end_time,
        last_error = state.cleanup_task.last_error,
        retry_count = state.cleanup_task.retry_count,
        is_running = (state.cleanup_task.status == CleanupStatus.RUNNING)
    }
end
function _M.pause_async_cleanup()
    if state.cleanup_task.status ~= CleanupStatus.RUNNING then
        return false
    end
    state.cleanup_task.status = CleanupStatus.PAUSED
    logger.info("[TRASH] Async cleanup paused at " .. state.cleanup_task.progress .. "%")
    return true
end
function _M.resume_paused_cleanup()
    if state.cleanup_task.status ~= CleanupStatus.PAUSED then
        return false
    end
    state.cleanup_task.status = CleanupStatus.RUNNING
    logger.info("[TRASH] Async cleanup resumed")
    return true
end
function _M.cancel_async_cleanup()
    if state.cleanup_task.status == CleanupStatus.IDLE or
       state.cleanup_task.status == CleanupStatus.COMPLETED or
       state.cleanup_task.status == CleanupStatus.FAILED then
        return false
    end
    state.cleanup_co = nil
    state.cleanup_task.status = CleanupStatus.IDLE
    state.cleanup_task.progress = 0
    logger.info("[TRASH] Async cleanup cancelled")
    return true
end
function _M.retry_failed_cleanup()
    if state.cleanup_task.retry_count >= config.max_retry_attempts then
        logger.warn(string.format("[TRASH] Max retry attempts (%d) reached", config.max_retry_attempts))
        return false
    end
    state.cleanup_task.retry_count = state.cleanup_task.retry_count + 1
    state.cleanup_task.status = CleanupStatus.RUNNING
    state.cleanup_task.last_error = nil
    logger.info(string.format("[TRASH] Retrying cleanup (attempt %d/%d)",
        state.cleanup_task.retry_count, config.max_retry_attempts))
    return true
end
return _M
