---
--- 汐源邮箱数据库模块入口
---

local _M = {
    _VERSION = "2.0.0",
    _NAME = "XiYuan Database",
}

-- ============================================
-- 子模块
-- ============================================

_M.db = require("storage.xiyuan_db.db")
_M.account = require("storage.xiyuan_db.account")
_M.contact = require("storage.xiyuan_db.contact")
_M.mail = require("storage.xiyuan_db.mail")
_M.folder = require("storage.xiyuan_db.folder")
_M.attachment = require("storage.xiyuan_db.attachment")

-- ============================================
-- 常量
-- ============================================

_M.AUTH_TYPES = {
    PASSWORD = "password",
    OAUTH2 = "oauth2",
    IMPLICIT = "implicit",
}

_M.PROVIDERS = {
    GMAIL = "gmail",
    OUTLOOK = "outlook",
    YAHOO = "yahoo",
    ICLOUD = "icloud",
    CUSTOM = "custom",
}

-- ============================================
-- 数据库管理器
-- ============================================

local DatabaseManager = {}
DatabaseManager.__index = DatabaseManager

_M._manager = nil

--- 获取全局管理器
function _M.get_manager()
    if not _M._manager then
        _M._manager = setmetatable({}, DatabaseManager)
        _M._manager._db = nil
        _M._manager._initialized = false
    end
    return _M._manager
end

--- 初始化数据库
function DatabaseManager:initialize(options)
    options = options or {}

    self._db = _M.db.new({
        path = options.path or "./data/xiyuan.db",
        timeout = options.timeout or 5,
    })

    self._db:initialize()
    self._initialized = true

    -- 创建 DAO
    self._account = _M.account.create(self._db)
    self._contact = _M.contact.create(self._db)
    self._mail = _M.mail.create_dao(self._db)
    self._folder = _M.folder.create_dao(self._db)
    self._attachment = _M.attachment.create_dao(self._db)

    return self._db
end

--- 获取数据库实例
function DatabaseManager:get_db()
    if not self._initialized then
        self:initialize()
    end
    return self._db
end

--- 获取账户 DAO
function DatabaseManager:get_account_dao()
    if not self._initialized then
        self:initialize()
    end
    return self._account
end

--- 获取联系人 DAO
function DatabaseManager:get_contact_dao()
    if not self._initialized then
        self:initialize()
    end
    return self._contact
end

--- 获取邮件 DAO
function DatabaseManager:get_mail_dao()
    if not self._initialized then
        self:initialize()
    end
    return self._mail
end

--- 获取文件夹 DAO
function DatabaseManager:get_folder_dao()
    if not self._initialized then
        self:initialize()
    end
    return self._folder
end

--- 获取附件 DAO
function DatabaseManager:get_attachment_dao()
    if not self._initialized then
        self:initialize()
    end
    return self._attachment
end

--- 关闭数据库
function DatabaseManager:close()
    if self._db then
        self._db:disconnect()
        self._db = nil
    end
    self._initialized = false
end

-- ============================================
-- 工厂函数
-- ============================================

--- 创建数据库
function _M.create(options)
    return _M.db.new(options)
end

--- 创建账户 DAO
function _M.create_account_dao(db)
    return _M.account.create(db)
end

--- 创建联系人 DAO
function _M.create_contact_dao(db)
    return _M.contact.create(db)
end

-- ============================================
-- 便捷函数
-- ============================================

--- 初始化默认数据库
function _M.init(options)
    local manager = _M.get_manager()
    manager:initialize(options)
    return manager
end

--- 获取数据库
function _M.get_db()
    return _M.get_manager():get_db()
end

--- 获取账户 DAO
function _M.get_account_dao()
    return _M.get_manager():get_account_dao()
end

--- 获取联系人 DAO
function _M.get_contact_dao()
    return _M.get_manager():get_contact_dao()
end

-- ============================================
-- 账户快捷方法
-- ============================================

--- 创建账户
function _M.create_account(account)
    local dao = _M.get_account_dao()
    return dao:create(account)
end

--- 更新账户
function _M.update_account(id, account)
    local dao = _M.get_account_dao()
    return dao:update(id, account)
end

--- 删除账户
function _M.delete_account(id)
    local dao = _M.get_account_dao()
    return dao:delete(id)
end

--- 获取账户
function _M.get_account(id)
    local dao = _M.get_account_dao()
    if type(id) == "number" then
        return dao:get_by_id(id)
    else
        return dao:get_by_email(id)
    end
end

--- 获取所有账户
function _M.get_all_accounts()
    local dao = _M.get_account_dao()
    return dao:get_all()
end

--- 获取启用的账户
function _M.get_enabled_accounts()
    local dao = _M.get_account_dao()
    return dao:get_enabled()
end

--- 获取默认账户
function _M.get_default_account()
    local dao = _M.get_account_dao()
    return dao:get_default()
end

--- 设置默认账户
function _M.set_default_account(id)
    local dao = _M.get_account_dao()
    return dao:set_default(id)
end

-- ============================================
-- 联系人快捷方法
-- ============================================

--- 创建联系人
function _M.create_contact(contact)
    local dao = _M.get_contact_dao()
    return dao:create(contact)
end

--- 批量创建联系人
function _M.create_contacts(contacts)
    local dao = _M.get_contact_dao()
    return dao:create_many(contacts)
end

--- 更新联系人
function _M.update_contact(id, contact)
    local dao = _M.get_contact_dao()
    return dao:update(id, contact)
end

--- 删除联系人
function _M.delete_contact(id)
    local dao = _M.get_contact_dao()
    return dao:delete(id)
end

--- 获取联系人
function _M.get_contact(id)
    local dao = _M.get_contact_dao()
    if type(id) == "number" then
        return dao:get_by_id(id)
    else
        return dao:get_by_email(id)
    end
end

--- 获取所有联系人
function _M.get_all_contacts(account_id)
    local dao = _M.get_contact_dao()
    return dao:get_all(account_id)
end

--- 搜索联系人
function _M.search_contacts(query, account_id)
    local dao = _M.get_contact_dao()
    return dao:search(query, account_id)
end

--- 获取收藏联系人
function _M.get_favorite_contacts(account_id)
    local dao = _M.get_contact_dao()
    return dao:get_favorites(account_id)
end

--- 获取最近联系人
function _M.get_recent_contacts(account_id, limit)
    local dao = _M.get_contact_dao()
    return dao:get_recent(account_id, limit)
end

--- 获取常用联系人
function _M.get_frequent_contacts(account_id, limit)
    local dao = _M.get_contact_dao()
    return dao:get_frequent(account_id, limit)
end

--- 自动补全联系人
function _M.autocomplete_contacts(query, account_id, limit)
    local dao = _M.get_contact_dao()
    return dao:autocomplete(query, account_id, limit)
end

--- 获取联系人分组
function _M.get_contact_groups(account_id)
    local dao = _M.get_contact_dao()
    return dao:get_groups(account_id)
end

--- 增加联系频率
function _M.increment_contact_frequency(id_or_emails)
    local dao = _M.get_contact_dao()
    if type(id_or_emails) == "number" then
        return dao:increment_frequency(id_or_emails)
    else
        return dao:increment_frequency_by_emails(id_or_emails)
    end
end

return _M
