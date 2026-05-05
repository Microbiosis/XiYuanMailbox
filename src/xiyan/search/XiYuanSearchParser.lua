--[[
XiYuanSearchParser.lua - XiYuan Mailbox 搜索语法解析器

汐源邮箱 - 潮汐之源，连接无限

解析高级搜索语法，支持 IMAP 风格和自由文本搜索。
]]

local XiYuanStrings = require("xiyan.core.XiYuanStrings")

local XiYuanSearchParser = {}
XiYuanSearchParser.__index = XiYuanSearchParser

-- 操作符定义
XiYuanSearchParser.OPERATORS = {
    -- 基础搜索
    FROM = "from",
    TO = "to",
    SUBJECT = "subject",
    BODY = "body",
    CC = "cc",
    BCC = "bcc",

    -- 状态
    READ = "read",
    UNREAD = "unread",
    STARRED = "starred",
    UNSTARRED = "unstarred",
    FLAGGED = "flagged",
    UNFLAGGED = "unflagged",

    -- 附件
    HAS_ATTACHMENT = "has_attachment",
    NO_ATTACHMENT = "no_attachment",

    -- 日期
    AFTER = "after",
    BEFORE = "before",
    ON = "on",
    SINCE = "since",
    BEFORE_TODAY = "before_today",
    AFTER_TODAY = "after_today",
    OLDER = "older",
    NEWER = "newer",

    -- 大小
    LARGER = "larger",
    SMALLER = "smaller",

    -- 标签/文件夹
    IN = "in",
    FOLDER = "folder",
    TAG = "tag",
    LABEL = "label",

    -- 高级
    ALL = "all",
    ANY = "any",
    NONE = "none",
}

