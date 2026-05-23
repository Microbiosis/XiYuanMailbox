--[[
XiYuanContact - XiYuan Mailbox 联系人管理

汐源邮箱 - 潮汐之源，连接无限

提供联系人存储、搜索、分组、自动补全等功能。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local Strings = require("xiyan.core.XiYuanStrings")
local generate_id = Strings.generate_id
local merge_defaults = Strings.merge_defaults
local XiYuanContact = {}
XiYuanContact.__index = XiYuanContact

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 联系人类型
local CONTACT_TYPE = {
    PERSONAL = "personal",
    WORK = "work",
    VIP = "vip",
    BLOCKED = "blocked",
    SYSTEM = "system",
}

--- 字段类型
local FIELD_TYPE = {
    EMAIL = "email",
    PHONE = "phone",
    ADDRESS = "address",
    URL = "url",
    IM = "im",
    SOCIAL = "social",
}

--- 排序方式
local SORT_BY = {
    NAME = "name",
    EMAIL = "email",
    CREATED = "created",
    LAST_CONTACT = "last_contact",
    FREQUENCY = "frequency",
}

--- 默认配置
local DEFAULTS = {
    max_contacts = 10000,
    max_groups = 500,
    auto_save = true,
    sync_enabled = false,
    default_type = CONTACT_TYPE.PERSONAL,
}

------------------------------------------------------------------------------
-- 联系人对象
------------------------------------------------------------------------------

---@class Contact
---@field id string 联系人 ID
---@field name string 显示名称
---@field first_name string 名
---@field last_name string 姓
---@field emails table 邮箱列表
---@field phones table 电话列表
---@field addresses table 地址列表
---@field urls table URL 列表
---@field ims table 即时通讯列表
---@field socials table 社交账户
---@field organization string 组织
---@field title string 职位
---@field department string 部门
---@field birthday string 生日
---@field notes string 备注
---@field avatar string 头像 (URL 或 base64)
---@field type string 联系人类型
---@field groups table 所属分组
---@field tags table 标签
---@field is_favorite boolean 是否收藏
---@field created_at number 创建时间
---@field updated_at number 更新时间
---@field last_contact number 最后联系时间
---@field contact_count number 联系次数
---@field metadata table 自定义元数据

---@class ContactGroup
---@field id string 分组 ID
---@field name string 分组名称
---@field description string 描述
---@field color string 颜色
---@field icon string 图标
---@field member_count number 成员数
---@field created_at number 创建时间
---@field updated_at number 更新时间

------------------------------------------------------------------------------
-- XiYuanContact 实现
------------------------------------------------------------------------------

--- 创建联系人管理器 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanContact 联系人管理器 @en Create new instance
--- 初始化联系人 @en Initialize contact
function XiYuanContact.new(options)
    local self = setmetatable({}, XiYuanContact)

    merge_defaults(self, DEFAULTS, options)

    -- 存储
    self._contacts = {}     -- id -> Contact
    self._by_email = {}     -- email -> id
    self._by_name = {}      -- name -> id[]
    self._groups = {}       -- id -> Group
    self._group_members = {}  -- group_id -> contact_id[]

    -- 索引
    self._index = {}        -- 搜索索引

    -- 统计
    self._stats = {
        total_contacts = 0,
        total_groups = 0,
        total_emails = 0,
    }

    return self
end

------------------------------------------------------------------------------
-- 联系人管理
------------------------------------------------------------------------------

--- 创建联系人 @en Create
-- @function create @en Create
-- @tparam table contact 联系人数据 @en Create
-- @treturn string 联系人 ID @en Create
-- @treturn string|nil 错误信息 @en Create
--- 创建联系人 @en Create new contact
-- @tparam table contact 联系人数据 @en Contact data
-- @treturn string 联系人 ID @en Contact ID
-- @treturn string|nil 错误信息 @en Error message
function XiYuanContact:create(contact)
    -- 检查数量限制
    if self._stats.total_contacts >= self._options.max_contacts then
        return nil, "maximum contacts reached"
    end

    -- 生成 ID
    local id = generate_id("contact_")

    -- 创建联系人对象
    local new_contact = {
        id = id,
        name = contact.name or "",
        first_name = contact.first_name or "",
        last_name = contact.last_name or "",
        emails = contact.emails or {},
        phones = contact.phones or {},
        addresses = contact.addresses or {},
        urls = contact.urls or {},
        ims = contact.ims or {},
        socials = contact.socials or {},
        organization = contact.organization or "",
        title = contact.title or "",
        department = contact.department or "",
        birthday = contact.birthday or "",
        notes = contact.notes or "",
        avatar = contact.avatar or nil,
        type = contact.type or self._options.default_type,
        groups = contact.groups or {},
        tags = contact.tags or {},
        is_favorite = contact.is_favorite or false,
        created_at = os.time(),
        updated_at = os.time(),
        last_contact = 0,
        contact_count = 0,
        metadata = contact.metadata or {},
    }

    -- 如果没有名称，从邮箱生成
    if not new_contact.name or new_contact.name == "" then
        if new_contact.emails and #new_contact.emails > 0 then
            new_contact.name = new_contact.emails[1].value
        end
    end

    -- 存储
    self._contacts[id] = new_contact
    self._stats.total_contacts = self._stats.total_contacts + 1

    -- 索引
    self:_index_contact(new_contact)

    -- 添加到默认分组
    if not contact.groups then
        table.insert(new_contact.groups, "default")
        self:_add_to_group("default", id)
    else
        for _, group_id in ipairs(new_contact.groups) do
            self:_add_to_group(group_id, id)
        end
    end

    return id
end

--- 获取联系人 @en Get
-- @function get @en GET request
-- @tparam string id 联系人 ID @en Get
-- @treturn table|nil 联系人 @en Get
--- 获取联系人 @en Get contact
--- 获取联系人 @en Get contact by ID
-- @tparam string id 联系人 ID @en Contact ID
-- @treturn table|nil 联系人 @en Contact
function XiYuanContact:get(id)
    return self._contacts[id]
end

--- 获取联系人 (按邮箱)
-- @function get_by_email
-- @tparam string email 邮箱地址
-- @treturn table|nil 联系人
--- 按邮箱获取 @en Get by email
--- 通过邮箱获取 @en Get contact by email
-- @tparam string email 邮箱地址 @en Email address
-- @treturn table|nil 联系人 @en Contact
function XiYuanContact:get_by_email(email)
    local normalized = self:_normalize_email(email)
    local id = self._by_email[normalized]
    if id then
        return self._contacts[id]
    end
    return nil
end

--- 更新联系人 @en Update
-- @function update @en Update
-- @tparam string id 联系人 ID @en Update
-- @tparam table updates 更新内容 @en Update
-- @treturn boolean 是否成功 @en Update
--- 更新联系人 @en Update contact
--- 更新联系人 @en Update contact
-- @tparam string id 联系人 ID @en Contact ID
-- @tparam table updates 更新数据 @en Update data
-- @treturn boolean 是否成功 @en Success
-- @treturn string|nil 错误信息 @en Error message
function XiYuanContact:update(id, updates)
    local contact = self._contacts[id]
    if not contact then
        return false
    end

    -- 更新字段
    for k, v in pairs(updates) do
        if k ~= "id" and k ~= "created_at" then
            contact[k] = v
        end
    end

    contact.updated_at = os.time()

    -- 重新索引
    self:_reindex_contact(contact)

    return true
end

--- 删除联系人 @en Delete
-- @function delete @en Delete mail
-- @tparam string id 联系人 ID @en Delete
-- @treturn boolean 是否成功 @en Delete
--- 删除联系人 @en Delete contact
--- 删除联系人 @en Delete contact
-- @tparam string id 联系人 ID @en Contact ID
-- @treturn boolean 是否成功 @en Success
function XiYuanContact:delete(id)
    local contact = self._contacts[id]
    if not contact then
        return false
    end

    -- 从索引移除
    self:_unindex_contact(contact)

    -- 从分组移除
    for _, group_id in ipairs(contact.groups) do
        self:_remove_from_group(group_id, id)
    end

    -- 删除
    self._contacts[id] = nil
    self._stats.total_contacts = self._stats.total_contacts - 1

    return true
end

--- 列出联系人
-- @function list @en List
-- @tparam[opt] table options 选项
-- @treturn table 联系人列表
--- 列出联系人 @en List contacts
--- 列出联系人 @en List contacts
-- @tparam[opt] table options 选项 @en Options
-- @treturn table 联系人列表 @en Contact list
function XiYuanContact:list(options)
    options = options or {}

    local contacts = {}
    for _, contact in pairs(self._contacts) do
        if self:_contact_matches_filter(contact, options) then
            table.insert(contacts, contact)
        end
    end

    -- 排序
    contacts = self:_sort_contacts(contacts, options.sort_by, options.sort_dir)

    -- 分页
    if options.limit then
        local offset = options.offset or 0
        local sliced = {}
        for i = offset + 1, math.min(offset + options.limit, #contacts) do
            table.insert(sliced, contacts[i])
        end
        contacts = sliced
    end

    return contacts
end

--- 搜索联系人
-- @function search
-- @tparam string query 搜索词 @en Search
-- @tparam[opt] table options 选项
-- @treturn table 匹配的联系人
--- 搜索联系人 @en Search contacts
--- 搜索联系人 @en Search contacts
-- @tparam string query 查询 @en Search query
-- @tparam[opt] table options 选项 @en Options
-- @treturn table 匹配结果 @en Search results
function XiYuanContact:search(query, options)
    options = options or {}
    options.limit = options.limit or 20

    query = query:lower()
    local results = {}

    -- 遍历所有联系人
    for _, contact in pairs(self._contacts) do
        local score = self:_calculate_match_score(contact, query)
        if score > 0 then
            contact._match_score = score
            table.insert(results, contact)
        end
    end

    -- 按分数排序
    table.sort(results, function(a, b)
        return a._match_score > b._match_score
    end)

    -- 限制结果
    if #results > options.limit then
        local sliced = {}
        for i = 1, options.limit do
            table.insert(sliced, results[i])
        end
        results = sliced
    end

    -- 移除分数
    for _, contact in ipairs(results) do
        contact._match_score = nil
    end

    return results
end

--- 自动补全
-- @function autocomplete
-- @tparam string query 搜索词
-- @tparam[opt] number limit 最大结果数
-- @treturn table 补全建议
--- 自动完成 @en Autocomplete contacts
--- 自动补全 @en Autocomplete contacts
-- @tparam string query 查询 @en Query string
-- @tparam[opt] number limit 限制数量 @en Max results
-- @treturn table 补全结果 @en Autocomplete results
function XiYuanContact:autocomplete(query, limit)
    limit = limit or 10
    query = query:lower()

    local results = {}

    for _, contact in pairs(self._contacts) do
        local name = contact.name:lower()
        local first_email = contact.emails and contact.emails[1] and contact.emails[1].value or ""

        if name:find(query, 1, true) or first_email:find(query, 1, true) then
            table.insert(results, {
                id = contact.id,
                name = contact.name,
                email = first_email,
                avatar = contact.avatar,
                type = contact.type,
            })

            if #results >= limit then
                break
            end
        end
    end

    return results
end

--- 获取最近联系人
-- @function get_recent
-- @tparam[opt] number limit 最大数量
-- @tparam[opt] number since 时间戳
-- @treturn table 最近联系人列表
--- 获取最近联系人 @en Get recent contacts
--- 获取最近联系人 @en Get recent contacts
-- @tparam[opt] number limit 限制数量 @en Max results
-- @tparam[opt] number since 起始时间 @en Since timestamp
-- @treturn table 最近联系人 @en Recent contacts
function XiYuanContact:get_recent(limit, since)
    limit = limit or 20
    since = since or 0

    local contacts = {}

    for _, contact in pairs(self._contacts) do
        if contact.last_contact and contact.last_contact > since then
            table.insert(contacts, contact)
        end
    end

    -- 按最后联系时间排序
    table.sort(contacts, function(a, b)
        return (a.last_contact or 0) > (b.last_contact or 0)
    end)

    -- 限制数量
    local result = {}
    for i = 1, math.min(limit, #contacts) do
        table.insert(result, contacts[i])
    end

    return result
end

--- 获取常用联系人
-- @function get_frequent
-- @tparam[opt] number limit 最大数量
-- @treturn table 常用联系人列表
--- 获取常用联系人 @en Get frequent contacts
--- 获取高频联系人 @en Get frequent contacts
-- @tparam[opt] number limit 限制数量 @en Max results
-- @treturn table 高频联系人 @en Frequent contacts
function XiYuanContact:get_frequent(limit)
    limit = limit or 20

    local contacts = {}

    for _, contact in pairs(self._contacts) do
        if contact.contact_count and contact.contact_count > 0 then
            table.insert(contacts, contact)
        end
    end

    -- 按联系次数排序
    table.sort(contacts, function(a, b)
        return (a.contact_count or 0) > (b.contact_count or 0)
    end)

    -- 限制数量
    local result = {}
    for i = 1, math.min(limit, #contacts) do
        table.insert(result, contacts[i])
    end

    return result
end

------------------------------------------------------------------------------
-- 分组管理
------------------------------------------------------------------------------

--- 创建分组
-- @function create_group
-- @tparam table group 分组数据
-- @treturn string 分组 ID
--- 创建分组 @en Create group
--- 创建分组 @en Create contact group
-- @tparam table group 分组数据 @en Group data
-- @treturn string 分组 ID @en Group ID
function XiYuanContact:create_group(group)
    local id = generate_id("group_")

    local new_group = {
        id = id,
        name = group.name or "New Group",
        description = group.description or "",
        color = group.color or "#4A9EFF",
        icon = group.icon or "folder",
        member_count = 0,
        created_at = os.time(),
        updated_at = os.time(),
    }

    self._groups[id] = new_group
    self._group_members[id] = {}
    self._stats.total_groups = self._stats.total_groups + 1

    return id
end

--- 获取分组
-- @function get_group
-- @tparam string id 分组 ID
-- @treturn table|nil 分组
--- 获取分组 @en Get group
--- 获取分组 @en Get group by ID
-- @tparam string id 分组 ID @en Group ID
-- @treturn table|nil 分组 @en Group
function XiYuanContact:get_group(id)
    return self._groups[id]
end

--- 更新分组
-- @function update_group
-- @tparam string id 分组 ID
-- @tparam table updates 更新内容
-- @treturn boolean 是否成功
--- 更新分组 @en Update group
--- 更新分组 @en Update group
-- @tparam string id 分组 ID @en Group ID
-- @tparam table updates 更新数据 @en Update data
-- @treturn boolean 是否成功 @en Success
function XiYuanContact:update_group(id, updates)
    local group = self._groups[id]
    if not group then
        return false
    end

    for k, v in pairs(updates) do
        if k ~= "id" and k ~= "created_at" then
            group[k] = v
        end
    end

    group.updated_at = os.time()
    return true
end

--- 删除分组
-- @function delete_group
-- @tparam string id 分组 ID
-- @tparam[opt] boolean move_members 移动成员到默认分组
-- @treturn boolean 是否成功
--- 删除分组 @en Delete group
--- 删除分组 @en Delete group
-- @tparam string id 分组 ID @en Group ID
-- @tparam[opt] boolean move_members 移动成员 @en Move members
-- @treturn boolean 是否成功 @en Success
function XiYuanContact:delete_group(id, move_members)
    local group = self._groups[id]
    if not group then
        return false
    end

    -- 移动成员
    if move_members then
        local members = self._group_members[id]
        for _, contact_id in ipairs(members or {}) do
            local contact = self._contacts[contact_id]
            if contact then
                -- 从分组移除
                for i, gid in ipairs(contact.groups) do
                    if gid == id then
                        table.remove(contact.groups, i)
                        break
                    end
                end
                -- 添加到默认分组
                table.insert(contact.groups, "default")
                self:_add_to_group("default", contact_id)
            end
        end
    end

    -- 移除成员
    for _, contact in pairs(self._contacts) do
        for i, gid in ipairs(contact.groups) do
            if gid == id then
                table.remove(contact.groups, i)
            end
        end
    end

    self._group_members[id] = nil
    self._groups[id] = nil
    self._stats.total_groups = self._stats.total_groups - 1

    return true
end

--- 列出分组
-- @function list_groups
-- @treturn table 分组列表
--- 列出分组 @en List all groups
-- @treturn table 分组列表 @en Group list
function XiYuanContact:list_groups()
    local groups = {}
    for _, group in pairs(self._groups) do
        group.member_count = #self._group_members[group.id]
        table.insert(groups, group)
    end

    table.sort(groups, function(a, b)
        return a.name < b.name
    end)

    return groups
end

--- 获取分组中的联系人
-- @function get_group_members
-- @tparam string group_id 分组 ID
-- @tparam[opt] table options 选项
-- @treturn table 联系人列表
--- 获取分组成员 @en Get group members
-- @tparam string group_id 分组 ID @en Group ID
-- @tparam[opt] table options 选项 @en Options
-- @treturn table 成员列表 @en Member list
function XiYuanContact:get_group_members(group_id, options)
    options = options or {}
    local member_ids = self._group_members[group_id] or {}
    local contacts = {}

    for _, contact_id in ipairs(member_ids) do
        local contact = self._contacts[contact_id]
        if contact then
            table.insert(contacts, contact)
        end
    end

    contacts = self:_sort_contacts(contacts, options.sort_by, options.sort_dir)

    return contacts
end

--- 添加到分组
-- @function _add_to_group
-- @local
-- @tparam string group_id 分组 ID
-- @tparam string contact_id 联系人 ID
--- 添加到分组 @en Add contact to group
-- @tparam string group_id 分组 ID @en Group ID
-- @tparam string contact_id 联系人 ID @en Contact ID
function XiYuanContact:_add_to_group(group_id, contact_id)
    if not self._group_members[group_id] then
        self._group_members[group_id] = {}
    end

    -- 检查是否已存在
    for _, id in ipairs(self._group_members[group_id]) do
        if id == contact_id then
            return
        end
    end

    table.insert(self._group_members[group_id], contact_id)
end

--- 从分组移除
-- @function _remove_from_group
-- @local
-- @tparam string group_id 分组 ID
-- @tparam string contact_id 联系人 ID
--- 从分组移除 @en Remove contact from group
-- @tparam string group_id 分组 ID @en Group ID
-- @tparam string contact_id 联系人 ID @en Contact ID
function XiYuanContact:_remove_from_group(group_id, contact_id)
    local members = self._group_members[group_id]
    if not members then
        return
    end

    for i, id in ipairs(members) do
        if id == contact_id then
            table.remove(members, i)
            return
        end
    end
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 获取统计
-- @function get_stats
-- @treturn table 统计信息
--- 获取统计信息 @en Get statistics
-- @treturn table 统计数据 @en Statistics
function XiYuanContact:get_stats()
    local emails = 0
    local with_avatar = 0
    local favorites = 0
    local by_type = {}

    for _, contact in pairs(self._contacts) do
        emails = emails + #(contact.emails or {})
        if contact.avatar then
            with_avatar = with_avatar + 1
        end
        if contact.is_favorite then
            favorites = favorites + 1
        end

        local t = contact.type or "personal"
        by_type[t] = (by_type[t] or 0) + 1
    end

    return {
        total_contacts = self._stats.total_contacts,
        total_groups = self._stats.total_groups,
        total_emails = emails,
        with_avatar = with_avatar,
        favorites = favorites,
        by_type = by_type,
    }
end

------------------------------------------------------------------------------
-- 索引和搜索
------------------------------------------------------------------------------

--- 索引联系人
--- 索引联系人 @en Index contact for search
-- @tparam table contact 联系人 @en Contact
function XiYuanContact:_index_contact(contact)
    -- 邮箱索引
    for _, email in ipairs(contact.emails or {}) do
        local normalized = self:_normalize_email(email.value)
        self._by_email[normalized] = contact.id
    end

    -- 名称索引
    local name = contact.name:lower()
    if not self._by_name[name] then
        self._by_name[name] = {}
    end
    table.insert(self._by_name[name], contact.id)

    -- 搜索索引
    local index_text = self:_build_index_text(contact)
    self._index[contact.id] = index_text
end

--- 重新索引
--- 重新索引联系人 @en Reindex contact
-- @tparam table contact 联系人 @en Contact
function XiYuanContact:_reindex_contact(contact)
    self:_unindex_contact(contact)
    self:_index_contact(contact)
end

--- 取消索引
--- 移除索引 @en Remove contact from index
-- @tparam table contact 联系人 @en Contact
function XiYuanContact:_unindex_contact(contact)
    -- 邮箱
    for _, email in ipairs(contact.emails or {}) do
        local normalized = self:_normalize_email(email.value)
        self._by_email[normalized] = nil
    end

    -- 名称
    local name = contact.name:lower()
    if self._by_name[name] then
        for i, id in ipairs(self._by_name[name]) do
            if id == contact.id then
                table.remove(self._by_name[name], i)
                break
            end
        end
    end

    -- 搜索索引
    self._index[contact.id] = nil
end

--- 构建索引文本
--- 构建索引文本 @en Build index text
-- @tparam table contact 联系人 @en Contact
-- @treturn string 索引文本 @en Index text
function XiYuanContact:_build_index_text(contact)
    local parts = {
        contact.name,
        contact.first_name,
        contact.last_name,
        contact.organization,
        contact.title,
        contact.notes,
    }

    for _, email in ipairs(contact.emails or {}) do
        table.insert(parts, email.value)
    end

    for _, tag in ipairs(contact.tags or {}) do
        table.insert(parts, tag)
    end

    return table.concat(parts, " "):lower()
end

--- 计算匹配分数
--- 计算匹配分数 @en Calculate match score
-- @tparam table contact 联系人 @en Contact
-- @tparam string query 查询 @en Query
-- @treturn number 匹配分数 @en Match score
function XiYuanContact:_calculate_match_score(contact, query)
    local score = 0
    local query_lower = query:lower()

    -- 名称匹配
    if contact.name:lower():find(query_lower, 1, true) then
        score = score + 10
    end

    -- 邮箱匹配
    for _, email in ipairs(contact.emails or {}) do
        if email.value:lower():find(query_lower, 1, true) then
            score = score + 8
            break
        end
    end

    -- 组织匹配
    if contact.organization and contact.organization:lower():find(query_lower, 1, true) then
        score = score + 5
    end

    -- 标签匹配
    for _, tag in ipairs(contact.tags or {}) do
        if tag:lower():find(query_lower, 1, true) then
            score = score + 3
            break
        end
    end

    return score
end

--- 规范化邮箱
--- 规范化邮箱 @en Normalize email address
-- @tparam string email 邮箱 @en Email
-- @treturn string 规范化后的邮箱 @en Normalized email
function XiYuanContact:_normalize_email(email)
    return email:lower():gsub("%s+", ""):gsub("[^%w@.]", "")
end

------------------------------------------------------------------------------
-- 筛选和排序
------------------------------------------------------------------------------

--- 检查过滤器匹配 @en Check if contact matches filter
-- @tparam table contact 联系人 @en Contact
-- @tparam table options 过滤器选项 @en Filter options
-- @treturn boolean 是否匹配 @en Matches
function XiYuanContact:_contact_matches_filter(contact, options)
    if options.type and contact.type ~= options.type then
        return false
    end

    if options.group_id then
        local in_group = false
        for _, gid in ipairs(contact.groups) do
            if gid == options.group_id then
                in_group = true
                break
            end
        end
        if not in_group then
            return false
        end
    end

    if options.is_favorite and not contact.is_favorite then
        return false
    end

    if options.has_email then
        if not contact.emails or #contact.emails == 0 then
            return false
        end
    end

    if options.has_avatar and not contact.avatar then
        return false
    end

    return true
end

--- 排序联系人 @en Sort contacts
-- @tparam table contacts 联系人列表 @en Contact list
-- @tparam string sort_by 排序字段 @en Sort field
-- @tparam string sort_dir 排序方向 @en Sort direction
-- @treturn table 排序后的列表 @en Sorted list
function XiYuanContact:_sort_contacts(contacts, sort_by, sort_dir)
    sort_by = sort_by or SORT_BY.NAME
    sort_dir = sort_dir or "asc"

    local compare

    if sort_by == SORT_BY.NAME then
        compare = function(a, b)
            return (a.name or "") < (b.name or "")
        end
    elseif sort_by == SORT_BY.EMAIL then
        compare = function(a, b)
            local email_a = a.emails and a.emails[1] and a.emails[1].value or ""
            local email_b = b.emails and b.emails[1] and b.emails[1].value or ""
            return email_a < email_b
        end
    elseif sort_by == SORT_BY.CREATED then
        compare = function(a, b)
            return (a.created_at or 0) < (b.created_at or 0)
        end
    elseif sort_by == SORT_BY.LAST_CONTACT then
        compare = function(a, b)
            return (a.last_contact or 0) < (b.last_contact or 0)
        end
    elseif sort_by == SORT_BY.FREQUENCY then
        compare = function(a, b)
            return (a.contact_count or 0) < (b.contact_count or 0)
        end
    end

    if compare then
        table.sort(contacts, compare)
        if sort_dir == "desc" then
            local reversed = {}
            for i = #contacts, 1, -1 do
                table.insert(reversed, contacts[i])
            end
            contacts = reversed
        end
    end

    return contacts
end

------------------------------------------------------------------------------
-- 导入导出
------------------------------------------------------------------------------

--- 从 vCard 导入
-- @function import_vcard
-- @tparam string vcard vCard 数据
-- @treturn string 导入的联系人 ID
--- 导入 vCard @en Import vCard
-- @tparam string vcard vCard 内容 @en vCard content
-- @treturn table 导入结果 @en Import results
function XiYuanContact:import_vcard(vcard)
    -- 简化 vCard 解析
    local contact = {
        name = "",
        emails = {},
        phones = {},
    }

    -- FN
    local fn = vcard:match("FN:(.-)\r?\n")
    if fn then
        contact.name = fn
    end

    -- N
    local n = vcard:match("N:(.-)\r?\n")
    if n then
        local parts = {}
        for part in n:gmatch("[^;]+") do
            table.insert(parts, part)
        end
        contact.last_name = parts[1] or ""
        contact.first_name = parts[2] or ""
        if contact.name == "" then
            contact.name = contact.first_name .. " " .. contact.last_name
        end
    end

    -- EMAIL
    for email in vcard:gmatch("EMAIL[^:]*:(.-)\r?\n") do
        table.insert(contact.emails, {
            value = email,
            type = "other",
        })
    end

    -- TEL
    for phone in vcard:gmatch("TEL[^:]*:(.-)\r?\n") do
        table.insert(contact.phones, {
            value = phone,
            type = "other",
        })
    end

    -- ORG
    local org = vcard:match("ORG:(.-)\r?\n")
    if org then
        contact.organization = org:gsub(";", ", ")
    end

    return self:create(contact)
end

--- 导出为 vCard
-- @function export_vcard
-- @tparam string id 联系人 ID
-- @tparam[opt] string version 版本 ("3.0" 或 "4.0")
-- @treturn string vCard 数据
--- 导出 vCard @en Export vCard
-- @tparam string id 联系人 ID @en Contact ID
-- @tparam[opt] string version 版本 @en vCard version
-- @treturn string vCard 内容 @en vCard content
function XiYuanContact:export_vcard(id, version)
    version = version or "3.0"
    local contact = self._contacts[id]
    if not contact then
        return nil
    end

    local lines = {"BEGIN:VCARD", "VERSION:" .. version}

    -- FN
    table.insert(lines, "FN:" .. (contact.name or ""))

    -- N
    table.insert(lines, "N:" .. (contact.last_name or "") .. ";" .. (contact.first_name or "") .. ";;;;")

    -- ORG
    if contact.organization and contact.organization ~= "" then
        table.insert(lines, "ORG:" .. contact.organization)
    end

    -- EMAIL
    for _, email in ipairs(contact.emails or {}) do
        local type_str = email.type and email.type ~= "other" and "TYPE=" .. email.type:upper() or ""
        table.insert(lines, "EMAIL" .. (type_str ~= "" and ":" .. type_str .. ":" or ":") .. email.value)
    end

    -- TEL
    for _, phone in ipairs(contact.phones or {}) do
        local type_str = phone.type and phone.type ~= "other" and "TYPE=" .. phone.type:upper() or ""
        table.insert(lines, "TEL" .. (type_str ~= "" and ":" .. type_str .. ":" or ":") .. phone.value)
    end

    -- NOTE
    if contact.notes and contact.notes ~= "" then
        table.insert(lines, "NOTE:" .. contact.notes)
    end

    table.insert(lines, "END:VCARD")

    return table.concat(lines, "\r\n")
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

XiYuanContact.TYPE = CONTACT_TYPE
XiYuanContact.FIELD_TYPE = FIELD_TYPE
XiYuanContact.SORT_BY = SORT_BY

-- ═══════════════════════════════════════════════════════════
-- 持久化（序列化 / 反序列化）
-- ═══════════════════════════════════════════════════════════

--- 序列化所有联系人到 JSON 字符串 @en Serialize all contacts to JSON
--- @treturn string JSON
function XiYuanContact:serialize()
    local json = require("ext.bindings.json")
    local data = {
        version = 1,
        contacts = {},
        groups = self._groups or {},
    }
    for _, c in ipairs(self._contacts or {}) do
        data.contacts[#data.contacts + 1] = {
            id = c.id,
            name = c.name,
            first_name = c.first_name,
            last_name = c.last_name,
            emails = c.emails,
            phones = c.phones,
            addresses = c.addresses,
            urls = c.urls,
            ims = c.ims,
            socials = c.socials,
            organization = c.organization,
            title = c.title,
            department = c.department,
            birthday = c.birthday,
            notes = c.notes,
            avatar = c.avatar,
            type = c.type,
            groups = c.groups,
            tags = c.tags,
            is_favorite = c.is_favorite,
            created_at = c.created_at,
            updated_at = c.updated_at,
            last_contact = c.last_contact,
            contact_count = c.contact_count,
            metadata = c.metadata,
        }
    end
    return json.encode(data)
end

--- 从 JSON 字符串反序列化并加载联系人 @en Deserialize contacts from JSON
--- @tparam string json_str JSON 字符串
--- @treturn boolean
function XiYuanContact:deserialize(json_str)
    local json = require("ext.bindings.json")
    local ok, data = pcall(json.decode, json_str)
    if not ok or type(data) ~= "table" then
        return false
    end
    self._contacts = {}
    for _, c in ipairs(data.contacts or {}) do
        local contact = {
            id = c.id or self:_generate_id(),
            name = c.name or c.display_name or "",
            first_name = c.first_name or "",
            last_name = c.last_name or "",
            emails = c.emails or self:_fields_to_emails(c.fields),
            phones = c.phones or {},
            addresses = c.addresses or {},
            urls = c.urls or {},
            ims = c.ims or {},
            socials = c.socials or {},
            organization = c.organization or "",
            title = c.title or "",
            department = c.department or "",
            birthday = c.birthday or "",
            notes = c.notes or "",
            avatar = c.avatar,
            type = c.type or CONTACT_TYPE.PERSONAL,
            groups = c.groups or {},
            tags = c.tags or {},
            is_favorite = c.is_favorite or false,
            created_at = c.created_at or c.created or os.time(),
            updated_at = c.updated_at or c.updated or os.time(),
            last_contact = c.last_contact or 0,
            contact_count = c.contact_count or 0,
            metadata = c.metadata or {},
        }
        self._contacts[#self._contacts + 1] = contact
    end
    self._groups = data.groups or {}
    self:_rebuild_index()
    return true
end

--- 从旧版 fields 格式提取邮箱列表（向后兼容 deserialize V0）
function XiYuanContact:_fields_to_emails(fields)
    if not fields then return {} end
    local emails = {}
    for _, f in ipairs(fields) do
        if f.type == "email" and f.value then
            emails[#emails + 1] = { value = f.value, type = f.label or "other" }
        end
    end
    return emails
end

--- 重建搜索索引 @en Rebuild search index
function XiYuanContact:_rebuild_index()
    self._index = {}
    self._by_email = {}
    self._by_name = {}
    for _, c in ipairs(self._contacts or {}) do
        self:_index_contact(c)
    end
end

--- 获取联系人总数 @en Get total contact count
--- @treturn number
function XiYuanContact:count()
    return #(self._contacts or {})
end

--- 生成唯一 ID
function XiYuanContact:_generate_id()
    return generate_id("contact_")
end

return XiYuanContact
