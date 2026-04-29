--[[
    反垃圾邮件模块 / Anti-Spam Module

    自动过滤垃圾邮件与钓鱼邮件，支持手动标记
    Automatically filter spam and phishing emails, support manual marking

    @module xiyuan.lib.anti_spam
    @version 1.0
]]

local _M = {}

-- 模块版本 / Module version
_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 常量定义 / Constants
--------------------------------------------------------------------------------

-- 垃圾邮件级别 / Spam level
_M.SPAM_LEVEL = {
    SAFE = 0,          -- 安全 / Safe
    LOW = 1,           -- 低风险 / Low risk
    MEDIUM = 2,        -- 中风险 / Medium risk
    HIGH = 3,         -- 高风险 / High risk
    PHISHING = 4      -- 钓鱼 / Phishing
}

-- 检测结果 / Detection result
_M.RESULT = {
    CLEAN = "clean",           -- 干净 / Clean
    SUSPICIOUS = "suspicious", -- 可疑 / Suspicious
    SPAM = "spam",             -- 垃圾 / Spam
    PHISHING = "phishing"      -- 钓鱼 / Phishing
}

-- 检测类别 / Detection categories
_M.CATEGORY = {
    CONTENT = "content",       -- 内容检测 / Content detection
    HEADER = "header",         -- 头部检测 / Header detection
    SENDER = "sender",         -- 发件人检测 / Sender detection
    LINK = "link",             -- 链接检测 / Link detection
    REPUTATION = "reputation"  -- 信誉检测 / Reputation detection
}

--------------------------------------------------------------------------------
-- 规则配置 / Rule Configuration
--------------------------------------------------------------------------------

-- 垃圾邮件关键词 / Spam keywords
local spam_keywords = {
    -- 英文关键词 / English keywords
    "free money", "click here", "act now", "limited time",
    "winner", "congratulations", "urgent action", "account suspended",
    "verify your", "confirm your identity", "suspended until",
    "click below", "buy now", "discount", "cheap pills",
    "make money fast", "earn extra cash", "work from home",
    "nigeria", "inheritance", "million dollars",
    "lottery", "casino", "adult content",

    -- 中文关键词 / Chinese keywords
    "免费", "中奖", "恭喜", "立刻", "限时", "立即",
    "账户异常", "验证身份", "点击此处", "点击下面",
    "购买", "折扣", "便宜", "赚钱", "兼职",
    "日赚", "在家工作", "尼日利亚", "遗产",
    "彩票", "博彩", "成人内容", "裸聊"
}

-- 钓鱼关键词 / Phishing keywords
local phishing_keywords = {
    -- 英文 / English
    "verify your account", "update your information",
    "confirm your password", "security alert",
    "unusual activity", "suspicious login",
    "verify your identity", "click to verify",
    "your account will be closed",
    "phishing", "fake", "forgery",

    -- 中文 / Chinese
    "验证账户", "更新信息", "确认密码",
    "安全警报", "异常活动", "可疑登录",
    "验证身份", "点击验证", "账户将被关闭"
}

-- 可疑域名模式 / Suspicious domain patterns
local suspicious_domain_patterns = {
    "%.tk$", "%.ml$", "%.ga$", "%.cf$", "%.gq$",  -- 免费域名 / Free domains
    ".-[0-9]+%.[a-z]+$",  -- 数字域名 / Number domains
    "%.[a-z]+-[a-z]+%.[a-z]+$"  -- 混合域名 / Hybrid domains
}

-- 可疑链接模式 / Suspicious link patterns
local suspicious_link_patterns = {
    "ip[a-z]*://",  -- IP地址链接 / IP address links
    "http://%d+%/%d+%/%d+",  -- 数字路径 / Number paths
    "bit%.ly", "tinyurl%.com", "t%.co",  -- 短链接 / Short URLs
    "redirect", "jump", "go", "link"  -- 重定向关键词 / Redirect keywords
}

-- SPF/DKIM/DMARC 检查状态 / Check status
_M.AUTH_STATUS = {
    PASS = "pass",       -- 通过 / Pass
    FAIL = "fail",       -- 失败 / Fail
    NONE = "none",       -- 无 / None
    SOFT_FAIL = "softfail", -- 软失败 / Soft fail
    NEUTRAL = "neutral"  -- 中性 / Neutral
}

--------------------------------------------------------------------------------
-- 统计数据 / Statistics
--------------------------------------------------------------------------------

local stats = {
    total_checked = 0,
    detected_spam = 0,
    detected_phishing = 0,
    false_positives = 0,
    by_category = {}
}

--------------------------------------------------------------------------------
-- 工具函数 / Utility Functions
--------------------------------------------------------------------------------

--[[
    深度拷贝 / Deep copy
    @param obj object 源对象 / Source object
    @return object 拷贝对象 / Copied object
]]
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

--[[
    提取域名 / Extract domain
    @param email_or_url string 邮箱或URL / Email or URL
    @return string 域名 / Domain
]]
local function extract_domain(email_or_url)
    if not email_or_url then
        return nil
    end

    -- 从邮箱提取 / Extract from email
    local domain = string.match(email_or_url, "@([%w%.-]+)")
    if domain then
        return string.lower(domain)
    end

    -- 从URL提取 / Extract from URL
    domain = string.match(email_or_url, "//([%w%.-]+)")
    if domain then
        return string.lower(domain)
    end

    return nil
end

--[[
    计算关键词匹配分数 / Calculate keyword match score
    @param text string 文本 / Text
    @param keywords table 关键词列表 / Keyword list
    @return number 分数 / Score
]]
local function calculate_keyword_score(text, keywords)
    if not text or not keywords then
        return 0
    end

    local text_lower = string.lower(text)
    local score = 0
    local matched = {}

    for _, keyword in ipairs(keywords) do
        if string.find(text_lower, string.lower(keyword), 1, true) then
            score = score + 1
            table.insert(matched, keyword)
        end
    end

    return score, matched
end

--[[
    检查域名模式 / Check domain pattern
    @param domain string 域名 / Domain
    @param patterns table 模式列表 / Pattern list
    @return boolean, string 是否匹配, 匹配的模式 / Matched, Pattern
]]
local function check_domain_pattern(domain, patterns)
    if not domain or not patterns then
        return false
    end

    for _, pattern in ipairs(patterns) do
        if string.match(domain, pattern) then
            return true, pattern
        end
    end

    return false
end

--[[
    提取URL / Extract URLs
    @param text string 文本 / Text
    @return table URL列表 / URL list
]]
local function extract_urls(text)
    if not text then
        return {}
    end

    local urls = {}

    -- 匹配 http/https 链接 / Match http/https links
    for url in string.gmatch(text, "https?://[^%s<>\"']+") do
        table.insert(urls, url)
    end

    -- 匹配 href 属性 / Match href attributes
    for href in string.gmatch(text, 'href=["\'](.-)["\']') do
        if not string.match(href, "^http") then
            table.insert(urls, href)
        end
    end

    return urls
end

--[[
    计算URL可疑度 / Calculate URL suspiciousness
    @param url string URL
    @return number, table 可疑度分数, 检查结果 / Suspiciousness score, Check results
]]
local function check_url_suspiciousness(url)
    local score = 0
    local results = {}

    if not url then
        return 0, results
    end

    -- 检查IP地址链接 / Check IP address links
    if string.match(url, "%d+%." .. "%d+%." .. "%d+%." .. "%d+") then
        score = score + 3
        table.insert(results, {type = "ip_link", score = 3})
    end

    -- 检查短链接 / Check short URLs
    if string.match(url, "bit%.ly") or string.match(url, "tinyurl%.com") then
        score = score + 1
        table.insert(results, {type = "short_url", score = 1})
    end

    -- 检查可疑字符 / Check suspicious characters
    if string.match(url, "@") then
        score = score + 2
        table.insert(results, {type = "has_at_symbol", score = 2})
    end

    -- 检查URL编码 / Check URL encoding
    if string.match(url, "%%") then
        score = score + 1
        table.insert(results, {type = "url_encoded", score = 1})
    end

    return score, results
end

--------------------------------------------------------------------------------
-- 内容检测 / Content Detection
--------------------------------------------------------------------------------

--[[
    检测内容垃圾分数 / Detect content spam score
    @param email table 邮件信息 / Email info
        - subject: string 主题 / Subject
        - body: string 正文 / Body
        - from: string 发件人 / Sender
    @return number, table 分数, 匹配结果 / Score, Match results
]]
function _M.check_content(email)
    if not email then
        return 0, {}
    end

    local text = (email.subject or "") .. " " .. (email.body or "")
    local results = {}

    -- 计算垃圾关键词分数 / Calculate spam keyword score
    local spam_score, spam_matches = calculate_keyword_score(text, spam_keywords)
    if spam_score > 0 then
        table.insert(results, {
            category = _M.CATEGORY.CONTENT,
            type = "spam_keywords",
            score = spam_score,
            matches = spam_matches
        })
    end

    -- 计算钓鱼关键词分数 / Calculate phishing keyword score
    local phishing_score, phishing_matches = calculate_keyword_score(text, phishing_keywords)
    if phishing_score > 0 then
        table.insert(results, {
            category = _M.CATEGORY.CONTENT,
            type = "phishing_keywords",
            score = phishing_score * 2,  -- 钓鱼权重更高 / Higher weight for phishing
            matches = phishing_matches
        })
    end

    -- 检查大写字母比例 / Check uppercase ratio
    local upper_count = 0
    local letter_count = 0
    for c in string.gmatch(text, "%a") do
        letter_count = letter_count + 1
        if c == string.upper(c) then
            upper_count = upper_count + 1
        end
    end
    if letter_count > 20 and upper_count / letter_count > 0.5 then
        table.insert(results, {
            category = _M.CATEGORY.CONTENT,
            type = "excessive_caps",
            score = 2,
            matches = {string.format("%.0f%% uppercase", upper_count / letter_count * 100)}
        })
    end

    -- 计算总分数 / Calculate total score
    local total_score = 0
    for _, r in ipairs(results) do
        total_score = total_score + r.score
    end

    return total_score, results
end

--------------------------------------------------------------------------------
-- 发件人检测 / Sender Detection
--------------------------------------------------------------------------------

--[[
    检测发件人可疑度 / Detect sender suspiciousness
    @param email table 邮件信息 / Email info
    @return number, table 分数, 检查结果 / Score, Check results
]]
function _M.check_sender(email)
    if not email or not email.from then
        return 0, {}
    end

    local score = 0
    local results = {}

    local domain = extract_domain(email.from)

    if not domain then
        score = score + 2
        table.insert(results, {
            category = _M.CATEGORY.SENDER,
            type = "invalid_domain",
            score = 2
        })
    else
        -- 检查可疑域名 / Check suspicious domain
        local is_suspicious, pattern = check_domain_pattern(domain, suspicious_domain_patterns)
        if is_suspicious then
            score = score + 2
            table.insert(results, {
                category = _M.CATEGORY.SENDER,
                type = "suspicious_domain",
                score = 2,
                matches = {domain}
            })
        end

        -- 检查新域名 / Check new domain
        -- (简化实现) / (Simplified implementation)
    end

    -- 检查显示名称与邮箱不匹配 / Check display name mismatch
    if email.from_name and email.from then
        local display_name = string.match(email.from_name, "^([^<]+)")
        if display_name then
            display_name = string.lower(string.gsub(display_name, "%s+", ""))
            if domain and not string.find(display_name, domain) then
                -- 显示名称不包含域名可能可疑 / Display name without domain may be suspicious
                score = score + 1
                table.insert(results, {
                    category = _M.CATEGORY.SENDER,
                    type = "name_domain_mismatch",
                    score = 1
                })
            end
        end
    end

    return score, results
