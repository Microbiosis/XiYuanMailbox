--[[
    Idempotency Module - Message Deduplication & Delivery Tracking
    幂等性模块 - 消息去重与投递追踪
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides idempotency guarantee for message processing including
    message ID deduplication, delivery status tracking, and
    prevention of duplicate deliveries.
    提供消息处理的幂等性保证，包括消息ID去重、投递状态追踪和防重复投递。
]]
local _M = {}
-- ============================================================================
-- Dependencies
-- 依赖项
-- ============================================================================
-- Error codes module / 错误码模块
local error_codes = require("xiyuan.core.error_codes")
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
local platform = require("xiyuan.lib.utils.platform")
-- Security utilities module / 安全工具模块
local common = require("xiyuan.lib.utils.common")
local ok, logger_module = pcall(require, "xiyuan.core.logger")
if not ok or not logger_module then
    logger_module = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end
-- ============================================================================
-- Constants
-- 常量
-- ============================================================================
local SEP = package.config:sub(1, 1)
-- Delivery status / 投递状态
local DeliveryStatus = {
    PENDING = "pending",           -- Message queued / 消息已排队
    PROCESSING = "processing",     -- Currently being processed / 正在处理中
    DELIVERED = "delivered",       -- Successfully delivered / 已成功投递
    FAILED = "failed",             -- Delivery failed / 投递失败
    RETRYING = "retrying",         -- Retrying delivery / 正在重试
    EXPIRED = "expired"            -- Message expired / 消息已过期
}
-- Idempotency key states / 幂等键状态
local KeyState = {
    PROCESSING = "processing",
    COMPLETED = "completed",
    FAILED = "failed"
}
-- ============================================================================
-- Module State
-- 模块状态
-- ============================================================================
local config = {
    -- Enable idempotency checks / 启用幂等性检查
    enabled = true,
    -- Storage path / 存储路径
    storage_path = "./data/idempotency/",
    -- Maximum age of idempotency keys (seconds) / 幂等键最大有效期（秒）
    max_key_age = 86400,  -- 24 hours
    -- Maximum retry attempts / 最大重试次数
    max_retries = 3,
    -- Retry delay base (seconds) / 重试延迟基础值（秒）
    retry_delay_base = 5,
    -- Enable automatic cleanup / 启用自动清理
    auto_cleanup = true,
    -- Cleanup interval (seconds) / 清理间隔（秒）
    cleanup_interval = 3600,
    -- Enable delivery tracking / 启用投递追踪
    enable_tracking = true,
    -- Tracking storage path / 追踪存储路径
    tracking_path = "./data/delivery/",
    -- Enable duplicate prevention / 启用防重复投递
    prevent_duplicates = true,
    -- Lock timeout (seconds) / 锁超时（秒）
    lock_timeout = 300
}
local state = {
    -- In-memory idempotency store / 内存幂等存储
    keys = {},
    -- Processing locks / 处理锁
    locks = {},
    -- Delivery tracking / 投递追踪
    delivery_records = {},
    -- Last cleanup time / 上次清理时间
    last_cleanup = os.time()
}
-- ============================================================================
-- Utility Functions
-- 工具函数
-- ============================================================================
local function get_timestamp_utc()
    return os.date("!%Y-%m-%dT%H:%M:%SZ")
end
local function ensure_dir(dir)
    if not dir or dir == "" then return true end

    local f = io.open(dir .. SEP .. ".test", "w")
    if f then
        f:close()
        os.remove(dir .. SEP .. ".test")
        return true
    end

    -- Use platform.mkdir for cross-platform directory creation
    -- 使用 platform.mkdir 进行跨平台目录创建
    return platform.mkdir(dir)
end
local function generate_idempotency_key(message_id, operation)
    -- Generate deterministic key / 生成确定性键
    return string.format("%s:%s", tostring(message_id), tostring(operation))
end
local function hash_data(data)
    -- Simple hash for identification / 简单的哈希标识
    local str = type(data) == "table" and _M.dump_data(data) or tostring(data)
    local hash = 0
    for i = 1, #str do
        hash = ((hash * 31) + string.byte(str, i)) % 2147483647
    end
    return string.format("%08x", hash)
