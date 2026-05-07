--[[
XiYuanSearchIndex.lua - XiYuan Mailbox 搜索索引

汐源邮箱 - 潮汐之源，连接无限

全文搜索索引，支持 FTS5 风格的搜索。
]]

local XiYuanPaths = require("xiyan.core.XiYuanPaths")
local XiYuanStrings = require("xiyan.core.XiYuanStrings")
local XiYuanUtils = require("xiyan.core.XiYuanUtils")

local XiYuanSearchIndex = {}
XiYuanSearchIndex.__index = XiYuanSearchIndex

-- 索引状态
XiYuanSearchIndex.STATUS = {
    IDLE = "idle",
    INDEXING = "indexing",
    ERROR = "error",
}

-- 分词器模式
XiYuanSearchIndex.TOKENIZERS = {
    SIMPLE = "simple",     -- 简单分词 (空格分隔)
    UNICODE = "unicode",   -- Unicode 分词
    ALPHA = "alpha",       -- 仅字母数字
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建搜索索引实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @tparam string options.db_path 数据库路径 @en Create new instance
-- @treturn XiYuanSearchIndex 索引实例 @en Create new instance
--- 创建搜索索引实例 @en Create search index instance
-- @tparam[opt] table options 配置选项 @en Options
-- @treturn XiYuanSearchIndex 索引实例 @en Index instance
function XiYuanSearchIndex.new(options)
    local self = setmetatable({}, XiYuanSearchIndex)

    options = options or {}

    -- 路径配置
    self._db_path = options.db_path or "./data/search.db"
    self._index_path = options.index_path or "./data/search_index"

    -- 索引配置
    self._tokenizer = options.tokenizer or XiYuanSearchIndex.TOKENIZERS.SIMPLE
    self._min_word_length = options.min_word_length or 2
    self._stop_words = options.stop_words or {}

    -- 内存索引 (用于演示)
    self._index = {}
    self._documents = {}

    -- 状态
    self._status = XiYuanSearchIndex.STATUS.IDLE
    self._last_update = nil
    self._document_count = 0

    -- 确保目录存在
    XiYuanUtils.ensure_dir(XiYuanPaths.dirname(self._index_path))

    return self
end

------------------------------------------------------------------------------
-- 索引管理 @en Initialize
------------------------------------------------------------------------------ @en Initialize

--- 初始化索引 @en Initialize
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息 @en Initialize
--- 初始化索引 @en Initialize index
function XiYuanSearchIndex:init()
    self._status = XiYuanSearchIndex.STATUS.IDLE

    -- 初始化内存索引
    self._index = {}
    self._documents = {}

    return true
end

--- 重建索引 @en Rebuild
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 重建索引 @en Rebuild index
function XiYuanSearchIndex:rebuild()
    self._status = XiYuanSearchIndex.STATUS.INDEXING

    -- 清空索引
    self._index = {}
    self._documents = {}

    self._status = XiYuanSearchIndex.STATUS.IDLE
    self._last_update = os.time()

    return true
end

--- 添加文档到索引
-- @tparam string doc_id 文档 ID @en Add document
-- @tparam table document 文档内容
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 添加文档到索引 @en Add document to index
-- @tparam string doc_id 文档 ID @en Document ID
-- @tparam table document 文档数据 @en Document data
function XiYuanSearchIndex:add_document(doc_id, document)
    -- 提取可搜索文本
    local text = self:_extract_text(document)

    -- 分词
    local tokens = self:_tokenize(text)

    -- 添加到倒排索引
    for _, token in ipairs(tokens) do
        if not self._index[token] then
            self._index[token] = {}
        end
        if not self._index[token][doc_id] then
            self._index[token][doc_id] = 0
        end
        self._index[token][doc_id] = self._index[token][doc_id] + 1
    end

    -- 存储文档摘要
    self._documents[doc_id] = {
        id = doc_id,
        subject = document.subject,
        from = document.from,
        date = document.date,
        snippet = self:_create_snippet(text, 100),
        _tokens = tokens,
    }

    self._document_count = self._document_count + 1
    self._last_update = os.time()

    return true
end

--- 从索引中移除文档
-- @tparam string doc_id 文档 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 从索引移除文档 @en Remove document from index
-- @tparam string doc_id 文档 ID @en Document ID
function XiYuanSearchIndex:remove_document(doc_id)
    local doc = self._documents[doc_id]
    if not doc then
        return true -- 已经不存在
    end

    -- 移除倒排索引中的引用
    for _, token in ipairs(doc._tokens or {}) do
        if self._index[token] then
            self._index[token][doc_id] = nil
            -- 如果 token 没有文档引用，清理
            local has_refs = false
            for _ in pairs(self._index[token]) do
                has_refs = true
                break
            end
            if not has_refs then
                self._index[token] = nil
            end
        end
    end

    -- 移除文档
    self._documents[doc_id] = nil
    self._document_count = self._document_count - 1
    self._last_update = os.time()

    return true
end

--- 更新文档索引
-- @tparam string doc_id 文档 ID @en Update document
-- @tparam table document 文档内容
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 更新索引中的文档 @en Update indexed document
-- @tparam string doc_id 文档 ID @en Document ID
-- @tparam table document 文档数据 @en Document data
function XiYuanSearchIndex:update_document(doc_id, document)
    self:remove_document(doc_id)
    return self:add_document(doc_id, document)
end

------------------------------------------------------------------------------
-- 搜索
------------------------------------------------------------------------------

--- 搜索文档
-- @tparam string query 查询字符串
-- @tparam table options 搜索选项
-- @tparam number options.limit 结果数量限制
-- @tparam number options.offset 结果偏移 @en Search
-- @tparam boolean options.fuzzy 是否模糊搜索
-- @treturn table 搜索结果
--- 搜索索引 @en Search index
-- @tparam string query 查询字符串 @en Query string
-- @tparam[opt] table options 搜索选项 @en Options
-- @treturn table 搜索结果 @en Search results
function XiYuanSearchIndex:search(query, options)
    options = options or {}
    local limit = options.limit or 50
    local offset = options.offset or 0
    local fuzzy = options.fuzzy or false

    -- 分词查询
    local query_tokens = self:_tokenize(query)

    if #query_tokens == 0 then
        return {
            results = {},
            total = 0,
            query = query,
        }
    end

    -- 收集匹配的文档
    local scores = {}

    for _, token in ipairs(query_tokens) do
        local matching_docs = self:_find_documents(token, fuzzy)

        for doc_id, weight in pairs(matching_docs) do
            scores[doc_id] = (scores[doc_id] or 0) + weight
        end
    end

    -- 排序
    local sorted = {}
    for doc_id, score in pairs(scores) do
        table.insert(sorted, { doc_id = doc_id, score = score })
    end

    table.sort(sorted, function(a, b)
        return a.score > b.score
    end)

    -- 分页
    local results = {}
    for i = offset + 1, math.min(offset + limit, #sorted) do
        local doc_id = sorted[i].doc_id
        local doc = self._documents[doc_id]
        if doc then
            table.insert(results, {
                id = doc_id,
                subject = doc.subject,
                from = doc.from,
                date = doc.date,
                snippet = doc.snippet,
                score = sorted[i].score,
            })
        end
    end

    return {
        results = results,
        total = #sorted,
        query = query,
        tokens = query_tokens,
    }
end

--- 查找匹配文档
-- @local
-- @tparam string token 搜索词
-- @tparam boolean fuzzy 是否模糊匹配
-- @treturn table 匹配的文档 ID 和权重
function XiYuanSearchIndex:_find_documents(token, fuzzy)
    local matches = {}

    if not fuzzy then
        -- 精确匹配
        if self._index[token] then
            for doc_id, count in pairs(self._index[token]) do
                matches[doc_id] = count
            end
        end
    else
        -- 模糊匹配
        local lower_token = token:lower()
        for indexed_token, docs in pairs(self._index) do
            if self:_fuzzy_match(lower_token, indexed_token:lower()) then
                for doc_id, count in pairs(docs) do
                    matches[doc_id] = (matches[doc_id] or 0) + count * 0.5 -- 模糊匹配权重降低
                end
            end
        end
    end

    return matches
end

--- 模糊匹配
-- @local
-- @tparam string s1 字符串1
-- @tparam string s2 字符串2
-- @treturn boolean 是否匹配
function XiYuanSearchIndex:_fuzzy_match(s1, s2)
    -- 简单的模糊匹配：前缀匹配或编辑距离
    if s1:sub(1, 1) == s2:sub(1, 1) then
        return true -- 开头相同
    end

    if s1:match("^" .. s2) or s2:match("^" .. s1) then
        return true -- 前缀匹配
    end

    return false
end

------------------------------------------------------------------------------
-- 分词
------------------------------------------------------------------------------

--- 文本分词
-- @local
-- @tparam string text 文本
-- @treturn table 词列表
--- 分词 @en Tokenize text
-- @tparam string text 文本 @en Text
-- @treturn table 分词列表 @en Tokens
function XiYuanSearchIndex:_tokenize(text)
    if not text then return {} end

    text = text:lower()
    text = text:gsub("[%p%s]+", " ")

    local cap = math.max(1, #text // 6)
    local tokens = table.create(cap, 0)
    local n = 0
    for word in text:gmatch("%S+") do
        if #word >= self._min_word_length and not self._stop_words[word] then
            n = n + 1
            tokens[n] = word
        end
    end

    return tokens
end

--- 提取可搜索文本
-- @local
-- @tparam table document 文档
-- @treturn string 可搜索文本
function XiYuanSearchIndex:_extract_text(document)
    local parts = table.create(5, 0)
    local n = 0

    if document.subject then n = n + 1; parts[n] = document.subject end
    if document.body    then n = n + 1; parts[n] = document.body    end
    if document.from    then n = n + 1; parts[n] = document.from    end
    if document.to      then n = n + 1; parts[n] = document.to      end
    if document.cc      then n = n + 1; parts[n] = document.cc      end

    return table.concat(parts, " ", 1, n)
end

--- 创建摘要
-- @local
-- @tparam string text 文本
-- @tparam number max_len 最大长度
-- @treturn string 摘要
function XiYuanSearchIndex:_create_snippet(text, max_len)
    if not text then
        return ""
    end

    text = text:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")

    if #text <= max_len then
        return text
    end

    return text:sub(1, max_len) .. "..."
end

------------------------------------------------------------------------------
-- 统计信息
------------------------------------------------------------------------------

--- 获取索引统计
-- @treturn table 统计信息
--- 获取统计信息 @en Get index statistics
-- @treturn table 统计信息 @en Statistics
function XiYuanSearchIndex:get_stats()
    local unique_terms = 0
    for _ in pairs(self._index) do
        unique_terms = unique_terms + 1
    end

    return {
        document_count = self._document_count,
        unique_terms = unique_terms,
        total_index_size = self:_estimate_size(),
        last_update = self._last_update,
        status = self._status,
    }
end

--- 估算索引大小
-- @local
-- @treturn number 大小 (字节)
function XiYuanSearchIndex:_estimate_size()
    local size = 0

    -- 估算文档存储
    for doc_id, doc in pairs(self._documents) do
        size = size + #doc_id + (doc.subject and #doc.subject or 0) + (doc.snippet and #doc.snippet or 0)
    end

    -- 估算索引存储
    for token, docs in pairs(self._index) do
        size = size + #token * 2 -- token 存储两次 (key + 在 doc 中)
    end

    return size
end

--- 获取索引状态
-- @treturn string 状态
--- 获取状态 @en Get index status
-- @treturn string 状态 @en Status
function XiYuanSearchIndex:get_status()
    return self._status
end

--- 获取文档数量
-- @treturn number 文档数量
--- 获取文档数量 @en Get document count
-- @treturn number 文档数量 @en Document count
function XiYuanSearchIndex:get_document_count()
    return self._document_count
end

------------------------------------------------------------------------------
-- 建议
------------------------------------------------------------------------------

--- 获取搜索建议
-- @tparam string prefix 前缀 @en Suggest
-- @tparam number limit 数量限制
-- @treturn table 建议列表
function XiYuanSearchIndex:suggest(prefix, limit)
    limit = limit or 10
    local suggestions = {}
    local lower_prefix = prefix:lower()

    -- 收集匹配的词
    for token in pairs(self._index) do
        if token:lower():sub(1, #lower_prefix) == lower_prefix then
            table.insert(suggestions, token)
        end
    end

    -- 按频率排序
    table.sort(suggestions, function(a, b)
        local count_a = 0
        for _ in pairs(self._index[a]) do count_a = count_a + 1 end
        local count_b = 0
        for _ in pairs(self._index[b]) do count_b = count_b + 1 end
        return count_a > count_b
    end)

    -- 限制数量
    local result = {}
    for i = 1, math.min(limit, #suggestions) do
        table.insert(result, suggestions[i])
    end

    return result
end

--- 获取热门搜索词
-- @tparam number limit 数量限制
-- @treturn table 热门词列表
function XiYuanSearchIndex:get_popular_terms(limit)
    limit = limit or 20
    local terms = {}

    for token, docs in pairs(self._index) do
        local count = 0
        for _ in pairs(docs) do
            count = count + 1
        end
        table.insert(terms, { term = token, count = count })
    end

    table.sort(terms, function(a, b)
        return a.count > b.count
    end)

    local result = {}
    for i = 1, math.min(limit, #terms) do
        table.insert(result, terms[i].term)
    end

    return result
end

------------------------------------------------------------------------------
-- 持久化 @en Save
------------------------------------------------------------------------------ @en Save

--- 保存索引到磁盘 @en Save
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息 @en Save
--- 保存索引 @en Save index to storage
function XiYuanSearchIndex:save()
    -- 简化实现：序列化为 Lua 表
    local data = {
        index = self._index,
        documents = self._documents,
        stats = self:get_stats(),
    }

    -- 使用简单格式保存
    local path = self._index_path .. ".lua"
    local file, err = io.open(path, "w")
    if not file then
        return false, err
    end

    -- 简单序列化 (实际应使用更好的序列化)
    file:write("return " .. self:_serialize_table(data))
    file:close()

    return true
end

--- 加载索引 @en Load
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息 @en Load
--- 加载索引 @en Load index from storage
function XiYuanSearchIndex:load()
    local path = self._index_path .. ".lua"

    local file, err = io.open(path, "r")
    if not file then
        -- 索引不存在，从头开始
        return self:init()
    end

    local content = file:read("*a")
    file:close()

    local chunk, err = load(content)
    if not chunk then
        return false, err
    end

    local ok, data = pcall(chunk)
    if not ok then
        return false, data
    end

    self._index = data.index or {}
    self._documents = data.documents or {}

    return true
end

--- 简单序列化
-- @local
-- @tparam table t 表
-- @treturn string 序列化字符串
function XiYuanSearchIndex:_serialize_table(t)
    if type(t) ~= "table" then
        return tostring(t)
    end

    local parts = {"{"}
    for k, v in pairs(t) do
        local key = type(k) == "string" and ('"' .. k .. '"') or tostring(k)
        local val

        if type(v) == "table" then
            val = self:_serialize_table(v)
        elseif type(v) == "string" then
            val = '"' .. v:gsub('"', '\\"') .. '"'
        else
            val = tostring(v)
        end

        table.insert(parts, key .. "=" .. val .. ",")
    end
    table.insert(parts, "}")

    return table.concat(parts)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanSearchIndex
