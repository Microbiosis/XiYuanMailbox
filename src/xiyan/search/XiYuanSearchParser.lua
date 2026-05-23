--[[
XiYuanSearchParser.lua - 搜索查询解析器（薄封装层）

V3.5.2: 简化为 IMAP 风格查询语法到 Rust ext.db.search 查询表的转换器。
Rust tantivy 负责实际的全文检索和过滤。
]]

local XiYuanSearchParser = {}
XiYuanSearchParser.__index = XiYuanSearchParser

--- 创建搜索解析器
function XiYuanSearchParser.new(options)
    local self = setmetatable({}, XiYuanSearchParser)
    self._options = options or {}
    return self
end

--- 解析搜索查询字符串为结构化查询表
-- 支持 IMAP 风格语法:
--   from:xxx  to:xxx  subject:xxx  body:xxx
--   is:read  is:unread  is:starred
--   has:attachment
--   after:2024-01-01  before:2024-12-31
--   folder:xxx  tag:xxx
function XiYuanSearchParser:parse(input)
    if not input or input == "" then
        return {}
    end

    local query = {}
    local remaining = input

    -- 布尔操作符
    local bool_ops = {
        { pattern = "is:read",              field = "is_read", value = true },
        { pattern = "is:unread",            field = "is_read", value = false },
        { pattern = "is:starred",           field = "is_starred", value = true },
        { pattern = "has:attachment",       field = "has_attachments", value = true },
        { pattern = "has:attachments",      field = "has_attachments", value = true },
    }

    for _, op in ipairs(bool_ops) do
        if remaining:find(op.pattern) then
            query[op.field] = op.value
            remaining = remaining:gsub(op.pattern, "")
        end
    end

    -- 值操作符
    local val_ops = {
        { pattern = "from:(%S+)",           field = "from" },
        { pattern = "to:(%S+)",             field = "to" },
        { pattern = "subject:\"([^\"]+)\"", field = "subject" },
        { pattern = "subject:(%S+)",        field = "subject" },
        { pattern = "body:(%S+)",           field = "body" },
        { pattern = "after:(%d%d%d%d%-%d%d%-%d%d)", field = "date_from" },
        { pattern = "before:(%d%d%d%d%-%d%d%-%d%d)", field = "date_to" },
        { pattern = "folder:(%S+)",         field = "folder" },
        { pattern = "tag:(%S+)",            field = "tag" },
    }

    for _, op in ipairs(val_ops) do
        local val = remaining:match(op.pattern)
        if val then
            if op.field == "tag" then
                query.tags = query.tags or {}
                table.insert(query.tags, val)
            else
                query[op.field] = val
            end
            remaining = remaining:gsub(op.pattern, "")
        end
    end

    -- 清理剩余文本作为全文搜索
    remaining = remaining:gsub("^%s+", ""):gsub("%s+$", "")
    remaining = remaining:gsub("%s+AND%s+", " "):gsub("%s+OR%s+", " ")
    remaining = remaining:gsub("NOT%s+", "")

    if remaining ~= "" then
        query.text = remaining
    end

    return query
end

--- 解析排序选项
function XiYuanSearchParser:parse_sort(sort_str)
    local sort_map = {
        date = "date_desc",
        ["date:asc"] = "date_asc",
        ["date:desc"] = "date_desc",
        relevance = "relevance",
        subject = "subject",
        from = "from",
    }
    return sort_map[sort_str] or "date_desc"
end

--- 生成 SQL WHERE 子句（兼容旧 API，实际不再使用）
function XiYuanSearchParser:to_sql(query)
    local conditions = {}
    if query.text then
        table.insert(conditions, "(subject LIKE '%" .. query.text .. "%' OR body LIKE '%" .. query.text .. "%')")
    end
    if query.from then
        table.insert(conditions, "from_addr LIKE '%" .. query.from .. "%'")
    end
    if query.is_read ~= nil then
        table.insert(conditions, "is_read = " .. (query.is_read and "1" or "0"))
    end
    if query.folder then
        table.insert(conditions, "folder = '" .. query.folder .. "'")
    end
    return #conditions > 0 and table.concat(conditions, " AND ") or "1=1"
end

return XiYuanSearchParser
