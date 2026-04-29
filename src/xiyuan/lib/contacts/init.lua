--[[
    联系人集成模块 / Contacts Integration Module

    自动匹配通讯录联系人，快速填充收件人
    Automatically match contacts from address book for quick recipient filling

    @module xiyuan.lib.contacts
    @version 1.0
]]

local _M = {}

-- 模块版本 / Module version
_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 常量定义 / Constants
--------------------------------------------------------------------------------

-- 联系人来源 / Contact Source
_M.SOURCE = {
    MANUAL = "manual",           -- 手动添加 / Manual entry
    EMAIL = "email",             -- 从邮件提取 / Extracted from email
    IMPORT = "import",           -- 导入 / Imported
    SYNC = "sync",              -- 同步 / Synced
    SYSTEM = "system"           -- 系统通讯录 / System address book
}

-- 联系人类型 / Contact Type
_M.TYPE = {
    PERSONAL = "personal",       -- 个人 / Personal
    WORK = "work",               -- 工作 / Work
    SHARED = "shared"            -- 共享 / Shared
}

-- 匹配模式 / Match Mode
_M.MATCH_MODE = {
    EXACT = "exact",             -- 精确匹配 / Exact match
    FUZZY = "fuzzy",             -- 模糊匹配 / Fuzzy match
    PARTIAL = "partial"          -- 部分匹配 / Partial match
}

--------------------------------------------------------------------------------
-- 联系人存储 / Contact Storage
--------------------------------------------------------------------------------

-- 联系人列表 / Contact list (indexed by email)
local contacts_by_email = {}

-- 联系人列表（数组）/ Contact list (array)
local contacts_array = {}

-- 域名分组 / Domain groups
local domain_groups = {}

-- 标签分组 / Tag groups
local tag_groups = {}

--------------------------------------------------------------------------------
-- 工具函数 / Utility Functions
--------------------------------------------------------------------------------

--[[
    生成唯一 ID / Generate unique ID
    @return string 唯一标识 / Unique identifier
]]
local function generate_id()
    return string.format("cnt_%s_%d", math.random(1000000, 9999999), os.time())
end

--[[
    深度拷贝 / Deep copy
    @param obj object 源对象 / Source object
    @return object 拷贝对象 / Copied object
]]
local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return copy
end

--[[
    规范化邮箱 / Normalize email
    @param email string 邮箱 / Email
    @return string 规范化后的邮箱 / Normalized email
]]
local function normalize_email(email)
    if not email then
        return nil
    end
    return string.lower(string.gsub(email, "%s+", ""))
end

--[[
    提取域名 / Extract domain
    @param email string 邮箱 / Email
    @return string 域名 / Domain
]]
local function extract_domain(email)
    if not email then
        return nil
    end
    return string.match(email, "@(.+)")
end

--[[
    计算相似度 / Calculate similarity
    @param str1 string 字符串1 / String 1
    @param str2 string 字符串2 / String 2
    @return number 相似度 (0-1) / Similarity (0-1)
]]
local function calculate_similarity(str1, str2)
    if not str1 or not str2 then
        return 0
    end

    str1 = string.lower(str1)
    str2 = string.lower(str2)

    if str1 == str2 then
        return 1
    end

    -- 简单实现：计算公共子串长度 / Simple: calculate common substring length
    local len1 = #str1
    local len2 = #str2
    local matches = 0

    for i = 1, len1 do
        for j = 1, len2 do
            if string.sub(str1, i, i) == string.sub(str2, j, j) then
                matches = matches + 1
                break
            end
        end
    end

    return matches / math.max(len1, len2)
end

--[[
    更新索引 / Update indexes
    @param contact table 联系人 / Contact
]]
local function update_indexes(contact)
    -- 邮箱索引 / Email index
    local email = normalize_email(contact.email)
    if email then
        contacts_by_email[email] = contact
    end

    -- 域名分组 / Domain group
    local domain = extract_domain(email)
    if domain then
        domain_groups[domain] = domain_groups[domain] or {}
        domain_groups[domain][contact.id] = true
    end

    -- 标签分组 / Tag group
    if contact.tags then
        for _, tag in ipairs(contact.tags) do
            tag_groups[tag] = tag_groups[tag] or {}
            tag_groups[tag][contact.id] = true
        end
    end
