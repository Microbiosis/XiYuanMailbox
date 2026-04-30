---
--- 汐源邮箱索引系统 - 搜索模块
--- 高级搜索查询解析和执行
---

local xiyuan_index_search = {}
local _M = xiyuan_index_search

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Index Search"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_time = require("xiyuan.xiyuan_utils").time
local xiyuan_string = require("xiyuan.xiyuan_utils").string

-- ============================================
-- 查询解析器
-- ============================================

local QueryParser = {}
QueryParser.__index = QueryParser

--- 创建查询解析器
function QueryParser.create()
    local self = setmetatable({}, QueryParser)
    return self
end

--- 解析查询字符串
function QueryParser:parse(query_str)
    local query = {
        type = "compound",
        operator = "AND",
        conditions = {},
    }

    -- 预处理
    query_str = query_str or ""
    query_str = xiyuan_string.trim(query_str)

    if query_str == "" then
        return query
    end

    -- 分割条件
    local conditions = self:_split_conditions(query_str)

    for _, condition_str in ipairs(conditions) do
        local condition = self:_parse_condition(condition_str)
        if condition then
            table.insert(query.conditions, condition)
        end
    end

    return query
end

--- 分割条件
function QueryParser:_split_conditions(query_str)
    local conditions = {}
    local current = ""
    local paren_depth = 0
    local in_quote = false

    for i = 1, #query_str do
        local char = query_str:sub(i, i)

        if char == '"' then
            in_quote = not in_quote
            current = current .. char
        elseif char == "(" then
            paren_depth = paren_depth + 1
            current = current .. char
        elseif char == ")" then
            paren_depth = paren_depth - 1
            current = current .. char
        elseif char == " " and not in_quote and paren_depth == 0 then
            if current ~= "" then
                table.insert(conditions, current)
                current = ""
            end
        else
            current = current .. char
        end
    end

    if current ~= "" then
        table.insert(conditions, current)
    end

    return conditions
end

--- 解析单个条件
function QueryParser:_parse_condition(condition_str)
    condition_str = xiyuan_string.trim(condition_str)

    -- 处理组合条件 (field:value)
    local field, operator, value = condition_str:match("^(%w+)([<>:]+)(.+)$")

    if field and operator and value then
        return self:_build_condition(field, operator, value)
    end

    -- 处理范围条件 [from TO to]
    local from, to = condition_str:match("^%[(.-)%s+TO%s+(.-)%]$")
    if from and to then
        return {
            type = "range",
            field = "date",
            from = from,
            to = to,
        }
    end

    -- 处理 OR 组合
    if condition_str:lower() == "or" then
        return nil  -- 特殊处理
    end

    -- 默认作为全文搜索
    return {
        type = "fulltext",
        value = condition_str:gsub('^"(.*)"$', "%1"),
    }
end

--- 构建条件
function QueryParser:_build_condition(field, operator, value)
    value = xiyuan_string.trim(value)
    value = value:gsub('^"(.*)"$', "%1")

    local condition = {
        field = field:lower(),
        operator = self:_normalize_operator(operator),
        value = value,
    }

    -- 转换日期
    if condition.field == "date" then
        condition.value = self:_parse_date(value)
    elseif condition.field == "since" then
        condition.field = "date"
        condition.operator = ">="
        condition.value = self:_parse_date(value)
    elseif condition.field == "before" then
        condition.field = "date"
        condition.operator = "<="
        condition.value = self:_parse_date(value)
    end

    -- 转换大小
    if condition.field == "size" then
        condition.value = self:_parse_size(value)
    end

    return condition
end

--- 规范化操作符
function QueryParser:_normalize_operator(operator)
    if operator == ":" or operator == "=" then
        return "="
    elseif operator == ":>" or operator == ">" then
        return ">"
    elseif operator == ":<" or operator == "<" then
        return "<"
    elseif operator == ":>=" or operator == ">=" then
        return ">="
    elseif operator == ":<=" or operator == "<=" then
        return "<="
    elseif operator == ":!=" or operator == "!~" then
        return "!="
    elseif operator == ":~" then
        return "~"  -- 正则匹配
    end

    return "="
end

--- 解析日期
function QueryParser:_parse_date(date_str)
    date_str = xiyuan_string.trim(date_str)

    -- 相对日期
    if date_str:match("^%d+[dDwWmMyY]$") then
        return self:_parse_relative_date(date_str)
    end

    -- 尝试解析具体日期
    local time = xiyuan_time.parse(date_str)
    if time then
        return time
    end

    -- 默认返回当前时间
    return xiyuan_time.time()
end

--- 解析相对日期
function QueryParser:_parse_relative_date(relative_str)
    local num, unit = relative_str:match("^(%d+)([dDwWmMyY])$")
    num = tonumber(num) or 0

    local multiplier = {
        d = 86400,  -- 天
        w = 604800, -- 周
        m = 2592000, -- 月 (30天)
        y = 31536000, -- 年 (365天)
    }

    local seconds = (multiplier[unit:lower()] or 86400) * num
    return xiyuan_time.time() - seconds
end

--- 解析大小
function QueryParser:_parse_size(size_str)
    size_str = xiyuan_string.trim(size_str):lower()

    local num, unit = size_str:match("^(%d+)([kmg]?b?)$")
    num = tonumber(num) or 0

    local multiplier = {
        k = 1024,
        m = 1024 * 1024,
        g = 1024 * 1024 * 1024,
        kb = 1024,
        mb = 1024 * 1024,
        gb = 1024 * 1024 * 1024,
        b = 1,
    }

    local mult = multiplier[unit] or 1
    return num * mult
end

-- ============================================
-- 搜索执行器
-- ============================================

local SearchExecutor = {}
SearchExecutor.__index = SearchExecutor

--- 创建搜索执行器
function SearchExecutor.create(indexer)
    local self = setmetatable({}, SearchExecutor)
    self.indexer = indexer
    return self
end

--- 执行搜索
function SearchExecutor:execute(query)
    if query.type == "compound" then
        return self:_execute_compound(query)
    elseif query.type == "fulltext" then
        return self:_execute_fulltext(query)
    elseif query.type == "field" then
        return self:_execute_field(query)
    elseif query.type == "range" then
        return self:_execute_range(query)
    end

    return {}
end

--- 执行组合查询
function SearchExecutor:_execute_compound(query)
    if #query.conditions == 0 then
        return {}
    end

    local results = nil

    for _, condition in ipairs(query.conditions) do
        local condition_results = self:execute(condition)

        if query.operator == "AND" then
            if results then
                results = self:_intersect(results, condition_results)
            else
                results = condition_results
            end
        elseif query.operator == "OR" then
            if results then
                results = self:_union(results, condition_results)
            else
                results = condition_results
            end
        end
    end

    return results or {}
end

--- 执行全文搜索
function SearchExecutor:_execute_fulltext(query)
    return self.indexer:search(query.value)
end

--- 执行字段搜索
function SearchExecutor:_execute_field(query)
    return self.indexer:search_by_field(query.field, query.value)
end

--- 执行范围搜索
function SearchExecutor:_execute_range(query)
    if query.field == "date" then
        return self.indexer:search_by_date_range(query.from, query.to)
    end

    return {}
end

--- 交集
function SearchExecutor:_intersect(set1, set2)
    local map = {}
    for _, item in ipairs(set1) do
        map[item.uid or item.doc_id] = item
    end

    local result = {}
    for _, item in ipairs(set2) do
        local key = item.uid or item.doc_id
        if map[key] then
            table.insert(result, item)
        end
    end

    return result
end

--- 并集
function SearchExecutor:_union(set1, set2)
    local map = {}
    for _, item in ipairs(set1) do
        map[item.uid or item.doc_id] = item
    end
    for _, item in ipairs(set2) do
        local key = item.uid or item.doc_id
        if not map[key] then
            map[key] = item
        end
    end

    local result = {}
    for _, item in pairs(map) do
        table.insert(result, item)
    end

    return result
end

-- ============================================
-- 搜索服务
-- ============================================

local SearchService = {}
SearchService.__index = SearchService

--- 创建搜索服务
function _M.create_service(indexer)
    local self = setmetatable({}, SearchService)

    self.indexer = indexer
    self.parser = QueryParser.create()
    self.executor = SearchExecutor.create(indexer)

    -- 搜索历史
    self.history = {
        recent = {},  -- 最近搜索
        saved = {},   -- 保存的搜索
    }

    -- 搜索建议
    self.suggestions = {
        recent_queries = {},
        popular_terms = {},
    }

    return self
end

