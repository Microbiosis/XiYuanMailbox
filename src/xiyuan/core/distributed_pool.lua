--[[
    Distributed Connection Pool - Connection Pool & State Management
    分布式连接池 - 连接池与状态管理
    Author: Microbiosis
    Version: 1.0.0
]]

-- Load core modules / 加载核心模块
local core = require("xiyuan.core.distributed_pool.core")
local heartbeat = require("xiyuan.core.distributed_pool.heartbeat")

local _M = core._M
local config = core.config
local state = core.state
local InstanceState = core.InstanceState
local get_time = core.get_time
local error_codes = core.error_codes
local default_config = core.default_config
local deep_copy = core.deep_copy
local ensure_shared_dir = core.ensure_shared_dir
local logger = core.logger

-- ============================================================================
-- Connection Pool Operations / 连接池操作
-- ============================================================================

local function update_pool_stats_on_acquire()
    state.pool_stats.total_acquired = state.pool_stats.total_acquired + 1
    state.pool_stats.current_active = state.pool_stats.current_active + 1
    if state.pool_stats.current_active > state.pool_stats.peak_active then
        state.pool_stats.peak_active = state.pool_stats.current_active
    end
end

local function build_local_connection(target_instance_id, inst)
    update_pool_stats_on_acquire()
    return {
        instance_id = target_instance_id,
        is_local = true,
        host = inst.host,
        port = inst.port,
        acquired_at = get_time()
    }
end

local function build_remote_connection(target_instance_id, inst)
    return {
        instance_id = target_instance_id,
        is_local = false,
        host = inst.host,
        port = inst.port,
        acquired_at = get_time(),
        remote = true
    }
end

local function create_host_filter(host)
    if not host then
        return nil
    end
    return function(inst)
        return inst.host == host
    end
end

function _M.acquire(options)
    options = options or {}

    local target_instance_id = options.instance_id

    if not target_instance_id then
        local host_filter = create_host_filter(options.host)
        target_instance_id = _M.select_instance(host_filter)

        if not target_instance_id then
            return false, error_codes.new("DIST_001", "No available instances")
        end
    end

    local instances = _M.get_active_instances()
    local inst = instances[target_instance_id]

    if not inst then
        return false, error_codes.new("DIST_002", "Instance not found: " .. target_instance_id)
    end

    if inst.is_local then
        return true, build_local_connection(target_instance_id, inst)
    else
        return true, build_remote_connection(target_instance_id, inst)
    end
end

function _M.release(connection_info)
    if not connection_info then
        return false
    end

    if connection_info.is_local then
        state.pool_stats.total_released = state.pool_stats.total_released + 1
        state.pool_stats.current_active = math.max(0, state.pool_stats.current_active - 1)
        return true
    end

    return true
end

-- ============================================================================
-- Heartbeat Control / 心跳控制
-- ============================================================================

function _M.start_heartbeat()
    if state.heartbeat_timer then
        return
    end

    if config.auto_register then
        _M.register()
    end

    heartbeat.update_heartbeat()

    state.heartbeat_timer = true

    logger.info(string.format(
        "[DIST] Heartbeat started, interval: %ds",
        config.heartbeat_interval
    ))
end

function _M.stop_heartbeat()
    state.heartbeat_timer = nil

    if config.distributed_mode then
        _M.unregister()
    end

    logger.info("[DIST] Heartbeat stopped")
end

function _M.send_heartbeat()
    return heartbeat.update_heartbeat()
end

-- ============================================================================
-- State Management / 状态管理
-- ============================================================================

function _M.set_state(new_state)
    local old_state = state.instance_state
    state.instance_state = new_state

    logger.info(string.format(
        "[DIST] Instance state changed: %s -> %s",
        old_state, new_state
    ))

    heartbeat.update_heartbeat()

    return true
end

function _M.suspend()
    return _M.set_state(InstanceState.SUSPENDED)
end

function _M.resume()
    return _M.set_state(InstanceState.ACTIVE)
end

-- ============================================================================
-- Statistics / 统计
-- ============================================================================

function _M.get_stats()
    return deep_copy(state.pool_stats)
end

function _M.get_cluster_status()
    local instances = _M.get_active_instances()
    local active_count = 0
    local total_connections = 0

    for _, inst in pairs(instances) do
        if inst.state == InstanceState.ACTIVE then
            active_count = active_count + 1
            total_connections = total_connections + (inst.stats and inst.stats.current_active or 0)
        end
    end

    return {
        distributed_mode = config.distributed_mode,
        current_instance = config.instance_id,
        instance_state = state.instance_state,
        total_instances = active_count,
        instances = instances,
        total_active_connections = total_connections,
        load_balance_strategy = config.load_balance_strategy,
        last_heartbeat = state.last_heartbeat
    }
end

-- ============================================================================
-- Initialization / 初始化
-- ============================================================================

local function merge_pool_config(source, target)
    if not source or type(source) ~= "table" then
        return
    end
    for k, v in pairs(source) do
        target[k] = v
    end
end

local function apply_user_config(user_config)
    if not user_config then
        return
    end

    for k, v in pairs(user_config) do
        if k == "pool_config" and type(v) == "table" then
            merge_pool_config(v, config.pool_config)
        else
            config[k] = v
        end
    end
end

function _M.init(user_config)
    for k, v in pairs(default_config) do
        if k == "pool_config" then
            config.pool_config = {}
            for pk, pv in pairs(v) do
                config.pool_config[pk] = pv
            end
        else
            config[k] = v
        end
    end

    apply_user_config(user_config)

    state.pool_stats = {
        total_acquired = 0,
        total_released = 0,
        current_active = 0,
        current_idle = 0,
        peak_active = 0
    }

    if config.distributed_mode then
        if not ensure_shared_dir() then
            logger.error("[DIST] Failed to create shared storage directory")
            return false, "Failed to create shared storage directory"
        end

        heartbeat.load_registry()
    end

    state.initialized = true

    if config.distributed_mode then
        _M.start_heartbeat()
    end

    logger.info(string.format(
        "[DIST] Distributed pool initialized v%s, instance: %s, mode: %s",
        _M._VERSION, config.instance_id, config.distributed_mode and "distributed" or "local"
    ))
    return true
end

function _M.set_config(new_config)
    if new_config.distributed_mode ~= nil then
        config.distributed_mode = new_config.distributed_mode
    end
    if new_config.instance_host then
        config.instance_host = new_config.instance_host
    end
    if new_config.instance_port then
        config.instance_port = new_config.instance_port
    end
    if new_config.load_balance_strategy then
        config.load_balance_strategy = new_config.load_balance_strategy
    end
    if new_config.heartbeat_interval then
        config.heartbeat_interval = new_config.heartbeat_interval
    end
    if new_config.pool_config then
        for k, v in pairs(new_config.pool_config) do
            config.pool_config[k] = v
        end
    end

    logger.info("[DIST] Configuration updated")
end

function _M.get_config()
    return deep_copy(config)
end

-- ============================================================================
-- Performance Test / 性能测试
-- ============================================================================

function _M.benchmark_acquire(iterations)
    iterations = iterations or 1000
    local total_time = 0
    for _ = 1, iterations do
        local start = os.clock()
        local conn_ok, conn = _M.acquire({})
        local finish = os.clock()
        total_time = total_time + (finish - start)
        if conn_ok and conn then
            _M.release(conn)
        end
    end
    return (total_time / iterations) * 1000
end

-- ============================================================================
-- Cleanup / 清理
-- ============================================================================

function _M.shutdown()
    _M.stop_heartbeat()
    state.initialized = false
    logger.info("[DIST] Distributed pool shutdown")
end

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
