--[[
    Rate Limiter Module - Definitions and Constants
    频率限制模块 - 定义与常量
    Part of rate_limiter module split
    令牌桶算法核心实现
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local ok, error_codes = pcall(require, "xiyuan.core.error_codes")
if not ok or not error_codes then
    error_codes = {
        new = function(code, msg, ctx)
            return {code = code, message = msg or code, context = ctx or {}}
        end
    }
end
local _, logger = pcall(require, "xiyuan.core.logger")
if not _ then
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
-- Rate limit types / 频率限制类型
local LimitType = {
    ACCOUNT = "account",     -- Per account limit / 按账户限制
    IP = "ip",              -- Per IP address limit / 按IP地址限制
    DOMAIN = "domain",       -- Per domain limit / 按域名限制
    GLOBAL = "global"       -- Global system limit / 全局系统限制
}
-- Limit window types / 限制窗口类型
local WindowType = {
    SECOND = "second",
    MINUTE = "minute",
    HOUR = "hour",
    DAY = "day"
}
-- Rate limit status / 频率限制状态
local LimitStatus = {
    ALLOWED = "allowed",         -- Request allowed / 请求允许
    RATE_LIMITED = "rate_limited", -- Rate limited / 被限速
    QUOTA_EXCEEDED = "quota_exceeded" -- Quota exceeded / 配额超出
}

-- ============================================================================
-- Default Configuration / 默认配置
-- ============================================================================
local DEFAULT_CONFIG = {
    -- Token bucket settings / 令牌桶设置
    token_bucket = {
        initial_tokens = 100,
        capacity = 200
    },
    -- Global limits / 全局限制
    global_limits = {
        enabled = true,
        per_minute = 1000,
        per_hour = 50000,
        per_day = 500000
    },
    -- Account limits / 账户限制
    account_limits = {
        enabled = true,
        per_minute = 100,
        per_hour = 5000,
        per_day = 50000,
        burst_limit = 150
    },
    -- IP limits / IP限制
    ip_limits = {
        enabled = true,
        per_minute = 60,
        per_hour = 3000,
        per_day = 30000,
        burst_limit = 100
    },
    -- Domain limits / 域名限制
    domain_limits = {
        enabled = true,
        per_minute = 50,
        per_hour = 2500,
        per_day = 25000,
        burst_limit = 80
    },
    -- Whitelist / 白名单
    whitelist = {
        enabled = false,
        accounts = {},
        ips = {},
        domains = {}
    },
    -- Blacklist / 黑名单
    blacklist = {
        enabled = false,
        accounts = {},
        ips = {},
        domains = {}
    },
    -- Storage settings / 存储设置
    storage = {
        path = "./data/rate_limiter",
        enabled = false
    },
    -- Logging / 日志记录
    log_rate_limits = true
}

-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    LimitType = LimitType,
    WindowType = WindowType,
    LimitStatus = LimitStatus
}

-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
local config = {}
local state = {
    -- Token buckets: bucket_id -> {tokens, last_update}
    -- 令牌桶：桶ID -> {令牌数, 上次更新时间}
    token_buckets = {},
    -- Request counters: key -> {count, window_start}
    -- 请求计数器：key -> {计数, 窗口开始时间}
    counters = {
        minute = {},
        hour = {},
        day = {}
    },
    -- Statistics / 统计
    stats = {
        total_requests = 0,
        allowed_requests = 0,
        rate_limited_requests = 0,
        quota_exceeded = 0,
        by_type = {
            account = {total = 0, allowed = 0, limited = 0},
            ip = {total = 0, allowed = 0, limited = 0},
            domain = {total = 0, allowed = 0, limited = 0},
            global = {total = 0, allowed = 0, limited = 0}
        }
    },
    -- Current state of limited entities / 被限制实体的当前状态
    limited_entities = {},
    -- Initialized flag / 初始化标志
    initialized = false
}

-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
local function get_time()
    return os.time()
end

local function normalize_ip(ip)
    if not ip then return nil end
    return string.lower(ip:match("^%s*(.-)%s*$"))
end

local function get_window_start(window_type)
    local now = get_time()
    if window_type == WindowType.MINUTE then
        return now - (now % 60)
    elseif window_type == WindowType.HOUR then
        return now - (now % 3600)
    elseif window_type == WindowType.DAY then
        local day_start = os.time({
            year = os.date("%Y"),
            month = os.date("%m"),
            day = os.date("%d"),
            hour = 0,
            min = 0,
            sec = 0
        })
        return day_start
    else
        return now
    end
end

local function make_bucket_key(limit_type, identifier)
    return limit_type .. ":" .. (identifier or "global")
end

local function make_counter_key(window_type, limit_type, identifier)
    return window_type .. ":" .. limit_type .. ":" .. (identifier or "global")
end

local function deep_copy(orig)
    local orig_type = type(orig)
    local copy
    if orig_type == 'table' then
        copy = {}
        for orig_key, orig_value in next, orig, nil do
            copy[deep_copy(orig_key)] = deep_copy(orig_value)
        end
        setmetatable(copy, deep_copy(getmetatable(orig)))
    else
        copy = orig
    end
    return copy
end

-- ============================================================================
-- Return exports / 导出
-- ============================================================================
return {
    _M = _M,
    LimitType = LimitType,
    WindowType = WindowType,
    LimitStatus = LimitStatus,
    DEFAULT_CONFIG = DEFAULT_CONFIG,
    config = config,
    state = state,
    -- Utility functions / 工具函数
    get_time = get_time,
    normalize_ip = normalize_ip,
    get_window_start = get_window_start,
    make_bucket_key = make_bucket_key,
    make_counter_key = make_counter_key,
    deep_copy = deep_copy,
    logger = logger,
    error_codes = error_codes
}
