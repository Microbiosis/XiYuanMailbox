--[[
    Mail Security Constants - Threat Levels, Check Types, and Actions
    邮件安全常量 - 威胁级别、检查类型和建议动作

    Refactored by: Microbiosis (明微)
]]
-- ============================================================================
-- Security Threat Levels / 安全威胁级别
-- ============================================================================
local ThreatLevel = {
    SAFE = "safe",           -- No threats detected / 未检测到威胁
    LOW = "low",             -- Minor concerns / 轻微问题
    MEDIUM = "medium",       -- Suspicious activity / 可疑活动
    HIGH = "high",           -- Likely phishing/scam / 可能是钓鱼/诈骗
    CRITICAL = "critical"    -- Confirmed malicious / 确认恶意
}
-- ============================================================================
-- Security Check Types / 安全检查类型
-- ============================================================================
local CheckType = {
    SPF = "spf",                     -- SPF record check / SPF记录检查
    REPLY_TO = "reply_to",           -- Reply-To consistency / Reply-To一致性
    PHISHING = "phishing",           -- Phishing link detection / 钓鱼链接检测
    ATTACHMENT = "attachment",      -- Suspicious attachment / 可疑附件
    HEADER_INTEGRITY = "header",    -- Header integrity / 邮件头完整性
    DOMAIN_MISMATCH = "domain",     -- Domain mismatch / 域名不匹配
    SUSPICIOUS_TLD = "suspicious_tld" -- Suspicious TLD / 可疑顶级域名
}
-- ============================================================================
-- Action Recommendations / 操作建议
-- ============================================================================
local RecommendedAction = {
    ALLOW = "allow",             -- Allow delivery / 允许投递
    WARN = "warn",               -- Deliver with warning / 带警告投递
    QUARANTINE = "quarantine",   -- Quarantine email / 隔离邮件
    REJECT = "reject"            -- Reject email / 拒绝邮件
}
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    ThreatLevel = ThreatLevel,
    CheckType = CheckType,
    RecommendedAction = RecommendedAction
}
return _M
