---
--- 汐源邮箱账户服务模块入口
---

local _M = {
    _VERSION = "2.0.0",
    _NAME = "XiYuan Account Service",
}

-- ============================================
-- 子模块
-- ============================================

_M.account = require("service.xiyuan_account.account")
_M.profile = require("service.xiyuan_account.profile")
_M.identity = require("service.xiyuan_account.identity")

-- ============================================
-- 常量
-- ============================================

_M.ACCOUNT_STATUS = _M.account.ACCOUNT_STATUS
_M.DEFAULT_SETTINGS = _M.profile.DEFAULT_SETTINGS
_M.PRESETS = _M.profile.PRESETS

-- ============================================
-- 工厂函数
-- ============================================

--- 创建账户服务
function _M.create_service(options)
    return _M.account.create_service(options)
end

--- 创建配置管理器
function _M.create_profile_manager(account_id)
    return _M.profile.create_manager(account_id)
end

--- 创建身份管理器
function _M.create_identity_manager(account_id)
    return _M.identity.create_manager(account_id)
end

-- ============================================
-- 便捷函数
-- ============================================

--- 创建账户
function _M.create_account(params)
    local service = _M.create_service()
    return service:create_account(params)
end

--- 更新账户
function _M.update_account(id, updates)
    local service = _M.create_service()
    return service:update_account(id, updates)
end

--- 删除账户
function _M.delete_account(id)
    local service = _M.create_service()
    return service:delete_account(id)
end

--- 获取账户
function _M.get_account(id)
    local service = _M.create_service()
    if type(id) == "number" then
        return service:get_account(id)
    else
        return service:get_account_by_email(id)
    end
end

--- 获取所有账户
function _M.get_all_accounts()
    local service = _M.create_service()
    return service:get_all_accounts()
end

--- 获取启用的账户
function _M.get_enabled_accounts()
    local service = _M.create_service()
    return service:get_enabled_accounts()
end

--- 获取默认账户
function _M.get_default_account()
    local service = _M.create_service()
    return service:get_default_account()
end

--- 设置默认账户
function _M.set_default_account(id)
    local service = _M.create_service()
    return service:set_default_account(id)
end

--- 验证密码
function _M.verify_password(id, password)
    local service = _M.create_service()
    return service:verify_password(id, password)
end

--- 修改密码
function _M.change_password(id, old_password, new_password)
    local service = _M.create_service()
    return service:change_password(id, old_password, new_password)
end

--- 获取账户配置
function _M.get_profile(account_id)
    return _M.profile.get_profile(account_id)
end

--- 获取身份管理器
function _M.get_identities(account_id)
    return _M.identity.get_manager(account_id)
end

--- 验证邮箱格式
function _M.validate_email(email)
    return _M.account.create_service():validate_email(email)
end

return _M
