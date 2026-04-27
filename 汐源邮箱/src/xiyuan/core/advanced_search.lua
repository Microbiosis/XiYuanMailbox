--[[
    Advanced Search Module - 高级搜索模块
    多条件邮件搜索引擎
    Simple, Clean, Error-Free Implementation

    Features:
    - Multi-condition search with AND/OR/NOT operators
    - Search history management
    - Result caching
    - Query templates
]]

-- ============================================================================
-- Dependencies / 依赖
-- ============================================================================
-- Add package path for xiyuan modules / 添加包路径
package.path = package.path .. ";"
    .. "./src/?.lua;./src/?/init.lua;"
    .. "./lib/?.lua;./lib/?/init.lua;"

-- Try to require platform with fallback / 尝试加载 platform，降级处理
local platform
local ok_plat, platform_mod = pcall(require, "xiyuan.lib.utils.platform")
if ok_plat and platform_mod then
    platform = platform_mod
else
    -- Safe fallback: 使用 LuaFileSystem 或 lfs 创建目录
    local lfs_ok, lfs = pcall(require, "lfs")
    platform = {
        mkdir = function(path)
            -- 安全验证路径
            if not path or path == "" then
                return false, "路径不能为空"
            end
            -- 防止路径遍历攻击
            if path:find("%.%.") then
                return false, "路径包含非法字符"
            end
            -- 移除危险字符
            path = path:gsub("[`;$<>|&]", "")

            -- 尝试使用 lfs
            if lfs_ok then
                local ok, err = lfs.mkdir(path)
                if ok then return true end
                -- 如果目录不存在，尝试创建父目录
                local parent = path:match("^(.*)/[^/]+$") or path:match("^(.*)\\[^\\]+$")
                if parent and parent ~= "" then
                    platform.mkdir(parent)
                    ok, err = lfs.mkdir(path)
                end
                return ok, err
            end

            -- 最后的 fallback：跨平台安全的目录创建
            if lfs_ok then
                -- lfs 已可用，重复尝试
                return false, "目录创建失败"
            end

            -- 使用 LuaJIT 的 ffi 或其他可用方法
            local ok, err = pcall(function()
                -- 尝试使用 io.popen 创建目录（跨平台）
                local cmd
                if package.config:sub(1,1) == "\\" then
                    -- Windows
                    cmd = 'if not exist "' .. path .. '" mkdir "' .. path .. '"'
                else
                    -- Unix/Linux/macOS
                    cmd = 'mkdir -p "' .. path:gsub('"', '\\"') .. '"'
                end
                local handle = io.popen(cmd)
                if handle then
                    handle:close()
                end
            end)
            if not ok then
                return false, err or "无法创建目录"
            end
            return true
        end
    }
end

-- Safe require with fallbacks / 安全加载依赖
pcall(require, "xiyuan.core.error")  -- Load error module if available

local logger
local _, logger_mod = pcall(require, "xiyuan.core.logger")
if _ and logger_mod then
    logger = logger_mod
else
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end

-- ============================================================================
-- Constants / 常量
-- ============================================================================
local SearchOperator = {
    AND = "AND",
    OR = "OR",
    NOT = "NOT"
}
local SearchField = {
    FROM = "from",
    TO = "to",
    CC = "cc",
    SUBJECT = "subject",
    BODY = "body",
    ATTACHMENT = "attachment",
    ALL = "all"
}
local SortField = {
    DATE = "date",
    SUBJECT = "subject",
    FROM = "from",
    RELEVANCE = "relevance"
}
local SortOrder = {
    ASC = "asc",
    DESC = "desc"
}

-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "2.0.0",
    Operator = SearchOperator,
    Field = SearchField,
    SortField = SortField,
    SortOrder = SortOrder
}

-- ============================================================================
-- Configuration / 配置
-- ============================================================================
local default_config = {
    storage_path = "./data/search",
    history_path = "./data/search/history.json",
    templates_path = "./data/search/templates.json",
    cache_enabled = true,
    cache_ttl = 3600,  -- seconds / 秒
    max_results = 1000,
    max_history_items = 100
}

-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
-- Deep copy / 深拷贝
local function deep_copy(obj)
    if type(obj) ~= "table" then return obj end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return setmetatable(copy, getmetatable(obj))
end

-- Configuration / 配置
local config = deep_copy(default_config)

-- ============================================================================
-- State / 状态
-- ============================================================================
local state = {
    history = {},
    templates = {},
    cache = {},
    stats = {
        total_searches = 0,
        cache_hits = 0,
        cache_misses = 0
    }
}

