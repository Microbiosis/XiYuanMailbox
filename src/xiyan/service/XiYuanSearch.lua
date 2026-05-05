--[[
XiYuanSearch - XiYuan Mailbox 搜索服务

汐源邮箱 - 潮汐之源，连接无限

提供邮件搜索、全文检索、搜索建议等功能。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanSearch = {}
XiYuanSearch.__index = XiYuanSearch

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 搜索操作符
local OPERATOR = {
    AND = "AND",
    OR = "OR",
    NOT = "NOT",
    ALL = "ALL",
}

--- 搜索字段
local FIELD = {
    FROM = "FROM",
    TO = "TO",
    CC = "CC",
    BCC = "BCC",
    SUBJECT = "SUBJECT",
    BODY = "BODY",
    TEXT = "TEXT",
    HEADER = "HEADER",
    FLAGS = "FLAGS",
    UID = "UID",
    FLAGGED = "FLAGGED",
    UNFLAGGED = "UNFLAGGED",
    SEEN = "SEEN",
    UNSEEN = "UNSEEN",
    ANSWERED = "ANSWERED",
    UNANSWERED = "UNANSWERED",
    DRAFT = "DRAFT",
    UNDRAFT = "UNDRAFT",
    BEFORE = "BEFORE",
    SINCE = "SINCE",
    ON = "ON",
    SENTBEFORE = "SENTBEFORE",
    SENTSINCE = "SENTSINCE",
    SMALLER = "SMALLER",
    LARGER = "LARGER",
    KEYWORD = "KEYWORD",
}

--- 搜索排序
local SORT = {
    DATE = "DATE",
    SUBJECT = "SUBJECT",
    FROM = "FROM",
    TO = "TO",
    SIZE = "SIZE",
    CC = "CC",
}

--- 排序方向
local DIRECTION = {
    ASC = "ASC",
    DESC = "DESC",
}

--- 默认配置
local DEFAULTS = {
    use_index = true,          -- 使用全文索引
    index_engine = nil,         -- XiYuanIndex 实例
    default_folder = "INBOX",  -- 默认搜索文件夹
    max_results = 1000,        -- 最大结果数
    timeout = 30,              -- 超时 (秒)
    fuzzy_search = false,      -- 模糊搜索
    highlight = true,          -- 高亮匹配
    snippet_length = 200,      -- 摘要长度
}

------------------------------------------------------------------------------
-- XiYuanSearch 实现
------------------------------------------------------------------------------

--- 创建搜索实例 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanSearch 搜索实例 @en Create new instance
function XiYuanSearch.new(options)
    local self = setmetatable({}, XiYuanSearch)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 账户
    self._account = nil

    -- 搜索历史
    self._history = {}
    self._max_history = 50

    return self
end

------------------------------------------------------------------------------
-- 基础配置
------------------------------------------------------------------------------

--- 设置账户 @en Set account
-- @tparam XiYuanAccount account 账户
-- @treturn XiYuanSearch 自身
function XiYuanSearch:set_account(account)
    self._account = account
    return self
end

--- 设置索引引擎 @en Set search index engine
-- @tparam table index XiYuanIndex 实例
-- @treturn XiYuanSearch 自身
function XiYuanSearch:set_index(index)
    self._options.index_engine = index
    return self
end

--- 获取配置 @en Get search options
-- @treturn table 配置
function XiYuanSearch:get_options()
    return self._options
end

------------------------------------------------------------------------------
-- 搜索操作
------------------------------------------------------------------------------

--- 搜索邮件 @en Search emails
-- @tparam table query 搜索查询
-- @tparam[opt] table options 搜索选项
-- @tparam[opt] function callback 回调函数
-- @treturn table|nil 搜索结果
-- @treturn string|nil 错误信息
function XiYuanSearch:search(query, options, callback)
    options = options or {}

    if callback then
        local co = coroutine.create(function()
            local results, err = self:_do_search(query, options)
            callback(results, err)
        end)
        coroutine.resume(co)
    else
        return self:_do_search(query, options)
    end
end

--- 执行搜索
-- @function _do_search
-- @local
-- @tparam table query 搜索查询
-- @tparam table options 搜索选项
-- @treturn table|nil 搜索结果
-- @treturn string|nil 错误信息
--- 执行搜索 @en Perform search operation
-- @tparam table query 查询
-- @tparam table options 选项
-- @treturn table 结果
function XiYuanSearch:_do_search(query, options)
    if not self._account then
        return nil, "account not set"
    end

    local folder = options.folder or self._options.default_folder
    local use_index = self._options.use_index and self._options.index_engine

    local results

    -- 决定搜索方式
    if use_index and query.type == "fulltext" then
        -- 使用全文索引
        results = self:_search_index(query, options)
    else
        -- 使用 IMAP 搜索
        results = self:_search_imap(query, options)
    end

    if not results then
        return nil, "search failed"
    end

    -- 排序
    if options.sort then
        results = self:_sort_results(results, options.sort, options.direction)
    end

    -- 限制结果数
    local max = options.max_results or self._options.max_results
    if #results > max then
        results = {table.unpack(results, 1, max)}
    end

    -- 添加高亮和摘要
    if self._options.highlight then
        results = self:_add_snippets(results, query)
    end

    -- 添加到历史
    self:_add_to_history(query)

    return results
end

--- IMAP 搜索
-- @function _search_imap
-- @local
-- @tparam table query 搜索查询
-- @tparam table options 搜索选项
-- @treturn table|nil 搜索结果
--- IMAP 搜索 @en Search via IMAP
-- @tparam table query 查询
-- @tparam table options 选项
-- @treturn table 结果
function XiYuanSearch:_search_imap(query, options)
    local folder = options.folder or self._options.default_folder

    -- 构建 IMAP 搜索条件
    local criteria = self:_build_criteria(query)

    -- 执行搜索
    local messages, err = self._account:list_messages(folder, criteria)
    if not messages then
        return nil, err
    end

    -- 转换为搜索结果格式
    local results = {}
    for _, msg in ipairs(messages) do
        table.insert(results, {
            uid = msg.uid,
            folder = folder,
            from = msg.from,
            to = msg.to,
            cc = msg.cc,
            subject = msg.subject,
            date = msg.date,
            flags = msg.flags,
            size = msg.size,
            snippet = nil,
            score = 1.0,
        })
    end

    return results
end

--- 索引搜索
-- @function _search_index
-- @local
-- @tparam table query 搜索查询
-- @tparam table options 搜索选项
-- @treturn table|nil 搜索结果
--- 索引搜索 @en Search via index
-- @tparam table query 查询
-- @tparam table options 选项
-- @treturn table 结果
function XiYuanSearch:_search_index(query, options)
    local folder = options.folder or nil

    local index_results, err = self._options.index_engine:search(
        query.text,
        {
            folder = folder,
            fuzzy = self._options.fuzzy_search,
            limit = options.max_results or self._options.max_results,
            offset = options.offset or 0,
        }
    )

    if not index_results then
        return nil, err
    end

    -- 转换结果
    local results = {}
    for _, result in ipairs(index_results) do
        table.insert(results, {
            uid = result.uid,
            folder = result.folder,
            from = result.from,
            to = result.to,
            subject = result.subject,
            date = result.date,
            flags = result.flags,
            size = result.size,
            snippet = result.snippet or result.excerpt,
            score = result.score or result.rank,
        })
    end

    return results
end

--- 构建 IMAP 搜索条件
-- @function _build_criteria
-- @local
-- @tparam table query 搜索查询
-- @treturn string 搜索条件
--- 构建搜索条件 @en Build search criteria
-- @tparam table query 查询
-- @treturn table 搜索条件
function XiYuanSearch:_build_criteria(query)
    local criteria = {}

    if query.type == "simple" then
        -- 简单文本搜索
        local text = query.text
        if text then
            if self._options.fuzzy_search then
                -- 模糊搜索使用 TEXT
                table.insert(criteria, "TEXT " .. self:_escape_text(text))
            else
                -- 精确搜索
                table.insert(criteria, "OR SUBJECT " .. self:_escape_text(text))
                table.insert(criteria, "OR FROM " .. self:_escape_text(text))
                table.insert(criteria, "OR TO " .. self:_escape_text(text))
            end
        end
    elseif query.type == "structured" then
        -- 结构化搜索
        if query.from then
            table.insert(criteria, "FROM " .. self:_escape_text(query.from))
        end

        if query.to then
            table.insert(criteria, "TO " .. self:_escape_text(query.to))
        end

        if query.cc then
            table.insert(criteria, "CC " .. self:_escape_text(query.cc))
        end

        if query.subject then
            table.insert(criteria, "SUBJECT " .. self:_escape_text(query.subject))
        end

        if query.body then
            table.insert(criteria, "BODY " .. self:_escape_text(query.body))
        end

        if query.text then
            table.insert(criteria, "TEXT " .. self:_escape_text(query.text))
        end

        -- 日期条件
        if query.before then
            table.insert(criteria, "BEFORE " .. self:_format_date(query.before))
        end

        if query.since then
            table.insert(criteria, "SINCE " .. self:_format_date(query.since))
        end

        if query.on then
            table.insert(criteria, "ON " .. self:_format_date(query.on))
        end

        -- 大小条件
        if query.larger_than then
            table.insert(criteria, "LARGER " .. tostring(query.larger_than))
        end

        if query.smaller_than then
            table.insert(criteria, "SMALLER " .. tostring(query.smaller_than))
        end

        -- 标志条件
        if query.unseen then
            table.insert(criteria, "UNSEEN")
        end

        if query.flagged then
            table.insert(criteria, "FLAGGED")
        end

        if query.answered then
            table.insert(criteria, "ANSWERED")
        end

        if query.draft then
            table.insert(criteria, "DRAFT")
        end

        -- UID 范围
        if query.uid_range then
            table.insert(criteria, "UID " .. query.uid_range)
        end
    end

    -- 组合条件
    if #criteria == 0 then
        return "ALL"
    end

    -- 使用 AND 连接多个条件
    if #criteria > 1 then
        local combined = criteria[1]
        for i = 2, #criteria do
            combined = combined .. " " .. OPERATOR.AND .. " " .. criteria[i]
        end
        return combined
    end

    return criteria[1]
end

--- 转义搜索文本
--- 转义文本 @en Escape text for search
-- @tparam string text 文本
-- @treturn string 转义后的文本
function XiYuanSearch:_escape_text(text)
    -- IMAP 搜索需要转义特殊字符
    text = text:gsub("[\\()\"]", function(c)
        return "\\" .. c
    end)
    return text
end

--- 格式化日期
--- 格式化日期 @en Format date for search
-- @tparam table date 日期
-- @treturn string 格式化后的日期
function XiYuanSearch:_format_date(date)
    if type(date) == "number" then
        -- 时间戳
        date = os.date("*t", date)
    elseif type(date) == "string" then
        -- ISO 格式
        local y, m, d = date:match("(%d+)-(%d+)-(%d+)")
        if y then
            date = {year = tonumber(y), month = tonumber(m), day = tonumber(d)}
        end
    end

    if type(date) == "table" then
        return os.date("%d-%b-%Y", os.time(date))
    end

    return date or "01-Jan-1970"
end

------------------------------------------------------------------------------
-- 搜索建议
------------------------------------------------------------------------------

--- 获取搜索建议
-- @function suggest
-- @tparam string query 搜索文本
-- @tparam[opt] number limit 最大建议数
-- @treturn table 建议列表
--- 搜索建议 @en Get search suggestions
-- @tparam string query 查询
-- @tparam number limit 限制
-- @treturn table 建议
function XiYuanSearch:suggest(query, limit)
    limit = limit or 5
    local suggestions = {}

    -- 从历史中获取
    for i = #self._history, 1, -1 do
        local item = self._history[i]
        if item.text and item.text:lower():find(query:lower(), 1, true) then
            table.insert(suggestions, {
                type = "history",
                text = item.text,
                display = item.text,
            })
            if #suggestions >= limit then
                break
            end
        end
    end

    -- 添加索引建议
    if self._options.index_engine then
        local index_suggestions = self._options.index_engine:suggest(query, limit - #suggestions)
        if index_suggestions then
            for _, s in ipairs(index_suggestions) do
                table.insert(suggestions, {
                    type = "suggestion",
                    text = s.text,
                    display = s.text,
                })
            end
        end
    end

    return suggestions
end

--- 获取搜索历史
-- @function get_history
-- @tparam[opt] number limit 最大条目数
-- @treturn table 历史列表
--- 获取搜索历史 @en Get search history
-- @tparam number limit 限制
-- @treturn table 历史记录
function XiYuanSearch:get_history(limit)
    limit = limit or self._max_history
    return {table.unpack(self._history, 1, math.min(#self._history, limit))}
end

--- 清空搜索历史
-- @function clear_history
--- 清空历史 @en Clear search history
function XiYuanSearch:clear_history()
    self._history = {}
end

--- 添加到历史
--- 添加到历史 @en Add query to history
-- @tparam string query 查询
function XiYuanSearch:_add_to_history(query)
    local item = {
        type = query.type or "simple",
        text = query.text,
        from = query.from,
        to = query.to,
        subject = query.subject,
        before = query.before,
        since = query.since,
        timestamp = os.time(),
    }

    -- 检查是否已存在
    for i, h in ipairs(self._history) do
        if h.text == item.text then
            -- 移到最后
            table.remove(self._history, i)
            break
        end
    end

    table.insert(self._history, item)

    -- 限制历史长度
    while #self._history > self._max_history do
        table.remove(self._history, 1)
    end
end

------------------------------------------------------------------------------
-- 高级搜索
------------------------------------------------------------------------------

--- 高级搜索
-- @function search_advanced
-- @tparam string search_string IMAP 搜索字符串
-- @tparam[opt] table options 搜索选项
-- @treturn table|nil 搜索结果
--- 高级搜索 @en Advanced search
-- @tparam string search_string 搜索字符串
-- @tparam table options 选项
-- @treturn table 结果
function XiYuanSearch:search_advanced(search_string, options)
    options = options or {}
    options.folder = options.folder or self._options.default_folder

    local folder = options.folder

    local messages, err = self._account:list_messages(folder, search_string)
    if not messages then
        return nil, err
    end

    local results = {}
    for _, msg in ipairs(messages) do
        table.insert(results, {
            uid = msg.uid,
            folder = folder,
            from = msg.from,
            to = msg.to,
            subject = msg.subject,
            date = msg.date,
            flags = msg.flags,
            size = msg.size,
            snippet = nil,
            score = 1.0,
        })
    end

    if self._options.highlight then
        results = self:_add_snippets(results, {text = search_string})
    end

    return results
end

--- 搜索多个文件夹
-- @function search_multi_folder
-- @tparam table query 搜索查询
-- @tparam table folders 文件夹列表
-- @tparam[opt] table options 搜索选项
-- @treturn table 搜索结果
--- 多文件夹搜索 @en Search multiple folders
-- @tparam table query 查询
-- @tparam table folders 文件夹列表
-- @tparam table options 选项
-- @treturn table 结果
function XiYuanSearch:search_multi_folder(query, folders, options)
    options = options or {}
    local all_results = {}

    for _, folder in ipairs(folders) do
        options.folder = folder
        local results = self:_do_search(query, options)
        if results then
            for _, r in ipairs(results) do
                table.insert(all_results, r)
            end
        end
    end

    -- 排序
    if options.sort then
        all_results = self:_sort_results(all_results, options.sort, options.direction)
    end

    return all_results
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 排序结果
--- 排序结果 @en Sort search results
-- @tparam table results 结果
-- @tparam string sort_by 排序字段
-- @tparam string direction 方向
-- @treturn table 排序后的结果
function XiYuanSearch:_sort_results(results, sort_by, direction)
    direction = direction or DIRECTION.DESC

    local compare
    if sort_by == SORT.DATE then
        compare = function(a, b)
            return a.date < b.date
        end
    elseif sort_by == SORT.SUBJECT then
        compare = function(a, b)
            return (a.subject or "") < (b.subject or "")
        end
    elseif sort_by == SORT.FROM then
        compare = function(a, b)
            return (a.from or "") < (b.from or "")
        end
    elseif sort_by == SORT.TO then
        compare = function(a, b)
            return (a.to or "") < (b.to or "")
        end
    elseif sort_by == SORT.SIZE then
        compare = function(a, b)
            return a.size < b.size
        end
    end

    if compare then
        table.sort(results, compare)
        if direction == DIRECTION.DESC then
            -- 反转
            local reversed = {}
            for i = #results, 1, -1 do
                table.insert(reversed, results[i])
            end
            results = reversed
        end
    end

    return results
end

--- 添加摘要
--- 添加摘要 @en Add search snippets
-- @tparam table results 结果
-- @tparam string query 查询
function XiYuanSearch:_add_snippets(results, query)
    local query_text = query.text or ""

    for _, result in ipairs(results) do
        if not result.snippet then
            result.snippet = self:_create_snippet(result, query_text)
        end
    end

    return results
end

--- 创建摘要
--- 创建摘要 @en Create search snippet
-- @tparam table message 邮件
-- @tparam string query 查询
-- @treturn table 摘要
function XiYuanSearch:_create_snippet(message, query)
    -- 如果有完整内容，从内容中提取摘要
    local content = message.body or message.text or ""

    if content == "" then
        return ""
    end

    -- 查找匹配位置
    local query_lower = query:lower()
    local content_lower = content:lower()
    local pos = content_lower:find(query_lower, 1, true)

    local snippet
    local length = self._options.snippet_length

    if pos then
        -- 在匹配位置周围提取
        local start = math.max(1, pos - length / 2)
        local finish = math.min(#content, pos + #query + length / 2)

        snippet = content:sub(start, finish)

        if start > 1 then
            snippet = "..." .. snippet
        end
        if finish < #content then
            snippet = snippet .. "..."
        end

        -- 高亮匹配
        snippet = snippet:gsub(query, "**" .. query .. "**")
    else
        -- 使用开头
        snippet = content:sub(1, length)
        if #content > length then
            snippet = snippet .. "..."
        end
    end

    return snippet
end

--- 保存搜索
-- @function save_search
-- @tparam string name 搜索名称
-- @tparam table query 搜索查询
-- @tparam[opt] table options 搜索选项
-- @treturn string 搜索 ID
--- 保存搜索 @en Save search query
-- @tparam string name 名称
-- @tparam string query 查询
-- @tparam table options 选项
function XiYuanSearch:save_search(name, query, options)
    local id = "search_" .. os.time() .. "_" .. math.random(1000, 9999)

    local search = {
        id = id,
        name = name,
        query = query,
        options = options or {},
        created_at = os.time(),
    }

    if not self._saved_searches then
        self._saved_searches = {}
    end

    self._saved_searches[id] = search
    return id
end

--- 获取保存的搜索
-- @function get_saved_search
-- @tparam string id 搜索 ID
-- @treturn table|nil 搜索定义
--- 获取保存的搜索 @en Get saved search
-- @tparam string id ID
-- @treturn table 保存的搜索
function XiYuanSearch:get_saved_search(id)
    return self._saved_searches and self._saved_searches[id]
end

--- 列出保存的搜索
-- @function list_saved_searches
-- @treturn table 搜索列表
--- 列出保存的搜索 @en List saved searches
-- @treturn table 搜索列表
function XiYuanSearch:list_saved_searches()
    local searches = {}
    for _, search in pairs(self._saved_searches or {}) do
        table.insert(searches, {
            id = search.id,
            name = search.name,
            query = search.query,
            created_at = search.created_at,
        })
    end
    return searches
end

--- 删除保存的搜索
-- @function delete_saved_search
-- @tparam string id 搜索 ID
-- @treturn boolean 是否成功
--- 删除保存的搜索 @en Delete saved search
-- @tparam string id ID
function XiYuanSearch:delete_saved_search(id)
    if self._saved_searches and self._saved_searches[id] then
        self._saved_searches[id] = nil
        return true
    end
    return false
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

XiYuanSearch.OPERATOR = OPERATOR
XiYuanSearch.FIELD = FIELD
XiYuanSearch.SORT = SORT
XiYuanSearch.DIRECTION = DIRECTION

return XiYuanSearch
