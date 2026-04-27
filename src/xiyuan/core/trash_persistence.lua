--[[
    Trash Persistence & Configuration Module
    回收站持久化与配置模块
    Provides: save/load, auto cleanup timer, config management, shutdown, benchmark
    提供：保存/加载、自动清理定时器、配置管理、关闭、性能测试
]]
-- ============================================================================
-- Import from core module / 从核心模块导入
-- ============================================================================
local core = require("xiyuan.core.trash_core")
local _M = core._M
local state = core.state
local config = core.config
local CleanupStatus = core.CleanupStatus
local logger = core.logger
local get_storage_dir = core.get_storage_dir
local serialize_table = core.serialize_table
local deserialize_table = core.deserialize_table
-- ============================================================================
-- Persistence Functions / 持久化函数
-- ============================================================================
function _M.save()
    local success, err = pcall(function()
        local filepath = get_storage_dir() .. core.SEP .. "trash_db.lua"
        local file = io.open(filepath, "w")
        if not file then
            error("Failed to open file for writing: " .. filepath)
        end
        local data = {
            trash_db = state.trash_db,
            user_trashes = state.user_trashes
        }
        file:write("-- Trash Database\n")
        file:write("-- Auto-generated, do not edit manually\n")
        file:write("return " .. serialize_table(data))
        file:close()
    end)
    if not success then
        logger.error("[TRASH] Failed to save trash data: " .. tostring(err))
        return false
    end
    return true
end
function _M.load()
    local success, err = pcall(function()
        local filepath = get_storage_dir() .. core.SEP .. "trash_db.lua"
        local file = io.open(filepath, "r")
        if not file then
            return
        end
        local content = file:read("*a")
        file:close()
        if content and content ~= "" then
            local data = deserialize_table(content)
            if data then
                state.trash_db = data.trash_db or {}
                state.user_trashes = data.user_trashes or {}
            end
        end
    end)
    if not success then
        logger.error("[TRASH] Failed to load trash data: " .. tostring(err))
        return false
    end
    return true
end
-- ============================================================================
-- Auto Cleanup Functions / 自动清理函数
-- ============================================================================
function _M.start_auto_cleanup()
    if state.cleanup_timer then
        return
    end
    state.cleanup_timer = true
    state.pending_cleanup = true
    logger.info(string.format("[TRASH] Auto cleanup started, interval: %ds, batch_size: %d",
        config.cleanup_interval, config.async_batch_size))
end
function _M.stop_auto_cleanup()
    state.cleanup_timer = nil
    state.pending_cleanup = false
    logger.info("[TRASH] Auto cleanup stopped")
end
function _M.run_cleanup()
    if not config.auto_cleanup_enabled then
        return 0
    end
    _M.trigger_async_cleanup()
    return 0
end
function _M.check_pending_cleanup()
    if state.pending_cleanup and state.cleanup_task.status ~= CleanupStatus.RUNNING then
        _M.trigger_async_cleanup()
        return true
    end
    return false
end
-- ============================================================================
-- Configuration Functions / 配置函数
-- ============================================================================
function _M.set_config(new_config)
    if new_config.retention_days then
        config.retention_days = new_config.retention_days
    end
    if new_config.max_capacity then
        config.max_capacity = new_config.max_capacity
    end
    if new_config.auto_cleanup_enabled ~= nil then
        config.auto_cleanup_enabled = new_config.auto_cleanup_enabled
        if config.auto_cleanup_enabled then
            _M.start_auto_cleanup()
        else
            _M.stop_auto_cleanup()
        end
    end
    if new_config.cleanup_interval then
        config.cleanup_interval = new_config.cleanup_interval
    end
    if new_config.async_batch_size then
        config.async_batch_size = new_config.async_batch_size
    end
    if new_config.async_batch_delay_ms then
        config.async_batch_delay_ms = new_config.async_batch_delay_ms
    end
    if new_config.enable_progress_tracking ~= nil then
        config.enable_progress_tracking = new_config.enable_progress_tracking
    end
    if new_config.max_retry_attempts then
        config.max_retry_attempts = new_config.max_retry_attempts
    end
    logger.info("[TRASH] Configuration updated")
end
function _M.get_config()
    return config
end
-- ============================================================================
-- Cleanup / 清理
-- ============================================================================
function _M.shutdown()
    _M.cancel_async_cleanup()
    _M.stop_auto_cleanup()
    _M.save()
    state.initialized = false
    logger.info("[TRASH] Trash module shutdown")
end
-- ============================================================================
-- Performance Test Support / 性能测试支持
-- ============================================================================
function _M.benchmark_delete(iterations)
    iterations = iterations or 100
    local total_time = 0
    for i = 1, iterations do
        local start = os.clock()
        _M.delete("bench_mail_" .. i, "bench_user", "INBOX", {subject = "Benchmark"})
        local finish = os.clock()
        total_time = total_time + (finish - start)
        local stats = _M.stats("bench_user")
        if stats.total > 0 then
            _M.empty("bench_user")
        end
    end
    return (total_time / iterations) * 1000
end
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
