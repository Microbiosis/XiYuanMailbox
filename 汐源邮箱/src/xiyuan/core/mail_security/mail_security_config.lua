--[[
    Mail Security Configuration - Default Settings and State Management
    邮件安全配置 - 默认设置和状态管理

    Refactored by: Microbiosis (明微)
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
pcall(require, "xiyuan.core.error_codes")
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
-- Default Configuration / 默认配置
-- ============================================================================
local default_config = {
    -- SPF check settings / SPF检查设置
    spf = {
        enabled = true,
        -- Fail action: warn, quarantine, reject / 失败动作
        fail_action = "warn",
        -- Softfail action: warn, quarantine / Softfail动作
        softfail_action = "warn",
        -- Neutral action: allow / Neutral动作
        neutral_action = "allow"
    },
    -- Reply-To check settings / Reply-To检查设置
    reply_to = {
        enabled = true,
        -- Check if Reply-To domain differs from From domain / 检查Reply-To域名是否与From不同
        check_domain_mismatch = true,
        -- Check if Reply-To is from suspicious domains / 检查Reply-To是否来自可疑域名
        check_suspicious_domain = true,
        -- Mismatch action / 不一致动作
        mismatch_action = "warn"
    },
    -- Phishing detection settings / 钓鱼检测设置
    phishing = {
        enabled = true,
        -- Common phishing patterns / 常见钓鱼模式
        patterns = {
            "login%-verify|account%-update|password%-reset|security%-alert",
            "urgent%-action|unauthorized%-access|suspicious%-activity",
            "confirm%-identity|verify%-account|update%-payment"
        },
        -- Suspicious TLDs for links / 可疑链接顶级域名
        suspicious_tlds = {
            ".xyz", ".top", ".work", ".click", ".loan", ".gq", ".ml", ".cf", ".tk"
        },
        -- Suspicious keywords in URLs / URL中的可疑关键词
        suspicious_keywords = {
            "login", "signin", "verify", "account", "secure", "update",
            "password", "banking", "payment", "confirm"
        },
        -- Urgent language patterns / 紧急用语模式
        urgent_patterns = {
            "urgent", "immediate", "action required", "suspended",
            "verify now", "confirm identity", "unauthorized"
        },
        -- Action on phishing detected / 检测到钓鱼时的动作
        action = "quarantine"
    },
    -- Attachment security settings / 附件安全设置
    attachment = {
        enabled = true,
        -- Dangerous file extensions / 危险文件扩展名
        dangerous_extensions = {
            ".exe", ".bat", ".cmd", ".scr", ".vbs", ".js", ".jar", ".app",
            ".dll", ".pif", ".msi", ".com", ".hta", ".cpl", ".msc"
        },
        -- Suspicious file extensions / 可疑文件扩展名
        suspicious_extensions = {
            ".zip", ".rar", ".7z", ".tar", ".gz",
            ".doc", ".docm", ".xls", ".xlsm", ".ppt", ".pptm",
            ".pdf", ".js"  -- PDF with JavaScript / 带JavaScript的PDF
        },
        -- Maximum attachment size (bytes) / 最大附件大小
        max_size = 25 * 1024 * 1024,  -- 25MB
        -- Action on dangerous attachment / 危险附件动作
        dangerous_action = "reject",
        -- Action on suspicious attachment / 可疑附件动作
        suspicious_action = "warn"
    },
    -- Header integrity check / 邮件头完整性检查
    header_check = {
        enabled = true,
        -- Check for missing standard headers / 检查是否缺少标准头
        check_missing_headers = true,
        -- Required headers / 必需的头部
        required_headers = {"from", "to", "date", "subject"},
        -- Check for header spoofing signs / 检查邮件头伪造迹象
        check_spoofing = true,
        -- Action on integrity failure / 完整性失败动作
        fail_action = "warn"
    },
    -- Domain check settings / 域名检查设置
    domain = {
        enabled = true,
        -- Check for lookalike domains / 检查相似域名
        check_lookalike = true,
        -- Known legitimate domains for lookalike check / 用于相似域名检查的已知合法域名
        trusted_domains = {
            "google.com", "microsoft.com", "apple.com", "amazon.com",
            "paypal.com", "facebook.com", "twitter.com", "linkedin.com",
            "bankofamerica.com", "chase.com", "wellsfargo.com"
        },
        -- Check for newly registered domains / 检查新注册域名
        check_new_domain = true,
        -- Age threshold in days for new domain / 新域名天数阈值
        new_domain_threshold = 90,
        -- Mismatch action / 不一致动作
        lookalike_action = "warn"
    },
    -- Logging / 日志
    log_security_checks = true,
    log_path = "./logs/mail_security.log"
}
-- Current configuration / 当前配置
local config = {}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
local state = {
    -- Known phishing domains / 已知钓鱼域名
    phishing_domains = {},
    -- Known safe domains / 已知安全域名
    safe_domains = {},
    -- Statistics / 统计
    stats = {
        total_checked = 0,
        spf_failures = 0,
        reply_to_mismatches = 0,
        phishing_detected = 0,
        dangerous_attachments = 0,
        header_failures = 0,
        domain_mismatches = 0
    },
    -- Initialized flag / 初始化标志
    initialized = false
}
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
-- Configuration Functions / 配置函数
-- ============================================================================
--[[
    Initialize module with configuration
    使用配置初始化模块
    @param user_config table User configuration / 用户配置
    @return boolean Success / 是否成功
]]
local function init(user_config)
    -- Merge user config with defaults
    -- 合并用户配置与默认配置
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

    state.initialized = true
    logger.info("Mail security module initialized")
    return true
end
--[[
    Get current configuration
    获取当前配置
    @return table Current configuration / 当前配置
]]
local function get_config()
    return deep_copy(config)
end
--[[
    Get current state
    获取当前状态
    @return table Current state / 当前状态
]]
local function get_state()
    return state
end
--[[
    Get stats
    获取统计数据
    @return table Statistics / 统计数据
]]
local function get_stats()
    return deep_copy(state.stats)
end
--[[
    Reset stats
    重置统计数据
    @return boolean Success / 是否成功
]]
local function reset_stats()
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
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    init = init,
    get_config = get_config,
    get_state = get_state,
    get_stats = get_stats,
    reset_stats = reset_stats,
    -- Export for submodules / 导出给子模块使用
    config = config,
    state = state,
    default_config = default_config
}

return _M