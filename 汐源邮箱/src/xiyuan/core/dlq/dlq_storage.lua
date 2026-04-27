--[[
    DLQ Storage Module - Persistence & State Management
    死信队列存储模块 - 持久化与状态管理

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Handles DLQ storage, serialization, and state management.
    处理死信队列的存储、序列化和状态管理。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local constants = require("xiyuan.core.dlq.dlq_constants")
local DLQStatus = constants.DLQStatus
local default_config = constants.default_config
local logger = pcall(require, "xiyuan.core.logger")
if not logger then
    logger = { debug = function() end, info = function() end, warn = function() end, error = function() end }
end
local platform = require("xiyuan.lib.utils.platform")
local common = require("xiyuan.lib.utils.common")
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
local SEP = package.config:sub(1, 1)
-- ============================================================================
-- State / 状态
-- ============================================================================
local state = {
    dlq_db = {},
    user_index = {},
    status_index = {},
    stats = {
        total_received = 0,
        total_processed = 0,
        total_discarded = 0,
        total_requeued = 0,
        by_reason = {}
    },
    initialized = false
}
local config = {}
-- ============================================================================
-- Storage Functions / 存储功能
-- ============================================================================
local function get_storage_dir()
    return config.storage_path or "./data/dlq"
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
local function generate_dlq_id()
    return string.format("DLQ_%s_%d", os.date("%Y%m%d%H%M%S"), math.random(1000, 9999))
end
-- ============================================================================
-- Index Management / 索引管理
-- ============================================================================
local function remove_from_status_index(status_index, dlq_id)
    for i, id in ipairs(status_index) do
        if id == dlq_id then
            table.remove(status_index, i)
            break
        end
    end
end
local function update_status_index(dlq_id, old_status, new_status)
    if old_status and state.status_index[old_status] then
        remove_from_status_index(state.status_index[old_status], dlq_id)
    end

    if new_status then
        if not state.status_index[new_status] then
            state.status_index[new_status] = {}
        end
        table.insert(state.status_index[new_status], dlq_id)
    end
end
local function update_user_index(user_id, dlq_id)
    user_id = user_id or "unknown"
    if not state.user_index[user_id] then
        state.user_index[user_id] = {}
    end
    table.insert(state.user_index[user_id], dlq_id)
end
-- ============================================================================
-- Serialization / 序列化
-- ============================================================================
local function serialize_value(value, result)
    local value_type = type(value)
    if value_type == "string" then
        table.insert(result, string.format("%q", value))
    elseif value_type == "number" then
        table.insert(result, tostring(value))
    elseif value_type == "boolean" then
        table.insert(result, tostring(value))
    elseif value_type == "nil" then
        table.insert(result, "nil")
    else
        table.insert(result, tostring(value))
    end
end
local function serialize_table_contents(tbl, result)
    for k, v in pairs(tbl) do
        table.insert(result, "[")
        serialize_value(k, result)
        table.insert(result, "]=")
        serialize_value(v, result)
        table.insert(result, ",")
    end
end
local function serialize_table(tbl)
    if type(tbl) ~= "table" then
        return tostring(tbl)
    end
    local result = {}
    table.insert(result, "{")
    serialize_table_contents(tbl, result)
    table.insert(result, "}")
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
-- ============================================================================
-- Persistence / 持久化
-- ============================================================================
local function get_save_path()
    return get_storage_dir() .. SEP .. "dlq_db.json"
end
local function save()
    local path = get_save_path()
    local data = {
        dlq_db = state.dlq_db,
        user_index = state.user_index,
        status_index = state.status_index,
        stats = state.stats
    }

    local ok, err = pcall(function()
        local content = platform.json_encode(data)
        if content then
            local file = io.open(path, "w")
            if file then
                file:write(content)
                file:close()
            end
        end
    end)

    if not ok then
        logger.error("[DLQ Storage] Failed to save: " .. tostring(err))
    end
    return ok
end
local function load()
    local path = get_save_path()
    local ok, data = pcall(function()
        local file = io.open(path, "r")
        if not file then return nil end
        local content = file:read("*a")
        file:close()
        if content and content ~= "" then
            return platform.json_decode(content)
        end
        return nil
    end)

    if ok and data then
        state.dlq_db = data.dlq_db or {}
        state.user_index = data.user_index or {}
        state.status_index = data.status_index or {}
        state.stats = data.stats or state.stats
    end
end
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    -- Config / 配置
    set_config = function(c) config = c end,
    get_config = function() return config end,

    -- State / 状态
    get_state = function() return state end,
    set_state = function(s) state = s end,

    -- Storage / 存储
    get_storage_dir = get_storage_dir,
    ensure_storage_dir = ensure_storage_dir,
    generate_dlq_id = generate_dlq_id,
    save = save,
    load = load,

    -- Index / 索引
    update_status_index = update_status_index,
    update_user_index = update_user_index,

    -- Serialization / 序列化
    serialize = serialize_table,
    deserialize = deserialize_table,

    -- Status constants / 状态常量
    DLQStatus = DLQStatus,
    default_config = default_config
}

return _M