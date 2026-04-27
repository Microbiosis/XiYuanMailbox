--[[
    Draft Manager - 常量与内部定义
    Draft Manager Module - Constants & Internal Definitions
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local error_codes_loaded, error_codes = pcall(require, "xiyuan.core.error_codes")
if not error_codes_loaded or not error_codes then
    error_codes = {
        new = function(code, msg, ctx)
            return {code = code, message = msg or code, context = ctx or {}}
        end
    }
end
local logger_loaded, logger = pcall(require, "xiyuan.core.logger")
if not logger_loaded then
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
local DraftStatus = {
    DRAFT = "draft",
    SENDING = "sending",
    SENT = "sent",
    FAILED = "failed",
    EXPIRED = "expired"
}

local SaveTrigger = {
    TIMER = "timer",
    CONTENT_CHANGE = "content",
    MANUAL = "manual",
    AUTO = "auto"
}

local default_config = {
    auto_save_interval = 30,
    max_versions = 10,
    expiration_days = 30,
    storage_path = "./data/drafts",
    auto_save_enabled = true,
    change_threshold = 0.05,
    cleanup_interval = 3600,
    enable_version_history = true
}

-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
local state = {
    draft_db = {},
    user_drafts = {},
    draft_versions = {},
    auto_save_timers = {},
    cleanup_timer = nil,
    initialized = false,
    last_cleanup = os.time()
}

local config = {}

-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
local function deep_copy(obj)
    if type(obj) ~= "table" then return obj end
    local copy = {}
    for k, v in pairs(obj) do
        copy[deep_copy(k)] = deep_copy(v)
    end
    return setmetatable(copy, getmetatable(obj))
end

local function generate_draft_id()
    return "draft_" .. os.time() .. "_" .. math.random(1000, 9999)
end

local function generate_version_id()
    return "v" .. os.time() .. "_" .. math.random(1000, 9999)
end

local function calculate_similarity(old_content, new_content)
    if not old_content or old_content == "" then
        return new_content and new_content ~= "" and 1 or 0
    end
    if not new_content or new_content == "" then
        return 0
    end

    local old_len = #old_content
    local new_len = #new_content

    local function levenshtein(s1, s2)
        local len1, len2 = #s1, #s2
        local d = {}
        for i = 0, len1 do
            d[i] = {}
            d[i][0] = i
        end
        for j = 0, len2 do
            d[0][j] = j
        end
        for i = 1, len1 do
            for j = 1, len2 do
                if s1:byte(i) == s2:byte(j) then
                    d[i][j] = d[i-1][j-1]
                else
                    d[i][j] = math.min(d[i-1][j] + 1, d[i][j-1] + 1, d[i-1][j-1] + 1)
                end
            end
        end
        return d[len1][len2]
    end

    local distance = levenshtein(old_content, new_content)
    local max_len = math.max(old_len, new_len)
    return 1 - (distance / max_len)
end

local function is_significant_change(old_content, new_content)
    if not old_content and new_content then
        return true
    end
    local similarity = calculate_similarity(old_content, new_content)
    local change_ratio = 1 - similarity
    return change_ratio >= config.change_threshold
end

local function serialize(data)
    local function serialize_value(v)
        if type(v) == "nil" then
            return "null"
        elseif type(v) == "boolean" then
            return tostring(v)
        elseif type(v) == "number" then
            return tostring(v)
        elseif type(v) == "string" then
            local escaped = v:gsub("\\", "\\\\")
            escaped = escaped:gsub("\"", "\\\"")
            escaped = escaped:gsub("\n", "\\n")
            escaped = escaped:gsub("\r", "\\r")
            escaped = escaped:gsub("\t", "\\t")
            return "\"" .. escaped .. "\""
        elseif type(v) == "table" then
            local parts = {}
            for _, val in ipairs(v) do
                table.insert(parts, serialize_value(val))
            end
            for k, val in pairs(v) do
                if type(k) == "string" then
                    table.insert(parts, "\"" .. k .. "\":" .. serialize_value(val))
                end
            end
            return "{" .. table.concat(parts, ",") .. "}"
        else
            return "null"
        end
    end
    return serialize_value(data)
end

local function get_expiration_time(draft_id)
    local draft = state.draft_db[draft_id]
    if not draft then
        return 0
    end
    return draft.created_at + (config.expiration_days * 86400)
end

-- ============================================================================
-- Exports / 导出
-- ============================================================================
return {
    DraftStatus = DraftStatus,
    SaveTrigger = SaveTrigger,
    default_config = default_config,
    config = config,
    state = state,
    deep_copy = deep_copy,
    serialize = serialize,
    generate_draft_id = generate_draft_id,
    generate_version_id = generate_version_id,
    is_significant_change = is_significant_change,
    get_expiration_time = get_expiration_time,
    logger = logger
}