end
-- ============================================================================
-- In-Memory Store Operations
-- 内存存储操作
-- ============================================================================
--[[
    Check if idempotency key exists / 检查幂等键是否存在
    @param key string Idempotency key / 幂等键
    @return boolean Exists / 是否存在
    @return table|nil Key data / 键数据
]]
local function check_key(key)
    local key_data = state.keys[key]
    if not key_data then
        return false, nil
    end

    -- Check if expired / 检查是否过期
    if os.time() - key_data.created_at > config.max_key_age then
        state.keys[key] = nil
        return false, nil
    end

    return true, key_data
end
-- ============================================================================
-- Persistence Operations
-- 持久化操作
-- ============================================================================
local function persist_key(key, data)
    if not config.enabled then return false end

    ensure_dir(config.storage_path)

    local filename = config.storage_path .. "key_" .. hash_data(key) .. ".json"
    local f = io.open(filename, "w")
    if f then
        f:write(_M.dump_data_json(data))
        f:close()
        return true
    end
    return false
end
--[[
    Store idempotency key / 存储幂等键
    @param key string Idempotency key / 幂等键
    @param data table Associated data / 关联数据
    @return boolean Success / 是否成功
]]
local function store_key(key, data)
    state.keys[key] = {
        created_at = os.time(),
        state = data.state or KeyState.PROCESSING,
        result = data.result,
        metadata = data.metadata or {}
    }

    -- Persist to disk / 持久化到磁盘
    persist_key(key, state.keys[key])

    return true
end
--[[
    Update idempotency key state / 更新幂等键状态
    @param key string Idempotency key / 幂等键
    @param new_state string New state / 新状态
    @param result table Result data / 结果数据
    @return boolean Success / 是否成功
]]
local function update_key_state(key, new_state, result)
    if not state.keys[key] then
        return false
    end

    state.keys[key].state = new_state
    state.keys[key].result = result
    state.keys[key].updated_at = os.time()

    -- Persist update / 持久化更新
    persist_key(key, state.keys[key])

    return true
end
local function load_persisted_keys()
    ensure_dir(config.storage_path)

    -- Sanitize path for command execution / 清理路径以执行命令
    local safe_path = common.sanitize_path(config.storage_path)
    if not safe_path or safe_path == "" then
        return {}
    end

    local keys = {}
    local files = platform.list_files(safe_path)
    for _, filename in ipairs(files) do
    -- [REFACTOR: deep nesting detected, depth=5]
        if filename:match("^key_.*%.json$") then
        -- [REFACTOR: deep nesting detected, depth=4]
            local f = io.open(safe_path .. filename, "r")
            if f then
                local content = f:read("*a")
                f:close()

                local success, data = pcall(function()
                    -- Use safe JSON decoding instead of loadstring
                    -- 使用安全的 JSON 解码替代 loadstring
                    return common.safe_json_decode(content)
                end)

                if success and data then
                    -- Check expiration / 检查过期
                    if os.time() - data.created_at <= config.max_key_age then
                        keys[data.key] = data
                    end
                end
            end
        end
    end

    -- Restore to state / 恢复到状态
    for _, data in pairs(keys) do
        if data.key then
            state.keys[data.key] = data
        end
    end

    return keys
end
-- ============================================================================
-- Lock Management
-- 锁管理
-- ============================================================================
--[[
    Acquire processing lock / 获取处理锁
    @param key string Idempotency key / 幂等键
    @param ttl number Lock TTL in seconds / 锁TTL（秒）
    @return boolean Success / 是否成功
]]
local function acquire_lock(key, ttl)
    ttl = ttl or config.lock_timeout

    local lock_data = state.locks[key]
    if lock_data then
        -- Check if lock is expired / 检查锁是否过期
        if os.time() - lock_data.acquired_at < lock_data.ttl then
            return false  -- Lock held by another process / 锁被其他进程持有
        end
    end

    state.locks[key] = {
        acquired_at = os.time(),
        ttl = ttl
    }

    return true
end
--[[
    Release processing lock / 释放处理锁
    @param key string Idempotency key / 幂等键
]]
local function release_lock(key)
    state.locks[key] = nil
end
--[[
    Check if key is locked / 检查键是否被锁定
    @param key string Idempotency key / 幂等键
    @return boolean Is locked / 是否被锁定
]]
local function is_locked(key)
    local lock_data = state.locks[key]
    if not lock_data then
        return false
    end

    -- Check if lock is expired / 检查锁是否过期
    if os.time() - lock_data.acquired_at >= lock_data.ttl then
        state.locks[key] = nil
        return false
    end

    return true
