--[[
  xiyuan_search/engine.lua - 搜索引擎

  提供全文搜索功能
]]

local Engine = {}
Engine.__index = Engine

-- 搜索引擎类型
local ENGINE_TYPE = {
    LOCAL = "local",
    XAPIAN = "xapian",
    LUCENE = "lucene",
    SOLR = "solr",
}

-- 创建搜索引擎
function Engine.new(config)
    local self = setmetatable({}, Engine)

    config = config or {}

    self.type = config.type or ENGINE_TYPE.LOCAL
    self.data_dir = config.data_dir or "~/.xiyuan/search"

    -- 索引配置
    self.index_config = {
        fields = config.fields or {
            "subject", "from", "to", "cc", "body", "attachments",
        },
        stemming = config.stemming ~= false,
        stop_words = config.stop_words or {
            "a", "an", "and", "are", "as", "at", "be", "by", "for",
            "from", "has", "he", "in", "is", "it", "its", "of", "on",
            "that", "the", "to", "was", "will", "with",
        },
        min_word_length = config.min_word_length or 2,
        max_word_length = config.max_word_length or 50,
    }

    -- 索引数据
    self.index = {}

    -- 查询缓存
    self.query_cache = config.query_cache ~= false
    self.cache = {}

    return self
end

-- 索引邮件
function Engine:index_message(message)
    if not message or not message.uid then
        return false, "Invalid message"
    end

    local doc = {
        uid = message.uid,
        subject = message.subject or "",
        from = self:_extract_addresses(message.from),
        to = self:_extract_addresses(message.to),
        cc = self:_extract_addresses(message.cc),
        body = message.body or "",
        date = message.date,
        flags = message.flags or {},
        attachments = message.attachments or {},
    }

    -- 提取和索引文本
    local index_doc = self:_create_index_document(doc)

    self.index[message.uid] = index_doc

    return true
end

-- 创建索引文档
function Engine:_create_index_document(doc)
    local terms = {}

    -- 索引主题
    if doc.subject then
        self:_add_terms(terms, doc.subject, 10)
    end

    -- 索引发件人
    if doc.from then
        self:_add_terms(terms, doc.from, 5)
    end

    -- 索引收件人
    if doc.to then
        self:_add_terms(terms, doc.to, 3)
    end

    -- 索引正文
    if doc.body then
        self:_add_terms(terms, doc.body, 1)
    end

    -- 索引附件名
    for _, attachment in ipairs(doc.attachments) do
        self:_add_terms(terms, attachment, 2)
    end

    return {
        uid = doc.uid,
        terms = terms,
        date = doc.date,
        flags = doc.flags,
    }
end

-- 提取地址
function Engine:_extract_addresses(addresses)
    if not addresses then
        return ""
    end

    if type(addresses) == "string" then
        return addresses
    end

    local parts = {}

    if type(addresses) == "table" then
        for _, addr in ipairs(addresses) do
            if type(addr) == "table" then
                table.insert(parts, addr.name or "")
                table.insert(parts, addr.mailbox or "")
                table.insert(parts, addr.host or "")
            else
                table.insert(parts, tostring(addr))
            end
        end
    end

    return table.concat(parts, " ")
end

-- 添加术语
function Engine:_add_terms(terms, text, weight)
    if not text or text == "" then
        return
    end

    local words = self:_tokenize(text)

    for _, word in ipairs(words) do
        local term = word:lower()

        -- 应用词干（简化实现）
        if self.index_config.stemming then
            term = self:_stem(term)
        end

        if not terms[term] then
            terms[term] = 0
        end

        terms[term] = terms[term] + weight
    end
end

-- 分词
function Engine:_tokenize(text)
    local words = {}

    -- 简单的分词：按空格和标点分割
    for word in text:gmatch("[%w]+") do
        if #word >= self.index_config.min_word_length and
           #word <= self.index_config.max_word_length then
            -- 检查是否是停用词
            local is_stop_word = false
            for _, stop in ipairs(self.index_config.stop_words) do
                if word:lower() == stop then
                    is_stop_word = true
                    break
                end
            end

            if not is_stop_word then
                table.insert(words, word)
            end
        end
    end

    return words
end

-- 简化词干提取
function Engine:_stem(word)
    -- 简化实现：移除常见后缀
    word = word:gsub("ing$", "")
    word = word:gsub("ed$", "")
    word = word:gsub("es$", "")
    word = word:gsub("s$", "")
    word = word:gsub("ly$", "")
    return word
end

-- 搜索
function Engine:search(query)
    local query_terms = self:_parse_query(query)

    if #query_terms == 0 then
        return {}
    end

    -- 检查缓存
    local cache_key = table.concat(query_terms, " ")
    if self.query_cache and self.cache[cache_key] then
        return self.cache[cache_key]
    end

    -- 计算每个文档的得分
    local results = {}

    for uid, doc in pairs(self.index) do
        local score = self:_calculate_score(doc, query_terms)

        if score > 0 then
            table.insert(results, {
                uid = uid,
                score = score,
                doc = doc,
            })
        end
    end

    -- 按分数排序
    table.sort(results, function(a, b)
        return a.score > b.score
    end)

    -- 缓存结果
    if self.query_cache then
        self.cache[cache_key] = results
    end

    return results
end

-- 解析查询
function Engine:_parse_query(query)
    local terms = {}

    if type(query) == "string" then
        local words = self:_tokenize(query)
        for _, word in ipairs(words) do
            table.insert(terms, word:lower())
        end
    elseif type(query) == "table" then
        for _, term in ipairs(query) do
            table.insert(terms, term:lower())
        end
    end

    return terms
end

-- 计算得分
function Engine:_calculate_score(doc, query_terms)
    local score = 0

    for _, term in ipairs(query_terms) do
        -- 应用词干
        if self.index_config.stemming then
            term = self:_stem(term)
        end

        -- 词频得分
        if doc.terms[term] then
            score = score + doc.terms[term]
        end

        -- 部分匹配
        for doc_term, weight in pairs(doc.terms) do
            if doc_term:find(term, 1, true) then
                score = score + (weight * 0.5)
            end
        end
    end

    return score
end

-- 从索引中移除
function Engine:remove_message(uid)
    if self.index[uid] then
        self.index[uid] = nil
        return true
    end
    return false
end

-- 清空索引
function Engine:clear()
    self.index = {}
    self.cache = {}
end

-- 保存索引
function Engine:save()
    local Storage = require("src.storage.xiyuan_storage")
    local storage = Storage.new({
        data_dir = self.data_dir,
    })

    storage:save("index.json", self.index)

    return true
end

-- 加载索引
function Engine:load()
    local Storage = require("src.storage.xiyuan_storage")
    local storage = Storage.new({
        data_dir = self.data_dir,
    })

    local index = storage:load("index.json")

    if index and type(index) == "table" then
        self.index = index
        return true
    end

    return false
end

-- 获取索引统计
function Engine:get_stats()
    local term_count = 0
    local doc_count = 0

    for uid, doc in pairs(self.index) do
        doc_count = doc_count + 1
        for term in pairs(doc.terms) do
            term_count = term_count + 1
        end
    end

    return {
        document_count = doc_count,
        term_count = term_count,
        cache_size = #self.cache,
    }
end

Engine.TYPE = ENGINE_TYPE

return Engine
