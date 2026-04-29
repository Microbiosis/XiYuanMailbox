---
--- 汐源邮箱联系人服务 - 联系人管理
---

local xiyuan_contact_service = {}
local _M = xiyuan_contact_service

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Contact Service"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_db = require("storage.xiyuan_db")
local xiyuan_net = require("xiyuan.xiyuan_net")
local xiyuan_event = require("xiyuan.xiyuan_event")
local xiyuan_log = require("xiyuan.xiyuan_log")

-- ============================================
-- 联系人服务
-- ============================================

local ContactService = {}
ContactService.__index = ContactService

function _M.create_service()
    local self = setmetatable({}, ContactService)

    self._dao = nil
    self._log = xiyuan_log.get_logger("contact")

    return self
end

function ContactService:_get_dao()
    if not self._dao then
        self._dao = xiyuan_db.get_contact_dao()
    end
    return self._dao
end

-- ============================================
-- CRUD
-- ============================================

--- 创建联系人
function ContactService:create(contact)
    contact = contact or {}

    -- 验证邮箱
    if contact.email then
        if not self:validate_email(contact.email) then
            return nil, "Invalid email format"
        end
        contact.email = contact.email:lower()
    end

    -- 格式化名称
    if not contact.display_name and contact.first_name then
        contact.display_name = contact.first_name
        if contact.last_name then
            contact.display_name = contact.first_name .. " " .. contact.last_name
        end
    end

    local dao = self:_get_dao()
    local created, err = dao:create(contact)

    if created then
        self._log:info("Contact created: " .. created.email)
        xiyuan_event.emit("contact:created", {contact_id = created.id})
    end

    return created, err
end

--- 批量创建
function ContactService:create_many(contacts)
    local created = {}
    local errors = {}

    for i, contact in ipairs(contacts) do
        local c, err = self:create(contact)
        if c then
            table.insert(created, c)
        else
            table.insert(errors, {index = i, error = err})
        end
    end

    return {
        created = created,
        errors = errors,
    }
end

--- 更新联系人
function ContactService:update(id, updates)
    if updates.email then
        if not self:validate_email(updates.email) then
            return nil, "Invalid email format"
        end
        updates.email = updates.email:lower()
    end

    local dao = self:_get_dao()
    local updated, err = dao:update(id, updates)

    if updated then
        self._log:info("Contact updated: " .. updated.email)
        xiyuan_event.emit("contact:updated", {contact_id = id})
    end

    return updated, err
end

--- 删除联系人
function ContactService:delete(id)
    local dao = self:_get_dao()
    local ok, err = dao:delete(id)

    if ok then
        self._log:info("Contact deleted: " .. id)
        xiyuan_event.emit("contact:deleted", {contact_id = id})
    end

    return ok, err
end

--- 获取联系人
function ContactService:get(id)
    return self:_get_dao():get_by_id(id)
end

--- 按邮箱获取
function ContactService:get_by_email(email)
    return self:_get_dao():get_by_email(email:lower())
end

--- 获取所有
function ContactService:get_all(account_id)
    return self:_get_dao():get_all(account_id)
end

--- 分页获取
function ContactService:get_page(account_id, page, per_page)
    return self:_get_dao():get_page(account_id, page, per_page)
end

-- ============================================
-- 搜索
-- ============================================

--- 搜索
function ContactService:search(query, account_id)
    if not query or query == "" then
        return {}
    end

    return self:_get_dao():search(query, account_id)
end

--- 自动补全
function ContactService:autocomplete(query, account_id, limit)
    if not query or query == "" then
        return {}
    end

    return self:_get_dao():autocomplete(query, account_id, limit)
end

-- ============================================
-- 分组
-- ============================================

--- 获取分组
function ContactService:get_groups(account_id)
    return self:_get_dao():get_groups(account_id)
end

--- 按分组获取
function ContactService:get_by_group(group, account_id)
    return self:_get_dao():get_by_group(group, account_id)
end

--- 添加到分组
function ContactService:add_to_group(contact_id, group_name)
    local contact = self:get(contact_id)
    if not contact then
        return false, "Contact not found"
    end

    local groups = contact.groups or ""
    local group_list = self:_split_groups(groups)

    -- 检查是否已存在
    for _, g in ipairs(group_list) do
        if g == group_name then
            return true  -- 已存在
        end
    end

    table.insert(group_list, group_name)
    contact.groups = table.concat(group_list, ",")

    return self:update(contact_id, {groups = contact.groups})
end

