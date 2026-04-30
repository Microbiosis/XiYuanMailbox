---
--- 汐源邮箱联系人服务模块入口
---

local _M = {
    _VERSION = "2.0.0",
    _NAME = "XiYuan Contact Service",
}

-- ============================================
-- 子模块
-- ============================================

_M.contact = require("service.xiyuan_contact.contact")
_M.group = require("service.xiyuan_contact.group")
_M.search = require("service.xiyuan_contact.search")

-- ============================================
-- 工厂函数
-- ============================================

--- 创建联系人服务
function _M.create_service()
    return _M.contact.create_service()
end

--- 创建分组管理器
function _M.create_group_manager(account_id)
    return _M.group.create_manager(account_id)
end

--- 创建搜索服务
function _M.create_search_service()
    return _M.search.create_service()
end

-- ============================================
-- 便捷函数
-- ============================================

--- 创建联系人
function _M.create_contact(contact)
    local service = _M.create_service()
    return service:create(contact)
end

--- 更新联系人
function _M.update_contact(id, updates)
    local service = _M.create_service()
    return service:update(id, updates)
end

--- 删除联系人
function _M.delete_contact(id)
    local service = _M.create_service()
    return service:delete(id)
end

--- 获取联系人
function _M.get_contact(id)
    local service = _M.create_service()
    return service:get(id)
end

--- 搜索联系人
function _M.search_contacts(query, account_id)
    local service = _M.create_service()
    return service:search(query, account_id)
end

--- 自动补全
function _M.autocomplete(query, account_id, limit)
    local service = _M.create_service()
    return service:autocomplete(query, account_id, limit)
end

--- 导入 vCard
function _M.import_vcard(vcard_str)
    local service = _M.create_service()
    return service:import_vcard(vcard_str)
end

--- 导出 vCard
function _M.export_vcard(contact)
    local service = _M.create_service()
    return service:export_vcard(contact)
end

return _M