end
-- ============================================================================
-- Delivery Tracking
-- 投递追踪
-- ============================================================================
--[[
    Record delivery status / 记录投递状态
    @param message_id string Message ID / 消息ID
    @param status string Delivery status / 投递状态
    @param details table Additional details / 额外详情
    @return boolean Success / 是否成功
]]
local function record_delivery(message_id, status, details)
    if not config.enable_tracking then return false end

    ensure_dir(config.tracking_path)

    local record = {
        message_id = message_id,
        status = status,
        timestamp = get_timestamp_utc(),
        details = details or {},
        attempts = 0
    }

    -- Update or create record / 更新或创建记录
    if state.delivery_records[message_id] then
        record.attempts = state.delivery_records[message_id].attempts + 1
        record.first_attempt = state.delivery_records[message_id].first_attempt
    else
        record.first_attempt = get_timestamp_utc()
    end

    state.delivery_records[message_id] = record

    -- Persist to disk / 持久化到磁盘
    local filename = config.tracking_path .. "delivery_" .. hash_data(message_id) .. ".json"
    local f = io.open(filename, "w")
    if f then
        f:write(_M.dump_data_json(record))
        f:close()
    end

    logger_module.debug("Delivery recorded: " .. message_id .. " = " .. status, "idempotency")
    return true
end
--[[
    Get delivery status / 获取投递状态
    @param message_id string Message ID / 消息ID
    @return table|nil Delivery record / 投递记录
]]
local function get_delivery_status(message_id)
    return state.delivery_records[message_id]
end
-- ============================================================================
-- Cleanup Operations
-- 清理操作
-- ============================================================================
--[[
    Cleanup expired keys and records / 清理过期的键和记录
    @return number Number of items cleaned / 清理的项目数
]]
local function cleanup_expired()
    local cleaned = 0
    local now = os.time()

    -- Cleanup keys / 清理键
    for key, data in pairs(state.keys) do
        if now - data.created_at > config.max_key_age then
            state.keys[key] = nil
            cleaned = cleaned + 1
        end
    end

    -- Cleanup locks / 清理锁
    for key, lock_data in pairs(state.locks) do
        if now - lock_data.acquired_at >= lock_data.ttl then
            state.locks[key] = nil
            cleaned = cleaned + 1
        end
    end

    -- Cleanup old delivery records / 清理旧的投递记录
    for message_id, record in pairs(state.delivery_records) do
        if record.status == DeliveryStatus.DELIVERED or
           record.status == DeliveryStatus.FAILED or
           record.status == DeliveryStatus.EXPIRED then
            -- Remove from memory after successful delivery or permanent failure
            -- 成功投递或永久失败后从内存移除
            if now - os.time() > 3600 then  -- Keep for 1 hour / 保留1小时
                state.delivery_records[message_id] = nil
                cleaned = cleaned + 1
            end
        end
    end

    state.last_cleanup = now
    logger_module.debug("Cleanup completed: " .. cleaned .. " items removed", "idempotency")

    return cleaned
end
-- ============================================================================
-- Public API
-- 公共API
-- ============================================================================
--[[
    Initialize idempotency module / 初始化幂等性模块
    @param options table Configuration options / 配置选项
]]
function _M.init(options)
    if options then
    -- [REFACTOR: deep nesting detected, depth=12]
        if options.enabled ~= nil then config.enabled = options.enabled end
        if options.storage_path then config.storage_path = options.storage_path end
        if options.max_key_age then config.max_key_age = options.max_key_age end
        if options.max_retries then config.max_retries = options.max_retries end
        if options.retry_delay_base then config.retry_delay_base = options.retry_delay_base end
        if options.auto_cleanup ~= nil then config.auto_cleanup = options.auto_cleanup end
        if options.cleanup_interval then config.cleanup_interval = options.cleanup_interval end
        if options.enable_tracking ~= nil then config.enable_tracking = options.enable_tracking end
        if options.tracking_path then config.tracking_path = options.tracking_path end
        if options.prevent_duplicates ~= nil then config.prevent_duplicates = options.prevent_duplicates end
        if options.lock_timeout then config.lock_timeout = options.lock_timeout end
    end

    -- Ensure directories exist / 确保目录存在
    ensure_dir(config.storage_path)
    ensure_dir(config.tracking_path)

    -- Load persisted keys / 加载持久化的键
    load_persisted_keys()

    -- Note: In production, use a proper timer mechanism for cleanup
    -- 注意：在生产环境中使用适当的定时器机制进行清理

    logger_module.info("Idempotency module initialized", "idempotency")
    return true