end

--------------------------------------------------------------------------------
-- 链接检测 / Link Detection
--------------------------------------------------------------------------------

--[[
    检测链接可疑度 / Detect link suspiciousness
    @param email table 邮件信息 / Email info
    @return number, table 分数, 检查结果 / Score, Check results
]]
function _M.check_links(email)
    if not email then
        return 0, {}
    end

    local text = (email.subject or "") .. " " .. (email.body or "")
    local urls = extract_urls(text)

    if #urls == 0 then
        return 0, {}
    end

    local score = 0
    local results = {}
    local suspicious_urls = {}

    for _, url in ipairs(urls) do
        local url_score, url_results = check_url_suspiciousness(url)
        if url_score > 0 then
            score = score + url_score
            for _, r in ipairs(url_results) do
                table.insert(results, {
                    category = _M.CATEGORY.LINK,
                    type = r.type,
                    score = r.score,
                    matches = {url}
                })
                table.insert(suspicious_urls, url)
            end
        end

        -- 检查链接域名与发件人域名不匹配 / Check link domain mismatch with sender
        local url_domain = extract_domain(url)
        local sender_domain = extract_domain(email.from)

        if url_domain and sender_domain and url_domain ~= sender_domain then
            -- 检查是否伪装成合法域名 / Check if pretending to be legitimate
            local is_spoofed = false
            local common_domains = {"google.com", "microsoft.com", "apple.com", "amazon.com",
                                   "paypal.com", "ebay.com", "facebook.com", "twitter.com"}

            for _, common in ipairs(common_domains) do
                if string.find(url_domain, common) and url_domain ~= common then
                    is_spoofed = true
                    break
                end
            end

            if is_spoofed then
                score = score + 5
                table.insert(results, {
                    category = _M.CATEGORY.LINK,
                    type = "domain_spoofing",
                    score = 5,
                    matches = {url_domain}
                })
            end
        end
    end

    return score, results
end

--------------------------------------------------------------------------------
-- 头部检测 / Header Detection
--------------------------------------------------------------------------------

--[[
    检测邮件头部 / Detect email header
    @param email table 邮件信息 / Email info
        - headers: table 邮件头部 / Email headers
    @return number, table 分数, 检查结果 / Score, Check results
]]
function _M.check_headers(email)
    if not email or not email.headers then
        return 0, {}
    end

    local score = 0
    local results = {}

    -- 检查认证结果 / Check authentication results
    if email.headers["Authentication-Results"] then
        local auth = email.headers["Authentication-Results"]

        -- SPF 检查 / SPF check
        if string.match(auth, "spf=fail") then
            score = score + 3
            table.insert(results, {
                category = _M.CATEGORY.HEADER,
                type = "spf_fail",
                score = 3
            })
        end

        -- DKIM 检查 / DKIM check
        if string.match(auth, "dkim=fail") then
            score = score + 3
            table.insert(results, {
                category = _M.CATEGORY.HEADER,
                type = "dkim_fail",
                score = 3
            })
        end

        -- DMARC 检查 / DMARC check
        if string.match(auth, "dmarc=fail") then
            score = score + 4
            table.insert(results, {
                category = _M.CATEGORY.HEADER,
                type = "dmarc_fail",
                score = 4
            })
        end
    end

    -- 检查 Reply-To 与 From 不匹配 / Check Reply-To mismatch
    if email.headers["Reply-To"] and email.headers["From"] then
        local reply_to_domain = extract_domain(email.headers["Reply-To"])
        local from_domain = extract_domain(email.headers["From"])

        if reply_to_domain and from_domain and reply_to_domain ~= from_domain then
            score = score + 2
            table.insert(results, {
                category = _M.CATEGORY.HEADER,
                type = "reply_to_mismatch",
                score = 2,
                matches = {reply_to_domain}
            })
        end
    end

    -- 检查 Received 头部数量 / Check Received header count
    local received_count = 0
    if email.headers["Received"] then
        if type(email.headers["Received"]) == "table" then
            received_count = #email.headers["Received"]
        else
            received_count = 1
        end
    end

    if received_count < 1 then
        score = score + 1
        table.insert(results, {
            category = _M.CATEGORY.HEADER,
            type = "missing_received",
            score = 1
        })
    end

    -- 检查 X-Mailer / Check X-Mailer
    if not email.headers["X-Mailer"] and not email.headers["User-Agent"] then
        score = score + 1
        table.insert(results, {
            category = _M.CATEGORY.HEADER,
            type = "missing_mailer",
            score = 1
        })
    end

    return score, results
end

--------------------------------------------------------------------------------
-- 综合检测 / Comprehensive Detection
--------------------------------------------------------------------------------

--[[
    综合垃圾邮件检测 / Comprehensive spam detection
    @param email table 邮件信息 / Email info
    @return table 检测结果 / Detection result
]]
function _M.detect(email)
    if not email then
        return {
            result = _M.RESULT.CLEAN,
            level = _M.SPAM_LEVEL.SAFE,
            score = 0,
            breakdown = {},
            reasons = {}
        }
    end

    -- 更新统计 / Update statistics
    stats.total_checked = stats.total_checked + 1

    -- 分项检测 / Check each category
    local content_score, content_results = _M.check_content(email)
    local sender_score, sender_results = _M.check_sender(email)
    local link_score, link_results = _M.check_links(email)
    local header_score, header_results = _M.check_headers(email)

    -- 合并结果 / Merge results
    local all_results = {}
    for _, r in ipairs(content_results) do table.insert(all_results, r) end
    for _, r in ipairs(sender_results) do table.insert(all_results, r) end
    for _, r in ipairs(link_results) do table.insert(all_results, r) end
    for _, r in ipairs(header_results) do table.insert(all_results, r) end

    -- 计算总分 / Calculate total score
    local total_score = content_score + sender_score + link_score + header_score

    -- 生成原因列表 / Generate reason list
    local reasons = {}
    for _, r in ipairs(all_results) do
        if r.matches and #r.matches > 0 then
            table.insert(reasons, string.format("%s: %s", r.type, table.concat(r.matches, ", ")))
        else
            table.insert(reasons, r.type)
        end
    end

    -- 确定结果 / Determine result
    local result, level
    if total_score >= 10 then
        result = _M.RESULT.PHISHING
        level = _M.SPAM_LEVEL.PHING
        stats.detected_phishing = stats.detected_phishing + 1
    elseif total_score >= 7 then
        result = _M.RESULT.SPAM
        level = _M.SPAM_LEVEL.HIGH
        stats.detected_spam = stats.detected_spam + 1
    elseif total_score >= 4 then
        result = _M.RESULT.SUSPICIOUS
        level = _M.SPAM_LEVEL.MEDIUM
    else
        result = _M.RESULT.CLEAN
        level = _M.SPAM_LEVEL.SAFE
    end

    -- 更新分类统计 / Update category stats
    for _, r in ipairs(all_results) do
        stats.by_category[r.category] = (stats.by_category[r.category] or 0) + r.score
    end

    return {
        result = result,
        level = level,
        score = total_score,
        breakdown = {
            content = content_score,
            sender = sender_score,
            link = link_score,
            header = header_score
        },
        details = all_results,
        reasons = reasons
    }
end

--------------------------------------------------------------------------------
-- 用户规则 / User Rules
--------------------------------------------------------------------------------

-- 用户自定义规则 / User-defined rules
local user_rules = {
    whitelist = {},   -- 白名单 / Whitelist
    blacklist = {}    -- 黑名单 / Blacklist
}

