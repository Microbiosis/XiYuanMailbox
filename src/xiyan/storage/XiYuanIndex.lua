--[[
XiYuanIndex.lua - XiYuan Mailbox 全文索引引擎

汐源邮箱 - 潮汐之源，连接无限

全文索引引擎，支持：
- 邮件内容索引
- 快速搜索
- 排名评分
- 增量更新
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanIndex 全文索引类
-- @type XiYuanIndex
local XiYuanIndex = {}
XiYuanIndex.__index = XiYuanIndex

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 索引字段类型
XiYuanIndex.FIELD = {
    FROM = "from",
    TO = "to",
    CC = "cc",
    SUBJECT = "subject",
    BODY = "body",
    DATE = "date",
    ATTACHMENTS = "attachments",
    ALL = "all",
}

--- 搜索操作符
XiYuanIndex.OPERATOR = {
    AND = "AND",
    OR = "OR",
    NOT = "NOT",
    PHRASE = "PHRASE",
    WILDCARD = "WILDCARD",
    FUZZY = "FUZZY",
}

--- 索引配置默认值
local DEFAULT_CONFIG = {
    db_path = "xiyuan_index.db",
    min_word_length = 2,
    max_word_length = 100,
    stop_words = {
        "the", "a", "an", "and", "or", "but", "in", "on", "at", "to", "for",
        "of", "with", "by", "from", "as", "is", "was", "are", "were", "be",
        "been", "being", "have", "has", "had", "do", "does", "did", "will",
        "would", "should", "could", "may", "might", "must", "can", "this",
        "that", "these", "those", "i", "you", "he", "she", "it", "we", "they",
    },
    stemming = false,
    case_sensitive = false,
    diacritics_insensitive = true,
}

--- FTS5 虚拟表 SQL 模板
local FTS5_TEMPLATE = [[
    CREATE VIRTUAL TABLE IF NOT EXISTS %s USING fts5(
        message_id UNINDEXED,
        from_field,
        to_field,
        cc_field,
        subject_field,
        body_field,
        attachments_field,
        date_field UNINDEXED,
        tokenize='unicode61 remove_diacritics 1'
    );
]]

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建索引实例 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table config 配置 @en Create new instance
-- @treturn XiYuanIndex 索引实例 @en Create new instance
function XiYuanIndex.new(config)
    local self = setmetatable({}, XiYuanIndex)

    self._config = {}
    for key, value in pairs(DEFAULT_CONFIG) do
        self._config[key] = config and config[key] or value
    end

    self._db = nil
    self._table_name = "mail_index"
    self._initialized = false
    self._stats = {
        indexed_count = 0,
        total_size = 0,
        last_index_time = nil,
    }

    return self
end

------------------------------------------------------------------------------
-- 初始化
------------------------------------------------------------------------------

--- 初始化索引 @en Initialize
-- @function init @en Initialize
-- @tparam[opt] table db 数据库实例 @en Initialize
-- @tparam[opt] table config 配置 @en Initialize
-- @treturn boolean 是否成功 @en Initialize
--- 初始化索引 @en Initialize index
-- @tparam XiYuanDB db 数据库实例 @en Database instance
-- @tparam[opt] table config 配置 @en Configuration
function XiYuanIndex:init(db, config)
    if config then
        for key, value in pairs(config) do
            self._config[key] = value
        end
    end

    if db then
        self._db = db
    else
        -- 创建数据库
        local XiYuanDB = require("xiyan.storage.XiYuanDB")
        self._db = XiYuanDB.new({
            filename = self._config.db_path,
        })
        self._db:connect()
    end

    -- 创建索引表
    local sql = string.format(FTS5_TEMPLATE, self._table_name)
    local ok, err = self._db:execute(sql)
    if not ok then
        error("Failed to create index: " .. tostring(err))
    end

    -- 创建元数据表
    self:_create_metadata_table()

    self._initialized = true
    return true
end

--- 创建元数据表
-- @function _create_metadata_table
-- @local
--- 创建元数据表 @en Create metadata table
function XiYuanIndex:_create_metadata_table()
    local sql = [[
        CREATE TABLE IF NOT EXISTS mail_index_meta (
            key TEXT PRIMARY KEY,
            value TEXT
        )
    ]]
    self._db:execute(sql)
end

--- 检查是否已初始化
-- @function is_initialized
-- @treturn boolean 是否已初始化
--- 检查是否已初始化 @en Check if initialized
-- @treturn boolean 是否初始化 @en Is initialized
function XiYuanIndex:is_initialized()
    return self._initialized
end

--- 关闭索引 @en Close
-- @function close @en Close
--- 关闭索引 @en Close index
function XiYuanIndex:close()
    if self._db then
        self._db:disconnect()
        self._db = nil
    end
    self._initialized = false
end

------------------------------------------------------------------------------
-- 索引操作
------------------------------------------------------------------------------

--- 索引邮件
-- @function index
-- @tparam table mail 邮件数据 @en Index
-- @tparam[opt] string raw_content 原始内容
-- @treturn boolean 是否成功
--- 索引邮件 @en Index mail message
-- @tparam table mail 邮件数据 @en Mail data
-- @tparam[opt] string raw_content 原始内容 @en Raw content
-- @treturn boolean 是否成功 @en Success
function XiYuanIndex:index(mail, raw_content)
    if not self._initialized then
        return false
    end

    -- 提取字段
    local message_id = mail.message_id or mail.id or ""
    local from = self:_extract_addresses(mail.from)
    local to = self:_extract_addresses(mail.to)
    local cc = self:_extract_addresses(mail.cc)
    local subject = mail.subject or ""
    local body = mail.body or raw_content or ""
    local attachments = self:_extract_attachments(mail.attachments)
    local date = mail.date or ""

    -- 删除旧索引 (如果存在)
    self:remove(mail.message_id or mail.id)

    -- 插入新索引
    local sql = string.format(
        "INSERT INTO %s (message_id, from_field, to_field, cc_field, subject_field, body_field, attachments_field, date_field) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
        self._table_name
    )

    local ok, err = self._db:execute(sql, message_id, from, to, cc, subject, body, attachments, date)
    if ok then
        self._stats.indexed_count = self._stats.indexed_count + 1
        self._stats.total_size = self._stats.total_size + #body
        self._stats.last_index_time = os.time()
    end

    return ok
end

--- 批量索引
-- @function index_batch
-- @tparam table mails 邮件列表
-- @tparam[opt] function progress 进度回调
-- @treturn table 索引结果
--- 批量索引 @en Batch index messages
-- @tparam table mails 邮件列表 @en Mail list
-- @tparam[opt] function progress 进度回调 @en Progress callback
-- @treturn number 索引数量 @en Indexed count
function XiYuanIndex:index_batch(mails, progress)
    if not self._initialized then
        return { success = 0, failed = 0, errors = {} }
    end

    local results = {
        success = 0,
        failed = 0,
        errors = {},
    }

    self._db:begin()

    for i, mail in ipairs(mails) do
        local ok = self:index(mail)
        if ok then
            results.success = results.success + 1
        else
            results.failed = results.failed + 1
            table.insert(results.errors, {
                message_id = mail.message_id,
                error = "Index failed",
            })
        end

        if progress then
            progress(i, #mails, mail)
        end
    end

    self._db:commit()

    return results
end

--- 移除索引 @en Remove
-- @function remove @en Remove
-- @tparam string message_id 消息 ID @en Remove
-- @treturn boolean 是否成功 @en Remove
--- 移除索引 @en Remove from index
-- @tparam string message_id 消息 ID @en Message ID
-- @treturn boolean 是否成功 @en Success
function XiYuanIndex:remove(message_id)
    if not self._initialized then
        return false
    end

    local sql = string.format("DELETE FROM %s WHERE message_id = ?", self._table_name)
    local ok, err = self._db:execute(sql, message_id)
    return ok
end

--- 清空索引
-- @function clear
-- @treturn boolean 是否成功
--- 清空索引 @en Clear index
function XiYuanIndex:clear()
    if not self._initialized then
        return false
    end

    local sql = "DELETE FROM " .. self._table_name
    local ok, err = self._db:execute(sql)
    if ok then
        self._stats.indexed_count = 0
        self._stats.total_size = 0
    end
    return ok
end

------------------------------------------------------------------------------
-- 搜索
------------------------------------------------------------------------------

--- 搜索
-- @function search
-- @tparam string query 查询字符串
-- @tparam[opt] table options 搜索选项
-- @treturn table 搜索结果
--- 搜索 @en Search index
-- @tparam string query 查询字符串 @en Query string
-- @tparam[opt] table options 搜索选项 @en Options
-- @treturn table 搜索结果 @en Search results
function XiYuanIndex:search(query, options)
    if not self._initialized then
        return {}
    end

    options = options or {}
    options.limit = options.limit or 100
    options.offset = options.offset or 0

    -- 构建 FTS5 查询
    local fts_query = self:_build_fts_query(query, options)

    if not fts_query or fts_query == "" then
        return {}
    end

    -- 执行搜索
    local sql = string.format(
        "SELECT message_id, subject_field, from_field, to_field, date_field, " ..
        "bm25(%s) as rank, snippet(%s, 4, '<mark>', '</mark>', '...', 32) as snippet " ..
        "FROM %s WHERE %s(%s) MATCH ? %s ORDER BY rank LIMIT ? OFFSET ?",
        self._table_name, self._table_name,
        self._table_name,
        self._table_name, self._table_name,
        options.order or "",
        fts_query,
        options.limit,
        options.offset
    )

    local ok, result = self._db:execute(sql, query)
    if not ok then
        return {}
    end

    return result.rows or {}
end

--- 构建 FTS5 查询
-- @function _build_fts_query
-- @tparam string query 查询字符串
-- @tparam table options 选项
-- @treturn string FTS5 查询
-- @local
--- 构建 FTS 查询 @en Build FTS query
-- @tparam string query 查询字符串 @en Query string
-- @tparam table options 选项 @en Options
-- @treturn string FTS 查询 @en FTS query
function XiYuanIndex:_build_fts_query(query, options)
    if not query or query == "" then
        return nil
    end

    -- 处理操作符
    query = self:_process_operators(query, options)

    -- 处理通配符
    if options.wildcard then
        query = self:_add_wildcards(query)
    end

    return query
end

--- 处理搜索操作符
-- @function _process_operators
-- @tparam string query 查询
-- @tparam table options 选项
-- @treturn string 处理后的查询
-- @local
--- 处理操作符 @en Process operators
-- @tparam string query 查询 @en Query
-- @tparam table options 选项 @en Options
-- @treturn string 处理后的查询 @en Processed query
function XiYuanIndex:_process_operators(query, options)
    -- 简化实现
    return query
end

--- 添加通配符
-- @function _add_wildcards
-- @tparam string query 查询
-- @treturn string 带通配符的查询
-- @local
--- 添加通配符 @en Add wildcards to query
-- @tparam string query 查询 @en Query
-- @treturn string 添加通配符后的查询 @en Query with wildcards
function XiYuanIndex:_add_wildcards(query)
    -- 在单词末尾添加 * 通配符
    return (query:gsub("%w+", function(word)
        if #word >= 3 then
            return word .. "*"
        end
        return word
    end))
end

--- 高级搜索
-- @function search_advanced
-- @tparam table criteria 搜索条件
-- @tparam[opt] table options 选项
-- @treturn table 搜索结果
--- 高级搜索 @en Advanced structured search
-- @tparam table criteria 搜索条件 @en Search criteria
-- @tparam[opt] table options 选项 @en Options
-- @treturn table 搜索结果 @en Search results
function XiYuanIndex:search_advanced(criteria, options)
    if not self._initialized then
        return {}
    end

    options = options or {}
    options.limit = options.limit or 100

    local conditions = {}
    local params = {}

    -- FROM
    if criteria.from then
        table.insert(conditions, "from_field MATCH ?")
        table.insert(params, criteria.from)
    end

    -- TO
    if criteria.to then
        table.insert(conditions, "to_field MATCH ?")
        table.insert(params, criteria.to)
    end

    -- CC
    if criteria.cc then
        table.insert(conditions, "cc_field MATCH ?")
        table.insert(params, criteria.cc)
    end

    -- SUBJECT
    if criteria.subject then
        table.insert(conditions, "subject_field MATCH ?")
        table.insert(params, criteria.subject)
    end

    -- BODY
    if criteria.body then
        table.insert(conditions, "body_field MATCH ?")
        table.insert(params, criteria.body)
    end

    -- 组合查询
    if criteria.query then
        table.insert(conditions, "subject_field || ' ' || body_field MATCH ?")
        table.insert(params, criteria.query)
    end

    -- 日期范围
    if criteria.date_from then
        table.insert(conditions, "date_field >= ?")
        table.insert(params, criteria.date_from)
    end

    if criteria.date_to then
        table.insert(conditions, "date_field <= ?")
        table.insert(params, criteria.date_to)
    end

    -- 附件
    if criteria.attachments then
        table.insert(conditions, "attachments_field MATCH ?")
        table.insert(params, criteria.attachments)
    end

    if #conditions == 0 then
        return {}
    end

    local where_clause = table.concat(conditions, " AND ")

    local sql = string.format(
        "SELECT message_id, subject_field, from_field, to_field, date_field, " ..
        "bm25(%s) as rank, snippet(%s, 4, '<mark>', '</mark>', '...', 32) as snippet " ..
        "FROM %s WHERE %s ORDER BY rank LIMIT ?",
        self._table_name, self._table_name,
        self._table_name,
        where_clause,
        options.limit
    )

    local ok, result = self._db:execute(sql, table.unpack(params))
    if not ok then
        return {}
    end

    return result.rows or {}
end

--- 建议搜索词
-- @function suggest
-- @tparam string prefix 前缀
-- @tparam[opt] number limit 限制
-- @treturn table 建议列表
--- 搜索建议 @en Get search suggestions
-- @tparam string prefix 前缀 @en Prefix
-- @tparam[opt] number limit 限制 @en Limit
-- @treturn table 建议列表 @en Suggestions
function XiYuanIndex:suggest(prefix, limit)
    if not self._initialized or not prefix or prefix == "" then
        return {}
    end

    limit = limit or 10

    -- 获取最常见的匹配词
    local sql = string.format(
        "SELECT term FROM %s WHERE term MATCH ? AND term NOT IN (%s) ORDER BY frequency DESC LIMIT ?",
        self._table_name .. "_terms",
        table.concat(self._config.stop_words, ", ")
    )

    local ok, result = self._db:execute(sql, prefix .. "*", limit)
    if not ok then
        return {}
    end

    local suggestions = {}
    for _, row in ipairs(result.rows or {}) do
        table.insert(suggestions, row.term)
    end

    return suggestions
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 提取地址
-- @function _extract_addresses
-- @tparam mixed from 来源
-- @treturn string 地址文本
-- @local
--- 提取地址 @en Extract addresses from field
-- @tparam string from 字段值 @en Field value
-- @treturn table 地址列表 @en Address list
function XiYuanIndex:_extract_addresses(from)
    if not from then
        return ""
    end

    if type(from) == "string" then
        return from
    elseif type(from) == "table" then
        local addresses = {}
        for _, addr in ipairs(from) do
            if type(addr) == "string" then
                table.insert(addresses, addr)
            elseif addr.email then
                table.insert(addresses, addr.email)
            elseif addr.address then
                table.insert(addresses, addr.address)
            end
        end
        return table.concat(addresses, " ")
    end

    return tostring(from)
end

--- 提取附件
-- @function _extract_attachments
-- @tparam mixed attachments 附件
-- @treturn string 附件文本
-- @local
--- 提取附件信息 @en Extract attachment info
-- @tparam table attachments 附件列表 @en Attachments
-- @treturn table 附件信息 @en Attachment info
function XiYuanIndex:_extract_attachments(attachments)
    if not attachments then
        return ""
    end

    if type(attachments) == "string" then
        return attachments
    elseif type(attachments) == "table" then
        local names = {}
        for _, att in ipairs(attachments) do
            if type(att) == "string" then
                table.insert(names, att)
            elseif att.filename then
                table.insert(names, att.filename)
            elseif att.name then
                table.insert(names, att.name)
            end
        end
        return table.concat(names, " ")
    end

    return ""
end

--- 清理文本
-- @function clean_text
-- @tparam string text 文本
-- @treturn string 清理后的文本
--- 清理文本 @en Clean text for indexing
-- @tparam string text 原始文本 @en Raw text
-- @treturn string 清理后的文本 @en Cleaned text
function XiYuanIndex:clean_text(text)
    if not text then
        return ""
    end

    -- 移除 HTML 标签
    text = text:gsub("<[^>]+>", " ")

    -- 移除多余空白
    text = text:gsub("%s+", " ")

    -- 移除特殊字符
    text = text:gsub("[^%w%s@%.%-_]", " ")

    return text:match("^%s*(.-)%s*$") or ""
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 获取统计信息
-- @function get_stats
-- @treturn table 统计信息
--- 获取统计信息 @en Get index statistics
-- @treturn table 统计信息 @en Statistics
function XiYuanIndex:get_stats()
    return {
        indexed_count = self._stats.indexed_count,
        total_size = self._stats.total_size,
        last_index_time = self._stats.last_index_time,
        db_path = self._config.db_path,
    }
end

--- 获取索引大小
-- @function get_size
-- @treturn number 索引大小 (字节)
--- 获取索引大小 @en Get index size
-- @treturn number 大小（字节） @en Size in bytes
function XiYuanIndex:get_size()
    if not self._db then
        return 0
    end

    local rows = self._db:query("SELECT page_count * page_size as size FROM pragma_page_count(), pragma_page_size()")
    if rows and rows[1] then
        return rows[1].size or 0
    end

    return 0
end

--- 优化索引
-- @function optimize
-- @treturn boolean 是否成功
--- 优化索引 @en Optimize index
function XiYuanIndex:optimize()
    if not self._initialized then
        return false
    end

    local sql = "INSERT INTO " .. self._table_name .. " (" .. self._table_name .. ") VALUES('optimize')"
    local ok, err = self._db:execute(sql)
    return ok
end

--- 检查索引完整性 @en Check integrity
-- @function check_integrity
-- @treturn boolean, table 是否完整, 错误列表
--- 检查完整性 @en Check index integrity
-- @treturn boolean 是否完整 @en Is valid
function XiYuanIndex:check_integrity()
    if not self._initialized then
        return false, {}
    end

    local sql = "INSERT INTO " .. self._table_name .. " (" .. self._table_name .. ") VALUES('integrity-check')"
    local ok, result = self._db:execute(sql)

    if ok and result.rows and result.rows[1] then
        local status = result.rows[1].message_id
        if status == "ok" then
            return true, {}
        else
            return false, { status }
        end
    end

    return false, { "Check failed" }
end

------------------------------------------------------------------------------
-- 元方法
------------------------------------------------------------------------------

--- 转为字符串 @en Convert to string
-- @treturn string 字符串表示 @en String representation
function XiYuanIndex:__tostring()
    return string.format("XiYuanIndex<initialized=%s, indexed=%d>",
        tostring(self._initialized),
        self._stats.indexed_count
    )
end

--- 垃圾回收 @en Garbage collection
function XiYuanIndex:__gc()
    self:close()
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanIndex
