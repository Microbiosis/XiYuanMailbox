--[[
    Mail Security Utilities - Common Helper Functions
    邮件安全工具函数 - 通用辅助函数

    Refactored by: Microbiosis (明微)
]]
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    Get current timestamp
    获取当前时间戳
    @return string ISO format timestamp / ISO格式时间戳
]]
local function get_timestamp()
    return os.date("%Y-%m-%d %H:%M:%S")
end
--[[
    Parse email address from string
    从字符串解析邮箱地址
    @param email_str string Email string / 邮箱字符串
    @return string Email address / 邮箱地址
]]
local function parse_email(email_str)
    if not email_str then return nil end
    local email = email_str:match("<(.+)>") or email_str
    return email:match("^%s*(.-)%s*$")
end
--[[
    Extract domain from email address
    从邮箱地址提取域名
    @param email string Email address / 邮箱地址
    @return string Domain / 域名
]]
local function extract_domain(email)
    if not email then return nil end
    return email:match("@(.+)")
end
--[[
    Normalize domain (lowercase, remove www)
    标准化域名（小写、移除www）
    @param domain string Domain / 域名
    @return string Normalized domain / 标准化域名
]]
local function normalize_domain(domain)
    if not domain then return nil end
    return string.lower(domain):gsub("^www%.", "")
end
--[[
    Check if string contains pattern
    检查字符串是否包含模式
    @param str string String to check / 要检查的字符串
    @param pattern string Pattern / 模式
    @return boolean Contains / 是否包含
]]
local function contains(str, pattern)
    if not str or not pattern then return false end
    return string.find(string.lower(str), string.lower(pattern), 1, true) ~= nil
end
--[[
    Extract URLs from text
    从文本中提取URL
    @param text string Text containing URLs / 包含URL的文本
    @return table List of URLs / URL列表
]]
local function extract_urls(text)
    if not text then return {} end
    local urls = {}
    local pattern = "https?://[^%s<>\"\']+"
    for url in string.gmatch(text, pattern) do
        table.insert(urls, url)
    end
    return urls
end
--[[
    Extract domain from URL
    从URL提取域名
    @param url string URL / URL
    @return string Domain / 域名
]]
local function extract_url_domain(url)
    if not url then return nil end
    local domain = url:match("https?://([^/%s]+)")
    if domain then
        domain = domain:gsub(":%d+$", "")  -- Remove port / 移除端口
    end
    return domain
end
--[[
    Calculate string similarity (simple Levenshtein-like)
    计算字符串相似度（简单类Levenshtein）
    @param s1 string First string / 第一个字符串
    @param s2 string Second string / 第二个字符串
    @return number Similarity score (0-1) / 相似度分数(0-1)
]]
local function string_similarity(s1, s2)
    if not s1 or not s2 then return 0 end
    s1 = string.lower(s1)
    s2 = string.lower(s2)

    if s1 == s2 then return 1 end

    local len1 = #s1
    local len2 = #s2
    if len1 == 0 or len2 == 0 then return 0 end

    -- Simple character overlap ratio / 简单字符重叠率
    local matches = 0
    local s2_copy = s2
    for i = 1, len1 do
        local c = s1:sub(i, i)
        local pos = s2_copy:find(c, 1, true)
        if pos then
            matches = matches + 1
            s2_copy = s2_copy:sub(1, pos - 1) .. s2_copy:sub(pos + 1)
        end
    end

    return (2 * matches) / (len1 + len2)
end
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    get_timestamp = get_timestamp,
    parse_email = parse_email,
    extract_domain = extract_domain,
    normalize_domain = normalize_domain,
    contains = contains,
    extract_urls = extract_urls,
    extract_url_domain = extract_url_domain,
    string_similarity = string_similarity
}

return _M