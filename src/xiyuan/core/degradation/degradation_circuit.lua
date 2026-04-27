--[[
    Degradation Circuit Breaker Module - Circuit Breaker Pattern Implementation
    降级熔断器模块 - 熔断器模式实现

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Implements standard circuit breaker pattern for service resilience.
    实现标准的熔断器模式以提高服务弹性。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local constants = require("xiyuan.core.degradation.degradation_constants")
local CircuitState = constants.CircuitState
local CircuitEvent = constants.CircuitEvent
local loaded, logger_mod = pcall(require, "xiyuan.core.logger")
if not loaded then
    logger_mod = { debug = function() end, info = function() end, warn = function() end, error = function() end }
end
local logger = logger_mod
-- ============================================================================
-- State / 状态
-- ============================================================================
local config = {}
local circuit_breakers = {}
local notify_callbacks = {}
-- ============================================================================
-- Circuit Breaker Functions / 熔断器函数
-- ============================================================================
local function create_circuit_breaker(service_type)
    return {
        service = service_type,
        state = CircuitState.CLOSED,
        failures = 0,
        successes = 0,
        last_failure_time = nil,
        last_success_time = nil,
        total_requests = 0,
        total_failures = 0,
        total_successes = 0,
        consecutive_failures = 0,
        consecutive_successes = 0,
        opened_at = nil,
        half_open_at = nil,
        event_history = {}
    }
end
local function get_circuit_breaker(service_type)
    if not circuit_breakers[service_type] then
        circuit_breakers[service_type] = create_circuit_breaker(service_type)
    end
    return circuit_breakers[service_type]
end
local function record_circuit_event(service_type, event, metadata)
    local cb = get_circuit_breaker(service_type)
    local timestamp = os.time()

    local event_entry = {
        event = event,
        timestamp = timestamp,
        state = cb.state,
        failures = cb.failures,
        successes = cb.successes
    }

    if metadata then
        for k, v in pairs(metadata) do
            event_entry[k] = v
        end
    end

    table.insert(cb.event_history, event_entry)

    if #cb.event_history > 100 then
        table.remove(cb.event_history, 1)
    end

    logger.debug(string.format(
        "[CIRCUIT] Service %s: %s event, state=%s, failures=%d, successes=%d",
        service_type, event, cb.state, cb.failures, cb.successes
    ))
end
local function count_window_failures(event_history, window_start)
    local window_failures = 0
    for _, evt in ipairs(event_history) do
        if evt.event == CircuitEvent.FAILURE and evt.timestamp >= window_start then
            window_failures = window_failures + 1
        end
    end
    return window_failures
end
local function should_open_circuit(cb)
    if cb.consecutive_failures >= (config.circuit_breaker and config.circuit_breaker.failure_threshold or 5) then
        return true
    end

    local volume_threshold = (config.circuit_breaker and config.circuit_breaker.volume_threshold or 10)
    if cb.total_requests >= volume_threshold and
       cb.failures >= (config.circuit_breaker and config.circuit_breaker.failure_threshold or 5) then
        local failure_rate = cb.failures / math.max(cb.total_requests, 1)
        if failure_rate >= 0.5 then
            return true
        end
    end

    return false
end
local function generate_circuit_message(service_type, new_state)
    local messages = {
        [CircuitState.OPEN] = string.format("Circuit breaker OPENED for service: %s", service_type),
        [CircuitState.CLOSED] = string.format("Circuit breaker CLOSED for service: %s", service_type),
        [CircuitState.HALF_OPEN] = string.format("Circuit breaker HALF-OPEN for service: %s", service_type)
    }
    return messages[new_state] or ""
end
local function log_circuit_notification(message, new_state)
    if new_state == CircuitState.OPEN then
        logger.warn("[CIRCUIT] " .. message)
    else
        logger.info("[CIRCUIT] " .. message)
    end
end
local function send_circuit_notification(service_type, new_state)
    local message = generate_circuit_message(service_type, new_state)
    log_circuit_notification(message, new_state)

    for _, callback in ipairs(notify_callbacks) do
        pcall(function()
            callback(service_type, new_state, message)
        end)
    end
end
local function classify_error_type(error_msg)
    error_msg = error_msg or ""
    if error_msg:find("timeout") or error_msg:find("TIMEOUT") then
        return "timeout"
    elseif error_msg:find("connection") or error_msg:find("CONNECTION") then
        return "connection"
    elseif error_msg:find("auth") or error_msg:find("AUTH") then
        return "auth"
    end
    return "unknown"
end
local function open_circuit(service_type, cb, current_time)
    cb.state = CircuitState.OPEN
    cb.opened_at = current_time

    record_circuit_event(service_type, CircuitEvent.STATE_CHANGE, {
        from = CircuitState.CLOSED,
        to = CircuitState.OPEN,
        reason = "failure_threshold_exceeded"
    })

    logger.warn(string.format(
        "[CIRCUIT] Circuit OPENED for %s: %d consecutive failures",
        service_type, cb.consecutive_failures
    ))

    send_circuit_notification(service_type, CircuitState.OPEN)

    return true
end
local function cleanup_window_failures(cb, current_time)
    local window_seconds = (config.circuit_breaker and config.circuit_breaker.window_seconds) or 60
    local window_start = current_time - window_seconds

    local new_history = {}
    for _, evt in ipairs(cb.event_history) do
        if evt.timestamp >= window_start then
            table.insert(new_history, evt)
        end
    end
    cb.event_history = new_history

    cb.failures = count_window_failures(cb.event_history, window_start)
end
local function handle_circuit_failure(service_type, error_type, error_message)
    if not config.circuit_breaker or not config.circuit_breaker.enabled then
        return false
    end

    local cb = get_circuit_breaker(service_type)
    local current_time = os.time()

    cleanup_window_failures(cb, current_time)

    cb.total_requests = cb.total_requests + 1
    cb.total_failures = cb.total_failures + 1
    cb.consecutive_failures = cb.consecutive_failures + 1
    cb.consecutive_successes = 0
    cb.last_failure_time = current_time

    record_circuit_event(service_type, CircuitEvent.FAILURE, {
        error_type = error_type,
        error_message = error_message
    })

    cleanup_window_failures(cb, current_time)

    if cb.state == CircuitState.HALF_OPEN then
        open_circuit(service_type, cb, current_time)
    elseif cb.state == CircuitState.CLOSED and should_open_circuit(cb) then
        open_circuit(service_type, cb, current_time)
    end

    return true
end
local function close_circuit(service_type, cb)
    cb.state = CircuitState.CLOSED
    cb.consecutive_failures = 0
    cb.consecutive_successes = 0
    cb.failures = 0
    cb.event_history = {}

    record_circuit_event(service_type, CircuitEvent.STATE_CHANGE, {
        from = CircuitState.OPEN,
        to = CircuitState.CLOSED,
        reason = "recovery_successful"
    })

    logger.info(string.format("[CIRCUIT] Circuit CLOSED for %s", service_type))

    send_circuit_notification(service_type, CircuitState.CLOSED)

    return true
end
local function should_close_circuit(cb)
    local success_threshold = (config.circuit_breaker and config.circuit_breaker.success_threshold) or 3
    return cb.consecutive_successes >= success_threshold
end
local function handle_circuit_success(service_type)
    if not config.circuit_breaker or not config.circuit_breaker.enabled then
        return false
    end

    local cb = get_circuit_breaker(service_type)
    local current_time = os.time()

    cb.total_requests = cb.total_requests + 1
    cb.total_successes = cb.total_successes + 1
    cb.consecutive_successes = cb.consecutive_successes + 1
    cb.consecutive_failures = 0
    cb.last_success_time = current_time

    record_circuit_event(service_type, CircuitEvent.SUCCESS, {})

    if cb.state == CircuitState.HALF_OPEN then
        if should_close_circuit(cb) then
            close_circuit(service_type, cb)
        end
    end

    return true
end
local function transition_to_half_open(service_type, cb, current_time)
    cb.state = CircuitState.HALF_OPEN
    cb.half_open_at = current_time
    cb.consecutive_failures = 0
    cb.consecutive_successes = 0

    record_circuit_event(service_type, CircuitEvent.STATE_CHANGE, {
        from = CircuitState.OPEN,
        to = CircuitState.HALF_OPEN,
        reason = "recovery_probe"
    })

    logger.info(string.format("[CIRCUIT] Circuit HALF-OPEN for %s", service_type))

    send_circuit_notification(service_type, CircuitState.HALF_OPEN)

    return true
end
local function allow_request(service_type)
    if not config.circuit_breaker or not config.circuit_breaker.enabled then
        return true
    end

    local cb = get_circuit_breaker(service_type)
    local current_time = os.time()

    if cb.state == CircuitState.CLOSED then
        return true
    end

    if cb.state == CircuitState.OPEN then
        local open_duration = (config.circuit_breaker and config.circuit_breaker.open_duration) or 30
        if cb.opened_at and (current_time - cb.opened_at) >= open_duration then
            transition_to_half_open(service_type, cb, current_time)
            return true
        end
        return false
    end

    if cb.state == CircuitState.HALF_OPEN then
        return true
    end

    return true
end
-- ============================================================================
-- Public API / 公共接口
-- ============================================================================
local _M = {}
function _M.execute_with_circuit(service_type, operation, fallback)
    if not allow_request(service_type) then
        logger.debug(string.format("[CIRCUIT] Request blocked for %s (circuit open)", service_type))
        if fallback then
            return fallback()
        end
        return nil, "circuit_open"
    end

    local cb = get_circuit_breaker(service_type)
    cb.total_requests = cb.total_requests + 1

    local ok, result = pcall(operation)

    if ok then
        handle_circuit_success(service_type)
        return result
    else
        local error_type = classify_error_type(result)
        handle_circuit_failure(service_type, error_type, tostring(result))

        if fallback then
            return fallback()
        end
        return nil, result
    end
end
function _M.get_circuit_status(service_type)
    local cb = get_circuit_breaker(service_type)
    return {
        service = cb.service,
        state = cb.state,
        failures = cb.failures,
        successes = cb.successes,
        total_requests = cb.total_requests,
        total_failures = cb.total_failures,
        total_successes = cb.total_successes,
        consecutive_failures = cb.consecutive_failures,
        consecutive_successes = cb.consecutive_successes,
        last_failure_time = cb.last_failure_time,
        last_success_time = cb.last_success_time,
        opened_at = cb.opened_at,
        half_open_at = cb.half_open_at
    }
end
function _M.get_all_circuit_statuses()
    local statuses = {}
    for service_type, _ in pairs(circuit_breakers) do
        statuses[service_type] = _M.get_circuit_status(service_type)
    end
    return statuses
end
function _M.reset_circuit(service_type)
    local cb = get_circuit_breaker(service_type)
    cb.state = CircuitState.CLOSED
    cb.failures = 0
    cb.successes = 0
    cb.consecutive_failures = 0
    cb.consecutive_successes = 0
    cb.event_history = {}
    cb.opened_at = nil
    cb.half_open_at = nil

    record_circuit_event(service_type, CircuitEvent.RESET, {})

    logger.info(string.format("[CIRCUIT] Circuit RESET for %s", service_type))

    return true
end
function _M.reset_all_circuits()
    for service_type, _ in pairs(circuit_breakers) do
        _M.reset_circuit(service_type)
    end
    return true
end
function _M.set_config(c)
    config = c
end
function _M.get_circuit_breakers()
    return circuit_breakers
end
function _M.set_circuit_breakers(cb)
    circuit_breakers = cb
end
function _M.register_notify_callback(callback)
    table.insert(notify_callbacks, callback)
end
function _M.unregister_notify_callback(callback)
    for i, cb in ipairs(notify_callbacks) do
        if cb == callback then
            table.remove(notify_callbacks, i)
            break
        end
    end
end
return _M