end
--[[
    Check if operation is idempotent (already processed)
    检查操作是否幂等（已处理）
    @param message_id string Message ID / 消息ID
    @param operation string Operation name / 操作名称
    @return boolean Is idempotent / 是否幂等
    @return table|nil Previous result / 上次结果
]]
function _M.check(message_id, operation)
    if not config.enabled then
        return false, nil
    end

    local key = generate_idempotency_key(message_id, operation)

    local exists, key_data = check_key(key)
    if exists then
        return true, key_data
    end

    return false, nil
end
--[[
    Begin idempotent operation / 开始幂等操作
    @param message_id string Message ID / 消息ID
    @param operation string Operation name / 操作名称
    @param metadata table Optional metadata / 可选元数据
    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
    @return string Idempotency key / 幂等键
]]
function _M.begin(message_id, operation, metadata)
    if not config.enabled then
        return true, nil
    end

    local key = generate_idempotency_key(message_id, operation)

    -- Check for existing operation / 检查现有操作
    local exists, key_data = check_key(key)
    if exists then
        if key_data.state == KeyState.COMPLETED then
            return true, nil, key  -- Already completed, return cached result
        elseif key_data.state == KeyState.PROCESSING then
            -- IDMP_001: Operation already in progress / 操作已在进行中
            return false, error_codes.new("IDMP_001", "Operation already in progress"), key
        elseif key_data.state == KeyState.FAILED then
            -- Allow retry / 允许重试
            state.keys[key] = nil
        end
    end

    -- Check for duplicate prevention / 检查防重复
    if config.prevent_duplicates and is_locked(key) then
        -- IDMP_002: Duplicate operation detected / 检测到重复操作
        return false, error_codes.new("IDMP_002", "Duplicate operation detected"), key
    end

    -- Acquire lock / 获取锁
    if not acquire_lock(key) then
        -- IDMP_003: Failed to acquire lock / 获取锁失败
        return false, error_codes.new("IDMP_003", "Failed to acquire lock"), key
    end

    -- Store key as processing / 存储键为处理中
    store_key(key, {
        state = KeyState.PROCESSING,
        metadata = metadata,
        message_id = message_id,
        operation = operation
    })

    return true, nil, key
end
--[[
    Complete idempotent operation / 完成幂等操作
    @param key string Idempotency key / 幂等键
    @param result table Operation result / 操作结果
    @param status string Delivery status / 投递状态
    @return boolean Success / 是否成功
]]
function _M.complete(key, result, status)
    if not config.enabled then
        return true
    end

    -- Update key state / 更新键状态
    update_key_state(key, KeyState.COMPLETED, result)

    -- Release lock / 释放锁
    release_lock(key)

    -- Record delivery / 记录投递
    if status then
        local key_data = state.keys[key]
        if key_data and key_data.message_id then
            record_delivery(key_data.message_id, status, result)
        end
    end

    logger_module.debug("Idempotent operation completed: " .. key, "idempotency")
    return true
end
--[[
    Fail idempotent operation / 失败幂等操作
    @param key string Idempotency key / 幂等键
    @param error string Error message / 错误消息
    @return boolean Success / 是否成功
]]
function _M.fail(key, error)
    if not config.enabled then
        return true
    end

    -- Update key state / 更新键状态
    update_key_state(key, KeyState.FAILED, {error = error})

    -- Release lock / 释放锁
    release_lock(key)

    logger_module.warn("Idempotent operation failed: " .. key .. " - " .. error, "idempotency")
    return true
end
--[[
    Execute operation with idempotency guarantee
    带幂等性保证地执行操作
    @param message_id string Message ID / 消息ID
    @param operation string Operation name / 操作名称
    @param func function Function to execute / 要执行的函数
    @param options table Execution options / 执行选项
    @return boolean Success / 是否成功
    @return any Result or error / 结果或错误
]]
function _M.execute(message_id, operation, func, options)
    options = options or {}

    -- Begin operation / 开始操作
    local success, err, key = _M.begin(message_id, operation, options.metadata)

    if not success then
        if err == "Operation already in progress" then
            return false, "duplicate_in_progress", nil
        end
        return false, err, nil
    end

    -- Execute the function / 执行函数
    local func_success, result = pcall(func)

    if func_success then
        _M.complete(key, result, options.delivery_status or DeliveryStatus.DELIVERED)
        return true, nil, result
    else
        -- Check if should retry / 检查是否应该重试
        local retry_count = (state.keys[key] and state.keys[key].retry_count) or 0

        if retry_count < config.max_retries then
            _M.fail(key, result)
            return false, "retry", {attempt = retry_count + 1, error = result}
        else
            _M.complete(key, {error = result}, DeliveryStatus.FAILED)
            return false, result, nil
        end
    end
