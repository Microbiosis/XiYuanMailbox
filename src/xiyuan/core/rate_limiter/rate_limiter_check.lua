--[[
    Rate Limiter Module - Limit Check Functions
    频率限制模块 - 限制检查函数
    Part of rate_limiter module split
    Contains account, IP, domain, and global limit check logic
]]
-- ============================================================================
-- Dependencies / 依赖
-- ============================================================================
local base = require("xiyuan.core.rate_limiter.rate_limiter_base")
local bucket_mod = require("xiyuan.core.rate_limiter.rate_limiter_bucket")
local acl = require("xiyuan.core.rate_limiter.rate_limiter_acl")

local LimitType = base.LimitType
local LimitStatus = base.LimitStatus
local WindowType = base.WindowType
local config = base.config
local state = base.state
local make_bucket_key = base.make_bucket_key
local get_time = base.get_time
local logger = base.logger

-- ============================================================================
-- Account Limit Check Functions / 账户限制检查函数
-- ============================================================================
--[[
    Check whitelist status for account
    检查账户的白名单状态
]]
local function check_account_whitelist(account)
    if acl.is_whitelisted(LimitType.ACCOUNT, account) then
        return false, {
            allowed = true,
            status = LimitStatus.ALLOWED,
            reason = "whitelisted",
            limit_type = LimitType.ACCOUNT
        }
    end
    return true, nil
end

local function check_account_blacklist(account)
    if acl.is_blacklisted(LimitType.ACCOUNT, account) then
        return false, {
            allowed = false,
            status = LimitStatus.RATE_LIMITED,
            reason = "blacklisted",
            limit_type = LimitType.ACCOUNT
        }
    end
    return true, nil
end

local function check_account_limit_enabled()
    if not config.account_limits or not config.account_limits.enabled then
        return false, {
            allowed = true,
            status = LimitStatus.ALLOWED,
            reason = "disabled",
            limit_type = LimitType.ACCOUNT
        }
    end
    return true, nil
end

local function check_account_token_bucket(account, tokens)
    local bucket_key = make_bucket_key(LimitType.ACCOUNT, account)
    local bucket_cfg = config.account_limits
    local bucket_data = bucket_mod.get_or_create_bucket(
        bucket_key,
        bucket_cfg.burst_limit,
        bucket_cfg.per_minute / 60
    )

    local can_consume, remaining = bucket_mod.consume_tokens(bucket_key, tokens)

    if not can_consume then
        state.stats.by_type.account.limited = state.stats.by_type.account.limited + 1
        state.limited_entities[account] = state.limited_entities[account] or {}
        state.limited_entities[account].account = {
            limited_at = get_time(),
            reason = "burst_limit"
        }

        return false, {
            allowed = false,
            status = LimitStatus.RATE_LIMITED,
            reason = "burst_limit_exceeded",
            limit_type = LimitType.ACCOUNT,
            remaining = remaining,
            bucket_capacity = bucket_data.capacity
        }, remaining
    end

    return true, nil, remaining
end

local function check_sliding_window(window_type, account, limit, window_name)
    local counter_ok, count = bucket_mod.check_and_increment_counter(
        window_type, LimitType.ACCOUNT, account, limit
    )

    if not counter_ok then
        return false, {
            allowed = false,
            status = LimitStatus.QUOTA_EXCEEDED,
            reason = window_name .. "_limit_exceeded",
            limit_type = LimitType.ACCOUNT,
            current = count,
            limit = limit,
            window = window_type
        }, count
    end

    return true, nil, count
end

local function check_account_sliding_windows(account)
    local counts = {}

    local minute_ok, minute_result, minute_count = check_sliding_window(
        WindowType.MINUTE, account, config.account_limits.per_minute, "minute"
    )
    counts.minute = minute_count
    if not minute_ok then return false, minute_result, counts end

    local hour_ok, hour_result, hour_count = check_sliding_window(
        WindowType.HOUR, account, config.account_limits.per_hour, "hour"
    )
    counts.hour = hour_count
    if not hour_ok then return false, hour_result, counts end

    local day_ok, day_result, day_count = check_sliding_window(
        WindowType.DAY, account, config.account_limits.per_day, "day"
    )
    counts.day = day_count
    if not day_ok then return false, day_result, counts end

    return true, nil, counts
end

local function update_account_stats()
    state.stats.by_type.account.allowed = state.stats.by_type.account.allowed + 1
end

local function build_account_success_result(remaining, counts)
    return {
        allowed = true,
        status = LimitStatus.ALLOWED,
        reason = "ok",
        limit_type = LimitType.ACCOUNT,
        remaining = remaining,
        current = counts
    }
end