--- 搜索
function SearchService:search(query_str, options)
    options = options or {}

    -- 解析查询
    local query = self.parser:parse(query_str)

    -- 执行搜索
    local results = self.executor:execute(query)

    -- 排序
    if options.sort_by then
        results = self:_sort_results(results, options.sort_by, options.sort_order)
    end

    -- 分页
    local total = #results
    if options.offset or options.limit then
        local offset = options.offset or 0
        local limit = options.limit or total
        results = self:_slice_results(results, offset, limit)
    end

    -- 添加到历史
    self:_add_to_history(query_str)

    return {
        query = query_str,
        results = results,
        total = total,
        options = options,
    }
end

--- 高级搜索
function SearchService:advanced_search(params)
    params = params or {}

    local query = {
        type = "compound",
        operator = params.operator or "AND",
        conditions = {},
    }

    -- 添加条件
    if params.subject then
        table.insert(query.conditions, {
            type = "field",
            field = "subject",
            operator = "~",
            value = params.subject,
        })
    end

    if params.from then
        table.insert(query.conditions, {
            type = "field",
            field = "from",
            operator = "=",
            value = params.from,
        })
    end

    if params.to then
        table.insert(query.conditions, {
            type = "field",
            field = "to",
            operator = "=",
            value = params.to,
        })
    end

    if params.body then
        table.insert(query.conditions, {
            type = "fulltext",
            value = params.body,
        })
    end

    if params.folder then
        table.insert(query.conditions, {
            type = "field",
            field = "folder",
            operator = "=",
            value = params.folder,
        })
    end

    if params.after or params.before then
        table.insert(query.conditions, {
            type = "range",
            field = "date",
            from = params.after and xiyuan_time.parse(params.after) or nil,
            to = params.before and xiyuan_time.parse(params.before) or nil,
        })
    end

    if params.has_attachment then
        table.insert(query.conditions, {
            type = "field",
            field = "has_attachment",
            operator = "=",
            value = "true",
        })
    end

    local results = self.executor:execute(query)

    -- 排序
    local sort_by = params.sort_by or "date"
    local sort_order = params.sort_order or "desc"
    results = self:_sort_results(results, sort_by, sort_order)

    -- 分页
    local total = #results
    if params.offset or params.limit then
        local offset = params.offset or 0
        local limit = params.limit or total
        results = self:_slice_results(results, offset, limit)
    end

    return {
        results = results,
        total = total,
        params = params,
    }
end

--- 排序结果
function SearchService:_sort_results(results, sort_by, sort_order)
    sort_order = sort_order or "desc"

    table.sort(results, function(a, b)
        local a_val = a[sort_by] or 0
        local b_val = b[sort_by] or 0

        if sort_order == "asc" then
            return a_val < b_val
        else
            return a_val > b_val
        end
    end)

    return results
end

--- 分页
function SearchService:_slice_results(results, offset, limit)
    local sliced = {}
    for i = offset + 1, offset + limit do
        if results[i] then
            table.insert(sliced, results[i])
        end
    end
    return sliced
end

--- 添加到历史
function SearchService:_add_to_history(query_str)
    if query_str == "" then return end

    -- 移除重复
    for i, q in ipairs(self.history.recent) do
        if q == query_str then
            table.remove(self.history.recent, i)
            break
        end
    end

    -- 添加到开头
    table.insert(self.history.recent, 1, query_str)

    -- 限制大小
    while #self.history.recent > 20 do
        table.remove(self.history.recent)
    end
end

--- 获取搜索历史
function SearchService:get_history()
    return self.history.recent
end

--- 保存搜索
function SearchService:save_search(name, query_str)
    self.history.saved[name] = query_str
    return true
end

--- 获取保存的搜索
function SearchService:get_saved_searches()
    return self.history.saved
end

--- 删除保存的搜索
function SearchService:delete_saved_search(name)
    self.history.saved[name] = nil
    return true
end

--- 获取建议
function SearchService:get_suggestions(partial)
    local suggestions = {}

    -- 从历史中匹配
    for _, query in ipairs(self.history.recent) do
        if query:lower():find(partial:lower(), 1, true) then
            table.insert(suggestions, {
                type = "recent",
                value = query,
            })
        end
    end

    -- 从热门词中匹配
    for term, count in pairs(self.suggestions.popular_terms) do
        if term:lower():find(partial:lower(), 1, true) then
            table.insert(suggestions, {
                type = "popular",
                value = term,
                count = count,
            })
        end
    end

    return suggestions
end

return _M
