--[[
XiYuanSearchEngine.lua - XiYuan Mailbox 搜索引擎（薄封装层）

V3.5.2: 委托给 Rust ext.db.search (tantivy 全文检索) 实现。
消除纯 Lua 倒排索引和搜索逻辑（~1800 行）。
]]

local XiYuanSearchEngine = {}
XiYuanSearchEngine.__index = XiYuanSearchEngine

-- 搜索模式（兼容旧 API，实际由 Rust 侧决定）
XiYuanSearchEngine.MODE = {
    FULLTEXT = "fulltext",
    STRUCTURED = "structured",
    HYBRID = "hybrid",
}

-- 排序字段
XiYuanSearchEngine.SORT = {
    RELEVANCE = "relevance",
    DATE_DESC = "date_desc",
    DATE_ASC = "date_asc",
    SUBJECT = "subject",
    FROM = "from",
}

--- 创建搜索引擎实例
function XiYuanSearchEngine.new(options)
    local self = setmetatable({}, XiYuanSearchEngine)
    options = options or {}
    self._default_limit = options.default_limit or 50
    self._max_limit = options.max_limit or 500
    return self
end

--- 执行搜索（委托给 Rust tantivy）
function XiYuanSearchEngine:search(query, options)
    options = options or {}

    -- 构建 Rust 搜索查询表
    local rust_query = {}

    if type(query) == "string" then
        -- 简单文本搜索
        rust_query.text = query
    elseif type(query) == "table" then
        -- 结构化查询
        rust_query.text = query.text or query.query
        rust_query.folder = query.folder
        rust_query.account_id = query.account_id
        rust_query.is_read = query.is_read
        rust_query.is_starred = query.is_starred
        rust_query.has_attachments = query.has_attachments
        rust_query.tags = query.tags
        rust_query.date_from = query.date_from
        rust_query.date_to = query.date_to
    end

    -- 合并选项
    rust_query.limit = options.limit or self._default_limit
    rust_query.offset = options.offset or 0
    rust_query.sort_by = options.sort_by or "relevance"

    -- 限制最大结果数
    if rust_query.limit > self._max_limit then
        rust_query.limit = self._max_limit
    end

    -- 调用 Rust 搜索
    local result = ext.db.search(rust_query)
    if not result then
        return { mails = {}, total = 0, highlights = {} }, "搜索失败"
    end

    return result
end

--- 保存搜索历史（委托给 Rust）
function XiYuanSearchEngine:save_search(name, query)
    if ext.db.save_search then
        return ext.db.save_search(name, query)
    end
end

--- 获取保存的搜索（委托给 Rust）
function XiYuanSearchEngine:get_saved_searches()
    if ext.db.get_saved_searches then
        return ext.db.get_saved_searches()
    end
    return {}
end

--- 获取搜索建议（委托给 Rust）
function XiYuanSearchEngine:get_suggestions(prefix)
    if ext.db.get_search_suggestions then
        return ext.db.get_search_suggestions(prefix)
    end
    return {}
end

--- 获取搜索历史（委托给 Rust）
function XiYuanSearchEngine:get_history()
    if ext.db.get_search_history then
        return ext.db.get_search_history()
    end
    return {}
end

return XiYuanSearchEngine
