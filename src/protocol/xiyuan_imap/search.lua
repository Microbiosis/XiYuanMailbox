--[[
  xiyuan_imap/search.lua - IMAP 搜索命令

  提供 IMAP SEARCH 命令的构建和执行
]]

local Search = {}
Search.__index = Search

-- 搜索键
local SEARCH_KEYS = {
    -- 基础键
    ALL = "ALL",
    ANSWERED = "ANSWERED",
    DELETED = "DELETED",
    DRAFT = "DRAFT",
    FLAGGED = "FLAGGED",
    SEEN = "SEEN",
    RECENT = "RECENT",
    NEW = "NEW",
    OLD = "OLD",
    UNANSWERED = "UNANSWERED",
    UNDELETED = "UNDELETED",
    UNFLAGGED = "UNFLAGGED",
    UNSEEN = "UNSEEN",

    -- 关键词搜索
    BCC = "BCC",
    CC = "CC",
    FROM = "FROM",
    SUBJECT = "SUBJECT",
    TEXT = "TEXT",
    TO = "TO",

    -- 标题搜索
    BODY = "BODY",
    KEYWORD = "KEYWORD",
    UNKEYWORD = "UNKEYWORD",

    -- 尺寸搜索
    LARGER = "LARGER",
    SMALLER = "SMALLER",

    -- 日期搜索
    BEFORE = "BEFORE",
    ON = "ON",
    SINCE = "SINCE",
    SENTBEFORE = "SENTBEFORE",
    SENTON = "SENTON",
    SENTSINCE = "SENTSINCE",

    -- 序列号搜索
    UID = "UID",
    SEQUENCE_NUMBER = "",
}

-- 创建搜索对象
function Search.new(client)
    local self = setmetatable({}, Search)

    self.client = client
    self.criteria = {}
    self.charset = "UTF-8"
    self.return_options = {}

    return self
end

-- 设置字符集
function Search:set_charset(charset)
    self.charset = charset or "UTF-8"
    return self
end

-- 添加返回选项
function Search:add_return_option(option)
    table.insert(self.return_options, option)
    return self
end

-- 添加搜索条件
function Search:add(criteria, value)
    if type(criteria) == "table" then
        for _, c in ipairs(criteria) do
            table.insert(self.criteria, c)
        end
    else
        table.insert(self.criteria, criteria)
        if value then
            table.insert(self.criteria, value)
        end
    end
    return self
end

-- 基础条件方法
function Search:all()
    return self:add("ALL")
end

function Search:answered()
    return self:add("ANSWERED")
end

function Search:deleted()
    return self:add("DELETED")
end

function Search:draft()
    return self:add("DRAFT")
end

function Search:flagged()
    return self:add("FLAGGED")
end

function Search:seen()
    return self:add("SEEN")
end

function Search:unseen()
    return self:add("UNSEEN")
end

function Search:recent()
    return self:add("RECENT")
end

function Search:new()
    return self:add("NEW")
end

-- 地址搜索
function Search:from(address)
    return self:add("FROM", self:_quote(address))
end

function Search:to(address)
    return self:add("TO", self:_quote(address))
end

function Search:cc(address)
    return self:add("CC", self:_quote(address))
end

function Search:bcc(address)
    return self:add("BCC", self:_quote(address))
end

-- 内容搜索
function Search:subject(text)
    return self:add("SUBJECT", self:_quote(text))
end

function Search:body(text)
    return self:add("BODY", self:_quote(text))
end

function Search:text(text)
    return self:add("TEXT", self:_quote(text))
end

-- 标志搜索
function Search:keyword(flag)
    return self:add("KEYWORD", flag)
end

function Search:unkeyword(flag)
    return self:add("UNKEYWORD", flag)
end

-- 尺寸搜索
function Search:larger(size)
    return self:add("LARGER", tostring(size))
end

function Search:smaller(size)
    return self:add("SMALLER", tostring(size))
end

-- 日期搜索
function Search:before(date)
    return self:add("BEFORE", self:_format_date(date))
end

function Search:on(date)
    return self:add("ON", self:_format_date(date))
end

function Search:since(date)
    return self:add("SINCE", self:_format_date(date))
end

function Search:sent_before(date)
    return self:add("SENTBEFORE", self:_format_date(date))
end

function Search:sent_on(date)
    return self:add("SENTON", self:_format_date(date))
end

function Search:sent_since(date)
    return self:add("SENTSINCE", self:_format_date(date))
end

-- UID 搜索
function Search:uid(range)
    if type(range) == "table" then
        return self:add("UID", range[1] .. ":" .. range[2])
    end
    return self:add("UID", tostring(range))
end

-- 序列号搜索
function Search:seqnum(range)
    if type(range) == "table" then
        return self:add(range[1] .. ":" .. range[2])
    end
    return self:add(tostring(range))
end

-- 逻辑组合
function Search:and_()
    return self:add("AND")
end

function Search:or_()
    return self:add("OR")
end

function Search:not_()
    return self:add("NOT")
end

function Search:or_not(key, value)
    return self:add("OR", "NOT", key, value)
end

-- Gmail 特定搜索
function Search:is_unread()
    return self:unseen()
end

function Search:is_starred()
    return self:keyword("\\Starred")
end

function Search:has_attachment()
    -- 需要检查 Content-Disposition
    return self:add("KEYWORD", "\\Attachment")
end

function Search:has_flags(flags)
    local result = self
    for _, flag in ipairs(flags) do
        result = result:add("KEYWORD", flag)
    end
    return result
end

function Search:is_from_me()
    -- 需要根据账户地址判断
    return self:add("FROM", "me")
end

-- 便捷方法
function Search:unread()
    return self:unseen()
end

function Search:read()
    return self:seen()
end

function Search:with_flag(flag)
    return self:keyword(flag)
end

function Search:without_flag(flag)
    return self:unkeyword(flag)
end

-- 日期范围
function Search:date_range(start_date, end_date)
    if start_date then
        self:since(start_date)
    end
    if end_date then
        self:before(end_date)
    end
    return self
end

function Search:sent_date_range(start_date, end_date)
    if start_date then
        self:sent_since(start_date)
    end
    if end_date then
        self:sent_before(end_date)
    end
    return self
end

-- 高级搜索
function Search:older_than(seconds)
    return self:add("OLDER", tostring(seconds))
end

function Search:younger_than(seconds)
    return self:add("YOUNGER", tostring(seconds))
end

function Search:modseq(modseq)
    return self:add("MODSEQ", tostring(modseq))
end

-- Gmail 搜索语法支持
function Search:gmail_query(query)
    -- 转换 Gmail 搜索语法为 IMAP SEARCH
    query = query:gsub("from:", "FROM ")
    query = query:gsub("to:", "TO ")
    query = query:gsub("subject:", "SUBJECT ")
    query = query:gsub("label:", "LABEL ")
    query = query:gsub("has:", "KEYWORD ")
    query = query:gsub("is:", "")
    query = query:gsub("in:", "")
    query = query:gsub("-", "NOT ")

    for word in query:gmatch("[^%s]+") do
        if word:upper() == "IS" then
            -- 跳过
        elseif word:upper() == "READ" then
            self:seen()
        elseif word:upper() == "UNREAD" then
            self:unseen()
        elseif word:upper() == "STARRED" then
            self:keyword("\\Starred")
        elseif word:upper() == "UNSTARRED" then
            self:unkeyword("\\Starred")
        elseif word:upper() == "IMPORTANT" then
            self:keyword("\\Important")
        elseif word:upper() == "CHAT" then
            self:add("KEYWORD", "\\Chat")
        else
            self:add(word)
        end
    end

    return self
end

-- 格式化日期
function Search:_format_date(date)
    if type(date) == "number" then
        -- 时间戳
        date = os.date("*t", date)
    end

    if type(date) == "table" then
        -- os.date 表
        return string.format("%02d-%s-%d",
            date.day,
            self:_month_name(date.month),
            date.year
        )
    end

    return tostring(date)
end

function Search:_month_name(month)
    local months = {
        "Jan", "Feb", "Mar", "Apr", "May", "Jun",
        "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
    }
    return months[month] or "Jan"
end

-- 转义引号
function Search:_quote(str)
    if not str then
        return ""
    end

    -- 如果包含空格或引号，需要引号
    if str:match("[%s\"']") then
        return '"' .. str:gsub('"', '\\"') .. '"'
    end

    return str
end

-- 构建搜索字符串
function Search:build()
    local parts = {}

    -- CHARSET
    if self.charset ~= "UTF-8" then
        table.insert(parts, "CHARSET " .. self.charset)
    end

    -- RETURN 选项
    if #self.return_options > 0 then
        table.insert(parts, "RETURN (" .. table.concat(self.return_options, " ") .. ")")
    end

    -- 搜索条件
    table.insert(parts, table.concat(self.criteria, " "))

    return table.concat(parts, " ")
end

-- 执行搜索
function Search:execute()
    if not self.client then
        return nil, "No client"
    end

    if #self.criteria == 0 then
        return {}, "No search criteria"
    end

    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("UID SEARCH", { self:build() })

    local ok, response = self.client:send_command(cmd)

    if ok then
        return self:_parse_search_response(response)
    end

    return nil, response
end

function Search:_parse_search_response(response)
    local uids = {}

    -- 解析 SEARCH 响应
    -- 格式: * SEARCH 1 2 3 4
    for uid in response:gmatch("*%s+SEARCH%s+([%d%s]+)") do
        for num in uid:gmatch("%d+") do
            table.insert(uids, tonumber(num))
        end
    end

    -- 处理多行响应
    if #uids == 0 then
        for uid in response:gmatch("%s+(%d+)%s*$") do
            table.insert(uids, tonumber(uid))
        end
    end

    return uids
end

-- 统计搜索结果
function Search:count()
    local results, err = self:execute()

    if results then
        return #results
    end

    return 0, err
end

Search.KEYS = SEARCH_KEYS

return Search
