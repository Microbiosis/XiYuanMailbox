--[[
    Contact Groups Manager
    联系人分组管理器

    Manage contact groups and memberships
    管理联系人分组和成员关系

    Author: Microbiosis (明微)
    @version 1.0
]]
local _M = {}
-- Internal state / 内部状态
local groups = {}      -- groupId -> group
local contacts = {}    -- contactId -> contact
local initialized = false
-- Generate unique ID / 生成唯一ID
local function genId()
    return tostring(os.time()) .. "_" .. tostring(math.random(10000, 99999))
end
--[[
    Initialize module
    初始化模块
    @param opts table|nil
]]
function _M.init(_opts)
    initialized = true
end
--[[
    Configure module
    配置模块
    @param opts table
]]
function _M.configure(_opts)
    -- opts handling placeholder / opts 处理占位符
end
--[[
    Check if initialized
    检查是否已初始化
    @return boolean
]]
function _M.isInitialized()
    return initialized
end
--[[
    Create a group
    创建分组
    @param name string Group name / 分组名称
    @param opts table|nil Options (description, parent_id)
    @return string groupId
]]
function _M.createGroup(name, opts)
    opts = opts or {}
    local id = genId()
    groups[id] = {
        id = id,
        name = name,
        description = opts.description or "",
        parent_id = opts.parent_id,
        members = {},
        created_at = os.time()
    }
    return id
end
--[[
    Update a group
    更新分组
    @param groupId string
    @param updates table
    @return boolean
]]
function _M.updateGroup(groupId, updates)
    local group = groups[groupId]
    if not group then return false, "Group not found" end

    if updates.name then group.name = updates.name end
    if updates.description then group.description = updates.description end
    group.updated_at = os.time()
    return true
end
--[[
    Delete a group
    删除分组
    @param groupId string
    @return boolean
]]
function _M.deleteGroup(groupId)
    if not groups[groupId] then return false, "Group not found" end
    groups[groupId] = nil
    return true
end
--[[
    Get a group by ID
    根据ID获取分组
    @param groupId string
    @return table|nil
]]
function _M.getGroup(groupId)
    return groups[groupId]
end
--[[
    Get all groups
    获取所有分组
    @return table
]]
function _M.getAllGroups()
    local result = {}
    for _, group in pairs(groups) do
        table.insert(result, group)
    end
    return result
end
--[[
    Get child groups
    获取子分组
    @param groupId string Parent group ID
    @return table
]]
function _M.getChildGroups(groupId)
    local result = {}
    for _, group in pairs(groups) do
        if group.parent_id == groupId then
            table.insert(result, group)
        end
    end
    return result
end
--[[
    Save data to storage
    保存数据到存储
    @return boolean
]]
function _M.save()
    -- Persistence handled by external storage module
    -- 持久化由外部存储模块处理
    return true
end
--[[
    Add member to group
    添加成员到分组
    @param groupId string
    @param contactId string
    @param opts table|nil (role)
    @return boolean
]]
function _M.addMember(groupId, contactId, opts)
    local group = groups[groupId]
    if not group then return false, "Group not found" end

    opts = opts or {}
    group.members[contactId] = {
        contact_id = contactId,
        role = opts.role or "member",
        added_at = os.time()
    }
    return true
end
--[[
    Remove member from group
    从分组移除成员
    @param groupId string
    @param contactId string
    @return boolean
]]
function _M.removeMember(groupId, contactId)
    local group = groups[groupId]
    if not group then return false, "Group not found" end

    group.members[contactId] = nil
    return true
end
--[[
    Get group members
    获取分组成员
    @param groupId string
    @param opts table|nil (include_details)
    @return table
]]
function _M.getGroupMembers(groupId, opts)
    local group = groups[groupId]
    if not group then return {} end

    local result = {}
    for contactId, membership in pairs(group.members) do
        if opts and opts.include_details and contacts[contactId] then
            table.insert(result, {
                contact = contacts[contactId],
                role = membership.role,
                added_at = membership.added_at
            })
        else
            table.insert(result, { contact_id = contactId, role = membership.role })
        end
    end
    return result
end
--[[
    Update member role
    更新成员角色
    @param groupId string
    @param contactId string
    @param role string
    @return boolean
]]
function _M.updateMemberRole(groupId, contactId, role)
    local group = groups[groupId]
    if not group or not group.members[contactId] then
        return false, "Member not found"
    end
    group.members[contactId].role = role
    return true
end
--[[
    Create a contact
    创建联系人
    @param data table Contact data
    @return string contactId
]]
function _M.createContact(data)
    if not data or not data.email then return nil, "Email required" end

    local id = genId()
    contacts[id] = {
        id = id,
        name = data.name or "",
        email = data.email,
        phone = data.phone or "",
        organization = data.organization or "",
        notes = data.notes or "",
        tags = data.tags or {},
        created_at = os.time()
    }
    return id
end
--[[
    Update a contact
    更新联系人
    @param contactId string
    @param updates table
    @return boolean
]]
function _M.updateContact(contactId, updates)
    local contact = contacts[contactId]
    if not contact then return false, "Contact not found" end

    for key, value in pairs(updates) do
        if contact[key] ~= nil then contact[key] = value end
    end
    contact.updated_at = os.time()
    return true
end
--[[
    Delete a contact
    删除联系人
    @param contactId string
    @return boolean
]]
function _M.deleteContact(contactId)
    if not contacts[contactId] then return false, "Contact not found" end
    contacts[contactId] = nil

    -- Remove from all groups / 从所有分组移除
    for _, group in pairs(groups) do
        group.members[contactId] = nil
    end
    return true
end
--[[
    Get a contact by ID
    根据ID获取联系人
    @param contactId string
    @return table|nil
]]
function _M.getContact(contactId)
    return contacts[contactId]
end
--[[
    Search contacts
    搜索联系人
    @param query string Search query
    @param opts table|nil (fields, limit)
    @return table
]]
function _M.searchContacts(query, opts)
    opts = opts or {}
    local fields = opts.fields or { "name", "email", "organization" }
    local limit = opts.limit or 100
    local results = {}

    query = query:lower()
    for _, contact in pairs(contacts) do
        local matched = false
        for _, field in ipairs(fields) do
            local value = contact[field]
            if value and type(value) == "string" and value:lower():find(query, 1, true) then
                matched = true
                break
            end
        end
        if matched then
            table.insert(results, contact)
            if #results >= limit then break end
        end
    end
    return results
end
--[[
    Export group to CSV
    导出分组为CSV
    @param groupId string
    @return string CSV content
]]
function _M.exportGroupToCSV(groupId)
    local group = groups[groupId]
    if not group then return "" end

    local lines = { "name,email,phone,organization,role" }
    for contactId, membership in pairs(group.members) do
        local contact = contacts[contactId]
        if contact then
            table.insert(lines, string.format("%s,%s,%s,%s,%s",
                contact.name or "", contact.email or "",
                contact.phone or "", contact.organization or "",
                membership.role or "member"))
        end
    end
    return table.concat(lines, "\n")
end
return _M