-- 逻辑操作符
XiYuanSearchParser.LOGICAL = {
    AND = "and",
    OR = "or",
    NOT = "not",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建搜索解析器实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanSearchParser 解析器实例 @en Create new instance
function XiYuanSearchParser.new(options)
    local self = setmetatable({}, XiYuanSearchParser)

    options = options or {}

    -- 配置
    self._case_sensitive = options.case_sensitive or false
    self._fuzzy_enabled = options.fuzzy_enabled or false

    -- 解析结果缓存
    self._last_query = nil
    self._last_result = nil

    return self
end

------------------------------------------------------------------------------
-- 核心解析
------------------------------------------------------------------------------ @en Parse

--- 解析搜索字符串 @en Parse
-- @tparam string query 搜索查询字符串 @en Parse
-- @treturn table, string 查询对象和错误信息 @en Parse
function XiYuanSearchParser:parse(query)
    if not query or query == "" then
        return { type = "all", conditions = {} }, nil
    end

    -- 保存查询
    self._last_query = query

    -- 词法分析
    local tokens, err = self:_tokenize(query)
    if not tokens then
        return nil, err
    end

    -- 语法分析
    local ast, err = self:_parse_tokens(tokens)
    if not ast then
        return nil, err
    end

    self._last_result = ast
    return ast, nil
end

--- 词法分析
-- @local
-- @tparam string query 查询字符串
-- @treturn table, string 词法单元和错误信息
function XiYuanSearchParser:_tokenize(query)
    local tokens = {}
    local pos = 1
    local len = #query

    while pos <= len do
        local char = query:sub(pos, pos)

        -- 跳过空白
        if char:match("%s") then
            pos = pos + 1

        -- 括号
        elseif char == "(" or char == ")" then
            table.insert(tokens, { type = "paren", value = char })
            pos = pos + 1

        -- 引号字符串
        elseif char == '"' then
            local end_pos = query:find('"', pos + 1, true)
            if not end_pos then
                return nil, "Unterminated string at position " .. pos
            end
            local str = query:sub(pos + 1, end_pos - 1)
            table.insert(tokens, { type = "string", value = str })
            pos = end_pos + 1

        -- 操作符 (后跟冒号)
        elseif char:match("%a") then
            local end_pos = pos
            while end_pos <= len and query:sub(end_pos, end_pos):match("[%a%d_.]") do
                end_pos = end_pos + 1
            end
            local word = query:sub(pos, end_pos - 1)

            -- 检查是否有冒号
            if query:sub(end_pos, end_pos) == ":" then
                table.insert(tokens, { type = "operator", value = word:lower() })
                pos = end_pos + 1
            else
                -- 普通文本，作为全文搜索
                table.insert(tokens, { type = "text", value = word })
                pos = end_pos
            end

        -- 逻辑操作符
        elseif char == "-" or char == "!" then
            table.insert(tokens, { type = "negation", value = true })
            pos = pos + 1

        -- OR 操作符
        elseif query:sub(pos, pos + 1):lower() == "or" and
               (query:sub(pos + 2, pos + 2):match("%s") or query:sub(pos + 2, pos + 2) == "(") then
            table.insert(tokens, { type = "logical", value = "or" })
            pos = pos + 2

        -- AND 操作符
        elseif query:sub(pos, pos + 2):lower() == "and" and
               (query:sub(pos + 3, pos + 3):match("%s") or query:sub(pos + 3, pos + 3) == "(") then
            table.insert(tokens, { type = "logical", value = "and" })
            pos = pos + 3

        -- 数字 (用于大小/日期)
        elseif char:match("%d") then
            local end_pos = pos
            while end_pos <= len and query:sub(end_pos, end_pos):match("[%d/]") do
                end_pos = end_pos + 1
            end
            local num = query:sub(pos, end_pos - 1)
            table.insert(tokens, { type = "number", value = num })
            pos = end_pos

        -- 忽略其他字符
        else
            pos = pos + 1
        end
    end

    return tokens, nil
end

--- 语法分析
-- @local
-- @tparam table tokens 词法单元
-- @treturn table, string AST 和错误信息
function XiYuanSearchParser:_parse_tokens(tokens)
    local ast = {
        type = "query",
        conditions = {},
        logical = XiYuanSearchParser.LOGICAL.AND,
    }

    local i = 1
    local len = #tokens

    while i <= len do
        local token = tokens[i]

        if token.type == "operator" then
            -- 解析操作符和值
            local condition, err = self:_parse_operator(token.value, tokens, i)
            if not condition then
                return nil, err
            end
            table.insert(ast.conditions, condition)
            i = i + condition._token_count

        elseif token.type == "text" then
            -- 全文搜索
            local condition = {
                type = "text",
                field = "all",
                value = token.value,
                _token_count = 1,
            }
            table.insert(ast.conditions, condition)
            i = i + 1

        elseif token.type == "string" then
            -- 字符串值作为全文搜索
            local condition = {
                type = "text",
                field = "all",
                value = token.value,
                _token_count = 1,
            }
            table.insert(ast.conditions, condition)
            i = i + 1

        elseif token.type == "logical" then
            ast.logical = token.value
            i = i + 1

        elseif token.type == "negation" then
            -- 下一个条件取反
            if i + 1 <= len then
                local next_token = tokens[i + 1]
                if next_token.type == "operator" then
                    local condition, err = self:_parse_operator(next_token.value, tokens, i + 1)
                    if not condition then
                        return nil, err
                    end
                    condition.negated = true
                    table.insert(ast.conditions, condition)
                    i = i + 1 + condition._token_count
                end
            end
            i = i + 1

        elseif token.type == "paren" then
            -- 括号组
            local start_i = i + 1
            local paren_depth = 1
            i = i + 1

            while i <= len and paren_depth > 0 do
                if tokens[i].type == "paren" then
                    if tokens[i].value == "(" then
                        paren_depth = paren_depth + 1
                    else
                        paren_depth = paren_depth - 1
                    end
                end
                i = i + 1
            end

            -- 解析括号内的内容
            local sub_tokens = {}
            for j = start_i, i - 2 do
                table.insert(sub_tokens, tokens[j])
            end

            local sub_ast, err = self:_parse_tokens(sub_tokens)
            if not sub_ast then
                return nil, err
            end

            sub_ast._token_count = i - start_i + 1
            table.insert(ast.conditions, sub_ast)

        else
            i = i + 1
        end
    end

    return ast, nil
end

--- 解析操作符
-- @local
-- @tparam string op 操作符
-- @tparam table tokens 词法单元
-- @tparam number start_i 开始位置
-- @treturn table, string 条件和错误信息
function XiYuanSearchParser:_parse_operator(op, tokens, start_i)
    local condition = {
        type = "operator",
        operator = op,
        value = nil,
        _token_count = 1,
    }

    local i = start_i + 1
    local len = #tokens

    if i > len then
        condition.value = true
        return condition, nil
    end

    local next_token = tokens[i]

    if next_token.type == "string" then
        condition.value = next_token.value
        condition._token_count = 2

    elseif next_token.type == "number" then
        condition.value = next_token.value
        condition._token_count = 2

    elseif next_token.type == "text" then
        condition.value = next_token.value
        condition._token_count = 2

    else
        -- 无值操作符 (read, unread 等)
        condition.value = true
        condition._token_count = 1
    end

    return condition, nil
end

------------------------------------------------------------------------------
-- 查询构建
------------------------------------------------------------------------------

--- 构建 SQL WHERE 子句
-- @tparam table query 查询对象
-- @treturn table, string SQL 片段和参数
function XiYuanSearchParser:to_sql(query)
    if not query then
        return "1=1", {}
    end

    local clauses = {}
    local params = {}

    for _, condition in ipairs(query.conditions or {}) do
        local clause, clause_params = self:_condition_to_sql(condition)
        if clause then
            table.insert(clauses, clause)
            for _, p in ipairs(clause_params) do
                table.insert(params, p)
            end
        end
    end

    local sql
    if #clauses == 0 then
        sql = "1=1"
    elseif query.logical == XiYuanSearchParser.LOGICAL.OR then
        sql = "(" .. table.concat(clauses, " OR ") .. ")"
    else
        sql = "(" .. table.concat(clauses, " AND ") .. ")"
    end

    return sql, params
end

--- 条件转 SQL
-- @local
-- @tparam table condition 条件
-- @treturn string, table SQL 片段和参数
function XiYuanSearchParser:_condition_to_sql(condition)
    if condition.type == "query" then
        -- 嵌套查询
        return self:to_sql(condition)
    end

    if condition.type == "text" then
        local field = condition.field or "all"
        if field == "all" then
            return "(subject LIKE ? OR body LIKE ? OR `from` LIKE ? OR `to` LIKE ?)",
                   { "%" .. condition.value .. "%", "%" .. condition.value .. "%",
                     "%" .. condition.value .. "%", "%" .. condition.value .. "%" }
        else
            return "(" .. field .. " LIKE ?)", { "%" .. condition.value .. "%" }
        end
    end

    -- 操作符处理
    local op = condition.operator
    local val = condition.value

    -- 日期处理
    if op == XiYuanSearchParser.OPERATORS.AFTER then
        return "(date > ?)", { val }
    elseif op == XiYuanSearchParser.OPERATORS.BEFORE then
        return "(date < ?)", { val }
    elseif op == XiYuanSearchParser.OPERATORS.ON then
        return "(date LIKE ?)", { val .. "%" }
    elseif op == XiYuanSearchParser.OPERATORS.SINCE then
        return "(date >= ?)", { val }

    -- 大小处理
    elseif op == XiYuanSearchParser.OPERATORS.LARGER then
        local size_bytes = self:_parse_size(val)
        return "(size > ?)", { size_bytes }
    elseif op == XiYuanSearchParser.OPERATORS.SMALLER then
        local size_bytes = self:_parse_size(val)
        return "(size < ?)", { size_bytes }

    -- 状态处理
    elseif op == XiYuanSearchParser.OPERATORS.READ then
        return "(flags LIKE ?)", { "%seen%" }
    elseif op == XiYuanSearchParser.OPERATORS.UNREAD then
        return "(flags NOT LIKE ?)", { "%seen%" }
    elseif op == XiYuanSearchParser.OPERATORS.STARRED then
        return "(flags LIKE ?)", { "%flagged%" }
    elseif op == XiYuanSearchParser.OPERATORS.UNSTARRED then
        return "(flags NOT LIKE ?)", { "%flagged%" }

    -- 附件
    elseif op == XiYuanSearchParser.OPERATORS.HAS_ATTACHMENT then
        return "(attachment_count > 0)", {}
    elseif op == XiYuanSearchParser.OPERATORS.NO_ATTACHMENT then
        return "(attachment_count = 0)", {}

    -- 字段匹配
    elseif op == XiYuanSearchParser.OPERATORS.FROM then
        return "(`from` LIKE ?)", { "%" .. val .. "%" }
    elseif op == XiYuanSearchParser.OPERATORS.TO then
        return "(`to` LIKE ?)", { "%" .. val .. "%" }
    elseif op == XiYuanSearchParser.OPERATORS.SUBJECT then
        return "(subject LIKE ?)", { "%" .. val .. "%" }
    elseif op == XiYuanSearchParser.OPERATORS.BODY then
        return "(body LIKE ?)", { "%" .. val .. "%" }
    elseif op == XiYuanSearchParser.OPERATORS.CC then
        return "(cc LIKE ?)", { "%" .. val .. "%" }
    elseif op == XiYuanSearchParser.OPERATORS.BCC then
        return "(bcc LIKE ?)", { "%" .. val .. "%" }
    elseif op == XiYuanSearchParser.OPERATORS.IN or op == XiYuanSearchParser.OPERATORS.FOLDER then
        return "(folder = ?)", { val }

    else
        return nil, {}
    end
end

--- 解析大小字符串
-- @local
-- @tparam string size_str 大小字符串 (如 "5MB")
-- @treturn number 字节数
function XiYuanSearchParser:_parse_size(size_str)
    local num = tonumber(size_str:match("^%d+"))
    local unit = size_str:match("%a+$") or "B"

    local multipliers = {
        B = 1,
        KB = 1024,
        MB = 1024 * 1024,
        GB = 1024 * 1024 * 1024,
    }

    return num * (multipliers[unit:upper()] or 1)
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------ @en Validate

--- 验证查询字符串 @en Validate
-- @tparam string query 搜索查询 @en Validate
-- @treturn boolean, string 是否有效和错误信息 @en Validate
function XiYuanSearchParser:validate(query)
    local ast, err = self:parse(query)
    if not ast then
        return false, err
    end
    return true, nil
end

--- 获取支持的搜索操作符
-- @treturn table 操作符列表
function XiYuanSearchParser:get_operators()
    return XiYuanSearchParser.OPERATORS
end

--- 生成人类可读的查询描述 @en Describe
-- @tparam table query 查询对象
-- @treturn string 描述
function XiYuanSearchParser:describe(query)
    if not query or not query.conditions or #query.conditions == 0 then
        return "全部邮件"
    end

    local parts = {}
    for _, cond in ipairs(query.conditions) do
        local desc = self:_describe_condition(cond)
        if desc then
            table.insert(parts, desc)
        end
    end

    if #parts == 0 then
        return "全部邮件"
    end

    local sep = query.logical == XiYuanSearchParser.LOGICAL.OR and " 或 " or " 且 "
    return table.concat(parts, sep)
end

--- 描述单个条件
-- @local
-- @tparam table condition 条件
-- @treturn string 描述
function XiYuanSearchParser:_describe_condition(condition)
    if condition.type == "text" then
        return "包含「" .. condition.value .. "」"
    end

    local op = condition.operator
    local val = condition.value

    local descriptions = {
        [XiYuanSearchParser.OPERATORS.FROM] = "发件人包含「" .. val .. "」",
        [XiYuanSearchParser.OPERATORS.TO] = "收件人包含「" .. val .. "」",
        [XiYuanSearchParser.OPERATORS.SUBJECT] = "主题包含「" .. val .. "」",
        [XiYuanSearchParser.OPERATORS.BODY] = "正文包含「" .. val .. "」",
        [XiYuanSearchParser.OPERATORS.READ] = "已读邮件",
        [XiYuanSearchParser.OPERATORS.UNREAD] = "未读邮件",
        [XiYuanSearchParser.OPERATORS.STARRED] = "已加星标",
        [XiYuanSearchParser.OPERATORS.HAS_ATTACHMENT] = "有附件",
        [XiYuanSearchParser.OPERATORS.LARGER] = "大于" .. val,
        [XiYuanSearchParser.OPERATORS.SMALLER] = "小于" .. val,
    }

    return descriptions[op] or (op .. ": " .. tostring(val))
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanSearchParser
