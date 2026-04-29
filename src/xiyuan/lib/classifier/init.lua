--[[
    邮件智能分类模块 / Intelligent Mail Classification Module

    自动识别并分类邮件：重要邮件、社交通知、促销邮件等
    Automatically identify and classify emails: Important, Social, Promotions, etc.

    @module xiyuan.lib.classifier
    @version 1.0
]]

local _M = {}

-- 模块版本 / Module version
_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 常量定义 / Constants
--------------------------------------------------------------------------------

-- 分类类别 / Classification categories
_M.CATEGORY = {
    IMPORTANT = "important",     -- 重要邮件 / Important emails
    SOCIAL = "social",           -- 社交通知 / Social notifications
    PROMOTIONS = "promotions",   -- 促销邮件 / Promotional emails
    NEWS = "news",               -- 新闻资讯 / News updates
    FORUMS = "forums",           -- 论坛通知 / Forum notifications
    SPAM = "spam",              -- 垃圾邮件 / Spam
    AUTO = "auto",              -- 自动处理 / Auto-processed
    UNCATEGORIZED = "uncategorized"  -- 未分类 / Uncategorized
}

-- 分类优先级 / Classification priority (higher = more important)
_M.PRIORITY = {
    [_M.CATEGORY.IMPORTANT] = 100,
    [_M.CATEGORY.SOCIAL] = 70,
    [_M.CATEGORY.PROMOTIONS] = 30,
    [_M.CATEGORY.NEWS] = 50,
    [_M.CATEGORY.FORUMS] = 40,
    [_M.CATEGORY.SPAM] = 10,
    [_M.CATEGORY.AUTO] = 60,
    [_M.CATEGORY.UNCATEGORIZED] = 0
}

-- 分类规则权重 / Classification rule weights
_M.WEIGHTS = {
    SENDER_MATCH = 10,      -- 发件人匹配权重 / Sender match weight
    KEYWORD_MATCH = 5,      -- 关键词匹配权重 / Keyword match weight
    DOMAIN_MATCH = 3,      -- 域名匹配权重 / Domain match weight
    PATTERN_MATCH = 2      -- 模式匹配权重 / Pattern match weight
}

--------------------------------------------------------------------------------
-- 分类规则 / Classification Rules
--------------------------------------------------------------------------------

-- 内置分类规则 / Built-in classification rules
local BUILTIN_RULES = {

    -- 重要邮件规则 / Important email rules
    [_M.CATEGORY.IMPORTANT] = {
        keywords = {
            -- English
            "urgent", "important", "asap", "priority", "critical",
            "action required", "deadline", "immediate",
            -- 中文
            "重要", "紧急", "紧急", "优先", "必须", "截止"
        },
        patterns = {
            "^[Re:][Ff]w:",  -- 回复/转发前缀
            "%[Urgent%]",
            "%[重要%]"
        },
        domains = {}  -- 用户可自定义
    },

    -- 社交通知规则 / Social notification rules
    [_M.CATEGORY.SOCIAL] = {
        keywords = {
            -- English
            "liked your", "commented on", "shared", "invited you",
            "new follower", "connection request", "birthday",
            "linkedin", "twitter", "facebook", "instagram",
            -- 中文
            "赞了", "评论了", "分享了", "邀请你", "新粉丝"
        },
        patterns = {
            "@linkedin.com",
            "@twitter.com",
            "@facebook.com",
            "@instagram.com",
            "@weibo.com",
            "@douyin.com"
        },
        domains = {
            "linkedin.com",
            "twitter.com",
            "facebook.com",
            "instagram.com",
            "weibo.com"
        }
    },

    -- 促销邮件规则 / Promotional email rules
    [_M.CATEGORY.PROMOTIONS] = {
        keywords = {
            -- English
            "sale", "discount", "offer", "deal", "coupon",
            "free shipping", "limited time", "buy now",
            "subscribe", "unsubscribe",
            -- 中文
            "促销", "打折", "优惠", "折扣", "免费",
            "限时", "订阅", "取消订阅"
        },
        patterns = {
            "%[Sale%]",
            "%[Offer%]",
            "%[Deal%]",
            "%[Promo%]",
            "unsubscribe"
        },
        domains = {
            "amazon.com",
            "ebay.com",
            "aliexpress.com",
            "taobao.com",
            "jd.com"
        }
    },

    -- 新闻资讯规则 / News rules
    [_M.CATEGORY.NEWS] = {
        keywords = {
            -- English
            "newsletter", "daily digest", "weekly update",
            "latest news", "headlines",
            -- 中文
            "新闻", "资讯", "日报", "周报", "摘要"
        },
        patterns = {
            "%[Newsletter%]",
            "%[Digest%]",
            "%[News%]"
        },
        domains = {
            "news.example.com",
            "rss.example.com"
        }
    },

    -- 论坛通知规则 / Forum notification rules
    [_M.CATEGORY.FORUMS] = {
        keywords = {
            -- English
            "replied to", "mentioned you", "quote:",
            "new topic", "thread", "post",
            -- 中文
            "回复了", "提到了", "新主题", "帖子"
        },
        patterns = {
            "%[Forum%]",
            "%[Reply%]",
            "%[Post%]"
        },
        domains = {
            "forum.example.com",
            "reddit.com",
            "stackoverflow.com"
        }
    }
}

--------------------------------------------------------------------------------
-- 分类器状态 / Classifier State
--------------------------------------------------------------------------------

-- 用户规则缓存 / User rules cache
local user_rules = {}

-- 分类统计 / Classification statistics
local stats = {
    total_classified = 0,
    by_category = {}
}

-- 初始化统计 / Initialize statistics
for _, cat in pairs(_M.CATEGORY) do
    stats.by_category[cat] = 0
end

--------------------------------------------------------------------------------
-- 工具函数 / Utility Functions
--------------------------------------------------------------------------------

--[[
    字符串模式匹配 / String pattern matching
    @param str string 目标字符串 / Target string
    @param pattern string 模式 / Pattern
    @return boolean 是否匹配 / Match result
]]
local function match_pattern(str, pattern)
    if not str or not pattern then
        return false
    end
    return string.match(string.lower(str), string.lower(pattern)) ~= nil
end

--[[
    多模式匹配 / Multiple pattern matching
    @param str string 目标字符串 / Target string
    @param patterns table 模式列表 / Pattern list
    @return boolean, number 是否匹配, 匹配数量 / Match result, match count
]]
local function match_any_pattern(str, patterns)
    if not str or not patterns then
        return false, 0
    end
    local count = 0
    local str_lower = string.lower(str)
    for _, pattern in ipairs(patterns) do
        if string.match(str_lower, string.lower(pattern)) then
            count = count + 1
        end
    end
    return count > 0, count
end

--[[
    域名提取 / Domain extraction
    @param email string 邮箱地址 / Email address
    @return string 域名 / Domain
]]
local function extract_domain(email)
    if not email then
        return nil
    end
    local domain = string.match(email, "@(.+)")
    return domain
end

--[[
    计算分类得分 / Calculate classification score
    @param category string 类别 / Category
    @param score number 当前得分 / Current score
    @param weight number 权重 / Weight
    @param matched boolean 是否匹配 / Matched
    @return number 新得分 / New score
]]
local function add_score(score, weight, matched)
    if matched then
        return (score or 0) + weight
    end
    return score or 0
end

--------------------------------------------------------------------------------
-- 核心分类函数 / Core Classification Functions
--------------------------------------------------------------------------------

--[[
    分析邮件并返回分类结果 / Analyze email and return classification result
    @param email table 邮件对象 / Email object
        - subject: string 主题 / Subject
        - sender: string 发件人 / Sender
        - body: string 正文 / Body
        - from_email: string 发件人邮箱 / Sender email
    @return string 分类结果 / Classification result
    @return number 置信度 / Confidence (0-100)
    @return table 详细分析 / Detailed analysis
]]
function _M.classify(email)
    if not email then
        return _M.CATEGORY.UNCATEGORIZED, 0, {}
    end

    -- 初始化得分 / Initialize scores
    local scores = {}
    for cat, _ in pairs(_M.CATEGORY) do
        scores[cat] = scores[cat] or 0
    end

    -- 分析结果 / Analysis result
    local analysis = {
        matched_keywords = {},
        matched_patterns = {},
        matched_domains = {},
        sender_matched = false
    }

    -- 合并内置规则和用户规则 / Merge built-in and user rules
    local all_rules = {}
    for cat, rule in pairs(BUILTIN_RULES) do
        all_rules[cat] = {
            keywords = rule.keywords or {},
            patterns = rule.patterns or {},
            domains = rule.domains or {}
        }
    end
    for cat, rule in pairs(user_rules) do
        if all_rules[cat] then
            -- 合并关键词 / Merge keywords
            for _, kw in ipairs(rule.keywords or {}) do
                table.insert(all_rules[cat].keywords, kw)
            end
            -- 合并模式 / Merge patterns
            for _, pt in ipairs(rule.patterns or {}) do
                table.insert(all_rules[cat].patterns, pt)
            end
            -- 合并域名 / Merge domains
            for _, dm in ipairs(rule.domains or {}) do
                table.insert(all_rules[cat].domains, dm)
            end
        else
            -- 新类别，添加到分数表 / New category, add to scores table
            all_rules[cat] = rule
            scores[cat] = 0
        end
    end

    -- 构建分析文本 / Build analysis text
    local text_to_analyze = ""
    text_to_analyze = text_to_analyze .. " " .. (email.subject or "")
    text_to_analyze = text_to_analyze .. " " .. (email.body or "")
    text_to_analyze = text_to_analyze .. " " .. (email.sender or "")
    text_to_analyze = text_to_analyze .. " " .. (email.from_email or "")
    text_to_analyze = string.lower(text_to_analyze)

    -- 提取发件人域名 / Extract sender domain
    local sender_domain = extract_domain(email.from_email)

    -- 对每个类别评分 / Score each category
    for category, rules in pairs(all_rules) do
        -- 关键词匹配 / Keyword matching
        if rules.keywords then
            for _, keyword in ipairs(rules.keywords) do
                if match_pattern(text_to_analyze, keyword) then
                    scores[category] = add_score(scores[category], _M.WEIGHTS.KEYWORD_MATCH, true)
                    table.insert(analysis.matched_keywords, keyword)
                end
            end
        end

        -- 模式匹配 / Pattern matching
        if rules.patterns then
            local matched, count = match_any_pattern(text_to_analyze, rules.patterns)
            if matched then
                scores[category] = add_score(scores[category], _M.WEIGHTS.PATTERN_MATCH * count, true)
            end
        end

        -- 域名匹配 / Domain matching
        if rules.domains and sender_domain then
            for _, domain in ipairs(rules.domains) do
                if match_pattern(sender_domain, domain) then
                    scores[category] = add_score(scores[category], _M.WEIGHTS.DOMAIN_MATCH, true)
                    table.insert(analysis.matched_domains, domain)
                    break
                end
            end
        end
    end

    -- 查找最高分类别 / Find highest scoring category
    local best_category = _M.CATEGORY.UNCATEGORIZED
    local best_score = 0
    for category, score in pairs(scores) do
        if score > best_score then
            best_score = score
            best_category = category
        end
    end

    -- 计算置信度 / Calculate confidence
    local max_possible = 0
    for _, weight in pairs(_M.WEIGHTS) do
        max_possible = max_possible + weight
    end
    local confidence = math.min(100, math.floor((best_score / max_possible) * 100))

    -- 更新统计 / Update statistics
    stats.total_classified = stats.total_classified + 1
    stats.by_category[best_category] = (stats.by_category[best_category] or 0) + 1

    return best_category, confidence, analysis
end

--[[
    批量分类邮件 / Batch classify emails
    @param emails table 邮件列表 / Email list
    @return table 分类结果映射 / Classification result map
        - {email_id = {category, confidence, analysis}, ...}
]]
function _M.batch_classify(emails)
    local results = {}
    for i, email in ipairs(emails or {}) do
        local category, confidence, analysis = _M.classify(email)
        results[i] = {
            category = category,
            confidence = confidence,
            analysis = analysis
        }
    end
    return results
end

--[[
    添加自定义分类规则 / Add custom classification rule
    @param category string 类别 / Category
    @param rule table 规则 / Rule
        - keywords: table 关键词列表 / Keyword list
        - patterns: table 模式列表 / Pattern list
        - domains: table 域名列表 / Domain list
]]
function _M.add_rule(category, rule)
    if not category or not rule then
        return false
    end

    user_rules[category] = user_rules[category] or {
        keywords = {},
        patterns = {},
        domains = {}
    }

    if rule.keywords then
        for _, kw in ipairs(rule.keywords) do
            table.insert(user_rules[category].keywords, kw)
        end
    end

    if rule.patterns then
        for _, pt in ipairs(rule.patterns) do
            table.insert(user_rules[category].patterns, pt)
        end
    end

    if rule.domains then
        for _, dm in ipairs(rule.domains) do
            table.insert(user_rules[category].domains, dm)
        end
    end

    return true
end

--[[
    清除自定义规则 / Clear custom rules
    @param category string 类别（可选）/ Category (optional)
]]
function _M.clear_rules(category)
    if category then
        user_rules[category] = nil
    else
        user_rules = {}
    end
end

--[[
    获取分类统计 / Get classification statistics
    @return table 统计信息 / Statistics
]]
function _M.get_stats()
    return {
        total = stats.total_classified,
        by_category = stats.by_category,
        distribution = _M.calculate_distribution()
    }
end

--[[
    计算分类分布 / Calculate classification distribution
    @return table 分布信息 / Distribution
]]
function _M.calculate_distribution()
    local dist = {}
    for cat, count in pairs(stats.by_category) do
        if stats.total_classified > 0 then
            dist[cat] = math.floor((count / stats.total_classified) * 100)
        else
            dist[cat] = 0
        end
    end
    return dist
end