--[[
    添加白名单 / Add to whitelist
    @param pattern string 模式（邮箱或域名）/ Pattern (email or domain)
    @return boolean 是否成功 / Success
]]
function _M.add_whitelist(pattern)
    if not pattern then
        return false
    end
    user_rules.whitelist[pattern] = true
    return true
end

--[[
    添加黑名单 / Add to blacklist
    @param pattern string 模式（邮箱或域名）/ Pattern (email or domain)
    @return boolean 是否成功 / Success
]]
function _M.add_blacklist(pattern)
    if not pattern then
        return false
    end
    user_rules.blacklist[pattern] = true
    return true
end

--[[
    移除白名单 / Remove from whitelist
    @param pattern string 模式 / Pattern
    @return boolean 是否成功 / Success
]]
function _M.remove_whitelist(pattern)
    if user_rules.whitelist[pattern] then
        user_rules.whitelist[pattern] = nil
        return true
    end
    return false
end

--[[
    移除黑名单 / Remove from blacklist
    @param pattern string 模式 / Pattern
    @return boolean 是否成功 / Success
]]
function _M.remove_blacklist(pattern)
    if user_rules.blacklist[pattern] then
        user_rules.blacklist[pattern] = nil
        return true
    end
    return false
end

--[[
    获取白名单 / Get whitelist
    @return table 白名单列表 / Whitelist
]]
function _M.get_whitelist()
    local list = {}
    for pattern, _ in pairs(user_rules.whitelist) do
        table.insert(list, pattern)
    end
    return list
end

--[[
    获取黑名单 / Get blacklist
    @return table 黑名单列表 / Blacklist
]]
function _M.get_blacklist()
    local list = {}
    for pattern, _ in pairs(user_rules.blacklist) do
        table.insert(list, pattern)
    end
    return list
end

--[[
    检查名单 / Check list
    @param email string 邮箱 / Email
    @return string "whitelist", "blacklist", 或 nil / nil
]]
function _M.check_lists(email)
    if not email then
        return nil
    end

    local domain = extract_domain(email)

    for pattern, _ in pairs(user_rules.whitelist) do
        if pattern == email or (domain and pattern == domain) then
            return "whitelist"
        end
    end

    for pattern, _ in pairs(user_rules.blacklist) do
        if pattern == email or (domain and pattern == domain) then
            return "blacklist"
        end
    end

    return nil
end

--------------------------------------------------------------------------------
-- 手动标记 / Manual Marking
--------------------------------------------------------------------------------

--[[
    标记为垃圾邮件 / Mark as spam
    @param email table 邮件信息 / Email info
    @return boolean 是否成功 / Success
]]
function _M.mark_as_spam(email)
    if not email then
        return false
    end

    local domain = extract_domain(email.from)
    if domain then
        _M.add_blacklist(domain)
    end

    return true
end

--[[
    标记为非垃圾邮件 / Mark as not spam
    @param email table 邮件信息 / Email info
    @return boolean 是否成功 / Success
]]
function _M.mark_as_not_spam(email)
    if not email then
        return false
    end

    local domain = extract_domain(email.from)
    if domain then
        _M.add_whitelist(domain)
    end

    -- 更新假阳性统计 / Update false positive statistics
    stats.false_positives = stats.false_positives + 1

    return true
end

--------------------------------------------------------------------------------
-- 统计 / Statistics
--------------------------------------------------------------------------------

--[[
    获取统计信息 / Get statistics
    @return table 统计信息 / Statistics
]]
function _M.get_stats()
    return deep_copy(stats)
end

--[[
    重置统计 / Reset statistics
]]
function _M.reset_stats()
    stats.total_checked = 0
    stats.detected_spam = 0
    stats.detected_phishing = 0
    stats.false_positives = 0
    stats.by_category = {}
end

--------------------------------------------------------------------------------
-- 模块导出 / Module Export
--------------------------------------------------------------------------------

return _M
