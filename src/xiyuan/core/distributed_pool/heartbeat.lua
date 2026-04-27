--[[
    Distributed Connection Pool - Storage & Heartbeat
    分布式连接池 - 存储与心跳
    Author: Microbiosis
    Version: 1.0.0
]]

-- Load core module / 加载核心模块
local core = require("xiyuan.core.distributed_pool.core")

local _M = core._M
local config = core.config
local state = core.state
local SEP = core.SEP
local lfs_ok = core.lfs_ok
local lfs = core.lfs
local get_time = core.get_time
local get_shared_dir = core.get_shared_dir
local get_registry_path = core.get_registry_path
local get_heartbeat_path = core.get_heartbeat_path
local error_codes = core.error_codes
local logger = core.logger
local common = core.common
local platform = core.platform
local serialize_table = core.serialize_table
local deserialize_table = core.deserialize_table

-- ============================================================================
-- Registry Functions / 注册表函数
-- ============================================================================

local function save_registry()
    if not config.distributed_mode then
        return true
    end

    local success, err = pcall(function()
        local filepath = get_registry_path()
        local file = io.open(filepath, "w")
        if not file then
            error("Failed to open file: " .. filepath)
        end

        local registry = {
            instances = state.instances,
            last_updated = get_time()
        }

        file:write("-- Instance Registry\n")
        file:write("-- Auto-generated\n")
        file:write("return " .. serialize_table(registry))
        file:close()
    end)

    if not success then
        logger.error("[DIST] Failed to save registry: " .. tostring(err))
        return false
    end

    return true
end

local function load_registry()
    if not config.distributed_mode then
        return true
    end

    local success, err = pcall(function()
        local filepath = get_registry_path()
        local file = io.open(filepath, "r")
        if not file then
            return
        end

        local content = file:read("*a")
        file:close()

        if content and content ~= "" then
            local data = deserialize_table(content)
            if data and data.instances then
                state.instances = data.instances
            end
        end
    end)

    if not success then
        logger.error("[DIST] Failed to load registry: " .. tostring(err))
        return false
    end

    return true
end

-- ============================================================================
-- Heartbeat Functions / 心跳函数
-- ============================================================================

local function update_heartbeat()
    if not config.distributed_mode then
        return true
    end

    local success, err = pcall(function()
        local filepath = get_heartbeat_path()
        local file, open_err = io.open(filepath, "w")
        if not file then
            local err_msg = string.format(
                "[DIST_POOL:update_heartbeat] Failed to open heartbeat file: %s, error: %s",
                filepath, tostring(open_err)
            )
            logger.error(err_msg)
            error(error_codes.new("DIST_102", "Heartbeat file write failed", {
                path = filepath,
                detail = tostring(open_err)
            }))
        end

        local heartbeat = {
            instance_id = config.instance_id,
            state = state.instance_state,
            timestamp = get_time(),
            host = config.instance_host,
            port = config.instance_port,
            stats = state.pool_stats
        }

        file:write("return " .. serialize_table(heartbeat))
        file:close()
    end)

    if not success then
        logger.error("[DIST] Failed to update heartbeat: " .. tostring(err))
        return false
    end

    state.last_heartbeat = get_time()
    return true
end

-- ============================================================================
-- Heartbeat Scanning / 心跳扫描
-- ============================================================================

local function is_valid_heartbeat_filename(filename)
    return filename and filename:match("^heartbeat_.*%.lua$")
end

local function extract_instance_id(filename)
    if not is_valid_heartbeat_filename(filename) then
        return nil
    end
    return filename:match("^heartbeat_([^%.]+)%.lua$")
end

local function is_different_instance(instance_id)
    return instance_id and instance_id ~= config.instance_id
end

local function load_heartbeat_data(filepath, current_time)
    local file = io.open(filepath, "r")
    if not file then
        return nil
    end

    local content = file:read("*a")
    file:close()

    local data = deserialize_table(content)
    if not data then
        return nil
    end

    local age = current_time - (data.timestamp or 0)
    if age > config.instance_timeout then
        return nil
    end

    return data
end

local function process_lfs_heartbeat_file(filename, dir, current_time, instances)
    local instance_id = extract_instance_id(filename)
    if not is_different_instance(instance_id) then
        return
    end

    local filepath = dir .. SEP .. filename
    local data = load_heartbeat_data(filepath, current_time)
    if data then
        instances[data.instance_id] = data
    end
end

local function scan_heartbeats_with_lfs(dir, current_time, instances)
    local scan_ok, iter, lfs_state, var = pcall(lfs.dir, dir)
    if not scan_ok or not iter then
        return
    end
    for filename in iter, lfs_state, var do
        process_lfs_heartbeat_file(filename, dir, current_time, instances)
    end
end

local function process_platform_heartbeat_file(heartbeat_file, dir, current_time, instances)
    local filename = heartbeat_file:match("([^/\\]+)$") or heartbeat_file
    local instance_id = filename:match("heartbeat_([^%.]+)%.lua")

    if not is_different_instance(instance_id) then
        return
    end

    local filepath = dir .. SEP .. "heartbeat_" .. instance_id .. ".lua"
    local data = load_heartbeat_data(filepath, current_time)
    if data then
        instances[data.instance_id] = data
    end
end

local function scan_heartbeats_with_platform(dir, current_time, instances)
    local safe_dir = common.sanitize_path(dir)
    if not safe_dir or safe_dir == "" then
        return
    end

    local heartbeat_files = platform.list_files(safe_dir, { pattern = "heartbeat_.*%.lua$" })

    for _, heartbeat_file in ipairs(heartbeat_files) do
        process_platform_heartbeat_file(heartbeat_file, dir, current_time, instances)
    end
end

function _M.scan_heartbeats()
    if not config.distributed_mode then
        return {}
    end

    local instances = {}
    local current_time = get_time()
    local dir = get_shared_dir()

    if not dir or dir == "" then
        return instances
    end
    pcall(function()
        if lfs_ok and lfs then
            scan_heartbeats_with_lfs(dir, current_time, instances)
        else
            scan_heartbeats_with_platform(dir, current_time, instances)
        end
    end)
    return instances
end

-- Export storage & heartbeat functions / 导出存储与心跳函数
return {
    save_registry = save_registry,
    load_registry = load_registry,
    update_heartbeat = update_heartbeat,
}
