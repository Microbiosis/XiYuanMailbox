--[[
    Mail Security Attachment Check - File Extension and Size Analysis
    邮件安全附件检查 - 文件扩展名和大小分析

    Refactored by: Microbiosis (明微)
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local constants_ok = pcall(require, "xiyuan.core.mail_security.mail_security_constants")
local ThreatLevel, RecommendedAction
if constants_ok then
    ThreatLevel = constants_ok.ThreatLevel
    RecommendedAction = constants_ok.RecommendedAction
else
    ThreatLevel = {SAFE = "safe", LOW = "low", MEDIUM = "medium", HIGH = "high", CRITICAL = "critical"}
    RecommendedAction = {ALLOW = "allow", WARN = "warn", QUARANTINE = "quarantine", REJECT = "reject"}
end
-- Config and state setup / 配置和状态设置
local config = {attachment = {
    enabled = true,
    max_size = 25 * 1024 * 1024,
    dangerous_extensions = {},
    suspicious_extensions = {}
}}
local state = {stats = {dangerous_attachments = 0}}
pcall(require, "xiyuan.core.mail_security.mail_security_config")  -- Optional dependency
pcall(require, "xiyuan.core.logger")  -- Optional dependency
-- ============================================================================
-- Attachment Security Sub-Functions / 附件安全子函数
-- ============================================================================
--[[
    Check single attachment size
    检查单个附件大小
]]
local function check_attachment_size(filename, size)
    local att_cfg = config.attachment or {}
    if size > (att_cfg.max_size or 25*1024*1024) then
        return {
            type = "size_exceeded",
            filename = filename,
            size = size,
            max_size = att_cfg.max_size or 25*1024*1024,
            description = "Attachment exceeds maximum allowed size"
        }
    end
    return nil
end
--[[
    Check for dangerous file extensions
    检查危险文件扩展名
]]
local function check_dangerous_extensions(filename)
    local att_cfg = config.attachment or {}
    local dangerous_exts = att_cfg.dangerous_extensions or {
        ".exe", ".bat", ".cmd", ".scr", ".vbs", ".js", ".jar", ".app",
        ".dll", ".pif", ".msi", ".com", ".hta", ".cpl", ".msc"
    }

    local ext_lower = string.lower(filename:match("%.%w+$") or "")
    for _, dangerous_ext in ipairs(dangerous_exts) do
        if ext_lower == dangerous_ext then
            return {
                type = "dangerous_attachment",
                filename = filename,
                extension = ext_lower,
                description = "Dangerous file extension detected"
            }
        end
    end
    return nil
end
--[[
    Check for suspicious file extensions
    检查可疑文件扩展名
]]
local function check_suspicious_extensions(filename)
    local att_cfg = config.attachment or {}
    local suspicious_exts = att_cfg.suspicious_extensions or {
        ".zip", ".rar", ".7z", ".tar", ".gz",
        ".doc", ".docm", ".xls", ".xlsm", ".ppt", ".pptm",
        ".pdf", ".js"
    }

    local ext_lower = string.lower(filename:match("%.%w+$") or "")
    for _, suspicious_ext in ipairs(suspicious_exts) do
        if ext_lower == suspicious_ext then
            return {
                type = "suspicious_attachment",
                filename = filename,
                extension = ext_lower,
                description = "Suspicious file extension that may contain malware"
            }
        end
    end
    return nil
end
--[[
    Check for double file extensions (common malware disguise)
    检查双文件扩展名（常见恶意软件伪装）
]]
local function check_double_extensions(filename)
    if filename:match("%..*%.") then
        local ext = filename:match("%.(%w+)$")
        if ext then
            ext = "." .. string.lower(ext)
            local att_cfg = config.attachment or {}
            local dangerous_exts = att_cfg.dangerous_extensions or {
                ".exe", ".bat", ".cmd", ".scr", ".vbs", ".js", ".jar", ".app",
                ".dll", ".pif", ".msi", ".com", ".hta", ".cpl", ".msc"
            }
            for _, dangerous_ext in ipairs(dangerous_exts) do
                if ext == dangerous_ext then
                    return {
                        type = "double_extension",
                        filename = filename,
                        description = "Double file extension detected (possible disguised malware)"
                    }
                end
            end
        end
    end
    return nil
end
--[[
    Check single attachment for all security threats
    检查单个附件的所有安全威胁
]]
local function check_single_attachment(attachment)
    local issues = {}
    local filename = attachment.filename or ""
    local size = attachment.size or 0

    -- Check file size
    local size_issue = check_attachment_size(filename, size)
    if size_issue then
        table.insert(issues, size_issue)
    end

    -- Check dangerous extensions
    local dangerous_issue = check_dangerous_extensions(filename)
    if dangerous_issue then
        table.insert(issues, dangerous_issue)
    end

    -- Check suspicious extensions
    local suspicious_issue = check_suspicious_extensions(filename)
    if suspicious_issue then
        table.insert(issues, suspicious_issue)
    end

    -- Check double extensions
    local double_issue = check_double_extensions(filename)
    if double_issue then
        table.insert(issues, double_issue)
    end

    return issues
end
-- ============================================================================
-- Public API / 公开API
-- ============================================================================
--[[
    Check attachments for security threats
    检查附件安全威胁
    @param email table Email data / 邮件数据
    @return table Check result / 检查结果
]]
local function check_attachments(email)
    local att_cfg = config.attachment
    if not att_cfg or not att_cfg.enabled then
        return {
            passed = true,
            attachments_checked = 0,
            issues = {},
            action = RecommendedAction.ALLOW,
            threat_level = ThreatLevel.SAFE,
            attachment_details = {}
        }
    end

    local issues = {}
    local threat_level = ThreatLevel.SAFE
    local attachments_checked = 0
    local attachment_details = {}

    local attachments = email.attachments or {}

    -- Check each attachment
    for _, attachment in ipairs(attachments) do
        attachments_checked = attachments_checked + 1
        local attachment_issues = check_single_attachment(attachment)

        if #attachment_issues > 0 then
            local detail = {
                filename = attachment.filename or "",
                size = attachment.size or 0,
                issues = attachment_issues
            }
            table.insert(attachment_details, detail)

            -- Merge issues to main list
            for _, issue in ipairs(attachment_issues) do
                table.insert(issues, issue)

                if issue.type == "dangerous_attachment" or issue.type == "double_extension" then
                    threat_level = ThreatLevel.HIGH
                    state.stats.dangerous_attachments = state.stats.dangerous_attachments + 1
                elseif issue.type == "suspicious_attachment" or issue.type == "size_exceeded" then
                    if threat_level < ThreatLevel.MEDIUM then
                        threat_level = ThreatLevel.MEDIUM
                    end
                end
            end
        end
    end

    local passed = #issues == 0

    -- Determine action based on highest threat level
    local action = RecommendedAction.ALLOW
    if not passed then
        for _, issue in ipairs(issues) do
            if issue.type == "dangerous_attachment" or issue.type == "double_extension" then
                action = att_cfg.dangerous_action or RecommendedAction.REJECT
                break
            elseif issue.type == "suspicious_attachment" then
                action = att_cfg.suspicious_action or RecommendedAction.WARN
            end
        end
    end

    return {
        passed = passed,
        attachments_checked = attachments_checked,
        issues = issues,
        action = action,
        threat_level = threat_level,
        attachment_details = attachment_details
    }
end
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    check_attachments = check_attachments
}

return _M