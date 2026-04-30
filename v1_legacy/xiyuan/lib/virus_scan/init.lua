--[[
    病毒查杀模块 / Virus Scanner Module

    支持邮件病毒扫描、附件安全检测、恶意链接识别
    Support email virus scanning, attachment security detection, and malicious link identification

    @module xiyuan.lib.virus_scan
    @version 1.0
]]

local _M = {}

_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 常量定义
--------------------------------------------------------------------------------

-- 扫描结果
_M.SCAN_RESULT = {
    CLEAN = "clean",             -- 安全
    SUSPICIOUS = "suspicious",   -- 可疑
    INFECTED = "infected",       -- 感染
    ERROR = "error"              -- 错误
}

-- 威胁类型
_M.THREAT_TYPE = {
    VIRUS = "virus",             -- 病毒
    MALWARE = "malware",         -- 恶意软件
    PHISHING = "phishing",       -- 钓鱼
    SPYWARE = "spyware",         -- 间谍软件
    TROJAN = "trojan",           -- 木马
    WORM = "worm",               -- 蠕虫
    RANSOMWARE = "ransomware",   -- 勒索软件
    ADWARE = "adware",           -- 广告软件
    UNKNOWN = "unknown"          -- 未知威胁
}

-- 风险级别
_M.RISK_LEVEL = {
    NONE = 0,
    LOW = 1,
    MEDIUM = 2,
    HIGH = 3,
    CRITICAL = 4
}

-- 扫描类型
_M.SCAN_TYPE = {
    QUICK = "quick",             -- 快速扫描
    FULL = "full",               -- 完整扫描
    CUSTOM = "custom"             -- 自定义扫描
}

-- 附件类型风险
_M.ATTACHMENT_RISK = {
    SAFE = "safe",
    CAUTION = "caution",
    DANGEROUS = "dangerous",
    BLOCKED = "blocked"
}

-- 危险扩展名
_M.DANGEROUS_EXTENSIONS = {
    ["exe"] = true,
    ["bat"] = true,
    ["cmd"] = true,
    ["com"] = true,
    ["pif"] = true,
    ["scr"] = true,
    ["vbs"] = true,
    ["js"] = true,
    ["jse"] = true,
    ["wsf"] = true,
    ["wsh"] = true,
    ["msc"] = true,
    ["cpl"] = true,
    ["msi"] = true,
    ["dll"] = true,
    ["ps1"] = true,
    ["psm1"] = true,
    ["reg"] = true,
    ["sh"] = true,
    ["bash"] = true,
    ["jar"] = true,
    ["app"] = true,
    ["deb"] = true,
    ["rpm"] = true,
    ["pkg"] = true,
    ["dmg"] = true,
    ["pkg"] = true,
    ["iso"] = true,
    ["img"] = true
}

-- 可疑扩展名
_M.SUSPICIOUS_EXTENSIONS = {
    ["zip"] = true,
    ["rar"] = true,
    ["7z"] = true,
    ["tar"] = true,
    ["gz"] = true,
    ["bz2"] = true,
    ["xz"] = true,
    ["doc"] = true,
    ["docx"] = true,
    ["xls"] = true,
    ["xlsx"] = true,
    ["ppt"] = true,
    ["pptx"] = true,
    ["pdf"] = true,
    ["odt"] = true,
    ["ods"] = true,
    ["odp"] = true
}

-- 默认配置
_M.DEFAULT_CONFIG = {
    auto_scan_attachments = true,
    block_dangerous_ext = true,
    warn_suspicious_ext = true,
    scan_links = true,
    check_url_reputation = true,
    max_scan_size_mb = 100,
    quarantine_infected = true,
    notify_on_threat = true,
    enable_heuristic = true,
    heuristic_depth = 3
}

--------------------------------------------------------------------------------
-- 数据结构
--------------------------------------------------------------------------------

-- 扫描任务
local scan_tasks = {}

-- 隔离区
local quarantine = {}

-- 扫描历史
local scan_history = {}

