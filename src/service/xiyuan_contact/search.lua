---
--- 汐源邮箱联系人服务 - 搜索
---

local xiyuan_contact_search = {}
local _M = xiyuan_contact_search

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Contact Search"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_contact = require("service.xiyuan_contact.contact")

-- ============================================
-- 搜索服务
-- ============================================

local ContactSearch = {}
ContactSearch.__index = ContactSearch

function _M.create_service()
    return setmetatable({}, ContactSearch)
end

-- ============================================
-- 搜索方法
-- ============================================

--- 搜索联系人
function ContactSearch:search(query, options)
    options = options or {}

    local contact_service = xiyuan_contact.create_service()
    local results = contact_service:search(query, options.account_id)

    -- 过滤
    if options.has_email ~= nil then
        results = self:_filter_has_email(results, options.has_email)
    end

    if options.is_favorite ~= nil then
        results = self:_filter_favorite(results, options.is_favorite)
    end

    if options.group then
        results = self:_filter_group(results, options.group)
    end

    -- 排序
    if options.sort_by then
        results = self:_sort(results, options.sort_by, options.sort_order)
    end

    -- 分页
    local total = #results
    if options.offset or options.limit then
        local offset = options.offset or 0
        local limit = options.limit or total
        results = self:_slice(results, offset, limit)
    end

    return {
        results = results,
        total = total,
        query = query,
    }
end

--- 自动补全
function ContactSearch:autocomplete(query, account_id, limit)
    limit = limit or 10

    local contact_service = xiyuan_contact.create_service()
    local results = contact_service:autocomplete(query, account_id, limit)

    -- 转换为补全格式
    local suggestions = {}
    for _, contact in ipairs(results) do
        table.insert(suggestions, {
            email = contact.email,
            display_name = contact.display_name or contact.email,
            type = "contact",
        })
    end

    return suggestions
end

-- ============================================
-- 过滤器
-- ============================================

function ContactSearch:_filter_has_email(contacts, has_email)
    local filtered = {}
    for _, c in ipairs(contacts) do
        if (c.email and c.email ~= "") == has_email then
            table.insert(filtered, c)
        end
    end
    return filtered
end

function ContactSearch:_filter_favorite(contacts, is_favorite)
    local filtered = {}
    for _, c in ipairs(contacts) do
        if (c.is_favorite == 1) == is_favorite then
            table.insert(filtered, c)
        end
    end
    return filtered
end

function ContactSearch:_filter_group(contacts, group_name)
    local filtered = {}
    for _, c in ipairs(contacts) do
        if c.groups then
            local in_group = false
            for _, g in c.groups:gmatch("[^,]+") do
                if g:gsub("^%s+", ""):gsub("%s+$", "") == group_name then
                    in_group = true
                    break
                end
            end
            if in_group then
                table.insert(filtered, c)
            end
        end
    end
    return filtered
end

-- ============================================
-- 排序
-- ============================================

function ContactSearch:_sort(contacts, sort_by, order)
    order = order or "asc"

    table.sort(contacts, function(a, b)
        local a_val = a[sort_by] or ""
        local b_val = b[sort_by] or ""

        if order == "asc" then
            return a_val < b_val
        else
            return a_val > b_val
        end
    end)

    return contacts
end

-- ============================================
-- 分页
-- ============================================

function ContactSearch:_slice(contacts, offset, limit)
    local sliced = {}
    for i = offset + 1, math.min(offset + limit, #contacts) do
        table.insert(sliced, contacts[i])
    end
    return sliced
end

-- ============================================
-- 高级搜索
-- ============================================

--- 高级搜索
function ContactSearch:advanced_search(params)
    params = params or {}

    local results = {}
    local contact_service = xiyuan_contact.create_service()

    -- 获取所有联系人
    local all = contact_service:get_all(params.account_id)

    for _, contact in ipairs(all) do
        if self:_matches(contact, params) then
            table.insert(results, contact)
        end
    end

    -- 排序
    if params.sort_by then
        results = self:_sort(results, params.sort_by, params.sort_order)
    end

    -- 分页
    local total = #results
    if params.offset or params.limit then
        local offset = params.offset or 0
        local limit = params.limit or total
        results = self:_slice(results, offset, limit)
    end

    return {
        results = results,
        total = total,
        params = params,
    }
end

function ContactSearch:_matches(contact, params)
    -- 邮箱搜索
    if params.email then
        if not contact.email:lower():find(params.email:lower(), 1, true) then
            return false
        end
    end

    -- 名称搜索
    if params.name then
        local name = (contact.display_name or ""):lower()
            .. " " .. (contact.first_name or ""):lower()
            .. " " .. (contact.last_name or ""):lower()

        if not name:find(params.name:lower(), 1, true) then
            return false
        end
    end

    -- 组织搜索
    if params.organization then
        if not (contact.organization or ""):lower():find(params.organization:lower(), 1, true) then
            return false
        end
    end

    -- 电话搜索
    if params.phone then
        if not (contact.phone or ""):find(params.phone, 1, true) then
            return false
        end
    end

    -- 收藏筛选
    if params.is_favorite ~= nil then
        if (contact.is_favorite == 1) ~= params.is_favorite then
            return false
        end
    end

    return true
end

return _M
