--[[
    Mail Security Phishing Detection - URL and Link Analysis
    邮件安全钓鱼检测 - URL和链接分析

    Refactored by: Microbiosis (明微)
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local constants_ok = pcall(require, "xiyuan.core.mail_security.mail_security_constants")
local ThreatLevel, CheckType, RecommendedAction
if constants_ok then
    ThreatLevel = constants_ok.ThreatLevel
    CheckType = constants_ok.CheckType
    RecommendedAction = constants_ok.RecommendedAction
else
    ThreatLevel = {SAFE = "safe", LOW = "low", MEDIUM = "medium", HIGH = "high", CRITICAL = "critical"}
    CheckType = {PHISHING = "phishing", DOMAIN_MISMATCH = "domain", SUSPICIOUS_TLD = "suspicious_tld"}
    RecommendedAction = {ALLOW = "allow", WARN = "warn", QUARANTINE = "quarantine", REJECT = "reject"}
end
local config_mod = pcall(require, "xiyuan.core.mail_security.mail_security_config")
local config, state
if config_mod then
    config = config_mod.config
    state = config_mod.state
else
    config = {phishing = {enabled = true}, domain = {check_lookalike = true, trusted_domains = {}}}
    state = {stats = {phishing_detected = 0, domain_mismatches = 0}, phishing_domains = {}}
end
local utils = pcall(require, "xiyuan.core.mail_security.mail_security_utils")
local normalize_domain, parse_email, extract_domain, extract_urls, extract_url_domain, string_similarity, contains_func
if utils then
    normalize_domain = utils.normalize_domain
    parse_email = utils.parse_email
    extract_domain = utils.extract_domain
    extract_urls = utils.extract_urls
    extract_url_domain = utils.extract_url_domain
    string_similarity = utils.string_similarity
    contains_func = utils.contains
else
    parse_email = function(s) return s and (s:match("<(.+)>") or s):match("^%s*(.-)%s*$") end
    extract_domain = function(s) return s and s:match("@(.+)") end
    normalize_domain = function(d) return d and string.lower(d):gsub("^www%.", "") end
    extract_urls = function(t)
        if not t then return {} end
        local u = {}
        for url in string.gmatch(t, "https?://[^%s<>\"']+") do
            table.insert(u, url)
        end
        return u
    end
    extract_url_domain = function(u)
        if not u then return nil end
        local d = u:match("https?://([^/%s]+)")
        return d and d:gsub(":%d+$", "") or nil
    end
    string_similarity = function(s1, s2)
        if not s1 or not s2 then return 0 end
        s1 = string.lower(s1)
        s2 = string.lower(s2)
        if s1 == s2 then return 1 end
        local l1, l2 = #s1, #s2
        if l1 == 0 or l2 == 0 then return 0 end
        local m = 0
        local s2c = s2
        for i = 1, l1 do
            local c = s1:sub(i, i)
            local p = s2c:find(c, 1, true)
            if p then
                m = m + 1
                s2c = s2c:sub(1, p - 1) .. s2c:sub(p + 1)
            end
        end
        return (2 * m) / (l1 + l2)
    end
    contains_func = function(str, pat)
        if not str or not pat then return false end
        return string.find(string.lower(str), string.lower(pat), 1, true) ~= nil
    end
end
local ok4, _ = pcall(require, "xiyuan.core.logger")
if not ok4 then
    logger = {debug = function() end, info = function() end, warn = function() end, error = function() end}
end
-- ============================================================================
-- Phishing Detection Sub-Functions / 钓鱼检测子函数
-- ============================================================================
--[[
    Check for known phishing domains in URLs
    检查URL中是否包含已知钓鱼域名
]]
local function check_known_phishing_domain(url_domain, normalized_domain)
    if state.phishing_domains[normalized_domain] then
        return {
            type = CheckType.PHISHING,
            url_domain = url_domain,
            description = "URL leads to known phishing domain"
        }
    end
    return nil
end
--[[
    Check for suspicious TLDs in URLs
    检查URL中是否包含可疑TLD
]]
local function check_suspicious_tld_in_url(url_domain, normalized_domain)
    local phishing_cfg = config.phishing or {}
    local tlds = phishing_cfg.suspicious_tlds or {}
    local keywords = phishing_cfg.suspicious_keywords or {}

    for _, tld in ipairs(tlds) do
        if contains_func(normalized_domain, tld) then
            local has_suspicious_keyword = false
            for _, keyword in ipairs(keywords) do
                if contains_func(normalized_domain, keyword) then
                    has_suspicious_keyword = true
                    break
                end
            end

            if has_suspicious_keyword then
                return {
                    type = CheckType.SUSPICIOUS_TLD,
                    url_domain = url_domain,
                    description = "URL uses suspicious TLD with phishing keywords"
                }
            end
        end
    end
    return nil
end
--[[
    Check for IP address URLs (common in phishing)
    检查IP地址URL（钓鱼中常见）
]]
local function check_ip_address_url(url)
    if url:match("https?://%d+%.%d+%.%d+%.%d+") then
        return {
            type = CheckType.PHISHING,
            url = url,
            description = "URL uses IP address instead of domain"
        }
    end
    return nil
end
--[[
    Check for lookalike domains (similar to trusted domains)
    检查相似域名（与可信域名相似）
]]
local function check_lookalike_domain(url_domain, normalized_domain)
    local domain_cfg = config.domain or {}
    if domain_cfg.check_lookalike then
        local trusted = domain_cfg.trusted_domains or {}
        for _, trusted_domain in ipairs(trusted) do
            local similarity = string_similarity(normalized_domain, trusted_domain)
            if similarity > 0.7 and similarity < 1 then
                return {
                    type = CheckType.DOMAIN_MISMATCH,
                    url_domain = url_domain,
                    expected_domain = trusted_domain,
                    similarity = similarity,
                    description = string.format(
                        "URL domain is %.0f%% similar to trusted domain %s",
                        similarity * 100, trusted_domain
                    )
                }
            end
        end
    end
    return nil
end
--[[
    Check for suspicious links in email
    检查邮件中的可疑链接
]]
local function check_suspicious_links(email)
    local issues = {}
    local threat_level = ThreatLevel.SAFE
    local urls_checked = 0

    local all_text = table.concat({
        email.subject or "",
        email.body or "",
        email.html_body or "",
        email.headers and email.headers["content-type"] or ""
    }, " ")

    local urls = extract_urls(all_text)

    for _, url in ipairs(urls) do
        urls_checked = urls_checked + 1
        local url_domain = extract_url_domain(url)
        local normalized_domain = normalize_domain(url_domain)

        if not normalized_domain then
            goto continue
        end

        -- Check known phishing domains
        local phishing_issue = check_known_phishing_domain(url_domain, normalized_domain)
        if phishing_issue then
            phishing_issue.url = url
            table.insert(issues, phishing_issue)
            threat_level = ThreatLevel.HIGH
            state.stats.phishing_detected = state.stats.phishing_detected + 1
        end

        -- Check suspicious TLDs
        local tld_issue = check_suspicious_tld_in_url(url_domain, normalized_domain)
        if tld_issue then
            tld_issue.url = url
            table.insert(issues, tld_issue)
            if threat_level < ThreatLevel.MEDIUM then
                threat_level = ThreatLevel.MEDIUM
            end
        end

        -- Check IP address URLs
        local ip_issue = check_ip_address_url(url)
        if ip_issue then
            table.insert(issues, ip_issue)
            if threat_level < ThreatLevel.HIGH then
                threat_level = ThreatLevel.HIGH
            end
        end

        -- Check lookalike domains
        local lookalike_issue = check_lookalike_domain(url_domain, normalized_domain)
        if lookalike_issue then
            lookalike_issue.url = url
            lookalike_issue.actual_domain = url_domain
            table.insert(issues, lookalike_issue)
            if threat_level < ThreatLevel.HIGH then
                threat_level = ThreatLevel.HIGH
            end
        end

        ::continue::
    end

    local _M = {
        urls_checked = urls_checked,
        issues = issues,
        threat_level = threat_level
    }
end
--[[
    Check for sender spoofing indicators
    检查发件人欺骗迹象
]]
local function check_sender_spoofing(email)
    local issues = {}
    local threat_level = ThreatLevel.SAFE

    local from = parse_email(email.from or "")
    local return_path = parse_email(email.return_path or "")

    -- Check for mismatched From and Return-Path
    if from and return_path then
        local from_domain = extract_domain(from)
        local rp_domain = extract_domain(return_path)
        if from_domain and rp_domain and normalize_domain(from_domain) ~= normalize_domain(rp_domain) then
            table.insert(issues, {
                type = CheckType.DOMAIN_MISMATCH,
                description = "From domain does not match Return-Path domain",
                from_domain = from_domain,
                return_path_domain = rp_domain
            })
            if threat_level < ThreatLevel.MEDIUM then
                threat_level = ThreatLevel.MEDIUM
            end
            state.stats.domain_mismatches = state.stats.domain_mismatches + 1
        end
    end

    -- Check sender domain against known phishing domains
    if from then
        local from_domain = extract_domain(from)
        local normalized_from_domain = normalize_domain(from_domain)
        if normalized_from_domain and state.phishing_domains[normalized_from_domain] then
            table.insert(issues, {
                type = CheckType.PHISHING,
                description = "Sender domain is known phishing domain",
                from_domain = from_domain
            })
            threat_level = ThreatLevel.CRITICAL
        end
    end

    return {
        issues = issues,
        threat_level = threat_level
    }
end
--[[
    Check for urgent language patterns (social engineering)
    检查紧急用语模式（社会工程学）
]]
local function check_urgent_language(email)
    local issues = {}
    local threat_level = ThreatLevel.SAFE

    local all_text = string.lower(table.concat({
        email.subject or "",
        email.body or ""
    }, " "))

    local phishing_cfg = config.phishing or {}
    local urgent_patterns = phishing_cfg.urgent_patterns or {}

    local urgent_count = 0
    for _, pattern in ipairs(urgent_patterns) do
        if contains_func(all_text, pattern) then
            urgent_count = urgent_count + 1
        end
    end

    if urgent_count >= 2 then
        table.insert(issues, {
            type = "urgent_language",
            count = urgent_count,
            description = string.format(
                "Email contains %d urgent action phrases (possible social engineering)",
                urgent_count
            )
        })
        threat_level = ThreatLevel.MEDIUM
    end

    return {
        issues = issues,
        threat_level = threat_level,
        urgent_count = urgent_count
    }
end
-- ============================================================================
-- Public API / 公开API
-- ============================================================================
--[[
    Check for phishing indicators in email
    检查邮件中的钓鱼迹象
    @param email table Email data / 邮件数据
    @return table Check result / 检查结果
]]
local function check_phishing(email)
    local phishing_cfg = config.phishing
    if not phishing_cfg or not phishing_cfg.enabled then
        return {
            passed = true,
            suspicious_links = {},
            sender_spoofing = {},
            urgent_language = {},
            issues = {},
            threat_level = ThreatLevel.SAFE
        }
    end

    -- Execute sub-checks
    local suspicious_links_result = check_suspicious_links(email)
    local sender_spoofing_result = check_sender_spoofing(email)
    local urgent_language_result = check_urgent_language(email)

    -- Aggregate all issues
    local all_issues = {}
    local max_threat_level = ThreatLevel.SAFE

    for _, issue in ipairs(suspicious_links_result.issues) do
        table.insert(all_issues, issue)
    end
    for _, issue in ipairs(sender_spoofing_result.issues) do
        table.insert(all_issues, issue)
    end
    for _, issue in ipairs(urgent_language_result.issues) do
        table.insert(all_issues, issue)
    end

    -- Determine highest threat level
    local threat_levels = {
        suspicious_links_result.threat_level,
        sender_spoofing_result.threat_level,
        urgent_language_result.threat_level
    }

    local threat_order = {
        [ThreatLevel.SAFE] = 0,
        [ThreatLevel.LOW] = 1,
        [ThreatLevel.MEDIUM] = 2,
        [ThreatLevel.HIGH] = 3,
        [ThreatLevel.CRITICAL] = 4
    }

    for _, level in ipairs(threat_levels) do
        if threat_order[level] > threat_order[max_threat_level] then
            max_threat_level = level
        end
    end

    local passed = #all_issues == 0
    local action = passed and RecommendedAction.ALLOW or (phishing_cfg.action or "quarantine")

    return {
        passed = passed,
        urls_checked = suspicious_links_result.urls_checked,
        issues = all_issues,
        action = action,
        threat_level = max_threat_level,
        details = {
            suspicious_links = suspicious_links_result,
            sender_spoofing = sender_spoofing_result,
            urgent_language = urgent_language_result
        }
    }
end
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    check_phishing = check_phishing
}

return _M