-- 威胁签名 (简化实现)
local threat_signatures = {
    -- 已知恶意模式
    patterns = {
        {name = "EICAR", pattern = "X5O!P%@AP[4\\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*"},
        {name = "JavaScript Redirect", pattern = "window%.location%s*=%s*[\"']https?:"},
        {name = "PowerShell Encoded", pattern = "powershell.*%-enc"},
        {name = "Base64 Shell", pattern = "echo%s+[A-Za-z0-9+/]+%s*|%s*base64%s*%-d"},
        {name = "CMD Shell", pattern = "cmd%.exe%s+/c"},
        {name = "Suspicious Macro", pattern = "Sub%s+AutoOpen%s*%("},
        {name = "Registry Modification", pattern = "HKEY_[A-Z_]+"},
        {name = "Downloader Script", pattern = "curl.*|.*sh"},
        {name = "Certificate Bypass", pattern = "[Ss]kip-[Vv]alidation"},
        {name = "Hidden Execute", pattern = "Start%-Process%s+%-WindowStyle%s+Hidden"}
    },
    -- 危险 URL 模式
    url_patterns = {
        {name = "IP URL", pattern = "https?://%d+%.%d+%.%d+%.%d+"},
        {name = "Free DNS Redirect", pattern = "[a-z]+%.[a-z]+%.[a-z]+%."},
        {name = "Suspicious TLD", pattern = "%.(tk|ml|ga|cf|gq|xyz|top)$"},
        {name = "URL Shortener", pattern = "(bit%.ly|tinyurl|goo%.gl|t%.co|ow%.ly)"},
        {name = "Phishing Keywords", pattern = "[Ss]ecure|[Ll]ogin|[Aa]ccount|[Vv]erify|[Uu]pdate"}
    }
}

--------------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------------

local function generate_id(prefix)
    prefix = prefix or "scan"
    return string.format("%s_%s_%d", prefix, math.random(1000000, 9999999), os.time())
end

local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return copy
end

-- 配置 (在 deep_copy 定义之后)
local config = deep_copy(_M.DEFAULT_CONFIG)

local function format_timestamp(ts)
    return os.date("%Y-%m-%d %H:%M:%S", ts)
end

local function get_file_extension(filename)
    if not filename then
        return nil
    end
    local ext = filename:match("%.(%w+)$")
    return ext and ext:lower() or nil
end

local function get_file_size(path)
    -- 简化实现，实际应读取文件系统
    return 0
end

local function is_dangerous_extension(ext)
    if not ext then
        return false
    end
    return _M.DANGEROUS_EXTENSIONS[ext:lower()] or false
end

local function is_suspicious_extension(ext)
    if not ext then
        return false
    end
    return _M.SUSPICIOUS_EXTENSIONS[ext:lower()] or false
end

local function get_risk_level_from_ext(ext)
    if is_dangerous_extension(ext) then
        return _M.RISK_LEVEL.CRITICAL
    elseif is_suspicious_extension(ext) then
        return _M.RISK_LEVEL.MEDIUM
    end
    return _M.RISK_LEVEL.NONE
end

--------------------------------------------------------------------------------
-- 内容扫描
--------------------------------------------------------------------------------

--[[
    扫描文本内容
    @param content string 内容
    @param options table 选项
    @return table 扫描结果
]]
function _M.scan_content(content, options)
    options = options or {}
    local result = {
        result = _M.SCAN_RESULT.CLEAN,
        threats = {},
        risk_level = _M.RISK_LEVEL.NONE,
        scanned_at = os.time()
    }

    if not content or #content == 0 then
        return result
    end

    -- 模式匹配扫描
    for _, sig in ipairs(threat_signatures.patterns) do
        if string.find(content, sig.pattern) then
            table.insert(result.threats, {
                type = _M.THREAT_TYPE.MALWARE,
                name = sig.name,
                confidence = 0.9
            })
            result.result = _M.SCAN_RESULT.SUSPICIOUS
            result.risk_level = math.max(result.risk_level, _M.RISK_LEVEL.HIGH)
        end
    end

    -- 启发式扫描
    if config.enable_heuristic then
        local heuristics = _M.run_heuristic_scan(content, options.heuristic_depth or config.heuristic_depth)
        for _, h in ipairs(heuristics) do
            table.insert(result.threats, h)
            result.risk_level = math.max(result.risk_level, h.risk_level or _M.RISK_LEVEL.MEDIUM)
        end

        if #heuristics > 0 then
            result.result = _M.SCAN_RESULT.SUSPICIOUS
        end
    end

    return result
