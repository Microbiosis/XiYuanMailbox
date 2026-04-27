--[[
    Mail Security SPF Check - Sender Policy Framework Verification
    邮件安全SPF检查 - 发件人策略框架验证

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
    CheckType = {SPF = "spf"}
    RecommendedAction = {ALLOW = "allow", WARN = "warn", QUARANTINE = "quarantine", REJECT = "reject"}
end
local config_mod = pcall(require, "xiyuan.core.mail_security.mail_security_config")
local config, state
if config_mod then
    config = config_mod.config
    state = config_mod.state
else
    config = {}
    state = {stats = {spf_failures = 0}}
end
local utils = pcall(require, "xiyuan.core.mail_security.mail_security_utils")
local normalize_domain, parse_email, extract_domain
if utils then
    normalize_domain = utils.normalize_domain
    parse_email = utils.parse_email
    extract_domain = utils.extract_domain
else
    parse_email = function(s) return s and (s:match("<(.+)>") or s):match("^%s*(.-)%s*$") end
    extract_domain = function(s) return s and s:match("@(.+)") end
    normalize_domain = function(d) return d and string.lower(d):gsub("^www%.", "") end
end
local ok4, _ = pcall(require, "xiyuan.core.logger")
if not ok4 then
    logger = {debug = function() end, info = function() end, warn = function() end, error = function() end}
end
local function contains(str, pattern)
    if not str or not pattern then return false end
    return string.find(string.lower(str), string.lower(pattern), 1, true) ~= nil
end
-- ============================================================================
-- SPF Check Functions / SPF检查函数
-- ============================================================================
--[[
    Simulate SPF check (in real implementation, query DNS)
    模拟SPF检查（实际实现中需要查询DNS）
    @param sender_ip string Sender IP address / 发送方IP地址
    @param sender_domain string Sender domain / 发送方域名
    @return table SPF result / SPF结果
]]
local function check_spf_record(sender_ip, sender_domain)
    -- In a real implementation, this would query DNS for SPF record
    -- 在实际实现中，这需要查询DNS获取SPF记录

    -- Simulated SPF result for testing
    -- 用于测试的模拟SPF结果
    local result = {
        check_type = CheckType.SPF,
        sender_ip = sender_ip,
        sender_domain = sender_domain,
        result = "pass",
        result_detail = "",
        explanation = "SPF check passed"
    }

    -- Simulate different scenarios based on sender domain
    -- 根据发送方域名模拟不同场景
    if sender_domain then
        local domain = normalize_domain(sender_domain)

        -- Known legitimate domains usually pass
        -- 已知合法域名通常通过
        if contains(domain, "google.com") or contains(domain, "microsoft.com") then
            result.result = "pass"
            result.explanation = "SPF record permits this server"

        -- Suspicious domains might softfail
        -- 可疑域名可能Softfail
        elseif contains(domain, "suspicious") or contains(domain, "spam") then
            result.result = "softfail"
            result.explanation = "SPF record explicitly states sender not authorized"

        -- New or unknown domains might neutral
        -- 新域名或未知域名可能Neutral
        elseif contains(domain, "newdomain") or contains(domain, "temp") then
            result.result = "neutral"
            result.explanation = "SPF record has no opinion about this sender"

        -- Very suspicious patterns might fail
        -- 非常可疑的模式可能Fail
        elseif contains(domain, "fake") or contains(domain, "spoof") then
            result.result = "fail"
            result.explanation = "SPF record does not permit this sender"
        end
    end

    return result
end
-- ============================================================================
-- Public API / 公开API
-- ============================================================================
--[[
    Perform SPF check on email
    对邮件执行SPF检查
    @param email table Email data / 邮件数据
    @return table Check result / 检查结果
]]
local function check_spf(email)
    if not config.spf or not config.spf.enabled then
        return {
            passed = true,
            result = "disabled",
            sender_ip = nil,
            sender_domain = nil,
            issues = {}
        }
    end

    local sender_ip = email.sender_ip or email.received_ip or "192.168.1.1"
    local sender_domain = extract_domain(parse_email(email.from or email.sender or ""))

    local result = check_spf_record(sender_ip, sender_domain)

    -- Determine pass/fail status
    -- 确定通过/失败状态
    local passed = result.result == "pass" or result.result == "neutral"

    if not passed then
        state.stats.spf_failures = state.stats.spf_failures + 1
    end

    -- Determine action based on result
    -- 根据结果确定动作
    local action = RecommendedAction.ALLOW
    local threat_level = ThreatLevel.SAFE

    if result.result == "fail" then
        action = config.spf.fail_action
        threat_level = ThreatLevel.MEDIUM
    elseif result.result == "softfail" then
        action = config.spf.softfail_action
        threat_level = ThreatLevel.LOW
    end

    return {
        passed = passed,
        result = result,
        action = action,
        threat_level = threat_level
    }
end
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    check_spf = check_spf
}

return _M