-- Generate unique ID / 生成唯一ID
local function generate_id(prefix)
    local uuid = string.format("%04x%04x-%04x-%04x-%04x-%04x%04x%04x",
        math.random(0, 0xffff), math.random(0, 0xffff),
        math.random(0, 0xffff), math.random(0, 0xffff),
        math.random(0, 0xffff), math.random(0, 0xffff),
        math.random(0, 0xffff), math.random(0, 0xffff))
    return string.format("%s_%s", prefix or "id", uuid)
end

-- Escape string / 转义字符串
local function escape_str(s)
    if not s then return "" end
    return (string.gsub(tostring(s), "['\"]", "\\%0"))
end

-- Tokenize text / 分词
local function tokenize(text)
    if not text then return {} end
    local tokens = {}
    for word in string.gmatch(string.lower(text), "%w+") do
        table.insert(tokens, word)
    end
    return tokens
end

-- Get field value from email / 从邮件获取字段值
local function get_field_value(email, field)
    if not email then return "" end
    if field == SearchField.ALL then
        return string.format("%s %s %s %s",
            email.from or "", email.to or "", email.subject or "", email.body or "")
    end
    return tostring(email[field] or "")
end

-- Caseless match / 不区分大小写匹配
local function caseless_match(field_value, search_value)
    return string.lower(field_value) == string.lower(search_value)
end

-- ============================================================================
-- SearchQuery Class / 搜索查询类
-- ============================================================================
local SearchQuery = {}
SearchQuery.__index = SearchQuery

function SearchQuery.new(params)
    local self = setmetatable({}, SearchQuery)
    params = params or {}
    self.conditions = params.conditions or {}
    self.operator = params.operator or SearchOperator.AND
    self.sort_field = params.sort_field or SortField.DATE
    self.sort_order = params.sort_order or SortOrder.DESC
    self.page = params.page or 1
    self.page_size = params.page_size or 20
    self.match_type = params.match_type or "contains"
    self.case_sensitive = params.case_sensitive or false
    return self
end

function SearchQuery:add_condition(field, value, match_type)
    match_type = match_type or self.match_type
    table.insert(self.conditions, {
        field = field,
        value = value,
        match_type = match_type
    })
    return self
end

function SearchQuery:set_operator(op)
    self.operator = op
    return self
end

function SearchQuery:to_string()
    local parts = {}
    for _, cond in ipairs(self.conditions) do
        table.insert(parts, string.format("%s:%s", cond.field, cond.value))
    end
    return table.concat(parts, " " .. self.operator .. " ")
end

