--[[
  xiyuan_search/query.lua - 搜索查询构建

  提供复杂搜索查询的构建和优化
]]

local Query = {}
Query.__index = Query

-- 查询操作符
local OPERATOR = {
    AND = "AND",
    OR = "OR",
    NOT = "NOT",
    PHRASE = "PHRASE",
    NEAR = "NEAR",
    REGEX = "REGEX",
}

-- 查询类型
local QUERY_TYPE = {
    TERM = "term",
    PHRASE = "phrase",
    WILDCARD = "wildcard",
    RANGE = "range",
    BOOLEAN = "boolean",
    NESTED = "nested",
}

-- 创建查询对象
function Query.new()
    local self = setmetatable({}, Query)

    self.type = nil
    self.field = nil
    self.value = nil
    self.children = {}
    self.operator = nil
    self.boost = 1.0
    self.negate = false

    return self
end

-- 创建术语查询
function Query.term(field, value)
    local q = Query.new()
    q.type = QUERY_TYPE.TERM
    q.field = field
    q.value = value
    return q
end

-- 创建短语查询
function Query.phrase(field, value)
    local q = Query.new()
    q.type = QUERY_TYPE.PHRASE
    q.field = field
    q.value = value
    return q
end

-- 创建通配符查询
function Query.wildcard(field, pattern)
    local q = Query.new()
    q.type = QUERY_TYPE.WILDCARD
    q.field = field
    q.value = pattern
    return q
end

-- 创建范围查询
function Query.range(field, options)
    local q = Query.new()
    q.type = QUERY_TYPE.RANGE
    q.field = field
    q.value = options
    return q
end

-- 创建布尔查询
function Query.boolean()
    local q = Query.new()
    q.type = QUERY_TYPE.BOOLEAN
    return q
end

-- 创建嵌套查询
function Query.nested(path)
    local q = Query.new()
    q.type = QUERY_TYPE.NESTED
    q.value = path
    return q
end

-- 添加 MUST 子句
function Query:add_must(sub_query)
    if self.type ~= QUERY_TYPE.BOOLEAN then
        error("Can only add must to boolean query")
    end

    table.insert(self.children, {
        operator = OPERATOR.AND,
        query = sub_query,
    })

    return self
end

-- 添加 SHOULD 子句
function Query:add_should(sub_query)
    if self.type ~= QUERY_TYPE.BOOLEAN then
        error("Can only add should to boolean query")
    end

    table.insert(self.children, {
        operator = OPERATOR.OR,
        query = sub_query,
    })

    return self
end

-- 添加 MUST_NOT 子句
function Query:add_must_not(sub_query)
    if self.type ~= QUERY_TYPE.BOOLEAN then
        error("Can only add must_not to boolean query")
    end

    table.insert(self.children, {
        operator = OPERATOR.NOT,
        query = sub_query,
    })

    return self
end

-- 设置 boost
function Query:set_boost(boost)
    self.boost = boost
    return self
end

-- 否定查询
function Query:negate()
    self.negate = true
    return self
end

-- 字段快捷方法
function Query:field(field)
    self.field = field
    return self
end

-- 解析查询字符串
function Query.parse(query_string)
    local tokens = Query._tokenize(query_string)

    if #tokens == 0 then
        return nil
    end

    return Query._parse_tokens(tokens)
end

-- 分词
function Query._tokenize(text)
    local tokens = {}
    local current = ""
    local in_phrase = false

    for i = 1, #text do
        local char = text:sub(i, i)

        if char == '"' then
            if in_phrase then
                if #current > 0 then
                    table.insert(tokens, { type = "phrase", value = current })
                end
                current = ""
                in_phrase = false
            else
                if #current > 0 then
                    table.insert(tokens, { type = "word", value = current })
                end
                current = ""
                in_phrase = true
            end
        elseif char == " " or char == "\t" then
            if #current > 0 then
                if in_phrase then
                    current = current .. char
                else
                    table.insert(tokens, { type = "word", value = current })
                    current = ""
                end
            end
        else
            current = current .. char
        end
    end

    if #current > 0 then
        table.insert(tokens, { type = "word", value = current })
    end

    return tokens
end

