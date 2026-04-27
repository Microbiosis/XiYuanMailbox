--[[
    Rate Limiter Module - Main Entry Point
    频率限制模块 - 主入口
    Split from original rate_limiter.lua (1543 lines)
    Submodules:
    - rate_limiter_base.lua: Constants, definitions, utility functions
    - rate_limiter_bucket.lua: Token bucket and counter implementation
    - rate_limiter_acl.lua: Whitelist/Blacklist management
    - rate_limiter_check.lua: Limit check logic
    Usage:
    local rate_limiter = require("xiyuan.core.rate_limiter.rate_limiter")
    rate_limiter.init()
    local result = rate_limiter.check({account = "user1", ip = "192.168.1.1"})
]]
-- ============================================================================
-- Load submodules / 加载子模块
-- ============================================================================
local base = require("xiyuan.core.rate_limiter.rate_limiter_base")
local bucket = require("xiyuan.core.rate_limiter.rate_limiter_bucket")
local acl = require("xiyuan.core.rate_limiter.rate_limiter_acl")
local check = require("xiyuan.core.rate_limiter.rate_limiter_check")

-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    LimitType = base.LimitType,
    WindowType = base.WindowType,
    LimitStatus = base.LimitStatus
}

-- Aliases for state and config
local state = base.state
local config = base.config

-- ============================================================================
-- Configuration Functions / 配置函数
-- ============================================================================
function _M.init(user_config)
    -- Initialize default config if not set
    -- 如果未设置则初始化默认配置
    if not config.token_bucket then
        config.token_bucket = base.DEFAULT_CONFIG.token_bucket
        config.global_limits = base.DEFAULT_CONFIG.global_limits
        config.account_limits = base.DEFAULT_CONFIG.account_limits
        config.ip_limits = base.DEFAULT_CONFIG.ip_limits
        config.domain_limits = base.DEFAULT_CONFIG.domain_limits
        config.whitelist = base.DEFAULT_CONFIG.whitelist
        config.blacklist = base.DEFAULT_CONFIG.blacklist
        config.storage = base.DEFAULT_CONFIG.storage
        config.log_rate_limits = base.DEFAULT_CONFIG.log_rate_limits
    end

    -- Merge user config
    -- 合并用户配置
    if user_config then
        for key, value in pairs(user_config) do
            if type(value) == 'table' then
                config[key] = config[key] or {}
                for k, v in pairs(value) do
                    config[key][k] = v
                end
            else
                config[key] = value
            end
        end
    end

    -- Create global token bucket
    -- 创建全局令牌桶
    bucket.get_or_create_bucket(
        base.make_bucket_key(base.LimitType.GLOBAL, nil),
        config.global_limits.per_minute,
        config.global_limits.per_minute / 60
    )

    state.initialized = true
    base.logger.info("Rate limiter module initialized")
    return true
end

function _M.get_config()
    return base.deep_copy(config)
end

-- ============================================================================
-- ACL Functions / ACL函数
-- ============================================================================
_M.is_whitelisted = acl.is_whitelisted
_M.is_blacklisted = acl.is_blacklisted
_M.add_to_whitelist = acl.add_to_whitelist
_M.remove_from_whitelist = acl.remove_from_whitelist
_M.add_to_blacklist = acl.add_to_blacklist
_M.remove_from_blacklist = acl.remove_from_blacklist

-- ============================================================================
-- Limit Check Functions / 限制检查函数
-- ============================================================================
_M.check_account_limit = check.check_account_limit
_M.check_ip_limit = check.check_ip_limit
_M.check_domain_limit = check.check_domain_limit
_M.check_global_limit = check.check_global_limit
_M.check = check.check

-- ============================================================================
-- Status and Monitoring Functions / 状态和监控函数
-- ============================================================================
function _M.get_status(limit_type, identifier)
    local bucket_key = base.make_bucket_key(limit_type, identifier)
    local b = state.token_buckets[bucket_key]

    local status = {
        limit_type = limit_type,
        identifier = identifier,
        whitelisted = acl.is_whitelisted(limit_type, identifier),
        blacklisted = acl.is_blacklisted(limit_type, identifier)
    }

    if b then
        local current_tokens = bucket.refill_bucket(b)
        status.tokens = math.floor(current_tokens + 0.5)
        status.capacity = b.capacity
        status.utilization = math.floor((1 - current_tokens // b.capacity) * 100 + 0.5)
    else
        status.tokens = 0
        status.capacity = 0
        status.utilization = 0
    end

    status.counters = {
        minute = bucket.get_counter_count(base.WindowType.MINUTE, limit_type, identifier),
        hour = bucket.get_counter_count(base.WindowType.HOUR, limit_type, identifier),
        day = bucket.get_counter_count(base.WindowType.DAY, limit_type, identifier)
    }

    if limit_type == base.LimitType.ACCOUNT then
        status.limits = config.account_limits
    elseif limit_type == base.LimitType.IP then
        status.limits = config.ip_limits
    elseif limit_type == base.LimitType.DOMAIN then
        status.limits = config.domain_limits
    else
        status.limits = config.global_limits
    end

    return status
end

function _M.get_limited_entities()
    return base.deep_copy(state.limited_entities)
end

function _M.is_limited(identifier)
    local info = state.limited_entities[identifier]
    if info then
        return true, info
    end
    return false, nil
end

function _M.release_limited(identifier)
    if state.limited_entities[identifier] then
        state.limited_entities[identifier] = nil
        base.logger.info("Released limited entity: " .. identifier)
        return true
    end
    return false
end

-- ============================================================================
-- Statistics Functions / 统计函数
-- ============================================================================
function _M.get_stats()
    local stats = base.deep_copy(state.stats)

    stats.total_by_type = {
        account = stats.by_type.account.total,
        ip = stats.by_type.ip.total,
        domain = stats.by_type.domain.total,
        global = stats.by_type.global.total
    }

    stats.allow_rate = 0
    if stats.total_requests > 0 then
        stats.allow_rate = ((stats.allowed_requests // stats.total_requests) * 10000 + 0.5) / 100
    end

    stats.limited_rate = 0
    if stats.total_requests > 0 then
        stats.limited_rate = ((stats.rate_limited_requests // stats.total_requests) * 10000 + 0.5) / 100
    end

    stats.active_buckets = 0
    for _ in pairs(state.token_buckets) do
        stats.active_buckets = stats.active_buckets + 1
    end

    return stats
end

function _M.reset_stats()
    state.stats = {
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
    }
    base.logger.info("Rate limiter statistics reset")
    return true
end

function _M.reset_all()
    state.token_buckets = {}
    state.counters = {
        minute = {},
        hour = {},
        day = {}
    }
    state.limited_entities = {}
    _M.reset_stats()
    base.logger.info("Rate limiter fully reset")
    return true
end

-- ============================================================================
-- Configuration Update Functions / 配置更新函数
-- ============================================================================
function _M.update_entity_limit(limit_type, identifier, new_limits)
    local bucket_key = base.make_bucket_key(limit_type, identifier)

    if not state.token_buckets[bucket_key] then
        return false, "Entity not found"
    end

    local b = state.token_buckets[bucket_key]

    if new_limits.capacity then
        b.capacity = new_limits.capacity
    end

    if new_limits.refill_rate then
        b.refill_rate = new_limits.refill_rate
    end

    b.tokens = b.capacity

    base.logger.info(string.format(
        "Updated entity limit: %s:%s, capacity=%d, refill_rate=%.2f",
        limit_type, identifier, b.capacity, b.refill_rate
    ))

    return true
end

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