-- ============================================================================
-- Match Functions / 匹配函数
-- ============================================================================
-- Match condition against value / 匹配条件与值
local function match_condition(email, condition)
    local field_value = get_field_value(email, condition.field)
    local search_value = condition.value or ""
    local match_type = condition.match_type or "contains"
    local case_sens = condition.case_sensitive or false

    if match_type == "exact" then
        if case_sens then
            return field_value == search_value
        else
            return string.lower(field_value) == string.lower(search_value)
        end
    elseif match_type == "contains" then
        if case_sens then
            return string.find(field_value, search_value, 1, true) ~= nil
        else
            return string.find(string.lower(field_value), string.lower(search_value), 1, true) ~= nil
        end
    elseif match_type == "starts_with" then
        local s = case_sens and field_value or string.lower(field_value)
        local p = case_sens and search_value or string.lower(search_value)
        return string.sub(s, 1, #p) == p
    elseif match_type == "ends_with" then
        local s = case_sens and field_value or string.lower(field_value)
        local p = case_sens and search_value or string.lower(search_value)
        return #s >= #p and string.sub(s, -#p) == p
    elseif match_type == "regex" then
        local match_ok, _ = pcall(string.match,
            case_sens and field_value or string.lower(field_value),
            search_value)
        return match_ok
    end
    -- Default: contains / 默认包含匹配
    return caseless_match(field_value, search_value)
end

-- Match email against query / 匹配邮件与查询
local function match_email(email, query)
    if #query.conditions == 0 then return true, {} end
    local results = {}
    for _, cond in ipairs(query.conditions) do
        table.insert(results, match_condition(email, cond))
    end
    -- Apply boolean operator / 应用布尔运算符
    if query.operator == SearchOperator.AND then
        for _, r in ipairs(results) do
            if not r then return false, {} end
        end
        return true, results
    elseif query.operator == SearchOperator.OR then
        for _, r in ipairs(results) do
            if r then return true, results end
        end
        return false, {}
    elseif query.operator == SearchOperator.NOT then
        return not results[1], results
    end
    return false, {}
end

-- Calculate relevance score / 计算相关性分数
local function calculate_score(email, query)
    local score = 0
    for _, cond in ipairs(query.conditions) do
        local field_value = get_field_value(email, cond.field)
        local search_value = cond.value or ""
        -- Exact match bonus / 精确匹配加分
        if string.lower(field_value) == string.lower(search_value) then
            score = score + 10
        end
        -- Subject match bonus / 主题匹配加分
        if cond.field == SearchField.SUBJECT then
            if caseless_match(field_value, search_value) then
                score = score + 5
            end
        end
        -- Word frequency in body / 正文词频
        if cond.field == SearchField.BODY or cond.field == SearchField.ALL then
            local words = tokenize(search_value)
            for _, word in ipairs(words) do
                local count = 0
                for _ in string.gmatch(string.lower(field_value), word) do
                    count = count + 1
                end
                score = score + count * 0.5
            end
        end
    end
    return score
end

-- Execute search / 执行搜索
local function execute_search(query, emails)
    -- local start_time = os.time()
    local results = {}

    for _, email in ipairs(emails) do
        local matched, _ = match_email(email, query)
        if matched then
            local score = calculate_score(email, query)
            table.insert(results, {
                email = email,
                score = score
            })
        end
    end

    -- Sort results / 排序结果
    local sort_func
    if query.sort_field == SortField.RELEVANCE then
        sort_func = function(a, b)
            if query.sort_order == SortOrder.ASC then
                return a.score < b.score
            else
                return a.score > b.score
            end
        end
    else
        sort_func = function(a, b)
            local val_a = a.email[query.sort_field] or ""
            local val_b = b.email[query.sort_field] or ""
            if query.sort_order == SortOrder.ASC then
                return val_a < val_b
            else
                return val_a > val_b
            end
        end
    end
    table.sort(results, sort_func)

    -- Limit results / 限制结果数量
    local total = #results
    if config.max_results and total > config.max_results then
        for _ = total, config.max_results + 1, -1 do
            table.remove(results)
        end
        total = config.max_results
    end

    -- Paginate / 分页
    local start_idx = (query.page - 1) * query.page_size + 1
    local end_idx = math.min(start_idx + query.page_size - 1, total)
    local paginated = {}
    for j = start_idx, end_idx do
        if results[j] then table.insert(paginated, results[j]) end
    end
    -- Update stats / 更新统计
    state.stats.total_searches = state.stats.total_searches + 1
    -- Cache results / 缓存结果
    if config.cache_enabled then
        local cache_key = query:to_string()
        state.cache[cache_key] = {
            results = paginated,
            total = total,
            timestamp = os.time()
        }
    end
    return paginated, total
end

-- ============================================================================
-- History Management / 历史记录管理
-- ============================================================================
-- Save history to file / 保存历史到文件
local function save_history_internal()
    if not config.history_path then
        logger.warn("History path not configured")
        return false
    end
    local file, err = io.open(config.history_path, "w")
    if not file then
        logger.error("Failed to open history file: " .. tostring(err))
        return false
    end
    local ok_write, write_err = pcall(function()
        file:write("return {\n")
        for i, entry in ipairs(state.history) do
            file:write(string.format("  [%d] = {\n", i))
            file:write(string.format('    id = "%s",\n', entry.id))
            file:write(string.format('    query_text = "%s",\n', escape_str(entry.query_text)))
            file:write(string.format('    operator = "%s",\n', entry.operator or SearchOperator.AND))
            file:write(string.format('    created_at = %d,\n', entry.created_at or 0))
            file:write("  },\n")
        end
        file:write("}\n")
    end)
    file:close()
    if not ok_write then
        logger.error("Failed to write history: " .. tostring(write_err))
        return false
    end
    return true
end

-- Load history from file / 从文件加载历史
local function load_history_internal()
    if not config.history_path then return end
    local file = io.open(config.history_path, "r")
    if not file then return end
    local content = file:read("*all")
    file:close()
    if content and content ~= "" then
        local load_ok, data = pcall(loadstring("local __ok, __data = " .. content .. " return __data"))
        if load_ok and data then
            state.history = data or {}
        end
    end
end

-- Add entry to history / 添加历史记录
local function add_to_history(query)
    local entry = {
        id = generate_id("hist"),
        query_text = query:to_string(),
        conditions = deep_copy(query.conditions),
        operator = query.operator,
        sort_field = query.sort_field,
        sort_order = query.sort_order,
        created_at = os.time()
    }
    table.insert(state.history, 1, entry)
    -- Limit history size / 限制历史记录大小
    while #state.history > (config.max_history_items or 100) do
        table.remove(state.history)
    end
    save_history_internal()
    return entry
end

-- ============================================================================
-- Persistence Functions / 持久化功能
-- ============================================================================
-- Save templates / 保存模板
local function save_templates()
    if not config.templates_path then return end
    local file, err = io.open(config.templates_path, "w")
    if not file then
        logger.error("Failed to open templates file: " .. tostring(err))
        return false
    end
    local ok_write, write_err = pcall(function()
        file:write("return {\n")
        for _, tpl in pairs(state.templates) do
            file:write(string.format('  ["%s"] = {\n', tpl.id))
            file:write(string.format('    id = "%s",\n', tpl.id))
            file:write(string.format('    name = "%s",\n', escape_str(tpl.name)))
            file:write(string.format('    operator = "%s",\n', tpl.operator))
            file:write(string.format('    created_at = %d,\n', tpl.created_at or 0))
            file:write("  },\n")
        end
        file:write("}\n")
    end)
    file:close()
    if not ok_write then
        logger.error("Failed to write templates: " .. tostring(write_err))
        return false
    end
    return true
end

-- Load templates / 加载模板
local function load_templates()
    if not config.templates_path then return end
    local file = io.open(config.templates_path, "r")
    if not file then return end
    local content = file:read("*all")
    file:close()
    if content and content ~= "" then
        local load_ok, data = pcall(loadstring("local __ok, __data = " .. content .. " return __data"))
        if load_ok and data then
            state.templates = data or {}
        end
    end
end

-- ============================================================================
-- Public API / 公共接口
-- ============================================================================
-- Initialize module / 初始化模块
function _M.init(user_config)
    if user_config then
        for k, v in pairs(user_config) do
            config[k] = v
        end
    end
    -- Create directories / 创建目录
    pcall(function()
        platform.mkdir(config.storage_path)
    end)
    -- Load persisted data / 加载持久化数据
    load_history_internal()
    load_templates()
    logger.info("Advanced search module initialized")
    return _M
end

--[[
    Search emails / 搜索邮件
    @param emails table - Array of email objects / 邮件对象数组
    @param query_params table - Search parameters / 搜索参数
    @return table - Search results / 搜索结果
]]
function _M.search(emails, query_params)
    query_params = query_params or {}
    local query = SearchQuery.new(query_params)
    local results, total = execute_search(query, emails or {})
    -- Add to history / 添加到历史记录
    if query_params.save_history ~= false then
        add_to_history(query)
    end
    return {
        results = results,
        total = total,
        page = query.page,
        page_size = query.page_size,
        total_pages = math.ceil(total / query.page_size)
    }
end

-- Create query / 创建查询
function _M.create_query(params)
    return SearchQuery.new(params)
end

-- ============================================================================
-- History API / 历史记录 API
-- ============================================================================
-- Get search history / 获取搜索历史
function _M.get_history(limit)
    limit = limit or 20
    local result = {}
    for i = 1, math.min(limit, #state.history) do
        table.insert(result, state.history[i])
    end
    return result
end

-- Clear search history / 清除搜索历史
function _M.clear_history()
    state.history = {}
    save_history_internal()
end

-- Save history (public) / 保存历史（公开）
function _M.save_history()
    return save_history_internal()
end

-- Load history (public) / 加载历史（公开）
function _M.load_history()
    load_history_internal()
end

-- Export history / 导出历史
function _M.export_history()
    return deep_copy(state.history)
end

-- Import history / 导入历史
function _M.import_history(history)
    if type(history) ~= "table" then return false end
    for _, entry in ipairs(history) do
        table.insert(state.history, entry)
    end
    save_history_internal()
    return true
end

-- ============================================================================
-- Template API / 模板 API
-- ============================================================================
-- Save template / 保存模板
function _M.save_template(query, name)
    local template = {
        id = generate_id("tpl"),
        name = name,
        conditions = deep_copy(query.conditions),
        operator = query.operator,
        sort_field = query.sort_field,
        sort_order = query.sort_order,
        created_at = os.time()
    }
    state.templates[template.id] = template
    save_templates()
    return template
end

-- Get templates / 获取模板
function _M.get_templates()
    local templates = {}
    for _, tpl in pairs(state.templates) do
        table.insert(templates, tpl)
    end
    table.sort(templates, function(a, b)
        return a.created_at > b.created_at
    end)
    return templates
end

-- Get template by ID / 获取模板
function _M.get_template(id)
    return state.templates[id]
end

-- Delete template / 删除模板
function _M.delete_template(id)
    if state.templates[id] then
        state.templates[id] = nil
        save_templates()
        return true
    end
    return false
end

-- Create query from template / 从模板创建查询
function _M.query_from_template(template_id)
    local template = state.templates[template_id]
    if not template then return nil end
    return SearchQuery.new({
        conditions = deep_copy(template.conditions),
        operator = template.operator,
        sort_field = template.sort_field,
        sort_order = template.sort_order
    })
end

-- ============================================================================
-- Utility API / 工具 API
-- ============================================================================
-- Get statistics / 获取统计
function _M.get_stats()
    return deep_copy(state.stats)
end

-- Clear cache / 清除缓存
function _M.clear_cache()
    state.cache = {}
end

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