-- 解析 tokens
function Query._parse_tokens(tokens)
    if #tokens == 0 then
        return nil
    end

    if #tokens == 1 then
        local token = tokens[1]
        if token.type == "phrase" then
            return Query.phrase(nil, token.value)
        else
            return Query.term(nil, token.value)
        end
    end

    -- 构建布尔查询
    local bool_query = Query.boolean()

    for _, token in ipairs(tokens) do
        local sub_query

        if token.value:upper() == "AND" then
            -- 跳过操作符
        elseif token.value:upper() == "OR" then
            -- 跳过操作符
        elseif token.value:upper() == "NOT" then
            -- 标记下一个查询为否定
        else
            if token.type == "phrase" then
                sub_query = Query.phrase(nil, token.value)
            else
                sub_query = Query.term(nil, token.value)
            end
        end
    end

    return bool_query
end

-- 构建查询字符串
function Query:to_string()
    if self.type == QUERY_TYPE.TERM then
        return self.field and self.field .. ":" .. self.value or self.value
    elseif self.type == QUERY_TYPE.PHRASE then
        return self.field and self.field .. ':"' .. self.value .. '"' or '"' .. self.value .. '"'
    elseif self.type == QUERY_TYPE.WILDCARD then
        return self.field and self.field .. ":" .. self.value or self.value
    elseif self.type == QUERY_TYPE.RANGE then
        local parts = {}
        if self.value.gte then
            table.insert(parts, "[" .. (self.value.gte or "*") .. " TO " .. (self.value.lte or "*") .. "]")
        end
        return self.field and self.field .. ":" .. table.concat(parts, " ") or table.concat(parts, " ")
    elseif self.type == QUERY_TYPE.BOOLEAN then
        local parts = {}
        for _, child in ipairs(self.children) do
            local child_str = child.query:to_string()
            if child.operator == OPERATOR.NOT then
                child_str = "NOT " .. child_str
            elseif child.operator == OPERATOR.OR then
                child_str = "OR " .. child_str
            else
                child_str = child_str
            end
            table.insert(parts, child_str)
        end
        return table.concat(parts, " AND ")
    end

    return ""
end

-- 构建 IMAP 搜索字符串
function Query:to_imap()
    if self.type == QUERY_TYPE.TERM then
        return { self.field or "TEXT", self.value }
    elseif self.type == QUERY_TYPE.PHRASE then
        return { self.field or "TEXT", self.value }
    elseif self.type == QUERY_TYPE.BOOLEAN then
        local parts = {}
        for _, child in ipairs(self.children) do
            local child_parts = child.query:to_imap()
            if child.operator == OPERATOR.NOT then
                table.insert(child_parts, 1, "NOT")
            elseif child.operator == OPERATOR.OR then
                table.insert(child_parts, 1, "OR")
            end
            for _, part in ipairs(child_parts) do
                table.insert(parts, part)
            end
        end
        return parts
    end

    return {}
end

-- 从自然语言构建查询
function Query.from_natural_language(text)
    local query = Query.boolean()

    -- 检测发件人
    local from_match = text:match("from:([^%s]+)")
    if from_match then
        query:add_must(Query.term("from", from_match))
    end

    -- 检测收件人
    local to_match = text:match("to:([^%s]+)")
    if to_match then
        query:add_must(Query.term("to", to_match))
    end

    -- 检测主题
    local subject_match = text:match("subject:([^%s]+)")
    if subject_match then
        query:add_must(Query.term("subject", subject_match))
    end

    -- 检测关键词
    local keywords = {}
    text = text:gsub("from:[^%s]+", "")
    text = text:gsub("to:[^%s]+", "")
    text = text:gsub("subject:[^%s]+", "")

    for word in text:gmatch("%w+") do
        if #word > 2 then
            table.insert(keywords, word)
        end
    end

    if #keywords > 0 then
        for _, keyword in ipairs(keywords) do
            query:add_should(Query.term("body", keyword))
        end
    end

    return query
end

-- 优化查询
function Query:optimize()
    -- 移除空的子查询
    if self.type == QUERY_TYPE.BOOLEAN then
        local new_children = {}
        for _, child in ipairs(self.children) do
            if child.query and child.query.type then
                table.insert(new_children, child)
            end
        end
        self.children = new_children

        -- 如果只有一个子查询，提升它
        if #self.children == 1 then
            return self.children[1].query
        end

        -- 如果没有子查询，返回 nil
        if #self.children == 0 then
            return nil
        end
    end

    return self
end

Query.OPERATOR = OPERATOR
Query.TYPE = QUERY_TYPE

return Query
