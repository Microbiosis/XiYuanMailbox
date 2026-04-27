--[[
    Distributed Connection Pool - Instance & Load Balance
    分布式连接池 - 实例管理与负载均衡
    Author: Microbiosis
    Version: 1.0.0
]]

-- Load core module / 加载核心模块
local core = require("xiyuan.core.distributed_pool.core")
local heartbeat = require("xiyuan.core.distributed_pool.heartbeat")

local _M = core._M
local config = core.config
local state = core.state
local InstanceState = core.InstanceState
local LoadBalanceStrategy = core.LoadBalanceStrategy
local get_time = core.get_time
local logger = core.logger

-- ============================================================================
-- Instance Registry / 实例注册
-- ============================================================================

function _M.register()
    if not config.distributed_mode then
        logger.debug("[DIST] Distributed mode disabled, skipping registration")
        return true
    end

    if state.registered then
        return true
    end

    state.instances[config.instance_id] = {
        instance_id = config.instance_id,
        state = state.instance_state,
        host = config.instance_host,
        port = config.instance_port,
        registered_at = get_time(),
        last_seen = get_time()
    }

    local success = heartbeat.save_registry()
    if success then
        state.registered = true
        logger.info(string.format(
            "[DIST] Registered instance %s at %s:%d",
            config.instance_id, config.instance_host, config.instance_port
        ))
    end

    return success
end

function _M.unregister()
    if not config.distributed_mode then
        return true
    end

    state.instances[config.instance_id] = nil
    state.registered = false

    pcall(function()
        local core_mod = require("xiyuan.core.distributed_pool.core")
        os.remove(core_mod.get_heartbeat_path())
    end)

    heartbeat.save_registry()

    logger.info("[DIST] Unregistered instance " .. config.instance_id)
    return true
end

-- ============================================================================
-- Instance Discovery / 实例发现
-- ============================================================================

local function build_local_instance()
    return {
        instance_id = config.instance_id,
        state = state.instance_state,
        host = config.instance_host,
        port = config.instance_port,
        stats = state.pool_stats,
        is_local = true
    }
end

local function build_remote_instance(id, heartbeat_data, current_time)
    local age = current_time - (heartbeat_data.timestamp or 0)
    if age > config.instance_timeout then
        return nil
    end

    return {
        instance_id = id,
        state = heartbeat_data.state,
        host = heartbeat_data.host,
        port = heartbeat_data.port,
        stats = heartbeat_data.stats,
        last_seen = heartbeat_data.timestamp,
        is_local = false
    }
end

local function merge_instances(heartbeat_instances)
    local result = {}
    local current_time = get_time()

    result[config.instance_id] = build_local_instance()

    for id, _ in pairs(state.instances) do
        if id ~= config.instance_id then
            local hb = heartbeat_instances[id]
            if hb then
                local remote_info = build_remote_instance(id, hb, current_time)
                if remote_info then
                    result[id] = remote_info
                end
            end
        end
    end
    return result
end

function _M.get_active_instances()
    if not config.distributed_mode then
        return {
            [config.instance_id] = build_local_instance()
        }
    end

    local heartbeat_instances = _M.scan_heartbeats()
    return merge_instances(heartbeat_instances)
end

-- ============================================================================
-- Load Balancing / 负载均衡
-- ============================================================================

local function filter_eligible_instances(instances, filter)
    local eligible = {}
    for _, instance in pairs(instances) do
        if instance.state == InstanceState.ACTIVE then
            if not filter or filter(instance) then
                table.insert(eligible, instance)
            end
        end
    end
    return eligible
end

local function select_round_robin(eligible)
    state.round_robin_counter = (state.round_robin_counter % #eligible) + 1
    return eligible[state.round_robin_counter].instance_id
end

local function select_least_connections(eligible)
    local min_connections = math.huge
    local best = nil
    for _, instance in ipairs(eligible) do
        local active = instance.stats and instance.stats.current_active or 0
        if active < min_connections then
            min_connections = active
            best = instance
        end
    end
    return best and best.instance_id or nil
end

local function get_instance_weight(instance)
    return instance.stats and instance.stats.current_active or 0
end

local function select_weighted(eligible)
    local total_weight = 0
    for _, instance in ipairs(eligible) do
        total_weight = total_weight + get_instance_weight(instance)
    end

    local rand = math.random() * total_weight
    local cumulative = 0
    for _, instance in ipairs(eligible) do
        cumulative = cumulative + get_instance_weight(instance)
        if cumulative >= rand then
            return instance.instance_id
        end
    end

    return eligible[1].instance_id
end

local function select_random(eligible)
    local idx = math.random(1, #eligible)
    return eligible[idx].instance_id
end

function _M.select_instance(filter)
    local instances = _M.get_active_instances()
    local eligible = filter_eligible_instances(instances, filter)

    if #eligible == 0 then
        return nil
    end

    local strategy = config.load_balance_strategy

    if strategy == LoadBalanceStrategy.ROUND_ROBIN then
        return select_round_robin(eligible)
    elseif strategy == LoadBalanceStrategy.LEAST_CONNECTIONS then
        return select_least_connections(eligible)
    elseif strategy == LoadBalanceStrategy.WEIGHTED then
        return select_weighted(eligible)
    else
        return select_random(eligible)
    end
end