end

--[[
    启发式扫描
    @param content string 内容
    @param depth number 扫描深度
    @return table 威胁列表
]]
function _M.run_heuristic_scan(content, depth)
    local threats = {}

    -- 检查可疑特征
    local suspicious_features = {
        {pattern = "eval%s*%(", weight = 2, desc = "Dynamic code execution"},
        {pattern = "document%.write%s*%(", weight = 2, desc = "Dynamic HTML injection"},
        {pattern = "XMLHttpRequest|fetch%s*%(", weight = 3, desc = "Network request"},
        {pattern = "localStorage|sessionStorage", weight = 1, desc = "Client-side storage access"},
        {pattern = "navigator%.userAgent", weight = 1, desc = "Browser fingerprinting"},
        {pattern = "crypto%|%.", weight = 3, desc = "Cryptography usage"},
        {pattern = "WebSocket%s*%(", weight = 3, desc = "WebSocket connection"},
        {pattern = "[Ff]unction%s+%w+%s*=%s*require%s*%(", weight = 2, desc = "Module loading"},
        {pattern = "child_process|spawn%s*%(", weight = 4, desc = "Process spawning"},
        {pattern = "fs%|%..*write|read", weight = 4, desc = "File system access"}
    }

    local total_weight = 0
    for _, feature in ipairs(suspicious_features) do
        local count = 0
        for _ in string.gmatch(content, feature.pattern) do
            count = count + 1
        end
        if count > 0 then
            total_weight = total_weight + feature.weight * count
        end
    end

    if total_weight >= 10 then
        table.insert(threats, {
            type = _M.THREAT_TYPE.SUSPICIOUS,
            name = "Heuristic Detection",
            description = "Suspicious code patterns detected",
            risk_level = total_weight >= 20 and _M.RISK_LEVEL.HIGH or _M.RISK_LEVEL.MEDIUM,
            confidence = math.min(total_weight / 50, 0.9)
        })
    end

    return threats
end

--------------------------------------------------------------------------------
-- URL 扫描
--------------------------------------------------------------------------------

--[[
    扫描 URL
    @param url string URL
    @return table 扫描结果
]]
function _M.scan_url(url)
    local result = {
        url = url,
        result = _M.SCAN_RESULT.CLEAN,
        threats = {},
        risk_level = _M.RISK_LEVEL.NONE,
        reputation = "unknown",
        scanned_at = os.time()
    }

    if not url then
        result.result = _M.SCAN_RESULT.ERROR
        return result
    end

    -- URL 模式匹配
    for _, pattern in ipairs(threat_signatures.url_patterns) do
        if string.find(url, pattern.pattern) then
            local risk = _M.RISK_LEVEL.LOW
            if pattern.name == "IP URL" then
                risk = _M.RISK_LEVEL.HIGH
            elseif pattern.name == "Suspicious TLD" then
                risk = _M.RISK_LEVEL.MEDIUM
            end

            table.insert(result.threats, {
                type = _M.THREAT_TYPE.PHISHING,
                name = pattern.name,
                risk_level = risk,
                confidence = 0.8
            })

            result.risk_level = math.max(result.risk_level, risk)
        end
    end

    -- 检查 URL 特征
    local url_features = _M.analyze_url_features(url)
    for _, feature in ipairs(url_features) do
        table.insert(result.threats, feature)
        result.risk_level = math.max(result.risk_level, feature.risk_level or _M.RISK_LEVEL.LOW)
    end

    if #result.threats > 0 then
        result.result = _M.SCAN_RESULT.SUSPICIOUS
        if result.risk_level >= _M.RISK_LEVEL.HIGH then
            result.result = _M.SCAN_RESULT.INFECTED
        end
        result.reputation = "suspicious"
    else
        result.reputation = "safe"
    end

    return result
end