--- 从分组移除
function ContactService:remove_from_group(contact_id, group_name)
    local contact = self:get(contact_id)
    if not contact then
        return false, "Contact not found"
    end

    local groups = contact.groups or ""
    local group_list = self:_split_groups(groups)

    local new_list = {}
    for _, g in ipairs(group_list) do
        if g ~= group_name then
            table.insert(new_list, g)
        end
    end

    return self:update(contact_id, {groups = table.concat(new_list, ",")})
end

function ContactService:_split_groups(groups_str)
    if not groups_str or groups_str == "" then
        return {}
    end

    local groups = {}
    for g in groups_str:gmatch("[^,]+") do
        g = g:gsub("^%s+", ""):gsub("%s+$", "")
        if g ~= "" then
            table.insert(groups, g)
        end
    end
    return groups
end

-- ============================================
-- 收藏和频率
-- ============================================

--- 切换收藏
function ContactService:toggle_favorite(id)
    local contact = self:get(id)
    if not contact then
        return false, "Contact not found"
    end

    return self:update(id, {is_favorite = not contact.is_favorite})
end

--- 增加联系频率
function ContactService:increment_frequency(id_or_emails)
    local dao = self:_get_dao()

    if type(id_or_emails) == "number" then
        return dao:increment_frequency(id_or_emails)
    else
        return dao:increment_frequency_by_emails(id_or_emails)
    end
end

--- 获取收藏
function ContactService:get_favorites(account_id)
    return self:_get_dao():get_favorites(account_id)
end

--- 获取常用
function ContactService:get_frequent(account_id, limit)
    return self:_get_dao():get_frequent(account_id, limit)
end

--- 获取最近
function ContactService:get_recent(account_id, limit)
    return self:_get_dao():get_recent(account_id, limit)
end

-- ============================================
-- 验证
-- ============================================

function ContactService:validate_email(email)
    return xiyuan_net.parse_email(email).address ~= nil
end

function ContactService:validate_contact(contact)
    local errors = {}

    if not contact.email then
        table.insert(errors, "Email is required")
    elseif not self:validate_email(contact.email) then
        table.insert(errors, "Invalid email format")
    end

    return #errors == 0 and true or errors
end

-- ============================================
-- 导入导出
-- ============================================

--- 导入 vCard
function ContactService:import_vcard(vcard_str)
    local contacts = self:_parse_vcard(vcard_str)
    return self:create_many(contacts)
end

--- 导出 vCard
function ContactService:export_vcard(contact)
    local parts = {"BEGIN:VCARD", "VERSION:3.0"}

    if contact.display_name then
        table.insert(parts, "FN:" .. contact.display_name)
    end

    table.insert(parts, "EMAIL:" .. contact.email)

    if contact.first_name then
        table.insert(parts, "N:" .. (contact.last_name or "") .. ";" .. contact.first_name .. ";;;")
    end

    if contact.organization then
        table.insert(parts, "ORG:" .. contact.organization)
    end

    if contact.phone then
        table.insert(parts, "TEL:" .. contact.phone)
    end

    if contact.address then
        table.insert(parts, "ADR:;;" .. contact.address .. ";;;" .. (contact.country or "") .. ";")
    end

    if contact.notes then
        table.insert(parts, "NOTE:" .. contact.notes:gsub("\n", "\\n"))
    end

    table.insert(parts, "END:VCARD")

    return table.concat(parts, "\r\n")
end

function ContactService:_parse_vcard(vcard_str)
    local contacts = {}

    for vcard in vcard_str:gmatch("BEGIN:VCARD.-END:VCARD") do
        local contact = {}

        -- FN
        local fn = vcard:match("FN:%s*(.+)")
        if fn then contact.display_name = fn end

        -- Email
        local email = vcard:match("EMAIL:%s*(.+)")
        if email then contact.email = email end

        -- N
        local n = vcard:match("N:%s*(.+)")
        if n then
            local parts = {}
            for p in n:gmatch("[^;]+") do
                table.insert(parts, p)
            end
            if parts[2] then contact.first_name = parts[2] end
            if parts[1] then contact.last_name = parts[1] end
        end

        -- TEL
        local tel = vcard:match("TEL:%s*(.+)")
        if tel then contact.phone = tel end

        -- ORG
        local org = vcard:match("ORG:%s*(.+)")
        if org then contact.organization = org end

        if contact.email then
            table.insert(contacts, contact)
        end
    end

    return contacts
end

-- ============================================
-- 统计
-- ============================================

function ContactService:count(account_id)
    return self:_get_dao():count(account_id)
end

function ContactService:get_stats(account_id)
    local dao = self:_get_dao()

    return {
        total = self:count(account_id),
        favorites = #self:get_favorites(account_id),
        groups = #self:get_groups(account_id),
    }
end

return _M
