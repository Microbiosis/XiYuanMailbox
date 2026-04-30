---
--- 汐源邮箱安全服务 - 安全检查
---

local xiyuan_security_service = {}
local _M = xiyuan_security_service

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Security Service"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_log = require("xiyuan.xiyuan_log")

-- ============================================
-- 安全检查
-- ============================================

function _M.check_message(message)
    local issues = {}

    -- 检查追踪器
    if _M.contains_trackers(message.body_html or "") then
        table.insert(issues, {
            type = "tracker",
            severity = "medium",
            message = "邮件包含追踪器",
        })
    end

    -- 检查外部图片
    if _M.contains_external_images(message.body_html or "") then
        table.insert(issues, {
            type = "external_content",
            severity = "low",
            message = "邮件包含外部图片",
        })
    end

    -- 检查钓鱼
    if _M.is_phishing(message) then
        table.insert(issues, {
            type = "phishing",
            severity = "high",
            message = "邮件可能是钓鱼攻击",
        })
    end

    -- 检查附件安全性
    for _, att in ipairs(message.attachments or {}) do
        local att_issues = _M.check_attachment(att)
        for _, issue in ipairs(att_issues) do
            issue.attachment = att.name
            table.insert(issues, issue)
        end
    end

    return {
        safe = #issues == 0,
        issues = issues,
    }
end

-- ============================================
-- 追踪器检测
-- ============================================

_M.TRACKER_PATTERNS = {
    -- 像素追踪
    "%f[%w]pixel%.%f[%W]",
    "%f[%w]beacon%.%f[%W]",
    "%f[%w]sp%.%f[%W]",

    -- 常见追踪服务
    "mailchimp%.com",
    "list-manage%.com",
    "sendgrid%.net",
    "mailgun%.org",
    "amazonses%.com",
    "mta%.yahoo%.com",
    "mail%.yahoo%.com",
    "imrworldwide%.com",
    "scorecardresearch%.com",
}

function _M.contains_trackers(html)
    if not html then return false end

    for _, pattern in ipairs(_M.TRACKER_PATTERNS) do
        if html:lower():match(pattern) then
            return true
        end
    end

    return false
end

-- ============================================
-- 外部内容检测
-- ============================================

function _M.contains_external_images(html)
    if not html then return false end

    -- 查找 img 标签中的外部域名
    for src in html:gmatch('src=["\']([^"\']+)["\']') do
        if src:match("^http") and not _M.is_trusted_domain(src) then
            return true
        end
    end

    return false
end

function _M.is_trusted_domain(url)
    -- 可以配置信任列表
    local trusted = {
        "googleusercontent%.com",
        "googleapis%.com",
        "gravatar%.com",
    }

    for _, pattern in ipairs(trusted) do
        if url:match(pattern) then
            return true
        end
    end

    return false
end

-- ============================================
-- 钓鱼检测
-- ============================================

_M.PHISHING_PATTERNS = {
    -- 紧急感
    "urgent",
    "immediate action",
    "verify your account",
    "confirm your identity",
    "suspend[ei]d?",
    "unauthorized access",

    -- 奖励
    "you have won",
    "lottery",
    "inheritance",
    "prize",

    -- 伪装链接
    "login%.secure",
    "account%.update",
    "password%.change",
}

function _M.is_phishing(message)
    local text = (message.body_plain or "") .. " " .. (message.subject or "")
    text = text:lower()

    for _, pattern in ipairs(_M.PHISHING_PATTERNS) do
        if text:match(pattern) then
            return true
        end
    end

    -- 检查可疑发件人
    if message.from and message.from.email then
        local domain = message.from.email:match("@(.+)")
        if domain and _M.is_suspicious_domain(domain) then
            return true
        end
    end

    return false
end

function _M.is_suspicious_domain(domain)
    domain = domain:lower()

    -- 新注册或短域名
    if #domain < 8 then
        return true
    end

    -- 常见钓鱼域名模式
    local suspicious = {
        "paypa1",  -- 1 代替 l
        "g00gle",
        "arnazon",
        "app1e",
    }

    for _, s in ipairs(suspicious) do
        if domain:find(s) then
            return true
        end
    end

    return false
end

-- ============================================
-- 附件检查
-- ============================================

_M.DANGEROUS_EXTENSIONS = {
    "exe", "bat", "cmd", "msi", "dll",
    "vbs", "js", "jse", "wsf", "wsh", "ps1",
    "scr", "pif", "application", "gadget",
    "jar", "ade", "adp", "bat", "chm",
    "cmd", "com", "cpl", "exe", "hta",
}

_M.SUSPICIOUS_EXTENSIONS = {
    "zip", "rar", "7z",
    "doc", "docx", "xls", "xlsx", "pdf",
}

function _M.check_attachment(attachment)
    local issues = {}

    local name = attachment.name or ""
    local ext = name:match("%.([^.]+)$")

    if ext then
        ext = ext:lower()

        -- 危险扩展名
        for _, dangerous in ipairs(_M.DANGEROUS_EXTENSIONS) do
            if ext == dangerous then
                table.insert(issues, {
                    type = "dangerous_attachment",
                    severity = "high",
                    message = "附件类型可能包含恶意代码: ." .. ext,
                })
                break
            end
        end

        -- 可疑扩展名
        for _, suspicious in ipairs(_M.SUSPICIOUS_EXTENSIONS) do
            if ext == suspicious then
                table.insert(issues, {
                    type = "suspicious_attachment",
                    severity = "medium",
                    message = "附件类型可能包含宏或脚本: ." .. ext,
                })
                break
            end
        end
    end

    -- 大文件
    if attachment.size and attachment.size > 50 * 1024 * 1024 then
        table.insert(issues, {
            type = "large_attachment",
            severity = "low",
            message = "附件较大，可能影响性能",
        })
    end

    return issues
end

return _M