end

--[[
    移除索引 / Remove indexes
    @param contact table 联系人 / Contact
]]
local function remove_indexes(contact)
    local email = normalize_email(contact.email)
    if email then
        contacts_by_email[email] = nil
    end

    local domain = extract_domain(email)
    if domain and domain_groups[domain] then
        domain_groups[domain][contact.id] = nil
    end

    if contact.tags then
        for _, tag in ipairs(contact.tags) do
            if tag_groups[tag] then
                tag_groups[tag][contact.id] = nil
            end
        end
    end
end

--------------------------------------------------------------------------------
-- 联系人管理 / Contact Management
--------------------------------------------------------------------------------

--[[
    添加联系人 / Add contact
    @param contact table 联系人信息 / Contact info
        - email: string 邮箱（必填）/ Email (required)
        - name: string 名称 / Name
        - display_name: string 显示名称 / Display name
        - phone: string 电话 / Phone
        - company: string 公司 / Company
        - department: string 部门 / Department
        - title: string 职位 / Title
        - address: string 地址 / Address
        - birthday: string 生日 / Birthday
        - tags: table 标签 / Tags
        - notes: string 备注 / Notes
        - source: string 来源 / Source
        - type: string 类型 / Type
    @return string, nil 联系人ID或错误 / Contact ID or error
]]
function _M.add_contact(contact)
    if not contact then
        return nil, "Contact is required"
    end

    if not contact.email then
        return nil, "Email is required"
    end

    local email = normalize_email(contact.email)
    if not email or not string.match(email, "^%S+@%S+$") then
        return nil, "Invalid email format"
    end

    -- 检查重复 / Check duplicate
    if contacts_by_email[email] then
        return nil, "Contact already exists"
    end

    local id = generate_id()

    local new_contact = {
        id = id,
        email = email,
        name = contact.name or "",
        display_name = contact.display_name or contact.name or contact.email,
        phone = contact.phone or "",
        company = contact.company or "",
        department = contact.department or "",
        title = contact.title or "",
        address = contact.address or "",
        birthday = contact.birthday or "",
        tags = contact.tags or {},
        notes = contact.notes or "",
        source = contact.source or _M.SOURCE.MANUAL,
        type = contact.type or _M.TYPE.PERSONAL,
        frequency = 0,  -- 通信频率 / Communication frequency
        last_contact = nil,
        starred = false,
        created_at = os.time(),
        updated_at = os.time()
    }

    -- 添加自定义字段 / Add custom fields
    if contact.custom then
        new_contact.custom = deep_copy(contact.custom)
    end

    -- 存储 / Store
    contacts_by_email[email] = new_contact
    table.insert(contacts_array, new_contact)
    update_indexes(new_contact)

    return id
end

--[[
    批量添加联系人 / Batch add contacts
    @param contacts table 联系人列表 / Contact list
    @return number 添加数量 / Added count
    @return number 跳过数量 / Skipped count
]]
function _M.batch_add_contacts(contacts)
    local added = 0
    local skipped = 0

    for _, contact in ipairs(contacts) do
        local id, err = _M.add_contact(contact)
        if id then
            added = added + 1
        else
            skipped = skipped + 1
        end
    end

    return added, skipped
end

--[[
    获取联系人 / Get contact
    @param identifier string 邮箱或ID / Email or ID
    @return table, nil 联系人或 nil / Contact or nil
]]
function _M.get_contact(identifier)
    if not identifier then
        return nil
    end

    -- 按邮箱查找 / Find by email
    local email = normalize_email(identifier)
    if email and contacts_by_email[email] then
        return deep_copy(contacts_by_email[email])
    end

    -- 按ID查找 / Find by ID
    for _, contact in ipairs(contacts_array) do
        if contact.id == identifier then
            return deep_copy(contact)
        end
    end

    return nil
