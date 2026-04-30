--[[
    Mail Search Module
    邮件搜索模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides full-text mail search functionality
    提供邮件全文搜索功能
]]
local _M = {}
-- Safe loadfile with whitelist / 带白名单的安全文件加载
-- @author Microbiosis (明微)
local safe_loadfile = require("xiyuan.lib.utils.common").safe_loadfile
-- 索引缓存
--[[
    搜索结果类
]]
local SearchResult = {}
SearchResult.__index = SearchResult
function SearchResult.new(messages)
    local instance = setmetatable({}, SearchResult)
    instance.messages = messages or {}
    instance.count = #messages
    return instance
end
function SearchResult:get(index)
    return self.messages[index]
end
function SearchResult:each(callback)
    for i, msg in ipairs(self.messages) do
        callback(i, msg)
    end
end
--[[
    搜索器类
]]
local MailSearcher = {}
MailSearcher.__index = MailSearcher
--[[
    创建新的搜索器
    @param storage table 存储后端 (Maildir 或其他)
    @return table 搜索器对象
]]
function _M.new(storage)
    local instance = setmetatable({}, MailSearcher)
    instance.storage = storage
    instance.index = {}
    return instance
end
--[[
    构建搜索索引
    @param messages table 邮件列表
]]
function _M.build_index(self, messages)
    self.index = {}

    for _, msg in ipairs(messages) do
        local doc_id = msg.uid or msg.filename or tostring(msg)
        local terms = _M.extract_terms(msg)

        for _, term in ipairs(terms) do
            if not self.index[term] then
                self.index[term] = {}
            end
            table.insert(self.index[term], doc_id)
        end
    end

    return self.index
end
--[[
    从邮件中提取搜索词
    @param msg table 邮件对象
    @return table 搜索词列表
]]
function _M.extract_terms(msg)
    local terms = {}

    -- 提取字段
    local text = ""

    if msg.subject then
        text = text .. " " .. msg.subject
    end

    if msg.from then
        text = text .. " " .. msg.from
    end

    if msg.to then
        text = text .. " " .. msg.to
    end

    if msg.body then
        text = text .. " " .. msg.body
    end

    -- 分词 (简化实现)
    for word in text:gmatch("%w+") do
        local w = word:lower()
        if #w >= 2 then
            table.insert(terms, w)
        end
    end

    return terms
end
--[[
    搜索邮件
    @param query string 搜索查询
    @return table 搜索结果
]]
function _M.search(self, query)
    query = query:lower()

    -- 解析查询
    local terms = {}
    for word in query:gmatch("%w+") do
        table.insert(terms, word:lower())
    end

    if #terms == 0 then
        return SearchResult.new({})
    end

    -- 收集匹配的文档
    local doc_scores = {}

    for _, term in ipairs(terms) do
        local docs = self.index[term] or {}

        for _, doc_id in ipairs(docs) do
            if not doc_scores[doc_id] then
                doc_scores[doc_id] = 0
            end
            doc_scores[doc_id] = doc_scores[doc_id] + 1
        end
    end

    -- 排序结果
    local results = {}
    for doc_id, score in pairs(doc_scores) do
        table.insert(results, {
            doc_id = doc_id,
            score = score / #terms  -- 归一化分数
        })
    end

    table.sort(results, function(a, b)
        return a.score > b.score
    end)

    -- 获取实际邮件对象
    local messages = {}
    for _, result in ipairs(results) do
        local msg = self:get_message_by_id(result.doc_id)
        if msg then
            table.insert(messages, msg)
        end
    end

    return SearchResult.new(messages)
end
--[[
    根据 ID 获取邮件
    @param doc_id string 文档 ID
    @return table|nil 邮件对象
]]
function _M.get_message_by_id(self, doc_id)
    if self.storage then
        return self.storage:read(doc_id)
    end
    return nil
end
--[[
    高级搜索
    @param criteria table 搜索条件
        - from: 发件人
        - to: 收件人
        - subject: 主题
        - body: 正文关键词
        - date_from: 开始日期
        - date_to: 结束日期
        - flags: 标志
    @return table 搜索结果
]]
function _M.advanced_search(self, criteria)
    local results = {}

    if not self.storage then
        return SearchResult.new({})
    end

    -- 获取所有邮件
    local messages = {}

    for _, filename in ipairs(self.storage:list_cur()) do
        local content = self.storage:read(filename)
        if content then
            local msg = _M.parse_email(content)
            msg.filename = filename
            table.insert(messages, msg)
        end
    end

    for _, filename in ipairs(self.storage:list_new()) do
        local content = self.storage:read(filename)
        if content then
            local msg = _M.parse_email(content)
            msg.filename = filename
            table.insert(messages, msg)
        end
    end

    -- 应用过滤条件
    for _, msg in ipairs(messages) do
        if _M.match_criteria(msg, criteria) then
            table.insert(results, msg)
        end
    end

    return SearchResult.new(results)
end
--[[
    匹配搜索条件
    @param msg table 邮件对象
    @param criteria table 搜索条件
    @return boolean 是否匹配
]]
function _M.match_criteria(msg, criteria)
    if criteria.from then
        if not (msg.from and msg.from:lower():find(criteria.from:lower())) then
            return false
        end
    end

    if criteria.to then
        if not (msg.to and msg.to:lower():find(criteria.to:lower())) then
            return false
        end
    end

    if criteria.subject then
        if not (msg.subject and msg.subject:lower():find(criteria.subject:lower())) then
            return false
        end
    end

    if criteria.body then
        if not (msg.body and msg.body:lower():find(criteria.body:lower())) then
            return false
        end
    end

    if criteria.date_from then
        local msg_date = _M.parse_date(msg.date)
        if msg_date and msg_date < _M.parse_date(criteria.date_from) then
            return false
        end
    end

    if criteria.date_to then
        local msg_date = _M.parse_date(msg.date)
        if msg_date and msg_date > _M.parse_date(criteria.date_to) then
            return false
        end
    end

    if criteria.flags then
        if not (msg.flags and msg.flags:find(criteria.flags)) then
            return false
        end
    end

    return true
end
--[[
    解析邮件内容
    @param content string 邮件原始内容
    @return table 解析后的邮件对象
]]
function _M.parse_email(content)
    local msg = {
        raw = content,
        headers = {},
        body = ""
    }

    -- 分割头部和正文
    local header_end = content:find("\r\n\r\n")
    if not header_end then
        header_end = content:find("\n\n")
    end

    if header_end then
        local headers_str = content:sub(1, header_end - 1)
        msg.body = content:sub(header_end + 2)

        -- 解析头部
        for key, value in headers_str:gmatch("([^\r\n]+):%s*([^\r\n]+)") do
            msg.headers[key:lower()] = value
        end

        msg.from = msg.headers.from
        msg.to = msg.headers.to
        msg.subject = msg.headers.subject
        msg.date = msg.headers.date
    end

    return msg
end
--[[
    解析日期字符串
    @param date_str string 日期字符串
    @return number|nil Unix 时间戳
]]
function _M.parse_date(date_str)
    if not date_str then
        return nil
    end

    -- 简化实现：尝试 os.time
    -- 实际需要更复杂的日期解析
    return os.time()
end
--[[
    保存索引到文件
    @param filepath string 文件路径
    @return boolean 是否成功
]]
function _M.save_index(self, filepath)
    local file, err = io.open(filepath, "w")
    if not file then
        return false, err
    end

    local content = "return " .. _M.dump_table(self.index)
    file:write(content)
    file:close()

    return true
end
--[[
    从文件加载索引 (使用白名单安全验证)
    @param filepath string 文件路径
    @return boolean 是否成功
    @author Microbiosis (明微)
]]
function _M.load_index(self, filepath)
    -- Use safe_loadfile with whitelist validation / 使用带白名单验证的安全文件加载
    local loader, err = safe_loadfile(filepath)
    if not loader then
        return false, err
    end

    -- Protected execution with pcall / 使用pcall保护执行
    local ok, result = pcall(loader)
    if not ok then
        return false, "Failed to execute index: " .. tostring(result)
    end

    self.index = result or {}
    return true
end
--[[
    导出表为字符串
    @param tbl table 表
    @param indent number 缩进
    @return string 字符串
]]
function _M.dump_table(tbl, indent)
    indent = indent or 0
    local lines = {"{"}

    for k, v in pairs(tbl) do
        local key = type(k) == "string" and '"' .. k .. '"' or tostring(k)

        if type(v) == "table" then
            table.insert(lines, string.rep("    ", indent + 1) .. "[" .. key .. "] = " .. _M.dump_table(v, indent + 1))
        elseif type(v) == "string" then
            table.insert(lines, string.rep("    ", indent + 1) .. "[" .. key .. '] = "' .. v .. '",')
        else
            table.insert(lines, string.rep("    ", indent + 1) .. "[" .. key .. "] = " .. tostring(v) .. ",")
        end
    end

    table.insert(lines, string.rep("    ", indent) .. "}")
    return table.concat(lines, "\n")
end
return _M
