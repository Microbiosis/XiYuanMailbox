--[[
    Mail Security Main Module - Entry Point and Integration
    邮件安全主模块 - 入口和集成

    This is the main entry point that integrates all security checks.
    Provides the unified check_email interface and backward compatibility.
    这是集成所有安全检查的主入口点，提供统一的check_email接口和向后兼容。

    Refactored by: Microbiosis (明微)
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
-- Constants / 常量
local constants_ok = pcall(require, "xiyuan.core.mail_security.mail_security_constants")
local ThreatLevel, CheckType, RecommendedAction
if constants_ok then
    ThreatLevel = constants_ok.ThreatLevel
    CheckType = constants_ok.CheckType
    RecommendedAction = constants_ok.RecommendedAction
else
    ThreatLevel = {SAFE = "safe", LOW = "low", MEDIUM = "medium", HIGH = "high", CRITICAL = "critical"}
    CheckType = {
        SPF = "spf",
        REPLY_TO = "reply_to",
        PHISHING = "phishing",
        ATTACHMENT = "attachment",
        HEADER_INTEGRITY = "header",
        DOMAIN_MISMATCH = "domain",
        SUSPICIOUS_TLD = "suspicious_tld"
    }
    RecommendedAction = {ALLOW = "allow", WARN = "warn", QUARANTINE = "quarantine", REJECT = "reject"}
end
-- Config and State / 配置和状态
local config_mod = pcall(require, "xiyuan.core.mail_security.mail_security_config")
local config, state
if config_mod then
    config = config_mod.config
    state = config_mod.state
else
    config = {}
    state = {initialized = false, phishing_domains = {}, stats = {total_checked = 0}}
end
-- Utils / 工具函数
local utils = pcall(require, "xiyuan.core.mail_security.mail_security_utils")
local get_timestamp, parse_email, extract_domain, normalize_domain, contains, string_similarity
if utils then
    get_timestamp = utils.get_timestamp
    parse_email = utils.parse_email
    extract_domain = utils.extract_domain
    normalize_domain = utils.normalize_domain
    contains = utils.contains
    string_similarity = utils.string_similarity
else
    parse_email = function(s) return s and (s:match("<(.+)>") or s):match("^%s*(.-)%s*$") end
    extract_domain = function(s) return s and s:match("@(.+)") end
    normalize_domain = function(d) return d and string.lower(d):gsub("^www%.", "") end
    contains = function(str, pat)
        if not str or not pat then return false end
        return string.find(string.lower(str), string.lower(pat), 1, true) ~= nil
    end
    get_timestamp = function() return os.date("%Y-%m-%d %H:%M:%S") end
    -- Simple string similarity using Jaccard index
    -- 简单的字符串相似度，使用 Jaccard 指数
    string_similarity = function(s1, s2)
        if not s1 or not s2 then return 0 end
        s1, s2 = string.lower(s1), string.lower(s2)
        if s1 == s2 then return 1 end
        local words1, words2 = {}, {}
        for w in string.gmatch(s1, "%w+") do words1[w] = true end
        for w in string.gmatch(s2, "%w+") do words2[w] = true end
        local intersection, union = 0, 0
        for w in pairs(words1) do
            if words2[w] then intersection = intersection + 1 end
            union = union + 1
        end
        for w in pairs(words2) do if not words1[w] then union = union + 1 end end
        return union > 0 and intersection / union or 0
    end
end
-- Submodules / 子模块
local spf_mod
pcall(function() spf_mod = require("xiyuan.core.mail_security.mail_security_spf") end)
local phishing_mod
pcall(function() phishing_mod = require("xiyuan.core.mail_security.mail_security_phishing") end)
local attachment_mod
pcall(function() attachment_mod = require("xiyuan.core.mail_security.mail_security_attachment") end)
local ok4, logger = pcall(require, "xiyuan.core.logger")
if not ok4 then
    logger = {debug = function() end, info = function() end, warn = function() end, error = function() end}
end
-- ============================================================================
-- Deep Copy Utility / 深拷贝工具
-- ============================================================================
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
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    ThreatLevel = ThreatLevel,
    CheckType = CheckType,
    RecommendedAction = RecommendedAction
}
-- ============================================================================
-- Initialization / 初始化
-- ============================================================================
--[[
    Initialize module with configuration
    使用配置初始化模块
    @param user_config table User configuration / 用户配置
    @return boolean Success / 是否成功
]]
function _M.init(user_config)
    -- Initialize config module
    if config_mod and config_mod.init then
        config_mod.init(user_config)
    else
        -- Fallback init
        for k, v in pairs(user_config or {}) do
            config[k] = v
        end
        state.initialized = true
    end

    -- Initialize phishing domains
    _M.load_phishing_domains()

    logger.info("Mail security module initialized")
    return true
end
-- ============================================================================
-- Reply-To Check / Reply-To检查
-- ============================================================================
--[[
    Check Reply-To domain consistency
    检查Reply-To域名一致性
    @param email table Email data / 邮件数据
    @return table Check result / 检查结果
]]
function _M.check_reply_to(email)
    local reply_cfg = config.reply_to
    if not reply_cfg or not reply_cfg.enabled then
        return {passed = true, skipped = true, reason = "Reply-To check disabled"}
    end

    local from_email = parse_email(email.from or "")
    local reply_to_email = parse_email(email.reply_to or "")

    if not reply_to_email then
        return {
            passed = true,
            has_reply_to = false,
            action = RecommendedAction.ALLOW,
            threat_level = ThreatLevel.SAFE
        }
    end

    local from_domain = extract_domain(from_email)
    local reply_to_domain = extract_domain(reply_to_email)

    local issues = {}
    local threat_level = ThreatLevel.SAFE

    -- Check domain mismatch
    if reply_cfg.check_domain_mismatch and from_domain and reply_to_domain then
        if normalize_domain(from_domain) ~= normalize_domain(reply_to_domain) then
            table.insert(issues, {
                type = CheckType.DOMAIN_MISMATCH,
                from_domain = from_domain,
                reply_to_domain = reply_to_domain,
                description = "Reply-To domain differs from From domain"
            })
            threat_level = ThreatLevel.MEDIUM
            state.stats.reply_to_mismatches = state.stats.reply_to_mismatches + 1
        end
    end

    -- Check suspicious Reply-To domains
    if reply_cfg.check_suspicious_domain and reply_to_domain then
        local normalized_domain = normalize_domain(reply_to_domain)
        local phishing_cfg = config.phishing or {}
        local tlds = phishing_cfg.suspicious_tlds or {}

        for _, tld in ipairs(tlds) do
            if contains(normalized_domain, tld) then
                table.insert(issues, {
                    type = CheckType.SUSPICIOUS_TLD,
                    domain = reply_to_domain,
                    description = "Reply-To uses suspicious TLD: " .. tld
                })
                if threat_level < ThreatLevel.MEDIUM then
                    threat_level = ThreatLevel.MEDIUM
                end
            end
        end

        if state.phishing_domains[normalized_domain] then
            table.insert(issues, {
                type = CheckType.PHISHING,
                domain = reply_to_domain,
                description = "Reply-To domain is known phishing domain"
            })
            threat_level = ThreatLevel.HIGH
        end
    end

    local passed = #issues == 0
    local action = passed and RecommendedAction.ALLOW or (reply_cfg.mismatch_action or "warn")

    return {
        passed = passed,
        has_reply_to = true,
        from_domain = from_domain,
        reply_to_domain = reply_to_domain,
        issues = issues,
        action = action,
        threat_level = threat_level
    }
end
-- ============================================================================
-- Header Integrity Check / 邮件头完整性检查
-- ============================================================================
--[[
    Check email header integrity
    检查邮件头完整性
    @param email table Email data / 邮件数据
    @return table Check result / 检查结果
]]
function _M.check_header_integrity(email)
    local header_cfg = config.header_check
    if not header_cfg or not header_cfg.enabled then
        return {passed = true, skipped = true, reason = "Header check disabled"}
    end

    local headers = email.headers or {}
    local issues = {}
    local max_threat_level = ThreatLevel.SAFE

    -- Check missing headers
    if header_cfg.check_missing_headers then
        local required = header_cfg.required_headers or {"from", "to", "date", "subject"}
        for _, req in ipairs(required) do
            local header_key = string.lower(req)
            local found = false
            for k, _ in pairs(headers) do
                if string.lower(k) == header_key then
                    found = true
                    break
                end
            end
            if email[req] or email[header_key] then
                found = true
            end
            if not found then
                table.insert(issues, {
                    type = CheckType.HEADER_INTEGRITY,
                    header = req,
                    description = "Required header '" .. req .. "' is missing"
                })
                if max_threat_level < ThreatLevel.LOW then
                    max_threat_level = ThreatLevel.LOW
                end
            end
        end
    end

    -- Check header spoofing
    if header_cfg.check_spoofing then
        local from_count = 0
        for k, _ in pairs(headers) do
            if string.lower(k) == "from" then
                from_count = from_count + 1
            end
        end

        if from_count > 1 then
            table.insert(issues, {
                type = CheckType.HEADER_INTEGRITY,
                description = "Multiple From headers detected",
                severity = "high"
            })
            if max_threat_level < ThreatLevel.HIGH then
                max_threat_level = ThreatLevel.HIGH
            end
            state.stats.header_failures = state.stats.header_failures + 1
        end
    end

    -- Check domain consistency
    local from = parse_email(email.from or "")
    local return_path = parse_email(email.return_path or "")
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
            if max_threat_level < ThreatLevel.MEDIUM then
                max_threat_level = ThreatLevel.MEDIUM
            end
            state.stats.domain_mismatches = state.stats.domain_mismatches + 1
        end
    end

    local passed = #issues == 0
    local action = passed and RecommendedAction.ALLOW or (header_cfg.fail_action or "warn")

    return {
        passed = passed,
        issues = issues,
        action = action,
        threat_level = max_threat_level
    }
end
-- ============================================================================
-- Domain Analysis / 域名分析
-- ============================================================================
--[[
    Analyze sender domain for security
    分析发件人域名安全性
    @param email table Email data / 邮件数据
    @return table Analysis result / 分析结果
]]
function _M.check_domain_analysis(email)
    local domain_cfg = config.domain
    if not domain_cfg or not domain_cfg.enabled then
        return {passed = true, skipped = true, reason = "Domain analysis disabled"}
    end

    local issues = {}
    local threat_level = ThreatLevel.SAFE

    local from = parse_email(email.from or "")
    local domain = extract_domain(from)
    local normalized_domain = normalize_domain(domain)

    if not domain then
        return {
            passed = true,
            skipped = true,
            reason = "No domain to analyze"
        }
    end

    -- Check for lookalike domains
    if domain_cfg.check_lookalike then
        local trusted = domain_cfg.trusted_domains or {}
        for _, trusted_domain in ipairs(trusted) do
            local similarity = string_similarity(normalized_domain, trusted_domain)
            if similarity > 0.7 and similarity < 1 then
                table.insert(issues, {
                    type = CheckType.DOMAIN_MISMATCH,
                    expected_domain = trusted_domain,
                    actual_domain = domain,
                    similarity = similarity,
                    description = string.format(
                        "Sender domain is %.0f%% similar to trusted domain %s (possible spoofing)",
                        similarity * 100, trusted_domain
                    )
                })
                if threat_level < ThreatLevel.HIGH then
                    threat_level = ThreatLevel.HIGH
                end
            end
        end
    end

    -- Check for suspicious TLDs
    local phishing_cfg = config.phishing or {}
    local tlds = phishing_cfg.suspicious_tlds or {}
    for _, tld in ipairs(tlds) do
        if contains(normalized_domain, tld) then
            table.insert(issues, {
                type = CheckType.SUSPICIOUS_TLD,
                domain = domain,
                tld = tld,
                description = "Sender domain uses high-risk TLD: " .. tld
            })
            if threat_level < ThreatLevel.MEDIUM then
                threat_level = ThreatLevel.MEDIUM
            end
        end
    end

    -- Check against known phishing domains
    if state.phishing_domains[normalized_domain] then
        table.insert(issues, {
            type = CheckType.PHISHING,
            domain = domain,
            description = "Sender domain is known phishing domain"
        })
        threat_level = ThreatLevel.CRITICAL
    end

    local passed = #issues == 0
    local action = passed and RecommendedAction.ALLOW or (domain_cfg.lookalike_action or "warn")

    return {
        passed = passed,
        domain = domain,
        issues = issues,
        action = action,
        threat_level = threat_level
    }
end
-- ============================================================================
-- Main Security Check / 主安全检查
-- ============================================================================
--[[
    Aggregate multiple check results into final report
    将多个检查结果汇总为最终报告
]]
local function aggregate_check_results(check_results)
    local all_issues = {}
    local max_threat_level = ThreatLevel.SAFE
    local overall_passed = true

    local threat_order = {
        [ThreatLevel.SAFE] = 0,
        [ThreatLevel.LOW] = 1,
        [ThreatLevel.MEDIUM] = 2,
        [ThreatLevel.HIGH] = 3,
        [ThreatLevel.CRITICAL] = 4
    }

    for _, check in ipairs(check_results) do
        if not check.result.passed then
            overall_passed = false
            if check.result.issues then
                for _, issue in ipairs(check.result.issues) do
                    issue.check_type = check.name
                    table.insert(all_issues, issue)
                end
            end
        end

        if threat_order[check.result.threat_level] > threat_order[max_threat_level] then
            max_threat_level = check.result.threat_level
        end
    end

    return {
        all_issues = all_issues,
        max_threat_level = max_threat_level,
        overall_passed = overall_passed
    }
end
--[[
    Determine recommended action based on threat level
    根据威胁级别确定建议动作
]]
local function determine_action(threat_level)
    if threat_level == ThreatLevel.CRITICAL then
        return RecommendedAction.REJECT
    elseif threat_level == ThreatLevel.HIGH then
        return RecommendedAction.QUARANTINE
    elseif threat_level == ThreatLevel.MEDIUM then
        return RecommendedAction.WARN
    elseif threat_level == ThreatLevel.LOW then
        return RecommendedAction.WARN
    end
    return RecommendedAction.ALLOW
end
--[[
    Perform all security checks on email
    对邮件执行所有安全检查
    @param email table Email data with headers, attachments, etc.
    @return table Comprehensive security report / 综合安全报告
]]
function _M.check_email(email)
    if not state.initialized then
        _M.init()
    end

    state.stats.total_checked = state.stats.total_checked + 1

    -- Execute all security checks
    local spf_result = (spf_mod and spf_mod.check_spf) and spf_mod.check_spf(email) or {passed = true}
    local reply_to_result = _M.check_reply_to(email)
    local phishing_check = phishing_mod and phishing_mod.check_phishing
    local phishing_result = phishing_check and phishing_check(email) or {passed = true}
    local attachment_check = attachment_mod and attachment_mod.check_attachments
    local attachment_result = attachment_check and attachment_check(email) or {passed = true}
    local header_result = _M.check_header_integrity(email)
    local domain_result = _M.check_domain_analysis(email)

    -- Organize check results
    local check_results = {
        {name = "SPF", result = spf_result},
        {name = "Reply-To", result = reply_to_result},
        {name = "Phishing", result = phishing_result},
        {name = "Attachment", result = attachment_result},
        {name = "Header", result = header_result},
        {name = "Domain", result = domain_result}
    }

    -- Aggregate results
    local aggregated = aggregate_check_results(check_results)
    local recommended_action = determine_action(aggregated.max_threat_level)

    -- Generate security warnings
    local warnings = {}
    for _, issue in ipairs(aggregated.all_issues) do
        table.insert(warnings, issue.description)
    end

    -- Build final report
    local report = {
        overall_passed = aggregated.overall_passed,
        threat_level = aggregated.max_threat_level,
        recommended_action = recommended_action,
        checks = {
            spf = spf_result,
            reply_to = reply_to_result,
            phishing = phishing_result,
            attachment = attachment_result,
            header = header_result,
            domain = domain_result
        },
        issues = aggregated.all_issues,
        warnings = warnings,
        email_summary = {
            from = parse_email(email.from or ""),
            subject = email.subject or "",
            has_attachments = #(email.attachments or {}) > 0,
            attachment_count = #(email.attachments or {})
        },
        checked_at = get_timestamp()
    }

    -- Log the check result
    if config.log_security_checks then
        local log_level = aggregated.overall_passed and "info" or "warn"
        logger[log_level](string.format(
            "Security check completed: from=%s, threat=%s, action=%s, issues=%d",
            report.email_summary.from or "unknown",
            aggregated.max_threat_level,
            recommended_action,
            #aggregated.all_issues
        ))
    end

    return report
end
-- ============================================================================
-- Security Warning Generation / 安全警告生成
-- ============================================================================
--[[
    Generate user-friendly security warning message
    生成用户友好的安全警告消息
    @param report table Security check report / 安全检查报告
    @param lang string Language code (en/zh) / 语言代码
    @return string Warning message / 警告消息
]]
function _M.generate_warning(report, lang)
    lang = lang or "en"

    local messages = {
        en = {
            header = "Security Warning",
            threat_level = "Threat Level",
            issues_found = "Security Issues Found",
            recommendation = "Recommendation",
            safe_delivery = "This email will be delivered normally.",
            deliver_with_caution = "This email will be delivered with caution.",
            quarantine = "This email has been quarantined for review.",
            rejected = "This email has been rejected.",
            no_issues = "No security issues were detected in this email."
        },
        zh = {
            header = "安全警告",
            threat_level = "威胁级别",
            issues_found = "发现问题",
            recommendation = "建议操作",
            safe_delivery = "此邮件将正常投递。",
            deliver_with_caution = "此邮件将谨慎投递。",
            quarantine = "此邮件已被隔离待审核。",
            rejected = "此邮件已被拒绝。",
            no_issues = "此邮件未检测到安全问题。"
        }
    }

    local msg = messages[lang] or messages.en
    local output = {}

    table.insert(output, "=" .. msg.header .. "=")
    table.insert(output, msg.threat_level .. ": " .. report.threat_level)

    if #report.issues > 0 then
        table.insert(output, msg.issues_found .. ":")
        for i, issue in ipairs(report.issues) do
            table.insert(output, string.format("  %d. %s", i, issue.description))
        end
    else
        table.insert(output, msg.no_issues)
    end

    table.insert(output, msg.recommendation .. ": ")
    if report.recommended_action == RecommendedAction.ALLOW then
        table.insert(output, msg.safe_delivery)
    elseif report.recommended_action == RecommendedAction.WARN then
        table.insert(output, msg.deliver_with_caution)
    elseif report.recommended_action == RecommendedAction.QUARANTINE then
        table.insert(output, msg.quarantine)
    elseif report.recommended_action == RecommendedAction.REJECT then
        table.insert(output, msg.rejected)
    end

    return table.concat(output, "\n")
end
-- ============================================================================
-- Phishing Domain Management / 钓鱼域名管理
-- ============================================================================
--[[
    Load known phishing domains
    加载已知钓鱼域名
]]
function _M.load_phishing_domains()
    state.phishing_domains = {
        ["secure-paypal.com"] = true,
        ["google-login.net"] = true,
        ["microsoft-verify.com"] = true,
        ["amazon-account.net"] = true,
        ["apple-id-verify.com"] = true,
        ["facebook-login-verify.com"] = true
    }
    return true
end
--[[
    Add domain to phishing list
    添加域名到钓鱼列表
    @param domain string Domain name / 域名
    @param reason string Optional reason / 可选原因
]]
function _M.add_phishing_domain(domain, reason)
    if not domain then return false end
    local normalized = normalize_domain(domain)
    state.phishing_domains[normalized] = {
        domain = normalized,
        reason = reason or "manual",
        added_at = get_timestamp()
    }
    logger.info("Added phishing domain: " .. normalized)
    return true
end
--[[
    Remove domain from phishing list
    从钓鱼列表移除域名
    @param domain string Domain name / 域名
]]
function _M.remove_phishing_domain(domain)
    if not domain then return false end
    local normalized = normalize_domain(domain)
    if state.phishing_domains[normalized] then
        state.phishing_domains[normalized] = nil
        logger.info("Removed phishing domain: " .. normalized)
        return true
    end
    return false
end
-- ============================================================================
-- Statistics Functions / 统计函数
-- ============================================================================
function _M.get_stats()
    return deep_copy(state.stats)
end
function _M.reset_stats()
    state.stats = {
        total_checked = 0,
        spf_failures = 0,
        reply_to_mismatches = 0,
        phishing_detected = 0,
        dangerous_attachments = 0,
        header_failures = 0,
        domain_mismatches = 0
    }
    logger.info("Mail security statistics reset")
    return true
end
-- ============================================================================
-- Configuration Functions / 配置函数
-- ============================================================================
function _M.get_config()
    return deep_copy(config)
end
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