local function check_account_limit(account, tokens)
    tokens = tokens or 1

    local whitelist_pass, whitelist_result = check_account_whitelist(account)
    if not whitelist_pass then return whitelist_result end

    local blacklist_pass, blacklist_result = check_account_blacklist(account)
    if not blacklist_pass then return blacklist_result end

    local enabled_pass, enabled_result = check_account_limit_enabled()
    if not enabled_pass then return enabled_result end

    local bucket_pass, bucket_result, remaining = check_account_token_bucket(account, tokens)
    if not bucket_pass then return bucket_result end

    local windows_pass, windows_result, counts = check_account_sliding_windows(account)
    if not windows_pass then return windows_result end

    update_account_stats()
    return build_account_success_result(remaining, counts)
end

-- ============================================================================
-- IP Limit Check Functions / IP限制检查函数
-- ============================================================================
local function check_ip_limit(ip, tokens)
    tokens = tokens or 1
    local normalized_ip = base.normalize_ip(ip)

    if acl.is_whitelisted(LimitType.IP, normalized_ip) then
        return {
            allowed = true,
            status = LimitStatus.ALLOWED,
            reason = "whitelisted",
            limit_type = LimitType.IP
        }
    end

    if acl.is_blacklisted(LimitType.IP, normalized_ip) then
        return {
            allowed = false,
            status = LimitStatus.RATE_LIMITED,
            reason = "blacklisted",
            limit_type = LimitType.IP
        }
    end

    if not config.ip_limits or not config.ip_limits.enabled then
        return {
            allowed = true,
            status = LimitStatus.ALLOWED,
            reason = "disabled",
            limit_type = LimitType.IP
        }
    end

    local bucket_key = make_bucket_key(LimitType.IP, normalized_ip)
    local b = bucket_mod.get_or_create_bucket(
        bucket_key,
        config.ip_limits.burst_limit,
        config.ip_limits.per_minute / 60
    )

    local can_consume, remaining = bucket_mod.consume_tokens(bucket_key, tokens)

    if not can_consume then
        state.stats.by_type.ip.limited = state.stats.by_type.ip.limited + 1
        state.limited_entities[normalized_ip] = state.limited_entities[normalized_ip] or {}
        state.limited_entities[normalized_ip].ip = {
            limited_at = get_time(),
            reason = "burst_limit"
        }

        return {
            allowed = false,
            status = LimitStatus.RATE_LIMITED,
            reason = "burst_limit_exceeded",
            limit_type = LimitType.IP,
            remaining = remaining,
            bucket_capacity = b.capacity
        }
    end

    local minute_ok, minute_count = bucket_mod.check_and_increment_counter(
        WindowType.MINUTE, LimitType.IP, normalized_ip, config.ip_limits.per_minute
    )
    if not minute_ok then
        return {
            allowed = false,
            status = LimitStatus.QUOTA_EXCEEDED,
            reason = "minute_limit_exceeded",
            limit_type = LimitType.IP,
            current = minute_count,
            limit = config.ip_limits.per_minute,
            window = WindowType.MINUTE
        }
    end

    local hour_ok, hour_count = bucket_mod.check_and_increment_counter(
        WindowType.HOUR, LimitType.IP, normalized_ip, config.ip_limits.per_hour
    )
    if not hour_ok then
        return {
            allowed = false,
            status = LimitStatus.QUOTA_EXCEEDED,
            reason = "hour_limit_exceeded",
            limit_type = LimitType.IP,
            current = hour_count,
            limit = config.ip_limits.per_hour,
            window = WindowType.HOUR
        }
    end

    local day_ok, day_count = bucket_mod.check_and_increment_counter(
        WindowType.DAY, LimitType.IP, normalized_ip, config.ip_limits.per_day
    )
    if not day_ok then
        return {
            allowed = false,
            status = LimitStatus.QUOTA_EXCEEDED,
            reason = "day_limit_exceeded",
            limit_type = LimitType.IP,
            current = day_count,
            limit = config.ip_limits.per_day,
            window = WindowType.DAY
        }
    end

    state.stats.by_type.ip.allowed = state.stats.by_type.ip.allowed + 1

    return {
        allowed = true,
        status = LimitStatus.ALLOWED,
        reason = "ok",
        limit_type = LimitType.IP,
        remaining = remaining,
        current = {minute = minute_count, hour = hour_count, day = day_count}
    }
end

