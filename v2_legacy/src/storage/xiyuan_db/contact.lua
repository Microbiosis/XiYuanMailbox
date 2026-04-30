---
--- 汐源邮箱数据库 - 联系人管理
---

local xiyuan_db_contact = {}
local _M = xiyuan_db_contact

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Contact DAO"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_time = require("xiyuan.xiyuan_utils").time
local xiyuan_string = require("xiyuan.xiyuan_utils").string
local xiyuan_table = require("xiyuan.xiyuan_utils").table

-- ============================================
-- Contact DAO
-- ============================================

local ContactDAO = {}
ContactDAO.__index = ContactDAO

--- 创建 ContactDAO
function _M.create_dao(db)
    local self = setmetatable({}, ContactDAO)
    self.db = db
    return self
end

--- 创建联系人
function ContactDAO:create(contact)
    local now = xiyuan_time.time()

    local sql = [[
        INSERT INTO contacts (
            account_id, email, display_name, first_name, last_name, nickname,
            organization, title, phone, phone_home, phone_work, phone_mobile,
            address, city, state, country, postal_code, website, birthday, notes,
            groups, avatar_path, is_favorite, frequency, last_contacted,
            created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]]

    local params = {
        contact.account_id,
        contact.email,
        contact.display_name,
        contact.first_name,
        contact.last_name,
        contact.nickname,
        contact.organization,
        contact.title,
        contact.phone,
        contact.phone_home,
        contact.phone_work,
        contact.phone_mobile,
        contact.address,
        contact.city,
        contact.state,
        contact.country,
        contact.postal_code,
        contact.website,
        contact.birthday,
        contact.notes,
        contact.groups,
        contact.avatar_path,
        contact.is_favorite and 1 or 0,
        contact.frequency or 0,
        contact.last_contacted,
        now,
        now,
    }

    local id, err = self.db:insert(sql, params)
    if not id then
        return nil, err
    end

    return self:get_by_id(id)
end

--- 批量创建联系人
function ContactDAO:create_many(contacts)
    local created = {}

    local ok, err = self.db:transaction(function(db)
        for _, contact in ipairs(contacts) do
            local c = self:create(contact)
            if c then
                table.insert(created, c)
            end
        end
    end)

    if not ok then
        return created, err
    end

    return created
end

--- 更新联系人
function ContactDAO:update(id, contact)
    local now = xiyuan_time.time()

    local fields = {}
    local params = {}

    local update_fields = {
        "account_id", "email", "display_name", "first_name", "last_name", "nickname",
        "organization", "title", "phone", "phone_home", "phone_work", "phone_mobile",
        "address", "city", "state", "country", "postal_code", "website", "birthday",
        "notes", "groups", "avatar_path", "is_favorite", "frequency", "last_contacted",
    }

    for _, field in ipairs(update_fields) do
        if contact[field] ~= nil then
            table.insert(fields, field .. " = ?")
            local value = contact[field]
            if type(value) == "boolean" then
                value = value and 1 or 0
            end
            table.insert(params, value)
        end
    end

    if #fields == 0 then
        return self:get_by_id(id)
    end

    table.insert(fields, "updated_at = ?")
    table.insert(params, now)
    table.insert(params, id)

    local sql = "UPDATE contacts SET " .. table.concat(fields, ", ") .. " WHERE id = ?"
    local ok, err = self.db:execute(sql, params)
    if not ok then
        return false, err
    end

    return self:get_by_id(id)
end

--- 删除联系人
function ContactDAO:delete(id)
    local sql = "DELETE FROM contacts WHERE id = ?"
    return self.db:execute(sql, {id})
end

--- 批量删除
function ContactDAO:delete_many(ids)
    if not ids or #ids == 0 then
        return true
    end

    local placeholders = table.concat(
        xiyuan_table.map(ids, function() return "?" end),
        ","
    )
    local sql = "DELETE FROM contacts WHERE id IN (" .. placeholders .. ")"
    return self.db:execute(sql, ids)
end

--- 按 ID 获取
function ContactDAO:get_by_id(id)
    local sql = "SELECT * FROM contacts WHERE id = ?"
    return self.db:get(sql, {id})
end

--- 按邮箱获取
function ContactDAO:get_by_email(email)
    local sql = "SELECT * FROM contacts WHERE email = ? COLLATE NOCASE"
    return self.db:get(sql, {email})
end

--- 按邮箱获取（可能多个）
function ContactDAO:get_all_by_email(email)
    local sql = "SELECT * FROM contacts WHERE email = ? COLLATE NOCASE"
    local ok, rows = self.db:query(sql, {email})
    if not ok then return {} end
    return rows
end

--- 获取所有联系人
function ContactDAO:get_all(account_id)
    local sql
    local params = {}

    if account_id then
        sql = "SELECT * FROM contacts WHERE account_id = ? ORDER BY display_name ASC"
        params = {account_id}
    else
        sql = "SELECT * FROM contacts ORDER BY display_name ASC"
    end

    local ok, rows = self.db:query(sql, params)
    if not ok then return {} end
    return rows
end

--- 分页获取
function ContactDAO:get_page(account_id, page, per_page)
    page = page or 1
    per_page = per_page or 50
    local offset = (page - 1) * per_page

    local where_clause = account_id and "WHERE account_id = ?" or ""
    local params = account_id and {account_id} or {}

    local count_sql = "SELECT COUNT(*) FROM contacts " .. where_clause
    local total = self.db:fetch(count_sql, params) or 0

    local sql = "SELECT * FROM contacts " .. where_clause ..
        " ORDER BY display_name ASC LIMIT ? OFFSET ?"
    table.insert(params, per_page)
    table.insert(params, offset)

    local ok, rows = self.db:query(sql, params)
    if not ok then return {}, 0 end

    return rows, total
end

--- 搜索联系人
function ContactDAO:search(query, account_id)
    local where = {
        "(email LIKE ? OR display_name LIKE ? OR first_name LIKE ? OR last_name LIKE ? OR organization LIKE ?)"
    }
    local params = {
        "%" .. query .. "%",
        "%" .. query .. "%",
        "%" .. query .. "%",
        "%" .. query .. "%",
        "%" .. query .. "%",
    }

    if account_id then
        table.insert(where, "account_id = ?")
        table.insert(params, account_id)
    end

    local sql = "SELECT * FROM contacts WHERE " ..
        table.concat(where, " AND ") ..
        " ORDER BY frequency DESC, display_name ASC LIMIT 100"

    local ok, rows = self.db:query(sql, params)
    if not ok then return {} end
    return rows
end

--- 获取收藏联系人
function ContactDAO:get_favorites(account_id)
    local where_clause = account_id and "WHERE account_id = ? AND is_favorite = 1" or "WHERE is_favorite = 1"
    local params = account_id and {account_id} or {}

    local sql = "SELECT * FROM contacts " .. where_clause .. " ORDER BY display_name ASC"
    local ok, rows = self.db:query(sql, params)
    if not ok then return {} end
    return rows
end

--- 获取最近联系人
function ContactDAO:get_recent(account_id, limit)
    limit = limit or 20

    local where_clause = account_id and "WHERE account_id = ?" or ""
    local params = account_id and {account_id} or {}

    local sql = "SELECT * FROM contacts " .. where_clause ..
        " ORDER BY last_contacted DESC, frequency DESC LIMIT ?"
    table.insert(params, limit)

    local ok, rows = self.db:query(sql, params)
    if not ok then return {} end
    return rows
end

--- 获取常用联系人
function ContactDAO:get_frequent(account_id, limit)
    limit = limit or 20

    local where_clause = account_id and "WHERE account_id = ?" or ""
    local params = account_id and {account_id} or {}

    local sql = "SELECT * FROM contacts " .. where_clause ..
        " ORDER BY frequency DESC LIMIT ?"
    table.insert(params, limit)

    local ok, rows = self.db:query(sql, params)
    if not ok then return {} end
    return rows
end

--- 增加联系频率
function ContactDAO:increment_frequency(id)
    local sql = "UPDATE contacts SET frequency = frequency + 1, last_contacted = ? WHERE id = ?"
    return self.db:execute(sql, {xiyuan_time.time(), id})
end

--- 批量增加联系频率
function ContactDAO:increment_frequency_by_emails(emails)
    if not emails or #emails == 0 then
        return true
    end

    local placeholders = table.concat(
        xiyuan_table.map(emails, function() return "?" end),
        ","
    )
    local sql = "UPDATE contacts SET frequency = frequency + 1, last_contacted = ? WHERE email IN (" .. placeholders .. ")"
    local params = {xiyuan_time.time()}
    xiyuan_table.extend(params, emails)
    return self.db:execute(sql, params)
end

--- 统计
function ContactDAO:count(account_id)
    local sql
    local params = {}

    if account_id then
        sql = "SELECT COUNT(*) FROM contacts WHERE account_id = ?"
        params = {account_id}
    else
        sql = "SELECT COUNT(*) FROM contacts"
    end

    return self.db:fetch(sql, params) or 0
end

-- ============================================
-- 分组管理
-- ============================================

--- 获取联系人分组
function ContactDAO:get_groups(account_id)
    local sql
    local params = {}

    if account_id then
        sql = "SELECT DISTINCT groups FROM contacts WHERE account_id = ? AND groups IS NOT NULL"
        params = {account_id}
    else
        sql = "SELECT DISTINCT groups FROM contacts WHERE groups IS NOT NULL"
    end

    local ok, rows = self.db:query(sql, params)
    if not ok then return {} end

    local groups = {}
    for _, row in ipairs(rows) do
        if row.groups and row.groups ~= "" then
            -- groups 可能是逗号分隔的字符串
            for _, group in ipairs(xiyuan_string.split(row.groups, ",")) do
                group = xiyuan_string.trim(group)
                if group ~= "" and not groups[group] then
                    groups[group] = true
                end
            end
        end
    end

    -- 转换为数组
    local result = {}
    for group, _ in pairs(groups) do
        table.insert(result, group)
    end
    table.sort(result)

    return result
end

--- 按分组获取联系人
function ContactDAO:get_by_group(group, account_id)
    local sql
    local params = {}

    if account_id then
        sql = "SELECT * FROM contacts WHERE account_id = ? AND groups LIKE ? ORDER BY display_name ASC"
        params = {account_id, "%" .. group .. "%"}
    else
        sql = "SELECT * FROM contacts WHERE groups LIKE ? ORDER BY display_name ASC"
        params = {"%" .. group .. "%"}
    end

    local ok, rows = self.db:query(sql, params)
    if not ok then return {} end

    -- 过滤精确匹配
    local result = {}
    for _, contact in ipairs(rows) do
        local contact_groups = xiyuan_string.split(contact.groups or "", ",")
        for _, g in ipairs(contact_groups) do
            if xiyuan_string.trim(g) == group then
                table.insert(result, contact)
                break
            end
        end
    end

    return result
end

-- ============================================
-- 自动补全
-- ============================================

--- 自动补全邮箱地址
function ContactDAO:autocomplete(query, account_id, limit)
    limit = limit or 10

    local sql
    local params = {}

    if account_id then
        sql = [[
            SELECT * FROM contacts
            WHERE account_id = ? AND (
                email LIKE ? OR display_name LIKE ?
            )
            ORDER BY frequency DESC
            LIMIT ?
        ]]
        params = {account_id, query .. "%", query .. "%", limit}
    else
        sql = [[
            SELECT * FROM contacts
            WHERE email LIKE ? OR display_name LIKE ?
            ORDER BY frequency DESC
            LIMIT ?
        ]]
        params = {query .. "%", query .. "%", limit}
    end

    local ok, rows = self.db:query(sql, params)
    if not ok then return {} end
    return rows
end

-- ============================================
-- 工厂函数
-- ============================================

function _M.create(db)
    return _M.create_dao(db)
end

return _M