--[[
    分析 URL 特征
    @param url string URL
    @return table 特征列表
]]
function _M.analyze_url_features(url)
    local features = {}

    -- 长度检查
    if #url > 200 then
        table.insert(features, {
            name = "Long URL",
            risk_level = _M.RISK_LEVEL.LOW,
            description = "URL is unusually long"
        })
    end

    -- 特殊字符检查
    local special_chars = string.match(url, "[<>'\"]")
    if special_chars then
        table.insert(features, {
            name = "Special Characters",
            risk_level = _M.RISK_LEVEL.MEDIUM,
            description = "URL contains special characters"
        })
    end

    -- 编码检查
    if string.find(url, "%%[0-9A-Fa-f][0-9A-Fa-f]") then
        table.insert(features, {
            name = "URL Encoding",
            risk_level = _M.RISK_LEVEL.LOW,
            description = "URL contains encoded characters"
        })
    end

    -- 子域名数量检查
    local subdomain_count = select(2, string.gsub(url, "%.%.", "."))
    if subdomain_count > 3 then
        table.insert(features, {
            name = "Multiple Subdomains",
            risk_level = _M.RISK_LEVEL.MEDIUM,
            description = "URL has many subdomains"
        })
    end

    return features
end

--------------------------------------------------------------------------------
-- 附件扫描
--------------------------------------------------------------------------------

--[[
    扫描附件
    @param attachment table 附件信息
        - name: string 文件名
        - size: number 文件大小
        - path: string 文件路径
        - content: string 文件内容 (可选)
    @param options table 扫描选项
    @return table 扫描结果
]]
function _M.scan_attachment(attachment, options)
    options = options or {}
    local result = {
        attachment = attachment,
        result = _M.SCAN_RESULT.CLEAN,
        threats = {},
        risk_level = _M.RISK_LEVEL.NONE,
        extension_risk = _M.ATTACHMENT_RISK.SAFE,
        scanned_at = os.time()
    }

    if not attachment or not attachment.name then
        result.result = _M.SCAN_RESULT.ERROR
        return result
    end

    local ext = get_file_extension(attachment.name)

    -- 检查文件大小
    if attachment.size and attachment.size > config.max_scan_size_mb * 1024 * 1024 then
        table.insert(result.threats, {
            type = _M.THREAT_TYPE.UNKNOWN,
            name = "File Too Large",
            risk_level = _M.RISK_LEVEL.LOW,
            description = string.format("File exceeds maximum scan size (%d MB)", config.max_scan_size_mb)
        })
        result.extension_risk = _M.ATTACHMENT_RISK.CAUTION
    end

    -- 扩展名检查
    if is_dangerous_extension(ext) then
        result.extension_risk = _M.ATTACHMENT_RISK.BLOCKED
        result.risk_level = _M.RISK_LEVEL.CRITICAL

        table.insert(result.threats, {
            type = _M.THREAT_TYPE.VIRUS,
            name = "Dangerous Extension",
            risk_level = _M.RISK_LEVEL.CRITICAL,
            description = string.format("Extension '.%s' is blocked", ext)
        })

        if config.block_dangerous_ext then
            result.result = _M.SCAN_RESULT.INFECTED
        end
    elseif is_suspicious_extension(ext) then
        result.extension_risk = _M.ATTACHMENT_RISK.CAUTION
        result.risk_level = _M.RISK_LEVEL.MEDIUM
    end

    -- 内容扫描 (如果有内容)
    if attachment.content then
        local content_result = _M.scan_content(attachment.content, options)
        for _, threat in ipairs(content_result.threats) do
            table.insert(result.threats, threat)
            result.risk_level = math.max(result.risk_level, threat.risk_level or _M.RISK_LEVEL.LOW)
        end

        if content_result.result == _M.SCAN_RESULT.SUSPICIOUS then
            result.result = _M.SCAN_RESULT.SUSPICIOUS
        elseif content_result.result == _M.SCAN_RESULT.INFECTED then
            result.result = _M.SCAN_RESULT.INFECTED
        end
    end

    -- URL 扫描 (检查附件名中的 URL)
    if attachment.name then
        local url_in_name = string.match(attachment.name, "https?://[^%s]+")
        if url_in_name then
            local url_result = _M.scan_url(url_in_name)
            for _, threat in ipairs(url_result.threats) do
                table.insert(result.threats, threat)
                result.risk_level = math.max(result.risk_level, threat.risk_level or _M.RISK_LEVEL.LOW)
            end
        end
    end

    return result
