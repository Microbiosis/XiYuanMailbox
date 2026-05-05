--[[
XiYuanSearchEngine.lua - XiYuan Mailbox 搜索引擎

汐源邮箱 - 潮汐之源，连接无限

统一搜索引擎，整合解析器和索引。
]]

local XiYuanSearchParser = require("xiyan.search.XiYuanSearchParser")
local XiYuanSearchIndex = require("xiyan.search.XiYuanSearchIndex")

local XiYuanSearchEngine = {}
XiYuanSearchEngine.__index = XiYuanSearchEngine

-- 搜索模式
XiYuanSearchEngine.MODE = {
    FULLTEXT = "fulltext",     -- 全文搜索
    STRUCTURED = "structured", -- 结构化搜索
    HYBRID = "hybrid",         -- 混合搜索
}

-- 排序字段
XiYuanSearchEngine.SORT = {
    RELEVANCE = "relevance",
    DATE_DESC = "date_desc",
    DATE_ASC = "date_asc",
    SUBJECT = "subject",
    FROM = "from",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建搜索引擎实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanSearchEngine 搜索引擎实例 @en Create new instance
--- 初始化搜索引擎 @en Initialize search engine
--- 创建搜索引擎实例 @en Create search engine instance
-- @tparam[opt] table options 配置选项 @en Options
-- @treturn XiYuanSearchEngine 搜索引擎实例 @en Search engine instance
function XiYuanSearchEngine.new(options)
    local self = setmetatable({}, XiYuanSearchEngine)

    options = options or {}

    -- 组件
    self._parser = XiYuanSearchParser.new(options.parser)
    self._index = XiYuanSearchIndex.new(options.index)

    -- 配置
    self._mode = options.mode or XiYuanSearchEngine.MODE.HYBRID
    self._default_limit = options.default_limit or 50
    self._max_limit = options.max_limit or 500

    -- 搜索历史
    self._history = {}
    self._max_history = 50

    -- 保存的搜索
    self._saved_searches = {}

    -- 初始化
    self._index:init()

    return self
end

------------------------------------------------------------------------------
-- 搜索
------------------------------------------------------------------------------

--- 执行搜索
-- @tparam string query 搜索查询 @en Search
-- @tparam table options 搜索选项
-- @treturn table, string 搜索结果和错误信息
--- 搜索 @en Search query
--- 搜索 @en Search emails
-- @tparam string query 查询字符串 @en Query string
-- @tparam[opt] table options 搜索选项 @en Options
-- @treturn table 搜索结果 @en Search results
function XiYuanSearchEngine:search(query, options)
    options = options or {}

    local limit = math.min(options.limit or self._default_limit, self._max_limit)
    local offset = options.offset or 0
    local sort_by = options.sort_by or XiYuanSearchEngine.SORT.DATE_DESC
    local fuzzy = options.fuzzy or false

    -- 解析查询
    local parsed, err = self._parser:parse(query)
    if not parsed then
        return nil, err
    end

    -- 执行搜索
    local results
    if self._mode == XiYuanSearchEngine.MODE.FULLTEXT then
        results = self:_fulltext_search(query, { limit = limit, offset = offset, fuzzy = fuzzy })
    elseif self._mode == XiYuanSearchEngine.MODE.STRUCTURED then
        results = self:_structured_search(parsed, { limit = limit, offset = offset })
    else -- HYBRID
        results = self:_hybrid_search(parsed, query, { limit = limit, offset = offset, fuzzy = fuzzy })
    end

    -- 排序
    results = self:_sort_results(results, sort_by)

    -- 添加到历史
    self:_add_to_history(query, results.total)

    return {
        query = query,
        parsed = parsed,
        description = self._parser:describe(parsed),
        results = results.results,
        total = results.total,
        limit = limit,
        offset = offset,
        took = results.took or 0,
    }, nil
end

--- 全文搜索
-- @local
-- @tparam string query 查询
-- @tparam table options 选项
-- @treturn table 搜索结果
--- 全文搜索 @en Full-text search
--- 全文搜索 @en Full-text search
-- @tparam string query 查询字符串 @en Query string
-- @tparam table options 搜索选项 @en Options
-- @treturn table 搜索结果 @en Search results
function XiYuanSearchEngine:_fulltext_search(query, options)
    local start_time = os.time()

    local index_results = self._index:search(query, {
        limit = options.limit,
        offset = options.offset,
        fuzzy = options.fuzzy,
    })

    return {
        results = index_results.results,
        total = index_results.total,
        took = os.time() - start_time,
    }
end

--- 结构化搜索
-- @local
-- @tparam table parsed 解析后的查询
-- @tparam table options 选项
-- @treturn table 搜索结果
--- 结构化搜索 @en Structured search
--- 结构化搜索 @en Structured search
-- @tparam table parsed 解析后的查询 @en Parsed query
-- @tparam table options 搜索选项 @en Options
-- @treturn table 搜索结果 @en Search results
function XiYuanSearchEngine:_structured_search(parsed, options)
    local start_time = os.time()

    -- 生成 SQL (简化实现)
    local sql, params = self._parser:to_sql(parsed)

    -- 通过搜索索引执行查询
    local results = {
        results = {},
        total = 0,
        took = os.time() - start_time,
    }
    local index = self._index
    if index then
        local ids, total = index:search(parsed.terms or {}, {
            folder = parsed.folder,
            from = parsed.from,
            to = parsed.to,
            subject = parsed.subject,
            since = parsed.since,
            before = parsed.before,
            limit = parsed.limit or 50,
            offset = parsed.offset or 0,
        })
        if ids then
            for _, id in ipairs(ids) do
                table.insert(results.results, { id = id })
            end
            results.total = total or #ids
        end
    end
    results.took = os.time() - start_time
    return results
end

--- 混合搜索
-- @local
-- @tparam table parsed 解析后的查询
-- @tparam string query 原始查询
-- @tparam table options 选项
-- @treturn table 搜索结果
--- 混合搜索 @en Hybrid search
--- 混合搜索 @en Hybrid search
-- @tparam table parsed 解析后的查询 @en Parsed query
-- @tparam string query 查询字符串 @en Query string
-- @tparam table options 搜索选项 @en Options
-- @treturn table 搜索结果 @en Search results
function XiYuanSearchEngine:_hybrid_search(parsed, query, options)
    local start_time = os.time()

    -- 合并全文和结构化搜索结果
    local index_results = self._index:search(query, {
        limit = options.limit,
        offset = options.offset,
        fuzzy = options.fuzzy,
    })

    return {
        results = index_results.results,
        total = index_results.total,
        took = os.time() - start_time,
    }
end

--- 排序结果
-- @local
-- @tparam table results 结果
-- @tparam string sort_by 排序字段
-- @treturn table 排序后的结果
--- 排序结果 @en Sort results
--- 排序结果 @en Sort search results
-- @tparam table results 搜索结果 @en Search results
-- @tparam string sort_by 排序字段 @en Sort field
-- @treturn table 排序后的结果 @en Sorted results
function XiYuanSearchEngine:_sort_results(results, sort_by)
    if sort_by == XiYuanSearchEngine.SORT.RELEVANCE then
        -- 按相关性排序 (已在索引中排序)
        return results
    end

    local sorted = { results = {}, total = results.total }

    table.sort(results.results, function(a, b)
        if sort_by == XiYuanSearchEngine.SORT.DATE_DESC then
            return (a.date or "") > (b.date or "")
        elseif sort_by == XiYuanSearchEngine.SORT.DATE_ASC then
            return (a.date or "") < (b.date or "")
        elseif sort_by == XiYuanSearchEngine.SORT.SUBJECT then
            return (a.subject or "") < (b.subject or "")
        elseif sort_by == XiYuanSearchEngine.SORT.FROM then
            return (a.from or "") < (b.from or "")
        end
        return false
    end)

    return sorted
end

------------------------------------------------------------------------------
-- 索引管理
------------------------------------------------------------------------------

--- 索引文档
-- @tparam string doc_id 文档 ID
-- @tparam table document 文档内容
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 索引文档 @en Index document
--- 索引文档 @en Index document
-- @tparam string doc_id 文档 ID @en Document ID
-- @tparam table document 文档数据 @en Document data
function XiYuanSearchEngine:index_document(doc_id, document)
    return self._index:add_document(doc_id, document)
end

--- 移除文档索引
-- @tparam string doc_id 文档 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 删除文档 @en Remove document
--- 移除文档 @en Remove document from index
-- @tparam string doc_id 文档 ID @en Document ID
function XiYuanSearchEngine:remove_document(doc_id)
    return self._index:remove_document(doc_id)
end

--- 更新文档索引
-- @tparam string doc_id 文档 ID @en Update document
-- @tparam table document 文档内容
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 更新文档 @en Update document
--- 更新文档 @en Update indexed document
-- @tparam string doc_id 文档 ID @en Document ID
-- @tparam table document 文档数据 @en Document data
function XiYuanSearchEngine:update_document(doc_id, document)
    return self._index:update_document(doc_id, document)
end

--- 重建索引
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 重建索引 @en Rebuild index
--- 重建索引 @en Rebuild search index
function XiYuanSearchEngine:rebuild_index()
    return self._index:rebuild()
end

--- 获取索引统计
-- @treturn table 统计信息
--- 获取索引统计 @en Get index statistics
--- 获取索引统计 @en Get index statistics
-- @treturn table 统计信息 @en Statistics
function XiYuanSearchEngine:get_index_stats()
    return self._index:get_stats()
end

------------------------------------------------------------------------------
-- 保存的搜索
------------------------------------------------------------------------------

--- 保存搜索
-- @tparam string name 名称
-- @tparam string query 查询
-- @tparam table options 选项
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 保存搜索 @en Save search
--- 保存搜索 @en Save search query
-- @tparam string name 保存名称 @en Save name
-- @tparam string query 查询字符串 @en Query string
-- @tparam[opt] table options 选项 @en Options
function XiYuanSearchEngine:save_search(name, query, options)
    if not name or name == "" then
        return false, "Search name is required"
    end

    self._saved_searches[name] = {
        name = name,
        query = query,
        options = options or {},
        created_at = os.time(),
    }

    return true
end

--- 获取保存的搜索
-- @tparam string name 名称
-- @treturn table|nil 保存的搜索
--- 获取已保存搜索 @en Get saved search
--- 获取已保存的搜索 @en Get saved search
-- @tparam string name 保存名称 @en Save name
-- @treturn table 已保存的搜索 @en Saved search
function XiYuanSearchEngine:get_saved_search(name)
    return self._saved_searches[name]
end

--- 列出所有保存的搜索
-- @treturn table 保存的搜索列表
--- 列出已保存搜索 @en List saved searches
--- 列出已保存的搜索 @en List saved searches
-- @treturn table 搜索列表 @en Search list
function XiYuanSearchEngine:list_saved_searches()
    local list = {}
    for name, search in pairs(self._saved_searches) do
        table.insert(list, search)
    end

    table.sort(list, function(a, b)
        return a.created_at > b.created_at
    end)

    return list
end

--- 删除保存的搜索
-- @tparam string name 名称
-- @treturn boolean 是否成功
--- 删除已保存搜索 @en Delete saved search
--- 删除已保存的搜索 @en Delete saved search
-- @tparam string name 保存名称 @en Save name
function XiYuanSearchEngine:delete_saved_search(name)
    self._saved_searches[name] = nil
    return true
end

--- 执行保存的搜索
-- @tparam string name 名称
-- @tparam table options 选项
-- @treturn table, string 搜索结果和错误信息
--- 执行已保存的搜索 @en Execute saved search
-- @tparam string name 保存名称 @en Save name
-- @tparam[opt] table options 选项 @en Options
-- @treturn table 搜索结果 @en Search results
function XiYuanSearchEngine:execute_saved_search(name, options)
    local saved = self._saved_searches[name]
    if not saved then
        return nil, "Saved search not found: " .. name
    end

    local search_options = {}
    for k, v in pairs(saved.options or {}) do
        search_options[k] = v
    end
    for k, v in pairs(options or {}) do
        search_options[k] = v
    end

    return self:search(saved.query, search_options)
end

------------------------------------------------------------------------------
-- 搜索建议
------------------------------------------------------------------------------

--- 获取搜索建议
-- @tparam string prefix 前缀 @en Suggest
-- @tparam number limit 数量限制
-- @treturn table 建议列表
--- 搜索建议 @en Get search suggestions
-- @tparam string prefix 前缀 @en Prefix
-- @tparam[opt] number limit 限制数量 @en Max results
-- @treturn table 建议列表 @en Suggestions
function XiYuanSearchEngine:suggest(prefix, limit)
    -- 索引建议
    local suggestions = self._index:suggest(prefix, limit or 5)

    -- 添加操作符建议
    local operators = {
        "from:", "to:", "subject:", "body:",
        "is:read", "is:unread", "is:starred",
        "has:attachment", "after:", "before:",
        "larger:", "smaller:",
    }

    for _, op in ipairs(operators) do
        if op:sub(1, #prefix):lower() == prefix:lower() then
            table.insert(suggestions, op)
        end
    end

    -- 去重
    local seen = {}
    local unique = {}
    for _, s in ipairs(suggestions) do
        if not seen[s] then
            seen[s] = true
            table.insert(unique, s)
        end
    end

    return unique
end

--- 获取热门搜索
-- @tparam number limit 数量限制
-- @treturn table 热门搜索列表
--- 获取热门搜索 @en Get popular searches
-- @tparam[opt] number limit 限制数量 @en Max results
-- @treturn table 热门搜索列表 @en Popular searches
function XiYuanSearchEngine:get_popular_searches(limit)
    limit = limit or 10

    -- 从历史中统计
    local counts = {}
    for _, entry in ipairs(self._history) do
        counts[entry.query] = (counts[entry.query] or 0) + entry.count
    end

    local popular = {}
    for query, count in pairs(counts) do
        table.insert(popular, { query = query, count = count })
    end

    table.sort(popular, function(a, b)
        return a.count > b.count
    end)

    local result = {}
    for i = 1, math.min(limit, #popular) do
        table.insert(result, popular[i].query)
    end

    return result
end

--- 获取最近搜索
-- @tparam number limit 数量限制
-- @treturn table 最近搜索列表
--- 获取最近搜索 @en Get recent searches
-- @tparam[opt] number limit 限制数量 @en Max results
-- @treturn table 最近搜索列表 @en Recent searches
function XiYuanSearchEngine:get_recent_searches(limit)
    limit = limit or 10

    local result = {}
    local seen = {}

    for i = #self._history, 1, -1 do
        local entry = self._history[i]
        if not seen[entry.query] then
            seen[entry.query] = true
            table.insert(result, entry.query)
            if #result >= limit then
                break
            end
        end
    end

    return result
end

------------------------------------------------------------------------------
-- 历史记录
------------------------------------------------------------------------------

--- 添加到历史
-- @local
-- @tparam string query 查询
-- @tparam number result_count 结果数量
--- 添加到历史 @en Add to search history
-- @tparam string query 查询 @en Query
-- @tparam number result_count 结果数量 @en Result count
function XiYuanSearchEngine:_add_to_history(query, result_count)
    -- 检查是否已有相同查询
    for i, entry in ipairs(self._history) do
        if entry.query == query then
            entry.count = entry.count + 1
            entry.last_time = os.time()
            entry.result_count = result_count
            return
        end
    end

    -- 添加新记录
    table.insert(self._history, {
        query = query,
        count = 1,
        last_time = os.time(),
        result_count = result_count,
    })

    -- 限制历史长度
    while #self._history > self._max_history do
        table.remove(self._history, 1)
    end
end

--- 清空历史
--- 清空历史 @en Clear search history
function XiYuanSearchEngine:clear_history()
    self._history = {}
end

------------------------------------------------------------------------------
-- 验证
------------------------------------------------------------------------------ @en Validate

--- 验证查询 @en Validate
-- @tparam string query 查询 @en Validate
-- @treturn boolean, string 是否有效和错误信息 @en Validate
--- 验证查询 @en Validate query syntax
-- @tparam string query 查询字符串 @en Query string
-- @treturn boolean 是否有效 @en Is valid
function XiYuanSearchEngine:validate(query)
    return self._parser:validate(query)
end

--- 获取支持的搜索语法
-- @treturn table 语法说明
--- 获取语法帮助 @en Get search syntax help
-- @treturn string 帮助文本 @en Help text
function XiYuanSearchEngine:get_syntax_help()
    return {
        operators = self._parser:get_operators(),
        examples = {
            { query = "from:boss subject:report", desc = "来自 boss 的报告邮件" },
            { query = "is:unread has:attachment", desc = "未读的有附件邮件" },
            { query = 'subject:"项目更新"', desc = "主题包含「项目更新」的邮件" },
            { query = "after:2024/01/01 before:2024/12/31", desc = "2024 年内的邮件" },
            { query = "larger:5MB", desc = "大于 5MB 的邮件" },
            { query = "-from:spam", desc = "排除来自 spam 的邮件" },
            { query = "(from:john OR from:jane)", desc = "来自 john 或 jane 的邮件" },
        },
    }
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

--- 设置搜索模式
-- @tparam string mode 搜索模式
--- 设置搜索模式 @en Set search mode
-- @tparam string mode 模式 @en Mode
function XiYuanSearchEngine:set_mode(mode)
    if mode == XiYuanSearchEngine.MODE.FULLTEXT or
       mode == XiYuanSearchEngine.MODE.STRUCTURED or
       mode == XiYuanSearchEngine.MODE.HYBRID then
        self._mode = mode
    end
end

--- 获取搜索模式
-- @treturn string 搜索模式
--- 获取搜索模式 @en Get search mode
-- @treturn string 当前模式 @en Current mode
function XiYuanSearchEngine:get_mode()
    return self._mode
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanSearchEngine
