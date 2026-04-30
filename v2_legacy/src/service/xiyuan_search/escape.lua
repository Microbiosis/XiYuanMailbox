--[[
  xiyuan_search/escape.lua - 搜索特殊字符转义

  处理搜索查询中的特殊字符，防止注入和错误
]]

local xiyuan_search_escape = {
    version = "2.0.0",
}

-- 搜索操作符（需要特殊处理）
local SEARCH_OPERATORS = {
    ALL = "ALL",
    ANSWERED = "ANSWERED",
    BCC = "BCC",
    BEFORE = "BEFORE",
    BODY = "BODY",
    CC = "CC",
    DELETED = "DELETED",
    DRAFT = "DRAFT",
    FLAGGED = "FLAGGED",
    FROM = "FROM",
    HEADER = "HEADER",
    KEYWORD = "KEYWORD",
    LARGER = "LARGER",
    NEW = "NEW",
    NOT = "NOT",
    OLD = "OLD",
    ON = "ON",
    OR = "OR",
    RECENT = "RECENT",
    SEEN = "SEEN",
    SENTBEFORE = "SENTBEFORE",
    SENTON = "SENTON",
    SINCE = "SINCE",
    SMALLER = "SMALLER",
    SUBJECT = "SUBJECT",
    TEXT = "TEXT",
    TO = "TO",
    UID = "UID",
    UNANSWERED = "UNANSWERED",
    UNDELETED = "UNDELETED",
    UNDRAFT = "UNDRAFT",
    UNFLAGGED = "UNFLAGGED",
    UNKEYWORD = "UNKEYWORD",
    UNSEEN = "UNSEEN",
}

-- 需要转义的 IMAP 特殊字符
local IMAP_SPECIAL_CHARS = {
    ["\\"] = "\\\\",  -- 反斜杠
    ['"'] = '\\"',    -- 双引号
    ["("] = "\\(",    -- 左括号
    [")"] = "\\)",    -- 右括号
    [" "] = " ",      -- 空格（保留）
    ["%"] = "\\%",   -- 通配符
    ["*"] = "\\*",    -- 通配符
    ["["] = "\\[",   -- 左方括号
    ["]"] = "\\]",    -- 右方括号
}

-- 转义 IMAP 搜索字符串
-- @param str string 原始字符串
-- @return string 转义后的字符串
function xiyuan_search_escape.escape_imap(str)
    if type(str) ~= "string" then
        return ""
    end

    local result = {}
    for i = 1, #str do
        local char = str:sub(i, i)
        local escaped = IMAP_SPECIAL_CHARS[char]
        if escaped then
            table.insert(result, escaped)
        else
            table.insert(result, char)
        end
    end

    return table.concat(result)
end

-- 转义正则表达式特殊字符
-- @param str string 原始字符串
-- @return string 转义后的字符串
function xiyuan_search_escape.escape_regex(str)
    if type(str) ~= "string" then
        return ""
    end

    local special_chars = {
        ["^"] = "%^",
        ["$"] = "%$",
        ["("] = "%(",
        [")"] = "%)",
        ["%"] = "%%",
        ["."] = "%.",
        ["["] = "%[",
        ["]"] = "%]",
        ["*"] = "%*",
        ["+"] = "%+",
        ["-"] = "%-",
        ["?"] = "%?",
        ["\0"] = "",
    }

    local result = {}
    for i = 1, #str do
        local char = str:sub(i, i)
        local escaped = special_chars[char]
        if escaped then
            table.insert(result, escaped)
        else
            table.insert(result, char)
        end
    end

    return table.concat(result)
end

-- 转义 SQL 特殊字符（用于本地搜索）
-- @param str string 原始字符串
-- @return string 转义后的字符串
function xiyuan_search_escape.escape_sql(str)
    if type(str) ~= "string" then
        return ""
    end

    return str:gsub("'", "''")
        :gsub("\\", "\\\\")
        :gsub("\0", "")
end

-- 转义 HTML 特殊字符（用于搜索结果展示）
-- @param str string 原始字符串
-- @return string 转义后的字符串
function xiyuan_search_escape.escape_html(str)
    if type(str) ~= "string" then
        return ""
    end

    local html_escape = {
        ["&"] = "&amp;",
        ["<"] = "&lt;",
        [">"] = "&gt;",
        ['"'] = "&quot;",
        ["'"] = "&#39;",
    }

    return str:gsub("[&<>\"']", function(c)
        return html_escape[c] or c
    end)
end

-- 规范化搜索字符串（去除多余空格）
-- @param str string 原始字符串
-- @return string 规范化后的字符串
function xiyuan_search_escape.normalize(str)
    if type(str) ~= "string" then
        return ""
    end

    -- 去除首尾空格
    str = str:match("^%s*(.-)%s*$")

    -- 将多个空格替换为单个空格
    str = str:gsub("%s+", " ")

    return str
end

-- 验证搜索关键字
-- @param str string 搜索字符串
-- @return boolean 是否有效
function xiyuan_search_escape.validate(str)
    if type(str) ~= "string" or #str == 0 then
        return false
    end

    -- 检查长度限制
    if #str > 1000 then
        return false
    end

    -- 检查是否包含控制字符
    if str:match("[%c]") then
        return false
    end

    return true
end

-- 构建 IMAP 搜索命令
-- @param criteria table 搜索条件
-- @return string IMAP 搜索命令
function xiyuan_search_escape.build_imap_search(criteria)
    local parts = {}

    for key, value in pairs(criteria) do
        local op = SEARCH_OPERATORS[key:upper()]
        if op then
            if type(value) == "boolean" then
                if value then
                    table.insert(parts, op)
                end
            elseif value then
                local escaped = xiyuan_search_escape.escape_imap(tostring(value))
                table.insert(parts, op .. " " .. escaped)
            end
        end
    end

    return "SEARCH " .. table.concat(parts, " ")
end

xiyuan_search_escape.OPERATORS = SEARCH_OPERATORS

return xiyuan_search_escape
