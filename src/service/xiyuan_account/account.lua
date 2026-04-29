---
--- 汐源邮箱账户服务 - 账户管理
--- 账户的创建、更新、删除和查询
---

local xiyuan_account_service = {}
local _M = xiyuan_account_service

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Account Service"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_db = require("storage.xiyuan_db")
local xiyuan_oauth = require("protocol.xiyuan_oauth")
local xiyuan_event = require("xiyuan.xiyuan_event")
local xiyuan_log = require("xiyuan.xiyuan_log")

-- ============================================
-- 账户状态
-- ============================================

_M.ACCOUNT_STATUS = {
    ACTIVE = "active",           -- 正常
    SUSPENDED = "suspended",     -- 暂停
    DISABLED = "disabled",       -- 禁用
    PENDING = "pending",         -- 待验证
    DELETED = "deleted",         -- 已删除
}

-- ============================================
-- 账户服务类
-- ============================================

local AccountService = {}
AccountService.__index = AccountService

--- 创建账户服务
function _M.create_service(options)
    local self = setmetatable({}, AccountService)

    self._dao = nil
    self._oauth_factory = nil
    self._log = xiyuan_log.get_logger("account")

    return self
end

--- 获取 DAO
function AccountService:_get_dao()
    if not self._dao then
        local db = xiyuan_db.get_db()
        self._dao = xiyuan_db.get_account_dao()
    end
    return self._dao
end

-- ============================================
-- 账户 CRUD
-- ============================================

--- 创建账户
function AccountService:create_account(params)
    params = params or {}

    -- 验证必要字段
    if not params.email or params.email == "" then
        return nil, "Email is required"
    end

    -- 检查邮箱格式
    if not self:validate_email(params.email) then
        return nil, "Invalid email format"
    end

    -- 检查邮箱是否已存在
    local existing = self:_get_dao():get_by_email(params.email)
    if existing then
        return nil, "Email already registered"
    end

    -- 构建账户对象
    local account = {
        email = params.email:lower(),
        display_name = params.display_name or params.email,
        provider = params.provider or "custom",

        -- IMAP 设置
        imap_host = params.imap_host,
        imap_port = params.imap_port or 993,
        imap_ssl = params.imap_ssl ~= false,

        -- SMTP 设置
        smtp_host = params.smtp_host,
        smtp_port = params.smtp_port or 465,
        smtp_ssl = params.smtp_ssl ~= false,

        -- 认证
        auth_type = params.auth_type or "password",
        username = params.username or params.email,

        -- OAuth
        oauth_provider = params.oauth_provider,

        -- 默认设置
        is_default = params.is_default or false,
        is_enabled = params.is_enabled ~= false,
    }

    -- 如果设置为默认，先清除其他默认
    if account.is_default then
        self:_get_dao():execute("UPDATE accounts SET is_default = 0")
    end

    -- 密码处理
    if params.password then
        account.password_encrypted = self:encrypt_password(params.password)
    end

    -- 创建账户
    local dao = self:_get_dao()
    local created, err = dao:create(account)

    if not created then
        self._log:error("Failed to create account: " .. (err or "unknown"))
        return nil, err
    end

    self._log:info("Account created: " .. created.email)

    -- 触发事件
    xiyuan_event.emit("account:created", {
        account_id = created.id,
        email = created.email,
    })

    return created
end

--- 更新账户
function AccountService:update_account(id, updates)
    local dao = self:_get_dao()

    -- 获取现有账户
    local existing = dao:get_by_id(id)
    if not existing then
        return nil, "Account not found"
    end

    -- 允许更新的字段
    local allowed_fields = {
        "display_name", "provider",
        "imap_host", "imap_port", "imap_ssl",
        "smtp_host", "smtp_port", "smtp_ssl",
        "username", "signature",
        "is_enabled",
    }

    local account_updates = {}

    for _, field in ipairs(allowed_fields) do
        if updates[field] ~= nil then
            account_updates[field] = updates[field]
        end
    end

    -- 密码更新
    if updates.password then
        account_updates.password_encrypted = self:encrypt_password(updates.password)
    end

    -- 设置默认账户
    if updates.is_default then
        dao:execute("UPDATE accounts SET is_default = 0")
    end

    local updated, err = dao:update(id, account_updates)

    if not updated then
        return nil, err
    end

    self._log:info("Account updated: " .. updated.email)

    -- 触发事件
    xiyuan_event.emit("account:updated", {
        account_id = id,
        changes = updates,
    })

    return updated