-- ============================================================================
-- Domain Limit Check Functions / 域名限制检查函数
-- ============================================================================
local function check_domain_limit(domain, tokens)
    tokens = tokens or 1
    local normalized_domain = string.lower(domain)

    if acl.is_whitelisted(LimitType.DOMAIN, normalized_domain) then
        return {
            allowed = true,
            status = LimitStatus.ALLOWED,
            reason = "whitelisted",
            limit_type = LimitType.DOMAIN
        }
    end

    if acl.is_blacklisted(LimitType.DOMAIN, normalized_domain) then
        return {
            allowed = false,
            status = LimitStatus.RATE_LIMITED,
            reason = "blacklisted",
            limit_type = LimitType.DOMAIN
        }
    end

    if not config.domain_limits or not config.domain_limits.enabled then
        return {
            allowed = true,
            status = LimitStatus.ALLOWED,
            reason = "disabled",
            limit_type = LimitType.DOMAIN
        }
    end

    local bucket_key = make_bucket_key(LimitType.DOMAIN, normalized_domain)
    local b = bucket_mod.get_or_create_bucket(
        bucket_key,
        config.domain_limits.burst_limit,
        config.domain_limits.per_minute / 60
    )

    local can_consume, remaining = bucket_mod.consume_tokens(bucket_key, tokens)

    if not can_consume then
        state.stats.by_type.domain.limited = state.stats.by_type.domain.limited + 1
        state.limited_entities[normalized_domain] = state.limited_entities[normalized_domain] or {}
        state.limited_entities[normalized_domain].domain = {
            limited_at = get_time(),
            reason = "burst_limit"
        }

        return {
            allowed = false,
            status = LimitStatus.RATE_LIMITED,
            reason = "burst_limit_exceeded",
            limit_type = LimitType.DOMAIN,
            remaining = remaining,
            bucket_capacity = b.capacity
        }
    end

    local minute_ok, minute_count = bucket_mod.check_and_increment_counter(
        WindowType.MINUTE, LimitType.DOMAIN, normalized_domain, config.domain_limits.per_minute
    )
    if not minute_ok then
        return {
            allowed = false,
            status = LimitStatus.QUOTA_EXCEEDED,
            reason = "minute_limit_exceeded",
            limit_type = LimitType.DOMAIN,
            current = minute_count,
            limit = config.domain_limits.per_minute,
            window = WindowType.MINUTE
        }
    end

    local hour_ok, hour_count = bucket_mod.check_and_increment_counter(
        WindowType.HOUR, LimitType.DOMAIN, normalized_domain, config.domain_limits.per_hour
    )
    if not hour_ok then
        return {
            allowed = false,
            status = LimitStatus.QUOTA_EXCEEDED,
            reason = "hour_limit_exceeded",
            limit_type = LimitType.DOMAIN,
            current = hour_count,
            limit = config.domain_limits.per_hour,
            window = WindowType.HOUR
        }
    end

    local day_ok, day_count = bucket_mod.check_and_increment_counter(
        WindowType.DAY, LimitType.DOMAIN, normalized_domain, config.domain_limits.per_day
    )
    if not day_ok then
        return {
            allowed = false,
            status = LimitStatus.QUOTA_EXCEEDED,
            reason = "day_limit_exceeded",
            limit_type = LimitType.DOMAIN,
            current = day_count,
            limit = config.domain_limits.per_day,
            window = WindowType.DAY
        }
    end

    state.stats.by_type.domain.allowed = state.stats.by_type.domain.allowed + 1

    return {
        allowed = true,
        status = LimitStatus.ALLOWED,
        reason = "ok",
        limit_type = LimitType.DOMAIN,
        remaining = remaining,
        current = {minute = minute_count, hour = hour_count, day = day_count}
    }
end

-- ============================================================================
-- Global Limit Check Functions / 全局限制检查函数
-- ============================================================================
local function check_global_limit(tokens)
    tokens = tokens or 1

    if not config.global_limits or not config.global_limits.enabled then
        return {
            allowed = true,
            status = LimitStatus.ALLOWED,
            reason = "disabled",
            limit_type = LimitType.GLOBAL
        }
    end

    local bucket_key = make_bucket_key(LimitType.GLOBAL, nil)
    local b = bucket_mod.get_or_create_bucket(
        bucket_key,
        config.global_limits.per_minute,
        config.global_limits.per_minute / 60
    )

    local can_consume, remaining = bucket_mod.consume_tokens(bucket_key, tokens)

    if not can_consume then
        state.stats.by_type.global.limited = state.stats.by_type.global.limited + 1

        return {
            allowed = false,
            status = LimitStatus.RATE_LIMITED,
            reason = "global_limit_exceeded",
            limit_type = LimitType.GLOBAL,
            remaining = remaining,
            bucket_capacity = b.capacity
        }
    end

    local minute_ok, minute_count = bucket_mod.check_and_increment_counter(
        WindowType.MINUTE, LimitType.GLOBAL, nil, config.global_limits.per_minute
    )
    if not minute_ok then
        return {
            allowed = false,
            status = LimitStatus.QUOTA_EXCEEDED,
            reason = "global_minute_limit_exceeded",
            limit_type = LimitType.GLOBAL,
            current = minute_count,
            limit = config.global_limits.per_minute,
            window = WindowType.MINUTE
        }
    end

    local hour_ok, hour_count = bucket_mod.check_and_increment_counter(
        WindowType.HOUR, LimitType.GLOBAL, nil, config.global_limits.per_hour
    )
    if not hour_ok then
        return {
            allowed = false,
            status = LimitStatus.QUOTA_EXCEEDED,
            reason = "global_hour_limit_exceeded",
            limit_type = LimitType.GLOBAL,
            current = hour_count,
            limit = config.global_limits.per_hour,
            window = WindowType.HOUR
        }
    end

    local day_ok, day_count = bucket_mod.check_and_increment_counter(
        WindowType.DAY, LimitType.GLOBAL, nil, config.global_limits.per_day
    )
    if not day_ok then
        return {
            allowed = false,
            status = LimitStatus.QUOTA_EXCEEDED,
            reason = "global_day_limit_exceeded",
            limit_type = LimitType.GLOBAL,
            current = day_count,
            limit = config.global_limits.per_day,
            window = WindowType.DAY
        }
    end

    state.stats.by_type.global.allowed = state.stats.by_type.global.allowed + 1

    return {
        allowed = true,
        status = LimitStatus.ALLOWED,
        reason = "ok",
        limit_type = LimitType.GLOBAL,
        remaining = remaining,
        current = {minute = minute_count, hour = hour_count, day = day_count}
    }
