--[[
    Rate Limiter Module - ACL (Whitelist/Blacklist)
    频率限制模块 - 访问控制列表（白名单/黑名单）
    Part of rate_limiter module split
]]
-- ============================================================================
-- Dependencies / 依赖
-- ============================================================================
local base = require("xiyuan.core.rate_limiter.rate_limiter_base")
local LimitType = base.LimitType
local config = base.config
local normalize_ip = base.normalize_ip
local logger = base.logger

-- ============================================================================
-- Whitelist/Blacklist Functions / 白名单/黑名单函数
-- ============================================================================
--[[
    Check if entity is whitelisted
    检查实体是否在白名单中
    @param limit_type string Limit type / 限制类型
    @param identifier string Entity identifier / 实体标识符
    @return boolean Is whitelisted / 是否在白名单中
]]
local function is_whitelisted(limit_type, identifier)
    if not config.whitelist or not config.whitelist.enabled then
        return false
    end

    if limit_type == LimitType.ACCOUNT then
        return config.whitelist.accounts[identifier] == true
    elseif limit_type == LimitType.IP then
        return config.whitelist.ips[normalize_ip(identifier)] == true
    elseif limit_type == LimitType.DOMAIN then
        return config.whitelist.domains[string.lower(identifier)] == true
    end

    return false
end
--[[
    Check if entity is blacklisted
    检查实体是否在黑名单中
    @param limit_type string Limit type / 限制类型
    @param identifier string Entity identifier / 实体标识符
    @return boolean Is blacklisted / 是否在黑名单中
]]
local function is_blacklisted(limit_type, identifier)
    if not config.blacklist or not config.blacklist.enabled then
        return false
    end

    if limit_type == LimitType.ACCOUNT then
        return config.blacklist.accounts[identifier] == true
    elseif limit_type == LimitType.IP then
        return config.blacklist.ips[normalize_ip(identifier)] == true
    elseif limit_type == LimitType.DOMAIN then
        return config.blacklist.domains[string.lower(identifier)] == true
    end

    return false
end
--[[
    Add to whitelist
    添加到白名单
    @param limit_type string Limit type / 限制类型
    @param identifier string Entity identifier / 实体标识符
    @return boolean Success / 是否成功
]]
local function add_to_whitelist(limit_type, identifier)
    if not config.whitelist then
        config.whitelist = {enabled = true, accounts = {}, ips = {}, domains = {}}
    end

    if limit_type == LimitType.ACCOUNT then
        config.whitelist.accounts[identifier] = true
    elseif limit_type == LimitType.IP then
        config.whitelist.ips[normalize_ip(identifier)] = true
    elseif limit_type == LimitType.DOMAIN then
        config.whitelist.domains[string.lower(identifier)] = true
    end
    logger.info("Added to whitelist: " .. limit_type .. ":" .. identifier)
    return true
end
--[[
    Remove from whitelist
    从白名单移除
    @param limit_type string Limit type / 限制类型
    @param identifier string Entity identifier / 实体标识符
    @return boolean Success / 是否成功
]]
local function remove_from_whitelist(limit_type, identifier)
    local removed = false
    if limit_type == LimitType.ACCOUNT then
        if config.whitelist.accounts[identifier] then
            config.whitelist.accounts[identifier] = nil
            removed = true
        end
    elseif limit_type == LimitType.IP then
        local ip = normalize_ip(identifier)
        if config.whitelist.ips[ip] then
            config.whitelist.ips[ip] = nil
            removed = true
        end
    elseif limit_type == LimitType.DOMAIN then
        local domain = string.lower(identifier)
        if config.whitelist.domains[domain] then
            config.whitelist.domains[domain] = nil
            removed = true
        end
    end

    if removed then
        logger.info("Removed from whitelist: " .. limit_type .. ":" .. identifier)
    end
    return removed
end
--[[
    Add to blacklist
    添加到黑名单
    @param limit_type string Limit type / 限制类型
    @param identifier string Entity identifier / 实体标识符
    @return boolean Success / 是否成功
]]
local function add_to_blacklist(limit_type, identifier)
    if not config.blacklist then
        config.blacklist = {enabled = true, accounts = {}, ips = {}, domains = {}}
    end

    if limit_type == LimitType.ACCOUNT then
        config.blacklist.accounts[identifier] = true
    elseif limit_type == LimitType.IP then
        config.blacklist.ips[normalize_ip(identifier)] = true
    elseif limit_type == LimitType.DOMAIN then
        config.blacklist.domains[string.lower(identifier)] = true
    end
    logger.info("Added to blacklist: " .. limit_type .. ":" .. identifier)
    return true
end
--[[
    Remove from blacklist
    从黑名单移除
    @param limit_type string Limit type / 限制类型
    @param identifier string Entity identifier / 实体标识符
    @return boolean Success / 是否成功
]]
local function remove_from_blacklist(limit_type, identifier)
    local removed = false
    if limit_type == LimitType.ACCOUNT then
        if config.blacklist.accounts[identifier] then
            config.blacklist.accounts[identifier] = nil
            removed = true
        end
    elseif limit_type == LimitType.IP then
        local ip = normalize_ip(identifier)
        if config.blacklist.ips[ip] then
            config.blacklist.ips[ip] = nil
            removed = true
        end
    elseif limit_type == LimitType.DOMAIN then
        local domain = string.lower(identifier)
        if config.blacklist.domains[domain] then
            config.blacklist.domains[domain] = nil
            removed = true
        end
    end

    if removed then
        logger.info("Removed from blacklist: " .. limit_type .. ":" .. identifier)
    end
    return removed
end

-- ============================================================================
-- Return exports / 导出
-- ============================================================================
return {
    is_whitelisted = is_whitelisted,
    is_blacklisted = is_blacklisted,
    add_to_whitelist = add_to_whitelist,
    remove_from_whitelist = remove_from_whitelist,
    add_to_blacklist = add_to_blacklist,
    remove_from_blacklist = remove_from_blacklist
}
