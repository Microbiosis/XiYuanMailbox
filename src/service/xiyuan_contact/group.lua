---
--- 汐源邮箱联系人服务 - 分组管理
---

local xiyuan_contact_group = {}
local _M = xiyuan_contact_group

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Contact Group"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_contact = require("service.xiyuan_contact.contact")

-- ============================================
-- 分组类
-- ============================================

local Group = {}
Group.__index = Group

function Group.create(data)
    return setmetatable(data or {}, Group)
end

function Group:get_name()
    return self.name
end

function Group:get_count()
    return self.count or 0
end

-- ============================================
-- 分组管理器
-- ============================================

local GroupManager = {}
GroupManager.__index = GroupManager

function _M.create_manager(account_id)
    local self = setmetatable({}, GroupManager)

    self.account_id = account_id
    self._groups = nil

    return self
end

--- 加载所有分组
function GroupManager:load()
    local contact_service = xiyuan_contact.create_service()
    local group_names = contact_service:get_groups(self.account_id)

    self._groups = {}
    for _, name in ipairs(group_names) do
        local contacts = contact_service:get_by_group(name, self.account_id)
        local group = Group.create({
            name = name,
            count = #contacts,
            contacts = contacts,
        })
        table.insert(self._groups, group)
    end

    return self._groups
end

--- 获取所有分组
function GroupManager:get_all()
    if not self._groups then
        self:load()
    end
    return self._groups
end

--- 获取分组
function GroupManager:get(name)
    for _, group in ipairs(self:get_all()) do
        if group.name == name then
            return group
        end
    end
    return nil
end

--- 创建分组（只是标记，不实际创建）
function GroupManager:create(name)
    -- 检查是否已存在
    if self:get(name) then
        return nil, "Group already exists"
    end

    local group = Group.create({
        name = name,
        count = 0,
        contacts = {},
    })

    if not self._groups then
        self._groups = {}
    end

    table.insert(self._groups, group)
    return group
end

--- 删除分组
function GroupManager:delete(name)
    local contact_service = xiyuan_contact.create_service()
    local contacts = contact_service:get_by_group(name, self.account_id)

    -- 从所有联系人中移除该分组
    for _, contact in ipairs(contacts) do
        contact_service:remove_from_group(contact.id, name)
    end

    -- 从列表移除
    if self._groups then
        for i, group in ipairs(self._groups) do
            if group.name == name then
                table.remove(self._groups, i)
                break
            end
        end
    end

    return true
end

--- 重命名分组
function GroupManager:rename(old_name, new_name)
    local contact_service = xiyuan_contact.create_service()
    local contacts = contact_service:get_by_group(old_name, self.account_id)

    -- 更新所有联系人
    for _, contact in ipairs(contacts) do
        contact_service:remove_from_group(contact.id, old_name)
        contact_service:add_to_group(contact.id, new_name)
    end

    -- 更新列表
    local group = self:get(old_name)
    if group then
        group.name = new_name
    end

    return true
end

--- 添加到分组
function GroupManager:add_contact(contact_id, group_name)
    local contact_service = xiyuan_contact.create_service()
    local ok, err = contact_service:add_to_group(contact_id, group_name)

    if ok then
        -- 刷新分组
        self:load()
    end

    return ok, err
end

--- 从分组移除
function GroupManager:remove_contact(contact_id, group_name)
    local contact_service = xiyuan_contact.create_service()
    local ok, err = contact_service:remove_from_group(contact_id, group_name)

    if ok then
        self:load()
    end

    return ok, err
end

--- 获取分组联系人
function GroupManager:get_contacts(group_name)
    local contact_service = xiyuan_contact.create_service()
    return contact_service:get_by_group(group_name, self.account_id)
end

--- 获取联系人所属分组
function GroupManager:get_contact_groups(contact_id)
    local contact_service = xiyuan_contact.create_service()
    local contact = contact_service:get(contact_id)

    if not contact or not contact.groups then
        return {}
    end

    local groups = {}
    for g in contact.groups:gmatch("[^,]+") do
        g = g:gsub("^%s+", ""):gsub("%s+$", "")
        if g ~= "" then
            table.insert(groups, g)
        end
    end

    return groups
end

return _M
