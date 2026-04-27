--[[
    Mail Security Module - Unified Entry Point (Thin Proxy)
    邮件安全模块 - 统一入口点（薄代理层）

    This module serves as a thin proxy that delegates to specialized sub-modules.
    本模块作为薄代理层，将调用委托给专门的子模块。

    Architecture:
    - mail_security_constants.lua : 常量定义 (ThreatLevel, CheckType, RecommendedAction)
    - mail_security_config.lua    : 配置管理 (init, get_config, get_stats, reset_stats)
    - mail_security_utils.lua      : 工具函数
    - mail_security_spf.lua        : SPF检查
    - mail_security_phishing.lua    : 钓鱼检测
    - mail_security_attachment.lua  : 附件安全检查
    - mail_security_main.lua      : 主入口+集成

    Author: Microbiosis (明微)
    Refactored: 2024
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
-- Load all sub-modules with pcall for graceful degradation
-- 使用pcall加载所有子模块，实现优雅降级

local constants_ok, constants = pcall(require, "xiyuan.core.mail_security.mail_security_constants")
local config_ok, config_mod = pcall(require, "xiyuan.core.mail_security.mail_security_config")
local spf_ok, spf = pcall(require, "xiyuan.core.mail_security.mail_security_spf")
local phishing_ok, phishing = pcall(require, "xiyuan.core.mail_security.mail_security_phishing")
local attachment_ok, attachment = pcall(require, "xiyuan.core.mail_security.mail_security_attachment")
local main_ok, main = pcall(require, "xiyuan.core.mail_security.mail_security_main")

-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.1.0",
    _AUTHOR = "Microbiosis",
    -- Export enums from constants module
    -- 从常量模块导出枚举
    ThreatLevel = constants_ok and constants.ThreatLevel or {
        SAFE = "safe",
        LOW = "low",
        MEDIUM = "medium",
        HIGH = "high",
        CRITICAL = "critical"
    },
    CheckType = constants_ok and constants.CheckType or {
        SPF = "spf",
        REPLY_TO = "reply_to",
        PHISHING = "phishing",
        ATTACHMENT = "attachment",
        HEADER_INTEGRITY = "header",
        DOMAIN_MISMATCH = "domain",
        SUSPICIOUS_TLD = "suspicious_tld"
    },
    RecommendedAction = constants_ok and constants.RecommendedAction or {
        ALLOW = "allow",
        WARN = "warn",
        QUARANTINE = "quarantine",
        REJECT = "reject"
    }
}

-- ============================================================================
-- Thin Proxy Functions / 薄代理函数
-- All functions delegate to the main module or appropriate sub-modules
-- 所有函数委托给主模块或相应的子模块
-- ============================================================================

--[[
    Initialize module with configuration
    使用配置初始化模块
    @param user_config table User configuration / 用户配置
    @return boolean Success / 是否成功
]]
function _M.init(user_config)
    if main_ok and main.init then
        return main.init(user_config)
    end
    -- Fallback: initialize config directly
    if config_ok and config_mod.init then
        config_mod.init(user_config)
    end
    return true
end

--[[
    Get current configuration
    获取当前配置
    @return table Configuration / 配置
]]
function _M.get_config()
    if main_ok and main.get_config then
        return main.get_config()
    end
    if config_ok then
        return config_mod.get_config and config_mod.get_config() or {}
    end
    return {}
end

--[[
    Check SPF record for email
    检查邮件的SPF记录
    @param email table Email data / 邮件数据
    @return table Check result / 检查结果
]]
function _M.check_spf(email)
    if spf_ok and spf.check_spf then
        return spf.check_spf(email)
    end
    return {passed = true, skipped = true, reason = "SPF module not available"}
end

--[[
    Check Reply-To domain consistency
    检查Reply-To域名一致性
    @param email table Email data / 邮件数据
    @return table Check result / 检查结果
]]
function _M.check_reply_to(email)
    if main_ok and main.check_reply_to then
        return main.check_reply_to(email)
    end
    return {passed = true, skipped = true, reason = "Reply-To check module not available"}
end

--[[
    Check for phishing links and suspicious content
    检查钓鱼链接和可疑内容
    @param email table Email data / 邮件数据
    @return table Check result / 检查结果
]]
function _M.check_phishing(email)
    if phishing_ok and phishing.check_phishing then
        return phishing.check_phishing(email)
    end
    return {passed = true, skipped = true, reason = "Phishing check module not available"}
end

--[[
    Check email attachments for security risks
    检查邮件附件的安全风险
    @param email table Email data / 邮件数据
    @return table Check result / 检查结果
]]
function _M.check_attachments(email)
    if attachment_ok and attachment.check_attachments then
        return attachment.check_attachments(email)
    end
    return {passed = true, skipped = true, reason = "Attachment check module not available"}
end

--[[
    Check email header integrity
    检查邮件头完整性
    @param email table Email data / 邮件数据
    @return table Check result / 检查结果
]]
function _M.check_header_integrity(email)
    if main_ok and main.check_header_integrity then
        return main.check_header_integrity(email)
    end
    return {passed = true, skipped = true, reason = "Header integrity check not available"}
end

--[[
    Analyze sender domain for security
    分析发件人域名安全性
    @param email table Email data / 邮件数据
    @return table Analysis result / 分析结果
]]
function _M.check_domain_analysis(email)
    if main_ok and main.check_domain_analysis then
        return main.check_domain_analysis(email)
    end
    return {passed = true, skipped = true, reason = "Domain analysis not available"}
end

--[[
    Perform comprehensive security check on email
    对邮件执行综合安全检查
    @param email table Email data with headers, attachments, etc. / 邮件数据
    @return table Comprehensive security report / 综合安全报告
]]
function _M.check_email(email)
    if main_ok and main.check_email then
        return main.check_email(email)
    end
    -- Fallback: run individual checks
    return {
        overall_passed = true,
        threat_level = _M.ThreatLevel.SAFE,
        recommended_action = _M.RecommendedAction.ALLOW,
        checks = {
            spf = _M.check_spf(email),
            reply_to = _M.check_reply_to(email),
            phishing = _M.check_phishing(email),
            attachment = _M.check_attachments(email),
            header = _M.check_header_integrity(email),
            domain = _M.check_domain_analysis(email)
        },
        issues = {},
        warnings = {}
    }
end

--[[
    Generate user-friendly security warning message
    生成用户友好的安全警告消息
    @param report table Security check report / 安全检查报告
    @param lang string Language code (en/zh) / 语言代码
    @return string Warning message / 警告消息
]]
function _M.generate_warning(report, lang)
    if main_ok and main.generate_warning then
        return main.generate_warning(report, lang)
    end
    -- Fallback warning
    return "Security check completed. Threat level: " .. (report.threat_level or "unknown")
end

--[[
    Load known phishing domains
    加载已知钓鱼域名
    @return boolean Success / 是否成功
]]
function _M.load_phishing_domains()
    if main_ok and main.load_phishing_domains then
        return main.load_phishing_domains()
    end
    return false
end

--[[
    Add domain to phishing list
    添加域名到钓鱼列表
    @param domain string Domain name / 域名
    @param reason string Optional reason / 可选原因
    @return boolean Success / 是否成功
]]
function _M.add_phishing_domain(domain, reason)
    if main_ok and main.add_phishing_domain then
        return main.add_phishing_domain(domain, reason)
    end
    return false
end

--[[
    Remove domain from phishing list
    从钓鱼列表移除域名
    @param domain string Domain name / 域名
    @return boolean Success / 是否成功
]]
function _M.remove_phishing_domain(domain)
    if main_ok and main.remove_phishing_domain then
        return main.remove_phishing_domain(domain)
    end
    return false
end

--[[
    Get security check statistics
    获取安全检查统计
    @return table Statistics / 统计数据
]]
function _M.get_stats()
    if main_ok and main.get_stats then
        return main.get_stats()
    end
    if config_ok and config_mod.get_stats then
        return config_mod.get_stats()
    end
    return {
        total_checked = 0,
        spf_failures = 0,
        reply_to_mismatches = 0,
        phishing_detected = 0,
        dangerous_attachments = 0,
        header_failures = 0,
        domain_mismatches = 0
    }
end

--[[
    Reset statistics
    重置统计数据
    @return boolean Success / 是否成功
]]
function _M.reset_stats()
    if main_ok and main.reset_stats then
        return main.reset_stats()
    end
    if config_ok and config_mod.reset_stats then
        return config_mod.reset_stats()
    end
    return true
end

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
