--[[
    Degradation Manager Module - Main API & Business Logic
    降级管理器模块 - 主API与业务逻辑

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Contains all public API functions for degradation management.
    包含所有降级管理的公共API函数。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local constants = require("xiyuan.core.degradation.degradation_constants")
local DegradationLevel = constants.DegradationLevel
local ServiceType = constants.ServiceType
local DegradationAction = constants.DegradationAction
local CircuitState = constants.CircuitState
local default_config = constants.default_config
local circuit = require("xiyuan.core.degradation.degradation_circuit")
pcall(require, "xiyuan.core.error_codes")
local _, logger = pcall(require, "xiyuan.core.logger")
if not _ then
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end,
    }
end
-- ============================================================================
-- State / 状态
-- ============================================================================
local config = {}
local state = {
    current_level = DegradationLevel.NORMAL,
    service_status = {},
    active_actions = {},
    credential_cache = {},
    history = {},
    notify_callbacks = {},
    initialized = false
}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
local function get_time()
    return os.time()
end
local function deep_copy(tbl)
    if type(tbl) ~= "table" then
        return tbl
    end
    local copy = {}
    for k, v in pairs(tbl) do
        copy[k] = deep_copy(v)
    end
    return copy
end
-- ============================================================================
-- Service Status Management / 服务状态管理
-- ============================================================================
local function init_service_status(service_type)
    state.service_status[service_type] = {
        available = true,
        last_check = get_time(),
        error_count = 0
    }
    return state.service_status[service_type]
end
local function mark_service_available(status)
    status.error_count = 0
    status.available = true
    status.last_error = nil
end
local function mark_service_unavailable(status, error_message, service_type)
    status.error_count = status.error_count + 1
    status.available = false
    status.last_error = error_message
    circuit.get_circuit_breaker(service_type)
end
local function update_service_status(service_type, available, error_message)
    local status = state.service_status[service_type]
    if not status then
        status = init_service_status(service_type)
    end

    status.last_check = get_time()

    if available then
        mark_service_available(status)
    else
        mark_service_unavailable(status, error_message, service_type)
    end

    logger.debug(string.format(
        "[DEGRADATION] Service %s status: %s (errors: %d)",
        service_type, tostring(available), status.error_count
    ))
end
-- ============================================================================
-- Degradation Level Calculation / 降级级别计算
-- ============================================================================
local function count_available_services()
    local total = 0
    local available = 0

    for service_type, _ in pairs(ServiceType) do
        total = total + 1
        if state.service_status[service_type] and state.service_status[service_type].available then
            available = available + 1
        end
    end

    return total, available
end
local function count_open_circuits()
    local open_count = 0
    local statuses = circuit.get_all_circuit_statuses()
    for _, cb in pairs(statuses) do
        if cb.state == CircuitState.OPEN then
            open_count = open_count + 1
        end
    end
    return open_count
end
local function calculate_degradation_level()
    if not config.enabled then
        return DegradationLevel.NORMAL
    end

    local total_services, available_services = count_available_services()
    local open_circuits = count_open_circuits()

    if total_services == 0 then
        return DegradationLevel.NORMAL
    end

    local effective_unavailable = (total_services - available_services) + open_circuits
    local availability_ratio = effective_unavailable / total_services

    if availability_ratio >= (config.thresholds and config.thresholds.critical or 0.9) then
        return DegradationLevel.CRITICAL
    elseif availability_ratio >= (config.thresholds and config.thresholds.severe or 0.75) then
        return DegradationLevel.SEVERE
    elseif availability_ratio >= (config.thresholds and config.thresholds.moderate or 0.5) then
        return DegradationLevel.MODERATE
    elseif availability_ratio >= (config.thresholds and config.thresholds.mild or 0.25) then
        return DegradationLevel.MILD
    end

    return DegradationLevel.NORMAL
end
local function apply_base_level_actions(level)
    if level == DegradationLevel.NORMAL then
        return {}
    elseif level == DegradationLevel.MILD then
        return { [DegradationAction.DISABLE_FEATURE] = true }
    elseif level == DegradationLevel.MODERATE then
        return {
            [DegradationAction.DISABLE_FEATURE] = true,
            [DegradationAction.CACHE_FALLBACK] = true
        }
    elseif level == DegradationLevel.SEVERE then
        return {
            [DegradationAction.DISABLE_FEATURE] = true,
            [DegradationAction.CACHE_FALLBACK] = true,
            [DegradationAction.READ_ONLY] = true
        }
    elseif level == DegradationLevel.CRITICAL then
        return {
            [DegradationAction.DISABLE_FEATURE] = true,
            [DegradationAction.CACHE_FALLBACK] = true,
            [DegradationAction.READ_ONLY] = true,
            [DegradationAction.QUEUE_ONLY] = true
        }
    end
    return {}
end
local function apply_degradation_actions(level)
    -- local old_actions = state.active_actions
    state.active_actions = apply_base_level_actions(level)

    logger.info(string.format(
        "[DEGRADATION] Level changed to %s, active actions: %s",
        level, table.concat(state.active_actions, ", ") or "none"
    ))
end
local function add_to_history(old_level, new_level)
    table.insert(state.history, {
        timestamp = get_time(),
        old_level = old_level,
        new_level = new_level
    })

    if #state.history > 100 then
        table.remove(state.history, 1)
    end
end
local function send_notification(old_level, new_level)
    if not config.notify_on_degradation and old_level ~= DegradationLevel.NORMAL then
        return
    end
    if not config.notify_on_recovery and new_level == DegradationLevel.NORMAL then
        return
    end

    local message = string.format(
        "[DEGRADATION] Level changed from %s to %s",
        old_level, new_level
    )

    if config.notify_channel == "log" then
        logger.info(message)
    end

    for _, callback in ipairs(state.notify_callbacks) do
        pcall(function()
            callback(old_level, new_level, message)
        end)
    end
end
local function apply_user_config(user_config)
    if not user_config then return end

    for k, v in pairs(user_config) do
        if k == "circuit_breaker" and type(v) == "table" then
            config.circuit_breaker = config.circuit_breaker or {}
            for ck, cv in pairs(v) do
                config.circuit_breaker[ck] = cv
            end
        else
            config[k] = v
        end
    end
end
-- ============================================================================
-- Public API / 公共接口
-- ============================================================================
local _M = {
    _VERSION = "2.0.0",
    _AUTHOR = "Microbiosis",
    Level = DegradationLevel,
    Service = ServiceType,
    Action = DegradationAction,
    CircuitState = CircuitState
}
function _M.init(user_config)
    for k, v in pairs(default_config) do
        if k == "circuit_breaker" then
            config.circuit_breaker = {}
            for ck, cv in pairs(v) do
                config.circuit_breaker[ck] = cv
            end
        else
            config[k] = v
        end
    end

    apply_user_config(user_config)
    circuit.set_config(config)

    for service_type, _ in pairs(ServiceType) do
        state.service_status[service_type] = {
            available = true,
            last_check = get_time(),
            error_count = 0
        }
    end

    state.initialized = true

    logger.info("[DEGRADATION] Degradation manager initialized v" .. _M._VERSION)
    return true
end
function _M.report_service_status(service_type, available, error_message)
    if not state.initialized then
        return {level = DegradationLevel.NORMAL}
    end

    update_service_status(service_type, available, error_message)

    local old_level = state.current_level
    local new_level = calculate_degradation_level()

    if new_level ~= old_level then
        state.current_level = new_level
        apply_degradation_actions(new_level)
        add_to_history(old_level, new_level)
        send_notification(old_level, new_level)
    end

    return {
        level = state.current_level,
        active_actions = state.active_actions,
        service_status = state.service_status,
        circuit_breaker = circuit.get_circuit_status(service_type)
    }
end
function _M.record_failure(service_type, error_type, error_message)
    circuit.handle_circuit_failure(service_type, error_type, error_message)

    local old_level = state.current_level
    local new_level = calculate_degradation_level()

    if new_level ~= old_level then
        state.current_level = new_level
        apply_degradation_actions(new_level)
        add_to_history(old_level, new_level)
        send_notification(old_level, new_level)
    end

    return circuit.get_circuit_status(service_type)
end
function _M.record_success(service_type)
    circuit.handle_circuit_success(service_type)

    local old_level = state.current_level
    local new_level = calculate_degradation_level()

    if new_level ~= old_level then
        state.current_level = new_level
        apply_degradation_actions(new_level)
        add_to_history(old_level, new_level)
        send_notification(old_level, new_level)
    end

    return circuit.get_circuit_status(service_type)
end
function _M.get_status()
    return {
        level = state.current_level,
        enabled = config.enabled,
        active_actions = deep_copy(state.active_actions),
        service_status = deep_copy(state.service_status),
        circuit_breakers = circuit.get_all_circuit_statuses(),
        history = deep_copy(state.history)
    }
end
function _M.is_action_active(action)
    return state.active_actions[action] == true
end
function _M.get_cached_credentials(user_id)
    if not config.cache_enabled or not state.active_actions[DegradationAction.CACHE_FALLBACK] then
        return nil
    end

    local cached = state.credential_cache[user_id]
    if not cached then
        return nil
    end

    local cache_ttl = config.cache_ttl or 3600
    local age = get_time() - cached.timestamp
    if age > cache_ttl then
        state.credential_cache[user_id] = nil
        return nil
    end

    return {
        username = cached.username,
        password = cached.password,
        token = cached.token,
        cached = true
    }
end
function _M.cache_credentials(user_id, username, password, token)
    if not config.cache_enabled then
        return
    end

    state.credential_cache[user_id] = {
        username = username,
        password = password,
        token = token,
        timestamp = get_time()
    }
end
function _M.get_protocol_fallback(requested_protocol)
    if not state.active_actions[DegradationAction.PROTOCOL_SWITCH] then
        return { can_fallback = false, reason = "Protocol switching not enabled" }
    end

    if requested_protocol == "imap" and state.service_status["imap"] and not state.service_status["imap"].available then
        return { can_fallback = true, fallback_protocol = "pop3", reason = "IMAP unavailable" }
    end

    return { can_fallback = false, reason = "No suitable fallback" }
end
function _M.check_insecure_mode()
    return state.active_actions[DegradationAction.INSECURE_MODE] == true
end
function _M.is_read_only()
    return state.active_actions[DegradationAction.READ_ONLY] == true
end
function _M.is_queue_only()
    return state.active_actions[DegradationAction.QUEUE_ONLY] == true
end
function _M.run_recovery_check()
    local new_level = calculate_degradation_level()

    if new_level ~= state.current_level then
        local old_level = state.current_level
        state.current_level = new_level
        apply_degradation_actions(new_level)
        add_to_history(old_level, new_level)
        send_notification(old_level, new_level)
    end

    return state.current_level
end
function _M.register_notify_callback(callback)
    table.insert(state.notify_callbacks, callback)
end
function _M.unregister_notify_callback(callback)
    for i, cb in ipairs(state.notify_callbacks) do
        if cb == callback then
            table.remove(state.notify_callbacks, i)
            break
        end
    end
end
function _M.get_stats()
    return {
        level = state.current_level,
        enabled = config.enabled,
        available_services = count_available_services(),
        open_circuits = count_open_circuits(),
        cached_credentials = #(state.credential_cache)
    }
end
function _M.get_history(limit)
    limit = limit or 20
    local history = state.history
    local result = {}
    local start = math.max(1, #history - limit + 1)

    for i = start, #history do
        table.insert(result, history[i])
    end

    return result
end
function _M.set_config(new_config)
    apply_user_config(new_config)
    circuit.set_config(config)
end
function _M.get_config()
    return config
end
function _M.clear_cache(user_id)
    if user_id then
        state.credential_cache[user_id] = nil
    else
        state.credential_cache = {}
    end
end
function _M.reset()
    state.current_level = DegradationLevel.NORMAL
    state.active_actions = {}
    state.service_status = {}
    state.history = {}
    circuit.reset_all_circuits()

    for service_type, _ in pairs(ServiceType) do
        state.service_status[service_type] = {
            available = true,
            last_check = get_time(),
            error_count = 0
        }
    end
end
function _M.shutdown()
    logger.info("[DEGRADATION] Degradation manager shutdown")
end
return _M