end

--[[
    更新联系人 / Update contact
    @param identifier string 邮箱或ID / Email or ID
    @param updates table 更新内容 / Update content
    @return boolean 是否成功 / Success
]]
function _M.update_contact(identifier, updates)
    local contact = _M.get_contact(identifier)
    if not contact then
        return false
    end

    -- 如果更新邮箱需要重新索引 / Re-index if email is updated
    local old_email = contact.email
    local new_email = updates.email and normalize_email(updates.email)

    if new_email and new_email ~= old_email then
        if contacts_by_email[new_email] then
            return false  -- 新邮箱已存在 / New email already exists
        end
        remove_indexes(contact)
    end

    -- 更新字段 / Update fields
    local fields = {
        "name", "display_name", "phone", "company", "department",
        "title", "address", "birthday", "notes", "type", "starred"
    }

    for _, field in ipairs(fields) do
        if updates[field] ~= nil then
            contact[field] = updates[field]
        end
    end

    if updates.email then
        contact.email = new_email
    end

    if updates.tags then
        contact.tags = updates.tags
    end

    if updates.custom then
        contact.custom = deep_copy(updates.custom)
    end

    contact.updated_at = os.time()

    -- 重新索引 / Re-index
    update_indexes(contact)

    return true
end

--[[
    删除联系人 / Delete contact
    @param identifier string 邮箱或ID / Email or ID
    @return boolean 是否成功 / Success
]]
function _M.delete_contact(identifier)
    local contact = _M.get_contact(identifier)
    if not contact then
        return false
    end

    remove_indexes(contact)

    for i, c in ipairs(contacts_array) do
        if c.id == contact.id then
            table.remove(contacts_array, i)
            break
        end
    end

    return true
end

--[[
    获取所有联系人 / Get all contacts
    @param options table 查询选项 / Query options
        - type: string 按类型筛选 / Filter by type
        - source: string 按来源筛选 / Filter by source
        - has_tag: string 按标签筛选 / Filter by tag
        - starred: boolean 仅星标 / Starred only
        - sort: string 排序字段 / Sort field
        - limit: number 返回数量 / Return limit
    @return table 联系人列表 / Contact list
]]
function _M.get_all_contacts(options)
    options = options or {}
    local result = {}

    for _, contact in ipairs(contacts_array) do
        local include = true

        if options.type and contact.type ~= options.type then
            include = false
        end

        if options.source and contact.source ~= options.source then
            include = false
        end

        if options.starred and not contact.starred then
            include = false
        end

        if options.has_tag then
            local has_tag = false
            for _, tag in ipairs(contact.tags) do
                if tag == options.has_tag then
                    has_tag = true
                    break
                end
            end
            if not has_tag then
                include = false
            end
        end

        if include then
            table.insert(result, deep_copy(contact))
        end
    end

    -- 排序 / Sort
    local sort_field = options.sort or "name"
    table.sort(result, function(a, b)
        return (a[sort_field] or "") < (b[sort_field] or "")
    end)

    -- 限制数量 / Limit
    if options.limit and #result > options.limit then
        local limited = {}
        for i = 1, options.limit do
            limited[i] = result[i]
        end
        result = limited
    end

    return result
end

--------------------------------------------------------------------------------
-- 搜索与匹配 / Search & Matching
--------------------------------------------------------------------------------