--[[
    重置统计 / Reset statistics
]]
function _M.reset_stats()
    stats.total_classified = 0
    for cat, _ in pairs(_M.CATEGORY) do
        stats.by_category[cat] = 0
    end
end

--[[
    训练分类器（基于用户反馈）/ Train classifier (based on user feedback)
    @param email table 邮件对象 / Email object
    @param category string 正确类别 / Correct category
]]
function _M.train(email, category)
    if not email or not category then
        return false
    end

    -- 将关键词添加到对应类别 / Add keywords to the correct category
    local keywords = {}
    if email.subject then
        -- 提取关键词（简单实现）/ Extract keywords (simple implementation)
        for word in string.gmatch(email.subject, "%w+") do
            if #word > 3 then
                table.insert(keywords, word)
            end
        end
    end

    if #keywords > 0 then
        _M.add_rule(category, {keywords = keywords})
    end

    return true
end

--[[
    获取类别信息 / Get category information
    @param category string 类别 / Category
    @return table 类别信息 / Category info
]]
function _M.get_category_info(category)
    return {
        name = category,
        priority = _M.PRIORITY[category] or 0,
        description = _M.get_category_description(category)
    }
end

--[[
    获取类别描述 / Get category description
    @param category string 类别 / Category
    @return string 描述 / Description
]]
function _M.get_category_description(category)
    local descriptions = {
        [_M.CATEGORY.IMPORTANT] = "重要邮件 - 需要立即处理的邮件",
        [_M.CATEGORY.SOCIAL] = "社交通知 - 社交媒体和平台通知",
        [_M.CATEGORY.PROMOTIONS] = "促销邮件 - 优惠、折扣和促销信息",
        [_M.CATEGORY.NEWS] = "新闻资讯 - 新闻通讯和定期更新",
        [_M.CATEGORY.FORUMS] = "论坛通知 - 论坛和社区讨论",
        [_M.CATEGORY.SPAM] = "垃圾邮件 - 被识别为垃圾的邮件",
        [_M.CATEGORY.AUTO] = "自动处理 - 系统自动处理的邮件",
        [_M.CATEGORY.UNCATEGORIZED] = "未分类 - 尚未分类的邮件"
    }
    return descriptions[category] or "未知类别"
end

--[[
    获取所有类别 / Get all categories
    @return table 类别列表 / Category list
]]
function _M.get_all_categories()
    local cats = {}
    for cat, _ in pairs(_M.CATEGORY) do
        table.insert(cats, {
            name = cat,
            priority = _M.PRIORITY[cat] or 0,
            description = _M.get_category_description(cat)
        })
    end
    -- 按优先级排序 / Sort by priority
    table.sort(cats, function(a, b)
        return a.priority > b.priority
    end)
    return cats
end

--------------------------------------------------------------------------------
-- 过滤器接口 / Filter Interface
--------------------------------------------------------------------------------

--[[
    创建分类过滤器 / Create classification filter
    @param options table 选项 / Options
        - include: table 要包含的类别 / Categories to include
        - exclude: table 要排除的类别 / Categories to exclude
        - min_confidence: number 最小置信度 / Minimum confidence
    @return function 过滤器函数 / Filter function
]]
function _M.create_filter(options)
    options = options or {}
    local include = options.include or {}
    local exclude = options.exclude or {}
    local min_confidence = options.min_confidence or 0

    return function(email)
        local category, confidence = _M.classify(email)

        -- 检查置信度 / Check confidence
        if confidence < min_confidence then
            return false, category, confidence
        end

        -- 检查排除列表 / Check exclude list
        for _, cat in ipairs(exclude) do
            if category == cat then
                return false, category, confidence
            end
        end

        -- 检查包含列表（如果指定）/ Check include list (if specified)
        if #include > 0 then
            for _, cat in ipairs(include) do
                if category == cat then
                    return true, category, confidence
                end
            end
            return false, category, confidence
        end

        return true, category, confidence
    end
end

--[[
    过滤邮件列表 / Filter email list
    @param emails table 邮件列表 / Email list
    @param options table 过滤选项 / Filter options
    @return table 过滤后的邮件 / Filtered emails
    @return table 未匹配的邮件 / Unmatched emails
]]
function _M.filter_emails(emails, options)
    local filter = _M.create_filter(options)
    local matched = {}
    local unmatched = {}

    for i, email in ipairs(emails or {}) do
        local is_matched, category, confidence = filter(email)
        if is_matched then
            table.insert(matched, {
                index = i,
                email = email,
                category = category,
                confidence = confidence
            })
        else
            table.insert(unmatched, {
                index = i,
                email = email,
                category = category,
                confidence = confidence
            })
        end
    end

    return matched, unmatched
end

--------------------------------------------------------------------------------
-- 模块导出 / Module Export
--------------------------------------------------------------------------------

return _M