end

--- 删除账户
function AccountService:delete_account(id)
    local dao = self:_get_dao()

    -- 获取账户信息（用于事件）
    local account = dao:get_by_id(id)
    if not account then
        return false, "Account not found"
    end

    -- 执行删除
    local ok, err = dao:delete(id)

    if ok then
        self._log:info("Account deleted: " .. account.email)

        -- 触发事件
        xiyuan_event.emit("account:deleted", {
            account_id = id,
            email = account.email,
        })
    end

    return ok, err
end

--- 获取账户
function AccountService:get_account(id)
    return self:_get_dao():get_by_id(id)
end

--- 按邮箱获取
function AccountService:get_account_by_email(email)
    return self:_get_dao():get_by_email(email:lower())
end

--- 获取所有账户
function AccountService:get_all_accounts()
    return self:_get_dao():get_all()
end

--- 获取启用的账户
function AccountService:get_enabled_accounts()
    return self:_get_dao():get_enabled()
end

--- 获取默认账户
function AccountService:get_default_account()
    return self:_get_dao():get_default()
end

--- 设置默认账户
function AccountService:set_default_account(id)
    local dao = self:_get_dao()

    -- 验证账户存在
    local account = dao:get_by_id(id)
    if not account then
        return false, "Account not found"
    end

    local ok, err = dao:set_default(id)

    if ok then
        self._log:info("Default account set: " .. account.email)

        xiyuan_event.emit("account:default_changed", {
            account_id = id,
            email = account.email,
        })
    end

    return ok, err
end

-- ============================================
-- 密码管理
-- ============================================

--- 加密密码
function AccountService:encrypt_password(password)
    local xiyuan_crypto = require("xiyuan.xiyuan_crypto")
    return xiyuan_crypto.password_hash(password)
end

--- 验证密码
function AccountService:verify_password(id, password)
    local account = self:get_account(id)
    if not account or not account.password_encrypted then
        return false
    end

    local xiyuan_crypto = require("xiyuan.xiyuan_crypto")
    return xiyuan_crypto.password_verify(password, account.password_encrypted)
end

--- 修改密码
function AccountService:change_password(id, old_password, new_password)
    -- 验证旧密码
    if not self:verify_password(id, old_password) then
        return false, "Invalid current password"
    end

    -- 更新密码
    return self:update_account(id, {
        password = new_password,
    })
end

--- 重置密码（管理员）
function AccountService:reset_password(id, new_password)
    return self:update_account(id, {
        password = new_password,
    })
end

-- ============================================
-- 验证
-- ============================================

--- 验证邮箱格式
function AccountService:validate_email(email)
    if not email or email == "" then
        return false
    end

    -- 基本格式检查
    local pattern = "^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+%.[a-zA-Z]{2,}$"
    return email:match(pattern) ~= nil
end

--- 验证账户设置
function AccountService:validate_account_settings(settings)
    local errors = {}

    -- IMAP 设置
    if settings.imap_host and settings.imap_host ~= "" then
        if not settings.imap_port then
            table.insert(errors, "IMAP port is required when IMAP host is set")
        end
    end

    -- SMTP 设置
    if settings.smtp_host and settings.smtp_host ~= "" then
        if not settings.smtp_port then
            table.insert(errors, "SMTP port is required when SMTP host is set")
        end
    end

    -- OAuth 需要 provider
    if settings.auth_type == "oauth2" and not settings.oauth_provider then
        table.insert(errors, "OAuth provider is required for OAuth2 authentication")
    end

    return #errors == 0 and true or errors
end

-- ============================================
-- 批量操作
-- ============================================

