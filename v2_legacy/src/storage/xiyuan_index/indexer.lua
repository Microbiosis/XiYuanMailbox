---
--- 汐源邮箱索引系统 - 索引器
--- 邮件全文索引和字段索引
---

local xiyuan_index = {}
local _M = xiyuan_index

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Indexer"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_path = require("xiyuan.xiyuan_utils").path
local xiyuan_string = require("xiyuan.xiyuan_utils").string
local xiyuan_time = require("xiyuan.xiyuan_utils").time
local xiyuan_table = require("xiyuan.xiyuan_utils").table

-- ============================================
-- 分词器
-- ============================================

local Tokenizer = {}
Tokenizer.__index = Tokenizer

--- 创建分词器
function Tokenizer.create(options)
    local self = setmetatable({}, Tokenizer)

    options = options or {}

    self.min_length = options.min_length or 2  -- 最小词长
    self.max_length = options.max_length or 50  -- 最大词长
    self.lowercase = options.lowercase ~= false  -- 是否转小写
    self.stem = options.stem or false  -- 是否词干提取
    self.stop_words = options.stop_words or self:_default_stop_words()

    return self
end

--- 默认停用词
function Tokenizer:_default_stop_words()
    return {
        -- 英文
        ["the"] = true, ["a"] = true, ["an"] = true, ["and"] = true,
        ["or"] = true, ["but"] = true, ["in"] = true, ["on"] = true,
        ["at"] = true, ["to"] = true, ["for"] = true, ["of"] = true,
        ["with"] = true, ["by"] = true, ["from"] = true, ["as"] = true,
        ["is"] = true, ["was"] = true, ["are"] = true, ["were"] = true,
        ["be"] = true, ["been"] = true, ["being"] = true, ["have"] = true,
        ["has"] = true, ["had"] = true, ["do"] = true, ["does"] = true,
        ["did"] = true, ["will"] = true, ["would"] = true, ["could"] = true,
        ["should"] = true, ["may"] = true, ["might"] = true, ["must"] = true,
        -- 中文
        ["的"] = true, ["了"] = true, ["在"] = true, ["是"] = true,
        ["我"] = true, ["有"] = true, ["和"] = true, ["就"] = true,
        ["不"] = true, ["人"] = true, ["都"] = true, ["一"] = true,
        ["一个"] = true, ["上"] = true, ["也"] = true, ["很"] = true,
        ["到"] = true, ["说"] = true, ["要"] = true, ["去"] = true,
        ["你"] = true, ["会"] = true, ["着"] = true, ["没有"] = true,
        ["看"] = true, ["好"] = true, ["自己"] = true, ["这"] = true,
    }
end

--- 分词
function Tokenizer:tokenize(text)
    if not text or text == "" then
        return {}
    end

    local tokens = {}

    -- 统一转小写
    if self.lowercase then
        text = string_lower(text)
    end

    -- 按空格和标点分割
    -- 先处理中英文混合情况
    local words = {}

    -- 英文单词提取
    for word in text:gmatch("[%w]+") do
        if #word >= self.min_length and #word <= self.max_length then
            if not self.stop_words[word] then
                table.insert(words, word)
            end
        end
    end

    -- 中文字符提取（简化版）
    -- 实际应用中应该使用更好的中文分词库
    for char in text:gmatch("[^\x00-\x7F]") do
        if not self.stop_words[char] then
            table.insert(words, char)
        end
    end

    -- 去重
    local seen = {}
    for _, token in ipairs(words) do
        if not seen[token] then
            seen[token] = true
            table.insert(tokens, token)
        end
    end

    return tokens
end

--- 规范化词
function Tokenizer:normalize(token)
    token = string_lower(token)

    -- 移除前后空白
    token = token:gsub("^%s+", "")
    token = token:gsub("%s+$", "")

    return token
end

-- ============================================
-- 倒排索引
-- ============================================

local InvertedIndex = {}
InvertedIndex.__index = InvertedIndex

--- 创建倒排索引
function InvertedIndex.create()
    local self = setmetatable({}, InvertedIndex)

    self.index = {}  -- token -> { doc_id -> positions }
    self.documents = {}  -- doc_id -> { tokens, metadata }

    return self
end

--- 添加文档
function InvertedIndex:add_document(doc_id, content, metadata)
    local tokenizer = Tokenizer.create()
    local tokens = tokenizer:tokenize(content)

    -- 存储文档
    self.documents[doc_id] = {
        tokens = tokens,
        metadata = metadata or {},
        indexed_at = xiyuan_time.time(),
    }

    -- 更新倒排索引
    local positions = {}
    for i, token in ipairs(tokens) do
        if not self.index[token] then
            self.index[token] = {}
        end

        if not self.index[token][doc_id] then
            self.index[token][doc_id] = {}
        end

        table.insert(self.index[token][doc_id], i)
    end

    return true
end

--- 获取文档
function InvertedIndex:get_document(doc_id)
    return self.documents[doc_id]
end

--- 删除文档
function InvertedIndex:remove_document(doc_id)
    local doc = self.documents[doc_id]
    if not doc then
        return false
    end

    -- 从倒排索引中移除
    for _, token in ipairs(doc.tokens) do
        if self.index[token] then
            self.index[token][doc_id] = nil

            -- 如果没有文档引用该词，删除该词
            local empty = true
            for _ in pairs(self.index[token]) do
                empty = false
                break
            end
            if empty then
                self.index[token] = nil
            end
        end
    end

    self.documents[doc_id] = nil
    return true
end

--- 搜索
function InvertedIndex:search(query)
    local tokenizer = Tokenizer.create()
    local query_tokens = tokenizer:tokenize(query)

    if #query_tokens == 0 then
        return {}
    end

    -- 统计每个文档的匹配次数
    local scores = {}

    for _, token in ipairs(query_tokens) do
        local posting = self.index[token]
        if posting then
            for doc_id, positions in pairs(posting) do
                if not scores[doc_id] then
                    scores[doc_id] = 0
                end
                scores[doc_id] = scores[doc_id] + #positions
            end
        end
    end

    -- 排序
    local results = {}
    for doc_id, score in pairs(scores) do
        table.insert(results, {
            doc_id = doc_id,
            score = score,
            document = self.documents[doc_id],
        })
    end

    table.sort(results, function(a, b)
        return a.score > b.score
    end)

    return results
end

--- 获取索引统计
function InvertedIndex:get_stats()
    local doc_count = 0
    local token_count = 0

    for doc_id in pairs(self.documents) do
        doc_count = doc_count + 1
    end

    for token in pairs(self.index) do
        token_count = token_count + 1
    end

    return {
        documents = doc_count,
        unique_tokens = token_count,
        total_tokens = self:_count_total_tokens(),
    }
end

function InvertedIndex:_count_total_tokens()
    local count = 0
    for doc_id, doc in pairs(self.documents) do
        count = count + #doc.tokens
    end
    return count
end

-- ============================================
-- 字段索引
-- ============================================

local FieldIndex = {}
FieldIndex.__index = FieldIndex

--- 创建字段索引
function FieldIndex.create(fields)
    local self = setmetatable({}, FieldIndex)

    self.fields = fields or {}  -- 字段定义
    self.indexes = {}  -- field -> { value -> [doc_ids] }
    self.documents = {}  -- doc_id -> { field -> value }

    return self
end

--- 添加文档
function FieldIndex:add_document(doc_id, values)
    self.documents[doc_id] = values

    for field, value in pairs(values) do
        if not self.indexes[field] then
            self.indexes[field] = {}
        end

        -- 支持多值字段
        if type(value) == "table" then
            for _, v in ipairs(value) do
                self:_index_value(doc_id, field, v)
            end
        else
            self:_index_value(doc_id, field, value)
        end
    end

    return true
end

--- 索引单个值
function FieldIndex:_index_value(doc_id, field, value)
    local key = tostring(value):lower()

    if not self.indexes[field][key] then
        self.indexes[field][key] = {}
    end

    table.insert(self.indexes[field][key], doc_id)
end

--- 获取文档
function FieldIndex:get_document(doc_id)
    return self.documents[doc_id]
end

--- 删除文档
function FieldIndex:remove_document(doc_id)
    local values = self.documents[doc_id]
    if not values then
        return false
    end

    for field, value in pairs(values) do
        if type(value) == "table" then
            for _, v in ipairs(value) do
                self:_remove_from_index(doc_id, field, v)
            end
        else
            self:_remove_from_index(doc_id, field, value)
        end
    end

    self.documents[doc_id] = nil
    return true
end

--- 从索引移除
function FieldIndex:_remove_from_index(doc_id, field, value)
    local key = tostring(value):lower()
    local bucket = self.indexes[field][key]

    if bucket then
        for i, id in ipairs(bucket) do
            if id == doc_id then
                table.remove(bucket, i)
                break
            end
        end

        if #bucket == 0 then
            self.indexes[field][key] = nil
        end
    end
end

--- 精确查询
function FieldIndex:get_by_field(field, value)
    local key = tostring(value):lower()
    local bucket = self.indexes[field] and self.indexes[field][key]

    if not bucket then
        return {}
    end

    return bucket
end

--- 范围查询（仅支持数值和日期）
function FieldIndex:get_by_range(field, min, max)
    local results = {}

    for key, doc_ids in pairs(self.indexes[field] or {}) do
        local num_key = tonumber(key)
        if num_key then
            if (not min or num_key >= min) and (not max or num_key <= max) then
                for _, doc_id in ipairs(doc_ids) do
                    table.insert(results, doc_id)
                end
            end
        end
    end

    return results
end

-- ============================================
-- 主索引器
-- ============================================

local MailIndexer = {}
MailIndexer.__index = MailIndexer

--- 创建邮件索引器
function _M.create_indexer(options)
    local self = setmetatable({}, MailIndexer)

    options = options or {}

    self.data_path = options.data_path or "./data/index"
    self.index_full_text = options.index_full_text ~= false
    self.index_attachments = options.index_attachments ~= false

    -- 索引实例
    self.full_text_index = InvertedIndex.create()
    self.field_index = FieldIndex.create({
        "uid",
        "message_id",
        "subject",
        "from",
        "to",
        "cc",
        "date",
        "folder",
        "flags",
        "size",
    })

    self._dirty = false

    return self
end

--- 索引邮件
function MailIndexer:index_message(message)
    local doc_id = message.uid or message.message_id

    if not doc_id then
        return false, "Message must have uid or message_id"
    end

    -- 索引全文
    if self.index_full_text then
        local full_text = self:_build_full_text(message)
        self.full_text_index:add_document(doc_id, full_text, {
            uid = message.uid,
            message_id = message.message_id,
        })
    end

    -- 索引字段
    local fields = {
        uid = message.uid,
        message_id = message.message_id,
        subject = message.subject,
        from = self:_extract_address(message.from),
        to = self:_extract_addresses(message.to),
        cc = self:_extract_addresses(message.cc),
        date = message.date and xiyuan_time.time(message.date) or nil,
        folder = message.folder,
        flags = message.flags,
        size = message.size,
    }

    self.field_index:add_document(doc_id, fields)

    self._dirty = true
    return true
end

--- 构建全文内容
function MailIndexer:_build_full_text(message)
    local parts = {}

    -- 主题
    if message.subject then
        table.insert(parts, message.subject)
    end

    -- 发件人
    if message.from then
        table.insert(parts, self:_extract_address(message.from))
    end

    -- 收件人
    if message.to then
        table.insert(parts, self:_extract_addresses(message.to))
    end

    -- 正文
    if message.body then
        table.insert(parts, message.body)
    end

    return table.concat(parts, " ")
end

--- 提取邮件地址
function MailIndexer:_extract_address(address)
    if not address then return "" end

    if type(address) == "string" then
        -- 格式: "Name" <email@example.com>
        local email = address:match("<(.+)>")
        return email or address
    elseif address.address then
        return address.address
    end

    return ""
end

--- 提取多个邮件地址
function MailIndexer:_extract_addresses(addresses)
    if not addresses then return "" end

    if type(addresses) == "string" then
        return self:_extract_address(addresses)
    elseif type(addresses) == "table" then
        local result = {}
        for _, addr in ipairs(addresses) do
            table.insert(result, self:_extract_address(addr))
        end
        return table.concat(result, " ")
    end

    return ""
end

--- 删除邮件索引
function MailIndexer:remove_message(uid)
    self.full_text_index:remove_document(uid)
    self.field_index:remove_document(uid)
    self._dirty = true
    return true
end

--- 搜索邮件
function MailIndexer:search(query)
    local results = self.full_text_index:search(query)

    local messages = {}
    for _, result in ipairs(results) do
        local fields = self.field_index:get_document(result.doc_id)
        if fields then
            table.insert(messages, {
                uid = fields.uid,
                message_id = fields.message_id,
                subject = fields.subject,
                from = fields.from,
                to = fields.to,
                date = fields.date,
                score = result.score,
            })
        end
    end

    return messages
end

--- 按字段搜索
function MailIndexer:search_by_field(field, value)
    local doc_ids = self.field_index:get_by_field(field, value)

    local messages = {}
    for _, doc_id in ipairs(doc_ids) do
        local fields = self.field_index:get_document(doc_id)
        if fields then
            table.insert(messages, fields)
        end
    end

    return messages
end

--- 按日期范围搜索
function MailIndexer:search_by_date_range(start_date, end_date)
    local start_time = xiyuan_time.time(start_date)
    local end_time = xiyuan_time.time(end_date)

    local doc_ids = self.field_index:get_by_range("date", start_time, end_time)

    local messages = {}
    for _, doc_id in ipairs(doc_ids) do
        local fields = self.field_index:get_document(doc_id)
        if fields then
            table.insert(messages, fields)
        end
    end

    return messages
end

--- 获取统计
function MailIndexer:get_stats()
    return {
        full_text = self.full_text_index:get_stats(),
        documents = xiyuan_table.count(self.field_index.documents),
        dirty = self._dirty,
    }
end

--- 保存索引
function MailIndexer:save()
    -- 确保目录存在
    xiyuan_path.mkdir(self.data_path)

    -- 保存字段索引
    local field_index_path = xiyuan_path.join(self.data_path, "field_index.lua")
    local ok, err = xiyuan_path.write_file(field_index_path,
        "return " .. xiyuan_table.to_json(self.field_index.documents))

    self._dirty = false
    return ok, err
end

--- 加载索引
function MailIndexer:load()
    local field_index_path = xiyuan_path.join(self.data_path, "field_index.lua")

    if xiyuan_path.exists(field_index_path) then
        local content, err = xiyuan_path.read_file(field_index_path)
        if content then
            local ok, documents = pcall(load, "return " .. content)
            if ok and documents then
                for doc_id, values in pairs(documents) do
                    self.field_index:add_document(doc_id, values)
                end
            end
        end
    end

    self._dirty = false
    return true
end

return _M