end

--------------------------------------------------------------------------------
-- 邮件扫描
--------------------------------------------------------------------------------

--[[
    扫描邮件
    @param email table 邮件信息
        - subject: string 主题
        - body: string 正文
        - from: string 发件人
        - attachments: table 附件列表
        - headers: table 邮件头
    @param options table 扫描选项
    @return table 扫描结果
]]
function _M.scan_email(email, options)
    options = options or {}
    local result = {
        email = email,
        result = _M.SCAN_RESULT.CLEAN,
        threats = {},
        risk_level = _M.RISK_LEVEL.NONE,
        scan_details = {
            subject = {clean = true},
            body = {clean = true},
            attachments = {clean = true, count = 0},
            headers = {clean = true},
            urls = {clean = true, count = 0}
        },
        scanned_at = os.time()
    }

    -- 扫描主题
    if email.subject then
        local subject_result = _M.scan_content(email.subject)
        if not subject_result.clean then
            result.scan_details.subject = subject_result
            for _, threat in ipairs(subject_result.threats) do
                table.insert(result.threats, threat)
            end
            result.risk_level = math.max(result.risk_level, subject_result.risk_level)
        end
    end

    -- 扫描正文
    if email.body then
        local body_result = _M.scan_content(email.body)

        -- 提取并扫描 URL
        local urls = {}
        for url in string.gmatch(email.body, "https?://[^%s<>\"']+") do
            table.insert(urls, url)
        end
        result.scan_details.urls.count = #urls

        for _, url in ipairs(urls) do
            local url_result = _M.scan_url(url)
            if not url_result.clean then
                for _, threat in ipairs(url_result.threats) do
                    threat.source = "body_url"
                    threat.url = url
                    table.insert(result.threats, threat)
                end
                result.risk_level = math.max(result.risk_level, url_result.risk_level)
                result.scan_details.urls.clean = false
            end
        end

        if not body_result.clean then
            result.scan_details.body = body_result
            for _, threat in ipairs(body_result.threats) do
                table.insert(result.threats, threat)
            end
            result.risk_level = math.max(result.risk_level, body_result.risk_level)
        end
    end

    -- 扫描附件
    if email.attachments and #email.attachments > 0 then
        result.scan_details.attachments.count = #email.attachments

        for _, attachment in ipairs(email.attachments) do
            local att_result = _M.scan_attachment(attachment, options)
            if not att_result.clean then
                result.scan_details.attachments.clean = false
                for _, threat in ipairs(att_result.threats) do
                    threat.source = "attachment"
                    threat.attachment_name = attachment.name
                    table.insert(result.threats, threat)
                end
                result.risk_level = math.max(result.risk_level, att_result.risk_level)
            end
        end
    end

    -- 确定最终结果
    if #result.threats > 0 then
        if result.risk_level >= _M.RISK_LEVEL.HIGH then
            result.result = _M.SCAN_RESULT.INFECTED
        else
            result.result = _M.SCAN_RESULT.SUSPICIOUS
        end
    end

    -- 记录扫描历史
    table.insert(scan_history, deep_copy(result))

    return result
end

--------------------------------------------------------------------------------
-- 隔离管理
--------------------------------------------------------------------------------

--[[
    隔离威胁文件
    @param threat_info table 威胁信息
    @param original_path string 原始路径
    @return string 隔离ID
]]
function _M.quarantine(threat_info, original_path)
    if not config.quarantine_infected then
        return nil
    end

    local quarantine_id = generate_id("quar")

    local item = {
        id = quarantine_id,
        original_path = original_path,
        threat = threat_info,
        quarantined_at = os.time(),
        status = "active"
    }

    quarantine[quarantine_id] = item
    return quarantine_id
end

--[[
    获取隔离区列表
    @return table 隔离项列表
]]
function _M.list_quarantine()
    local result = {}
    for _, item in pairs(quarantine) do
        table.insert(result, deep_copy(item))
    end
    return result
end

--[[
    恢复隔离文件
    @param quarantine_id string 隔离ID
    @return boolean 是否成功
]]
function _M.restore_quarantine(quarantine_id)
    local item = quarantine[quarantine_id]
    if not item then
        return false
    end

    item.status = "restored"
    item.restored_at = os.time()
    return true
end

--[[
    删除隔离文件
    @param quarantine_id string 隔离ID
    @param permanent boolean 是否永久删除
    @return boolean 是否成功
]]
function _M.delete_quarantine(quarantine_id, permanent)
    if permanent then
        quarantine[quarantine_id] = nil
    else
        local item = quarantine[quarantine_id]
        if item then
            item.status = "deleted"
            item.deleted_at = os.time()
        end
    end
    return true
end

--------------------------------------------------------------------------------
-- 扫描任务
--------------------------------------------------------------------------------

--[[
    创建扫描任务
    @param target string 扫描目标
    @param options table 扫描选项
    @return string 任务ID
]]
function _M.create_scan_task(target, options)
    options = options or {}

    local task_id = generate_id("task")

    local task = {
        id = task_id,
        target = target,
        type = options.type or _M.SCAN_TYPE.QUICK,
        status = "pending",
        progress = 0,
        threats_found = 0,
        created_at = os.time(),
        started_at = nil,
        completed_at = nil
    }

    scan_tasks[task_id] = task
    return task_id
end

--[[
    获取任务状态
    @param task_id string 任务ID
    @return table 任务状态
]]
function _M.get_task_status(task_id)
    return scan_tasks[task_id]
end

--[[
    获取扫描历史
    @param options table 查询选项
    @return table 历史列表
]]
function _M.get_scan_history(options)
    options = options or {}
    local result = deep_copy(scan_history)

    -- 按时间倒序
    table.sort(result, function(a, b)
        return a.scanned_at > b.scanned_at
    end)

    -- 限制数量
    if options.limit and #result > options.limit then
        for i = #result, options.limit + 1, -1 do
            result[i] = nil
        end
    end

    return result
end

--------------------------------------------------------------------------------
-- 配置管理
--------------------------------------------------------------------------------

--[[
    设置配置
    @param cfg table 配置
]]
function _M.set_config(cfg)
    if cfg.auto_scan_attachments ~= nil then
        config.auto_scan_attachments = cfg.auto_scan_attachments
    end
    if cfg.block_dangerous_ext ~= nil then
        config.block_dangerous_ext = cfg.block_dangerous_ext
    end
    if cfg.max_scan_size_mb then
        config.max_scan_size_mb = cfg.max_scan_size_mb
    end
    if cfg.enable_heuristic ~= nil then
        config.enable_heuristic = cfg.enable_heuristic
    end
end

--[[
    获取配置
    @return table 配置
]]
function _M.get_config()
    return deep_copy(config)
end

--------------------------------------------------------------------------------
-- 统计信息
--------------------------------------------------------------------------------

--[[
    获取扫描统计
    @return table 统计信息
]]
function _M.get_stats()
    local stats = {
        total_scans = #scan_history,
        clean_count = 0,
        suspicious_count = 0,
        infected_count = 0,
        quarantined_count = 0,
        by_threat_type = {},
        recent_scans = 10
    }

    for _, scan in ipairs(scan_history) do
        if scan.result == _M.SCAN_RESULT.CLEAN then
            stats.clean_count = stats.clean_count + 1
        elseif scan.result == _M.SCAN_RESULT.SUSPICIOUS then
            stats.suspicious_count = stats.suspicious_count + 1
        elseif scan.result == _M.SCAN_RESULT.INFECTED then
            stats.infected_count = stats.infected_count + 1
        end

        for _, threat in ipairs(scan.threats or {}) do
            local t = threat.type or "unknown"
            stats.by_threat_type[t] = (stats.by_threat_type[t] or 0) + 1
        end
    end

    for _, item in pairs(quarantine) do
        if item.status == "active" then
            stats.quarantined_count = stats.quarantined_count + 1
        end
    end

    return stats
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
