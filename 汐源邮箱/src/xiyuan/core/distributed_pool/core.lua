--[[
    Distributed Connection Pool - Core Definitions
    分布式连接池 - 核心定义
    Author: Microbiosis
    Version: 1.0.0
]]

-- Module Dependencies / 模块依赖
local platform = require("xiyuan.lib.utils.platform")
local lfs_ok, lfs = pcall(require, "lfs")
if not lfs_ok then
    lfs = nil
end
local common = require("xiyuan.lib.utils.common")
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
        error = function() end,
    }
end

-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
local SEP = package.config:sub(1, 1)
local InstanceState = {
    ACTIVE = "active",
    SUSPENDED = "suspended",
    SHUTDOWN = "shutdown",
}
local LoadBalanceStrategy = {
    ROUND_ROBIN = "round_robin",
    LEAST_CONNECTIONS = "least_connections",
    WEIGHTED = "weighted",
    RANDOM = "random",
}

-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    InstanceState = InstanceState,
    LoadBalanceStrategy = LoadBalanceStrategy
}

-- Default configuration / 默认配置
local default_config = {
    instance_id = "instance_" .. os.time() .. "_" .. math.random(1000, 9999),
    instance_host = "localhost",
    instance_port = 9090,
    distributed_mode = false,
    heartbeat_interval = 10,
    instance_timeout = 60,
    shared_storage_path = "./data/distributed",
    load_balance_strategy = LoadBalanceStrategy.ROUND_ROBIN,
    auto_register = true,
    pool_config = {
        max_connections = 1000,
        min_connections = 10,
        idle_timeout = 300
    }
}

-- Current configuration / 当前配置
local config = {}

-- Internal State / 内部状态
local state = {
    initialized = false,
    instance_state = InstanceState.ACTIVE,
    instances = {},
    pool_stats = {
        total_acquired = 0,
        total_released = 0,
        current_active = 0,
        current_idle = 0,
        peak_active = 0
    },
    heartbeat_timer = nil,
    last_heartbeat = nil,
    round_robin_counter = 0,
    registered = false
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

local function get_shared_dir()
    return config.shared_storage_path
end

local function ensure_shared_dir()
    local dir = get_shared_dir()
    local test_file = io.open(dir .. SEP .. ".test", "w")
    if test_file then
        test_file:close()
        os.remove(dir .. SEP .. ".test")
        return true
    end
    return platform.mkdir(dir)
end

local function get_registry_path()
    return get_shared_dir() .. SEP .. "instance_registry.lua"
end

local function get_heartbeat_path()
    return get_shared_dir() .. SEP .. "heartbeat_" .. config.instance_id .. ".lua"
end

-- ============================================================================
-- Serialization Functions / 序列化函数
-- ============================================================================

local function serialize_table(tbl)
    local result = {}
    local function serialize(t)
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
                serialize(k)
                table.insert(result, "]=")
                serialize(v)
                table.insert(result, ",")
            end
            table.insert(result, "}")
        end
    end
    serialize(tbl)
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

-- Export shared resources / 导出共享资源
return {
    _M = _M,
    config = config,
    state = state,
    default_config = default_config,
    error_codes = error_codes,
    logger = logger,
    SEP = SEP,
    lfs_ok = lfs_ok,
    lfs = lfs,
    -- Utility exports / 工具函数导出
    get_time = get_time,
    deep_copy = deep_copy,
    get_shared_dir = get_shared_dir,
    ensure_shared_dir = ensure_shared_dir,
    get_registry_path = get_registry_path,
    get_heartbeat_path = get_heartbeat_path,
    serialize_table = serialize_table,
    deserialize_table = deserialize_table,
}