end

-- ============================================================================
-- Main Check Function / 主检查函数
-- ============================================================================
local function parse_check_options(options)
    options = options or {}
    return {
        account = options.account,
        ip = options.ip,
        domain = options.domain
    }, options.tokens or 1
end

local function update_rate_limited_stats()
    state.stats.rate_limited_requests = state.stats.rate_limited_requests + 1
end

local function log_rate_limit_exceeded(level, message)
    if config.log_rate_limits then
        if level == "warn" then
            logger.warn(message)
        end
    end
end

local function build_level_rejection_result(level_result, ...)
    local results = {...}
    return {
        allowed = false,
        status = level_result.status,
        reason = level_result.reason,
        global = results[1],
        account = results[2],
        ip = results[3],
        domain = results[4]
    }
end

local function build_check_success_result(global_result, account_result, ip_result, domain_result)
    state.stats.allowed_requests = state.stats.allowed_requests + 1
    return {
        allowed = true,
        status = LimitStatus.ALLOWED,
        reason = "all_checks_passed",
        global = global_result,
        account = account_result,
        ip = ip_result,
        domain = domain_result
    }
end

local function check(options)
    if not state.initialized then
        local main = require("xiyuan.core.rate_limiter.rate_limiter")
        main.init()
    end

    local opts, tokens = parse_check_options(options)
    local account = opts.account
    local ip = opts.ip
    local domain = opts.domain

    state.stats.total_requests = state.stats.total_requests + 1

    local global_result = check_global_limit(tokens)
    if not global_result.allowed then
        update_rate_limited_stats()
        log_rate_limit_exceeded("warn", string.format(
            "Rate limit exceeded (global): tokens=%d, remaining=%.1f",
            tokens, global_result.remaining
        ))
        return {
            allowed = false,
            status = global_result.status,
            reason = global_result.reason,
            global = global_result,
            account = nil,
            ip = nil,
            domain = nil
        }
    end

    local account_result = nil
    if account then
        account_result = check_account_limit(account, tokens)
        if not account_result.allowed then
            update_rate_limited_stats()
            log_rate_limit_exceeded("warn", string.format(
                "Rate limit exceeded (account): account=%s, reason=%s",
                account, account_result.reason
            ))
            return build_level_rejection_result(
                account_result, global_result, nil, nil, nil
            )
        end
    end

    local ip_result = nil
    if ip then
        ip_result = check_ip_limit(ip, tokens)
        if not ip_result.allowed then
            update_rate_limited_stats()
            log_rate_limit_exceeded("warn", string.format(
                "Rate limit exceeded (ip): ip=%s, reason=%s",
                ip, ip_result.reason
            ))
            return build_level_rejection_result(
                ip_result, global_result, account_result, nil, nil
            )
        end
    end

    local domain_result = nil
    if domain then
        domain_result = check_domain_limit(domain, tokens)
        if not domain_result.allowed then
            update_rate_limited_stats()
            log_rate_limit_exceeded("warn", string.format(
                "Rate limit exceeded (domain): domain=%s, reason=%s",
                domain, domain_result.reason
            ))
            return build_level_rejection_result(
                domain_result, global_result, account_result, ip_result, nil
            )
        end
    end

    return build_check_success_result(global_result, account_result, ip_result, domain_result)
end

-- ============================================================================
-- Return exports / 导出
-- ============================================================================
return {
    check_account_limit = check_account_limit,
    check_ip_limit = check_ip_limit,
    check_domain_limit = check_domain_limit,
    check_global_limit = check_global_limit,
    check = check
}
