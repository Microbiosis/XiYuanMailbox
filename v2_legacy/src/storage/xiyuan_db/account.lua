---
--- 汐源邮箱数据库 - 账户管理
---

local xiyuan_db_account = {}
local _M = xiyuan_db_account

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Account DAO"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_time = require("xiyuan.xiyuan_utils").time
local xiyuan_crypto = require("xiyuan.xiyuan_crypto")

-- ============================================
-- 账户 DAO
-- ============================================

local AccountDAO = {}
AccountDAO.__index = AccountDAO

--- 创建 AccountDAO
function _M.create_dao(db)
    local self = setmetatable({}, AccountDAO)
    self.db = db
    return self
end

--- 创建账户
function AccountDAO:create(account)
    local now = xiyuan_time.time()

    local sql = [[
        INSERT INTO accounts (
            email, display_name, provider, imap_host, imap_port, imap_ssl,
            smtp_host, smtp_port, smtp_ssl, auth_type, username,
            password_encrypted, oauth_provider, oauth_token, signature,
            is_default, is_enabled, created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]]

    local params = {
        account.email,
        account.display_name or account.email,
        account.provider or "custom",
        account.imap_host,
        account.imap_port or 993,
        account.imap_ssl and 1 or 0,
        account.smtp_host,
        account.smtp_port or 465,
        account.smtp_ssl and 1 or 0,
        account.auth_type or "password",
        account.username or account.email,
        account.password_encrypted,
        account.oauth_provider,
        account.oauth_token,
        account.signature,
        account.is_default and 1 or 0,
        account.is_enabled and 1 or 0,
        now,
        now,
    }

    local id, err = self.db:insert(sql, params)
    if not id then
        return nil, err
    end

    return self:get_by_id(id)
end

--- 更新账户
function AccountDAO:update(id, account)
    local now = xiyuan_time.time()

    local fields = {}
    local params = {}

    local update_fields = {
        "email", "display_name", "provider", "imap_host", "imap_port", "imap_ssl",
        "smtp_host", "smtp_port", "smtp_ssl", "auth_type", "username",
        "password_encrypted", "oauth_provider", "oauth_token", "signature",
        "is_default", "is_enabled",
    }

    for _, field in ipairs(update_fields) do
        if account[field] ~= nil then
            table.insert(fields, field .. " = ?")
            local value = account[field]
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

    local sql = "UPDATE accounts SET " .. table.concat(fields, ", ") .. " WHERE id = ?"
    local ok, err = self.db:execute(sql, params)
    if not ok then
        return false, err
    end

    return self:get_by_id(id)
end

--- 删除账户
function AccountDAO:delete(id)
    local sql = "DELETE FROM accounts WHERE id = ?"
    return self.db:execute(sql, {id})
end

--- 按 ID 获取
function AccountDAO:get_by_id(id)
    local sql = "SELECT * FROM accounts WHERE id = ?"
    return self.db:get(sql, {id})
end

--- 按邮箱获取
function AccountDAO:get_by_email(email)
    local sql = "SELECT * FROM accounts WHERE email = ?"
    return self.db:get(sql, {email})
end

--- 获取所有账户
function AccountDAO:get_all()
    local sql = "SELECT * FROM accounts ORDER BY is_default DESC, created_at ASC"
    local ok, rows = self.db:query(sql)
    if not ok then
        return {}
    end
    return rows
end

--- 获取启用的账户
function AccountDAO:get_enabled()
    local sql = "SELECT * FROM accounts WHERE is_enabled = 1 ORDER BY is_default DESC"
    local ok, rows = self.db:query(sql)
    if not ok then
        return {}
    end
    return rows
end

--- 获取默认账户
function AccountDAO:get_default()
    local sql = "SELECT * FROM accounts WHERE is_default = 1 LIMIT 1"
    return self.db:get(sql)
end

--- 设置默认账户
function AccountDAO:set_default(id)
    -- 先清除所有默认
    self.db:execute("UPDATE accounts SET is_default = 0")

    -- 设置新的默认
    return self.db:execute("UPDATE accounts SET is_default = 1 WHERE id = ?", {id})
end

--- 统计账户
function AccountDAO:count()
    return self.db:fetch("SELECT COUNT(*) FROM accounts") or 0
end

-- ============================================
-- 密码管理
-- ============================================

--- 设置密码（加密存储）
function AccountDAO:set_password(id, password)
    local encrypted = xiyuan_crypto.password_hash(password)
    return self:update(id, { password_encrypted = encrypted })
end

--- 验证密码
function AccountDAO:verify_password(id, password)
    local account = self:get_by_id(id)
    if not account or not account.password_encrypted then
        return false
    end

    return xiyuan_crypto.password_verify(password, account.password_encrypted)
end

-- ============================================
-- OAuth 令牌
-- ============================================

--- 保存 OAuth 令牌
function AccountDAO:save_token(id, token)
    local token_json = _M.encode_json(token)
    return self:update(id, { oauth_token = token_json })
end

--- 获取 OAuth 令牌
function AccountDAO:get_token(id)
    local account = self:get_by_id(id)
    if not account or not account.oauth_token then
        return nil
    end

    return _M.decode_json(account.oauth_token)
end

-- ============================================
-- JSON 工具
-- ============================================

function _M.encode_json(t)
    -- 简单的 JSON 编码
    if type(t) == "nil" then return "null" end
    if type(t) == "string" then
        return '"' .. t:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t") .. '"'
    end
    if type(t) == "number" then return tostring(t) end
    if type(t) == "boolean" then return t and "true" or "false" end
    if type(t) == "table" then
        local items = {}
        for k, v in pairs(t) do
            table.insert(items, _M.encode_json(k) .. ":" .. _M.encode_json(v))
        end
        return "{" .. table.concat(items, ",") .. "}"
    end
    return "null"
end

function _M.decode_json(s)
    if not s then return nil end

    local ok, result = pcall(function()
        -- 尝试使用 Lua 解析
        if s == "null" then return nil end

        -- 简单解析
        if s:match('^".*"$') then
            return s:sub(2, -2)
                :gsub('\\"', '"')
                :gsub("\\\\", "\\")
                :gsub("\\n", "\n")
                :gsub("\\r", "\r")
                :gsub("\\t", "\t")
        end

        if s:match("^%d+$") then
            return tonumber(s)
        end

        if s == "true" then return true end
        if s == "false" then return false end

        if s:match("^%{.*%}$") then
            local obj = {}
            for key, val in s:gmatch('"([^"]+)":([^,}]+)') do
                obj[key] = _M.decode_json(val)
            end
            return obj
        end

        return nil
    end)

    return ok and result or nil
end

-- ============================================
-- 工厂函数
-- ============================================

function _M.create(db)
    return _M.create_dao(db)
end

return _M
