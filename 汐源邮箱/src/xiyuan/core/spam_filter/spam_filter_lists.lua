--[[
    Spam Filter Module - Lists
    垃圾邮件过滤模块 - 名单管理
    Contains whitelist/blacklist management.
    包含白名单/黑名单管理。
]]
-- ============================================================================
-- Load core module / 加载核心模块
-- ============================================================================
local spam_filter_core = require("xiyuan.core.spam_filter.spam_filter_core")
local _spam_filter_rules = require("xiyuan.core.spam_filter.spam_filter_rules")
local config = spam_filter_core.config
local state = spam_filter_core.state
local normalize_text = spam_filter_core.normalize_text
local get_timestamp = spam_filter_core.get_timestamp
-- ============================================================================
-- Whitelist Management / 白名单管理
-- ============================================================================
function spam_filter_core.add_to_whitelist(entry, reason)
    if not entry then return false end
    local normalized = normalize_text(entry)
    state.whitelist[normalized] = {entry = normalized, reason = reason or "manual", added_at = get_timestamp()}
    return true
end
function spam_filter_core.remove_from_whitelist(entry)
    local normalized = normalize_text(entry)
    if state.whitelist[normalized] then
        state.whitelist[normalized] = nil
        return true
    end
    return false
end
function spam_filter_core.is_whitelisted(entry)
    if not entry or not config.enable_whitelist then return false end
    local normalized = normalize_text(entry)
    if state.whitelist[normalized] then return true end
    local domain = normalized:match("@(.+)")
    if domain and state.whitelist["*" .. domain] then return true end
    return false
end
function spam_filter_core.get_whitelist()
    local entries = {}
    for _, entry in pairs(state.whitelist) do table.insert(entries, entry) end
    return entries
end
function spam_filter_core.load_whitelist()
    state.whitelist = {
        ["friend@example.com"] = {entry = "friend@example.com", reason = "trusted", added_at = get_timestamp()},
        ["*@company.com"] = {entry = "*@company.com", reason = "trusted_domain", added_at = get_timestamp()}
    }
    return true
end
-- ============================================================================
-- Blacklist Management / 黑名单管理
-- ============================================================================
function spam_filter_core.add_to_blacklist(entry, reason, score)
    if not entry then return false end
    local normalized = normalize_text(entry)
    state.blacklist[normalized] = {entry = normalized, reason = reason or "manual", score = score or 10.0, added_at = get_timestamp()}
    return true
end
function spam_filter_core.remove_from_blacklist(entry)
    local normalized = normalize_text(entry)
    if state.blacklist[normalized] then
        state.blacklist[normalized] = nil
        return true
    end
    return false
end
function spam_filter_core.is_blacklisted(entry)
    if not entry or not config.enable_blacklist then return false, 0 end
    local normalized = normalize_text(entry)
    if state.blacklist[normalized] then return true, state.blacklist[normalized].score end
    local domain = normalized:match("@(.+)")
    if domain and state.blacklist["*" .. domain] then return true, state.blacklist["*" .. domain].score end
    return false, 0
end
function spam_filter_core.get_blacklist()
    local entries = {}
    for _, entry in pairs(state.blacklist) do table.insert(entries, entry) end
    return entries
end
function spam_filter_core.load_blacklist()
    state.blacklist = {
        ["known-spammer@example.net"] = {entry = "known-spammer@example.net", reason = "known_spammer", score = 10.0, added_at = get_timestamp()},
        ["*@spam-domain.xyz"] = {entry = "*@spam-domain.xyz", reason = "spam_domain", score = 10.0, added_at = get_timestamp()}
    }
    return true
end
-- ============================================================================
-- Quarantine Management / 隔离区管理
-- ============================================================================
function spam_filter_core.quarantine_email(email, reason)
    if not config.enable_quarantine then return nil, "Quarantine disabled" end
    local quarantine_id = "QTN_" .. os.time() .. "_" .. math.random(1000, 9999)
    state.quarantine[quarantine_id] = {id = quarantine_id, email = spam_filter_core.deep_copy(email), reason = reason or "spam_detected", quarantined_at = get_timestamp(), status = "pending_review"}
    return quarantine_id
end
function spam_filter_core.get_quarantined(quarantine_id)
    return state.quarantine[quarantine_id]
end
function spam_filter_core.release_from_quarantine(quarantine_id)
    local entry = state.quarantine[quarantine_id]
    if not entry then return false, "Quarantine entry not found" end
    entry.status = "released"
    entry.released_at = get_timestamp()
    return true
end
function spam_filter_core.delete_from_quarantine(quarantine_id)
    if state.quarantine[quarantine_id] then
        state.quarantine[quarantine_id] = nil
        return true
    end
    return false
end
function spam_filter_core.get_all_quarantined(filter)
    local results = {}
    for _, entry in pairs(state.quarantine) do
        local include = true
        if filter then
            if filter.status and entry.status ~= filter.status then include = false end
            if filter.since and entry.quarantined_at < filter.since then include = false end
        end
        if include then table.insert(results, entry) end
    end
    return results
end
-- ============================================================================
-- Statistics / 统计
-- ============================================================================
function spam_filter_core.get_stats()
    local stats = spam_filter_core.deep_copy(state.stats)
    stats.whitelist_count = #spam_filter_core.get_whitelist()
    stats.blacklist_count = #spam_filter_core.get_blacklist()
    stats.quarantine_count = 0
    for _ in pairs(state.quarantine) do stats.quarantine_count = stats.quarantine_count + 1 end
    stats.rule_count = 0
    for _ in pairs(state.rules) do stats.rule_count = stats.rule_count + 1 end
    stats.spam_detection_rate = 0
    if stats.total_checked > 0 then
        stats.spam_detection_rate = ((stats.spam_caught // stats.total_checked) * 10000 + 0.5) / 100
    end
    return stats
end
function spam_filter_core.reset_stats()
    state.stats = {total_checked = 0, spam_caught = 0, false_positives = 0, false_negatives = 0, auto_learned = 0}
    return true
end
return spam_filter_core
