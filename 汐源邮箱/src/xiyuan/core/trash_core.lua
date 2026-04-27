--[[
    Trash Can & Soft Delete Module - Core Definitions
    回收站与软删除模块 - 核心定义
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Contains: Constants, Configuration, State, Utility Functions
    包含：常量、配置、状态、工具函数
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local _common = require("xiyuan.lib.utils.common")
local ok, error_codes = pcall(require, "xiyuan.core.error_codes")
if not ok or not error_codes then
    error_codes = {
        new = function(code, msg, ctx)
            return {code = code, message = msg or code, context = ctx or {}}
        end
    }
end
local _, logger = pcall(require, "xiyuan.core.logger")
if not _ or not logger then
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
local SEP = package.config:sub(1, 1)
local _platform = require("xiyuan.lib.utils.platform")
-- Trash status / 回收站状态
local TrashStatus = {
    ACTIVE = "active",           -- Mail is active / 邮件是活跃的
    PENDING = "pending",          -- Waiting for permanent deletion / 等待永久删除
    DELETED = "deleted"           -- Permanently deleted / 已永久删除
}
-- Cleanup task status / 清理任务状态
local CleanupStatus = {
    IDLE = "idle",               -- No cleanup running / 无清理运行
    RUNNING = "running",         -- Cleanup in progress / 清理进行中
    PAUSED = "paused",           -- Cleanup paused / 清理已暂停
    COMPLETED = "completed",     -- Cleanup completed / 清理已完成
    FAILED = "failed"            -- Cleanup failed / 清理失败
}
-- ============================================================================
-- Module Configuration / 模块配置
-- ============================================================================
local _M = {
    _VERSION = "2.0.0",
    _AUTHOR = "Microbiosis",
    Status = TrashStatus,
    CleanupStatus = CleanupStatus
}
local _default_config = {
    retention_days = 30,
    max_capacity = 10000,
    auto_cleanup_enabled = true,
    cleanup_interval = 3600,
    async_batch_size = 100,
    async_batch_delay_ms = 10,
    enable_progress_tracking = true,
    max_retry_attempts = 3,
    retry_delay = 60,
    storage_path = "./data/trash",
    auto_purge_on_full = false
}
local config = {}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
local state = {
    trash_db = {},
    user_trashes = {},
    cleanup_timer = nil,
    initialized = false,
    cleanup_co = nil,
    cleanup_task = {
        status = CleanupStatus.IDLE,
        progress = 0,
        total_items = 0,
        processed_items = 0,
        failed_items = 0,
        current_user = nil,
        start_time = nil,
        end_time = nil,
        last_error = nil,
        retry_count = 0
    },
    pending_cleanup = false
}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
local function get_storage_dir()
    return config.storage_path
end
local function ensure_storage_dir()
    local dir = get_storage_dir()
    local test_file = io.open(dir .. SEP .. ".test", "w")
    if test_file then
        test_file:close()
        os.remove(dir .. SEP .. ".test")
        return true
    end
    return platform.mkdir(dir)
end
local function generate_trash_id(mail_id, user_id)
    return string.format("trash_%s_%s_%d", user_id, mail_id, os.time())
end
local function calculate_expiration()
    return os.time() + (config.retention_days * 24 * 3600)
end
local function is_expired(entry)
    if not entry or not entry.expired_at then
        return false
    end
    return os.time() >= entry.expired_at
end
local function serialize_table(tbl)
    local result = {}
    local function serialize(t, indent)
        if type(t) ~= "table" then
            if type(t) == "string" then
                table.insert(result, string.format("%q", t))
            else
                table.insert(result, tostring(t))
            end
        else
            table.insert(result, "{")
            for k, v in pairs(t) do
                table.insert(result, "[")
                serialize(k, indent + 1)
                table.insert(result, "]=")
                serialize(v, indent + 1)
                table.insert(result, ",")
            end
            table.insert(result, "}")
        end
    end
    serialize(tbl, 0)
    return table.concat(result)
end
local function deserialize_table(str)
    if not str or str == "" then
        return nil
    end
    local data = common.safe_json_decode(str)
    if data then
        return data
    end
    return nil
end
local function sleep_ms(ms)
    if ms <= 0 then return end
    local ok_sock, socket = pcall(require, "socket")
    if ok_sock and socket and socket.sleep then
        socket.sleep(ms / 1000)
    else
        local seconds = math.ceil(ms / 1000)
        pcall(os.execute, platform.sleep_cmd(seconds))
    end
end
local function update_cleanup_progress(processed, failed)
    if not config.enable_progress_tracking then return end
    state.cleanup_task.processed_items = processed
    state.cleanup_task.failed_items = failed
    if state.cleanup_task.total_items > 0 then
        state.cleanup_task.progress = ((processed // state.cleanup_task.total_items) * 100)
    end
    if state.cleanup_task.progress % 10 == 0 then
        logger.debug(string.format(
            "[TRASH] Cleanup progress: %d%% (%d/%d), failed: %d",
            state.cleanup_task.progress,
            processed,
            state.cleanup_task.total_items,
            failed
        ))
    end
end
-- Export for use by other modules / 导出供其他模块使用
return {
    _M = _M,
    state = state,
    config = config,
    TrashStatus = TrashStatus,
    CleanupStatus = CleanupStatus,
    error_codes = error_codes,
    logger = logger,
    -- Utility functions
    get_storage_dir = get_storage_dir,
    ensure_storage_dir = ensure_storage_dir,
    generate_trash_id = generate_trash_id,
    calculate_expiration = calculate_expiration,
    is_expired = is_expired,
    serialize_table = serialize_table,
    deserialize_table = deserialize_table,
    sleep_ms = sleep_ms,
    update_cleanup_progress = update_cleanup_progress
}