--- 批量导入账户
function AccountService:import_accounts(accounts)
    local imported = {}
    local failed = {}

    for _, params in ipairs(accounts) do
        local account, err = self:create_account(params)
        if account then
            table.insert(imported, account)
        else
            table.insert(failed, {
                email = params.email,
                error = err,
            })
        end
    end

    return {
        imported = imported,
        failed = failed,
        total = #imported + #failed,
        success = #imported,
        errors = #failed,
    }
end

--- 导出账户配置
function AccountService:export_account(id)
    local account = self:get_account(id)
    if not account then
        return nil, "Account not found"
    end

    -- 移除敏感字段
    local export = {
        email = account.email,
        display_name = account.display_name,
        provider = account.provider,
        imap_host = account.imap_host,
        imap_port = account.imap_port,
        imap_ssl = account.imap_ssl == 1,
        smtp_host = account.smtp_host,
        smtp_port = account.smtp_port,
        smtp_ssl = account.smtp_ssl == 1,
        auth_type = account.auth_type,
    }

    return export
end

-- ============================================
-- OAuth 集成
-- ============================================

--- 初始化 OAuth
function AccountService:init_oauth(account_id, oauth_params)
    local account = self:get_account(account_id)
    if not account then
        return nil, "Account not found"
    end

    local oauth = xiyuan_oauth.create_client(oauth_params)

    return {
        oauth = oauth,
        authorize_url = oauth:get_authorize_url(),
    }
end

--- 完成 OAuth 授权
function AccountService:complete_oauth(account_id, code)
    local account = self:get_account(account_id)
    if not account then
        return nil, "Account not found"
    end

    -- 获取 OAuth 配置
    local oauth_params = self:_get_oauth_params(account)
    local oauth = xiyuan_oauth.create_client(oauth_params)

    -- 交换令牌
    local token, err = oauth:exchange_code(code)
    if not token then
        return nil, "Failed to exchange code: " .. (err or "unknown")
    end

    -- 保存令牌
    local dao = self:_get_dao()
    local ok, update_err = dao:save_token(account_id, token)
    if not ok then
        return nil, "Failed to save token: " .. (update_err or "unknown")
    end

    return token
end

--- 刷新 OAuth 令牌
function AccountService:refresh_oauth_token(account_id)
    local dao = self:_get_dao()
    local token = dao:get_token(account_id)
    if not token then
        return nil, "No token found"
    end

    local account = self:get_account(account_id)
    local oauth_params = self:_get_oauth_params(account)

    local oauth = xiyuan_oauth.create_client(oauth_params)
    oauth:set_token(token)

    local new_token, err = oauth:refresh()
    if not new_token then
        return nil, "Failed to refresh token: " .. (err or "unknown")
    end

    dao:save_token(account_id, new_token)
    return new_token
end

--- 获取 OAuth 参数
function AccountService:_get_oauth_params(account)
    local provider = account.oauth_provider or "generic"

    local params = {
        provider = provider,
    }

    -- 根据提供商设置
    if provider == "google" then
        params.client_id = os.getenv("GOOGLE_CLIENT_ID")
        params.client_secret = os.getenv("GOOGLE_CLIENT_SECRET")
        params.redirect_uri = "xiyuan://oauth/google"
    elseif provider == "microsoft" then
        params.client_id = os.getenv("MICROSOFT_CLIENT_ID")
        params.client_secret = os.getenv("MICROSOFT_CLIENT_SECRET")
        params.redirect_uri = "xiyuan://oauth/microsoft"
    end

    return params
end

-- ============================================
-- 统计
-- ============================================

--- 获取账户统计
function AccountService:get_stats()
    local dao = self:_get_dao()

    return {
        total = dao:count(),
        enabled = self:_count_enabled(),
        oauth = self:_count_oauth(),
    }
end

function AccountService:_count_enabled()
    local accounts = self:_get_dao():get_all()
    local count = 0
    for _, acc in ipairs(accounts) do
        if acc.is_enabled == 1 then
            count = count + 1
        end
    end
    return count
end

function AccountService:_count_oauth()
    local accounts = self:_get_dao():get_all()
    local count = 0
    for _, acc in ipairs(accounts) do
        if acc.oauth_provider then
            count = count + 1
        end
    end
    return count
end

return _M
