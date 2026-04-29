--- 补丁: B-004 搜索特殊字符转义
--- 文件: src/service/xiyuan_search/escape.lua
--- 修复: 自动转义正则特殊字符

local M = {}

--- 正则特殊字符表
local META_CHARS = {
    ["^"] = "\\^",
    ["$"] = "\\$",
    ["("] = "\\(",
    [")"] = "\\)",
    ["["] = "\\[",
    ["]"] = "\\]",
    ["{"] = "\\{",
    ["}"] = "\\}",
    ["."] = "\\.",
    ["*"] = "\\*",
    ["+"] = "\\+",
    ["?"] = "\\?",
    ["-"] = "\\-",
    ["|"] = "\\|",
    ["\\"] = "\\\\",
    ["/"] = "\\/",
}

--- 转义字符串中的正则特殊字符
-- @param s string 原始字符串
-- @return string 转义后的字符串
function M.escape_pattern(s)
    if type(s) ~= "string" then
        return ""
    end

    return (s:gsub("[%^$%(%)%[%]%{%}%*%+%?%-|\\/%]", function(c)
        return META_CHARS[c] or c
    end))
end

--- 转义用户输入用于 LIKE 查询
-- @param s string 原始字符串
-- @return string 转义后的字符串
function M.escape_like(s)
    if type(s) ~= "string" then
        return ""
    end

    -- SQL LIKE 特殊字符: % _ \
    return (s:gsub("[%%\\_]", function(c)
        return "\\" .. c
    end))
end

--- 转义用于 IMAP SEARCH
-- @param s string 原始字符串
-- @return string 转义后的字符串
function M.escape_imap(s)
    if type(s) ~= "string" then
        return ""
    end

    -- IMAP 搜索需要转义引号和反斜杠
    return (s:gsub("[\\\"]", function(c)
        return "\\" .. c
    end))
end

--- 解析搜索语法
-- @param query string 搜索查询
-- @return table 解析结果
function M.parse_query(query)
    if type(query) ~= "string" then
        return { raw = query, terms = {} }
    end

    local result = {
        raw = query,
        terms = {},
        criteria = {},
        exact = false,
    }

    -- 解析搜索操作符
    local operators = {
        "from:", "to:", "subject:", "body:", "cc:", "bcc:",
        "has:", "is:", "after:", "before:", "since:",
        "larger:", "smaller:", "filename:"
    }

    local remaining = query
    for _, op in ipairs(operators) do
        local value = remaining:match(op .. "([^%s]+)")
        if value then
            table.insert(result.criteria, {
                operator = op:gsub(":", ""),
                value = value,
                escaped = M.escape_imap(value)
            })
            remaining = remaining:gsub(op .. "[^%s]+%s*", "")
        end
    end

    -- 剩余部分作为普通搜索词
    remaining = remaining:gsub("^%s+", ""):gsub("%s+$", "")
    if remaining ~= "" then
        result.terms = {
            raw = remaining,
            escaped = M.escape_pattern(remaining),
            like = M.escape_like(remaining),
            imap = M.escape_imap(remaining)
        }
    end

    -- 检查精确匹配
    if query:match('"[^"]+"') then
        result.exact = true
        result.terms.exact = query:match('"([^"]+)"')
    end

    return result
end

--- 构建 IMAP SEARCH 命令
-- @param query string 搜索查询
-- @return string IMAP SEARCH 命令
function M.build_imap_search(query)
    local parsed = M.parse_query(query)

    local parts = {}

    -- 添加标准条件
    for _, crit in ipairs(parsed.criteria) do
        if crit.operator == "from" then
            table.insert(parts, string.format('FROM "%s"', crit.escaped))
        elseif crit.operator == "to" then
            table.insert(parts, string.format('TO "%s"', crit.escaped))
        elseif crit.operator == "subject" then
            table.insert(parts, string.format('SUBJECT "%s"', crit.escaped))
        elseif crit.operator == "body" then
            table.insert(parts, string.format('BODY "%s"', crit.escaped))
        elseif crit.operator == "has" and crit.value == "attachment" then
            table.insert(parts, 'KEYWORD $HasAttachment')
        elseif crit.operator == "is" then
            if crit.value == "unread" then
                table.insert(parts, "UNSEEN")
            elseif crit.value == "read" then
                table.insert(parts, "SEEN")
            elseif crit.value == "flagged" then
                table.insert(parts, "FLAGGED")
            end
        end
    end

    -- 添加全文搜索
    if parsed.terms.imap then
        table.insert(parts, string.format('TEXT "%s"', parsed.terms.imap))
    end

    if #parts == 0 then
        return "ALL"
    end

    return table.concat(parts, " ")
end

--- 验证搜索词是否包含危险模式
-- @param query string 搜索查询
-- @return boolean, string 安全性和警告信息
function M.validate_query(query)
    if type(query) ~= "string" then
        return false, "无效的查询类型"
    end

    -- 检查空查询
    if query:gsub("%s+", "") == "" then
        return false, "查询不能为空"
    end

    -- 检查超长查询
    if #query > 1000 then
        return false, "查询过长（最大 1000 字符）"
    end

    -- 检查潜在的 ReDoS 模式（重复的特殊字符）
    if query:match("[%*%+%?].*[%*%+%?]") then
        return false, "查询包含可能导致性能问题的模式"
    end

    return true, nil
end

return M