end
--[[
    Get idempotency key info / 获取幂等键信息
    @param key string Idempotency key / 幂等键
    @return table|nil Key info / 键信息
]]
function _M.get_key_info(key)
    return state.keys[key]
end
--[[
    Clear idempotency key / 清除幂等键
    @param key string Idempotency key / 幂等键
    @return boolean Success / 是否成功
]]
function _M.clear(key)
    if state.keys[key] then
        state.keys[key] = nil
        release_lock(key)
        return true
    end
    return false
end
--[[
    Get delivery status / 获取投递状态
    @param message_id string Message ID / 消息ID
    @return table|nil Delivery record / 投递记录
]]
function _M.get_delivery(message_id)
    return get_delivery_status(message_id)
end
--[[
    Update delivery status / 更新投递状态
    @param message_id string Message ID / 消息ID
    @param status string New status / 新状态
    @param details table Additional details / 额外详情
    @return boolean Success / 是否成功
]]
function _M.update_delivery(message_id, status, details)
    return record_delivery(message_id, status, details)
end
--[[
    Get statistics / 获取统计信息
    @return table Statistics / 统计信息
]]
function _M.get_stats()
    local stats = {
        total_keys = 0,
        processing = 0,
        completed = 0,
        failed = 0,
        locked = 0,
        delivery_records = 0
    }

    for _, data in pairs(state.keys) do
        stats.total_keys = stats.total_keys + 1
        if data.state == KeyState.PROCESSING then
            stats.processing = stats.processing + 1
        elseif data.state == KeyState.COMPLETED then
            stats.completed = stats.completed + 1
        elseif data.state == KeyState.FAILED then
            stats.failed = stats.failed + 1
        end
    end

    for _ in pairs(state.locks) do
        stats.locked = stats.locked + 1
    end

    for _ in pairs(state.delivery_records) do
        stats.delivery_records = stats.delivery_records + 1
    end

    stats.last_cleanup = state.last_cleanup

    return stats
end
--[[
    Force cleanup / 强制清理
    @return number Number of items cleaned / 清理的项目数
]]
function _M.cleanup()
    return cleanup_expired()
end
--[[
    Reset module state / 重置模块状态
]]
function _M.reset()
    state.keys = {}
    state.locks = {}
    state.delivery_records = {}
    state.last_cleanup = os.time()

    logger_module.info("Idempotency module reset", "idempotency")
end
-- ============================================================================
-- Utility Functions
-- 工具函数
-- ============================================================================
--[[
    Dump data to JSON-like string / 将数据转储为类JSON字符串
    @param data any Data to dump / 要转储的数据
    @return string JSON string / JSON字符串
]]
function _M.dump_data_json(data)
    local function escape_str(s)
        s = tostring(s)
        s = s:gsub('\\', '\\\\')
        s = s:gsub('"', '\\"')
        s = s:gsub('\n', '\\n')
        s = s:gsub('\r', '\\r')
        s = s:gsub('\t', '\\t')
        return '"' .. s .. '"'
    end

    local function format_value(v)
        if type(v) == "string" then
            return escape_str(v)
        elseif type(v) == "number" then
            return tostring(v)
        elseif type(v) == "boolean" then
            return tostring(v)
        elseif type(v) == "nil" then
            return "null"
        elseif type(v) == "table" then
            local items = {}
            local is_array = #v > 0
            for k, val in pairs(v) do
                local key_str = is_array and "" or escape_str(tostring(k)) .. ":"
                table.insert(items, key_str .. format_value(val))
            end
            return "{" .. table.concat(items, ",") .. "}"
        else
            return escape_str(tostring(v))
        end
    end

    return format_value(data)
end
-- ============================================================================
-- Exported Constants
-- 导出的常量
-- ============================================================================
_M.DeliveryStatus = DeliveryStatus
_M.KeyState = KeyState
return _M