--[[
    搜索联系人 / Search contacts
    @param query string 搜索关键词 / Search query
    @param options table 搜索选项 / Search options
        - mode: string 匹配模式 / Match mode
        - limit: number 返回数量 / Return limit
    @return table 匹配的联系人 / Matching contacts
]]
function _M.search_contacts(query, options)
    options = options or {}
    options.mode = options.mode or _M.MATCH_MODE.PARTIAL
    options.limit = options.limit or 20

    if not query then
        return {}
    end

    local query_lower = string.lower(query)
    local results = {}

    for _, contact in ipairs(contacts_array) do
        local score = 0
        local match_type = nil

        -- 精确邮箱匹配 / Exact email match
        if contact.email == query_lower then
            score = 100
            match_type = "exact"
        -- 邮箱包含查询 / Email contains query
        elseif string.find(contact.email, query_lower, 1, true) then
            score = 80
            match_type = "email"
        -- 名称匹配 / Name match
        elseif contact.name and string.find(string.lower(contact.name), query_lower, 1, true) then
            score = 60
            match_type = "name"
        -- 公司匹配 / Company match
        elseif contact.company and string.find(string.lower(contact.company), query_lower, 1, true) then
            score = 40
            match_type = "company"
        -- 模糊匹配 / Fuzzy match
        elseif options.mode ~= _M.MATCH_MODE.EXACT then
            local sim = calculate_similarity(query_lower, string.lower(contact.name or ""))
            if sim > 0.3 then
                score = math.floor(sim * 30)
                match_type = "fuzzy"
            end
        end

        if score > 0 then
            table.insert(results, {
                contact = deep_copy(contact),
                score = score,
                match_type = match_type
            })
        end
    end

    -- 按分数排序 / Sort by score
    table.sort(results, function(a, b)
        return a.score > b.score
    end)

    -- 限制结果 / Limit results
    local limited = {}
    for i = 1, math.min(options.limit, #results) do
        table.insert(limited, results[i])
    end

    return limited
end

--[[
    自动补全 / Autocomplete
    @param query string 查询字符串 / Query string
    @param options table 选项 / Options
        - limit: number 返回数量 / Return limit
    @return table 补全建议 / Suggestions
]]
function _M.autocomplete(query, options)
    options = options or {}
    options.limit = options.limit or 10

    if not query or #query < 1 then
        return {}
    end

    local results = _M.search_contacts(query, {
        mode = _M.MATCH_MODE.PARTIAL,
        limit = options.limit
    })

    -- 格式化建议 / Format suggestions
    local suggestions = {}
    for _, result in ipairs(results) do
        local contact = result.contact
        local display = contact.display_name .. " <" .. contact.email .. ">"

        table.insert(suggestions, {
            display = display,
            email = contact.email,
            name = contact.name,
            contact = contact
        })
    end

    return suggestions
end

--[[
    获取域名联系人 / Get contacts by domain
    @param domain string 域名 / Domain
    @return table 联系人列表 / Contact list
]]
function _M.get_contacts_by_domain(domain)
    if not domain then
        return {}
    end

    local domain_lower = string.lower(domain)
    local ids = domain_groups[domain_lower]

    if not ids then
        return {}
    end

    local result = {}
    for id, _ in pairs(ids) do
        local contact = _M.get_contact(id)
        if contact then
            table.insert(result, contact)
        end
    end

    return result
end

--[[
    获取标签联系人 / Get contacts by tag
    @param tag string 标签 / Tag
    @return table 联系人列表 / Contact list
]]
function _M.get_contacts_by_tag(tag)
    if not tag then
        return {}
    end

    local ids = tag_groups[tag]

    if not ids then
        return {}
    end

    local result = {}
    for id, _ in pairs(ids) do
        local contact = _M.get_contact(id)
        if contact then
            table.insert(result, contact)
        end
    end

    return result
end

--------------------------------------------------------------------------------
-- 频率追踪 / Frequency Tracking
--------------------------------------------------------------------------------

--[[
    更新通信频率 / Update communication frequency
    @param email string 邮箱 / Email
    @return boolean 是否成功 / Success
]]
function _M.update_frequency(email)
    local contact = _M.get_contact(email)
    if not contact then
        return false
    end

    contact.frequency = (contact.frequency or 0) + 1
    contact.last_contact = os.time()
    contact.updated_at = os.time()

    return true
end

--[[
    获取高频联系人 / Get frequent contacts
    @param limit number 返回数量 / Return limit
    @return table 联系人列表 / Contact list
]]
function _M.get_frequent_contacts(limit)
    limit = limit or 20

    local result = deep_copy(contacts_array)

    -- 按频率排序 / Sort by frequency
    table.sort(result, function(a, b)
        return (a.frequency or 0) > (b.frequency or 0)
    end)

    -- 限制数量 / Limit
    local limited = {}
    for i = 1, math.min(limit, #result) do
        table.insert(limited, result[i])
    end

    return limited
end

--[[
    获取最近联系人 / Get recent contacts
    @param limit number 返回数量 / Return limit
    @return table 联系人列表 / Contact list
]]
function _M.get_recent_contacts(limit)
    limit = limit or 20

    local result = {}

    for _, contact in ipairs(contacts_array) do
        if contact.last_contact then
            table.insert(result, contact)
        end
    end

    -- 按最后联系时间排序 / Sort by last contact
    table.sort(result, function(a, b)
        return (a.last_contact or 0) > (b.last_contact or 0)
    end)

    -- 限制数量 / Limit
    local limited = {}
    for i = 1, math.min(limit, #result) do
        table.insert(limited, deep_copy(result[i]))
    end

    return limited
end

--------------------------------------------------------------------------------
-- 标签管理 / Tag Management
--------------------------------------------------------------------------------

--[[
    获取所有标签 / Get all tags
    @return table 标签列表 / Tag list
]]
function _M.get_all_tags()
    local tags = {}
    for tag, _ in pairs(tag_groups) do
        local count = 0
        for _, _ in pairs(tag_groups[tag]) do
            count = count + 1
        end
        table.insert(tags, {
            name = tag,
            count = count
        })
    end

    -- 按数量排序 / Sort by count
    table.sort(tags, function(a, b)
        return a.count > b.count
    end)

    return tags
end

--[[
    添加联系人标签 / Add contact tag
    @param identifier string 邮箱或ID / Email or ID
    @param tag string 标签 / Tag
    @return boolean 是否成功 / Success
]]
function _M.add_tag(identifier, tag)
    local contact = _M.get_contact(identifier)
    if not contact then
        return false
    end

    -- 检查是否已存在 / Check if already exists
    for _, t in ipairs(contact.tags) do
        if t == tag then
            return true  -- 已存在 / Already exists
        end
    end

    table.insert(contact.tags, tag)
    update_indexes(contact)

    return true
end

--[[
    移除联系人标签 / Remove contact tag
    @param identifier string 邮箱或ID / Email or ID
    @param tag string 标签 / Tag
    @return boolean 是否成功 / Success
]]
function _M.remove_tag(identifier, tag)
    local contact = _M.get_contact(identifier)
    if not contact then
        return false
    end

    for i, t in ipairs(contact.tags) do
        if t == tag then
            table.remove(contact.tags, i)
            update_indexes(contact)
            return true
        end
    end

    return false
end

--------------------------------------------------------------------------------
-- 星标管理 / Star Management
--------------------------------------------------------------------------------

--[[
    切换星标状态 / Toggle star
    @param identifier string 邮箱或ID / Email or ID
    @return boolean 新状态 / New status
]]
function _M.toggle_star(identifier)
    local contact = _M.get_contact(identifier)
    if not contact then
        return false
    end

    contact.starred = not contact.starred
    contact.updated_at = os.time()

    return contact.starred
end

--[[
    获取星标联系人 / Get starred contacts
    @return table 联系人列表 / Contact list
]]
function _M.get_starred_contacts()
    return _M.get_all_contacts({starred = true})
end

--------------------------------------------------------------------------------
-- 导入导出 / Import/Export
--------------------------------------------------------------------------------

--[[
    导出联系人 / Export contacts
    @param format string 格式 (json/csv/vcard) / Format
    @return string 导出数据 / Exported data
]]
function _M.export_contacts(format)
    format = format or "json"

    if format == "json" then
        local json = require("cjson")
        if json then
            return json.encode(contacts_array)
        end
    elseif format == "csv" then
        local lines = {"email,name,company,phone,tags"}
        for _, contact in ipairs(contacts_array) do
            local tags = table.concat(contact.tags, ";")
            table.insert(lines, string.format("%s,%s,%s,%s,%s",
                contact.email, contact.name or "",
                contact.company or "", contact.phone or "", tags))
        end
        return table.concat(lines, "\n")
    elseif format == "vcard" then
        local cards = {}
        for _, contact in ipairs(contacts_array) do
            local card = {
                "BEGIN:VCARD",
                "VERSION:3.0",
                "FN:" .. (contact.display_name or contact.name or contact.email),
                "EMAIL:" .. contact.email
            }
            if contact.phone and contact.phone ~= "" then
                table.insert(card, "TEL:" .. contact.phone)
            end
            if contact.company and contact.company ~= "" then
                table.insert(card, "ORG:" .. contact.company)
            end
            if contact.address and contact.address ~= "" then
                table.insert(card, "ADR:" .. contact.address)
            end
            table.insert(card, "END:VCARD")
            table.insert(cards, table.concat(card, "\n"))
        end
        return table.concat(cards, "\n")
    end

    return ""
end

--[[
    导入联系人 / Import contacts
    @param data string 导入数据 / Import data
    @param format string 格式 (json/csv/vcard) / Format
    @param options table 选项 / Options
        - overwrite: boolean 覆盖已存在 / Overwrite existing
    @return number 导入数量 / Import count
    @return number 跳过数量 / Skipped count
]]
function _M.import_contacts(data, format, options)
    options = options or {}
    local imported = 0
    local skipped = 0

    if format == "json" then
        local success, contacts = pcall(function()
            local json = require("cjson")
            return json.decode(data)
        end)

        if success and contacts then
            imported, skipped = _M.batch_add_contacts(contacts)
        end
    elseif format == "csv" then
        for line in string.gmatch(data, "[^\n]+") do
            local email, name, company, phone, tags_str =
                string.match(line, '"([^"]+)","([^"]*)","([^"]*)","([^"]*)","([^"]*)"')

            if email and email ~= "email" then
                local contact = {
                    email = email,
                    name = name,
                    company = company,
                    phone = phone,
                    tags = tags_str and {string.match(tags_str, "([^;]+)")} or {},
                    source = _M.SOURCE.IMPORT
                }
                local id, err = _M.add_contact(contact)
                if id then
                    imported = imported + 1
                else
                    skipped = skipped + 1
                end
            end
        end
    elseif format == "vcard" then
        local current = {}
        for line in string.gmatch(data, "[^\n]+") do
            if line == "BEGIN:VCARD" then
                current = {}
            elseif line == "END:VCARD" then
                if current.email then
                    local id, err = _M.add_contact(current)
                    if id then
                        imported = imported + 1
                    else
                        skipped = skipped + 1
                    end
                end
            else
                local key, value = string.match(line, "([^:]+):(.+)")
                if key and value then
                    key = string.upper(key)
                    if key == "EMAIL" then
                        current.email = value
                    elseif key == "FN" then
                        current.name = value
                        current.display_name = value
                    elseif key == "TEL" then
                        current.phone = value
                    elseif key == "ORG" then
                        current.company = value
                    elseif key == "ADR" then
                        current.address = value
                    end
                end
            end
        end
    end

    return imported, skipped
end

--------------------------------------------------------------------------------
-- 统计 / Statistics
--------------------------------------------------------------------------------

--[[
    获取统计信息 / Get statistics
    @return table 统计信息 / Statistics
]]
function _M.get_stats()
    return {
        total = #contacts_array,
        by_type = {
            personal = 0,
            work = 0,
            shared = 0
        },
        by_source = {
            manual = 0,
            email = 0,
            import = 0,
            sync = 0,
            system = 0
        },
        with_phone = 0,
        with_company = 0,
        starred = 0,
        tags = #tag_groups
    }
end

--------------------------------------------------------------------------------
-- 模块导出 / Module Export
--------------------------------------------------------------------------------

return _M
