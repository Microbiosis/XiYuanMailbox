---
--- 汐源邮箱账户服务 - 身份管理
--- 多身份管理、发送身份、别名等
---

local xiyuan_identity = {}
local _M = xiyuan_identity

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Identity"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_db = require("storage.xiyuan_db")
local xiyuan_net = require("xiyuan.xiyuan_net")

-- ============================================
-- 身份表结构
-- ============================================

_M.SCHEMA = [[
    CREATE TABLE IF NOT EXISTS identities (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL,
        email TEXT NOT NULL,
        display_name TEXT,
        organization TEXT,
        reply_to TEXT,
        bcc_self INTEGER DEFAULT 0,
        signature TEXT,
        signature_html TEXT,
        is_default INTEGER DEFAULT 0,
        is_enabled INTEGER DEFAULT 1,
        sort_order INTEGER DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
    )
]]

-- ============================================
-- 身份类
-- ============================================

local Identity = {}
Identity.__index = Identity

function Identity.create(data)
    return setmetatable(data or {}, Identity)
end

function Identity:to_header()
    local parts = {}

    if self.display_name and self.display_name ~= "" then
        table.insert(parts, string.format("%q <%s>", self.display_name, self.email))
    else
        table.insert(parts, self.email)
    end

    return table.concat(parts, ", ")
end

function Identity:is_valid()
    if not self.email or self.email == "" then
        return false, "Email is required"
    end

    local parsed = xiyuan_net.parse_email(self.email)
    if not parsed.address then
        return false, "Invalid email format"
    end

    return true
end

-- ============================================
-- 身份管理器
-- ============================================

local IdentityManager = {}
IdentityManager.__index = IdentityManager

function _M.create_manager(account_id)
    local self = setmetatable({}, IdentityManager)

    self.account_id = account_id
    self._db = nil
    self._cache = nil

    return self
end

function IdentityManager:_get_db()
    if not self._db then
        self._db = xiyuan_db.get_db()
        self:_ensure_table()
    end
    return self._db
end

function IdentityManager:_ensure_table()
    self._db:execute(_M.SCHEMA)
end

function IdentityManager:_get_cache()
    if not self._cache then
        self._cache = self:_load_all()
    end
    return self._cache
end

function IdentityManager:_load_all()
    local db = self:_get_db()
    local sql = "SELECT * FROM identities WHERE account_id = ? ORDER BY sort_order ASC, is_default DESC"
    local ok, rows = db:query(sql, {self.account_id})

    if not ok then
        return {}
    end

    local identities = {}
    for _, row in ipairs(rows) do
        table.insert(identities, Identity.create(row))
    end

    return identities
end

function IdentityManager:_invalidate_cache()
    self._cache = nil
end

-- ============================================
-- CRUD 操作
-- ============================================

--- 创建身份
function IdentityManager:create(data)
    data = data or {}

    -- 验证
    local identity = Identity.create(data)
    local valid, err = identity:is_valid()
    if not valid then
        return nil, err
    end

    local db = self:_get_db()
    local now = os.time()

    local sql = [[
        INSERT INTO identities (
            account_id, email, display_name, organization,
            reply_to, bcc_self, signature, signature_html,
            is_default, is_enabled, sort_order,
            created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]]

    local params = {
        self.account_id,
        data.email:lower(),
        data.display_name,
        data.organization,
        data.reply_to,
        data.bcc_self and 1 or 0,
        data.signature,
        data.signature_html,
        data.is_default and 1 or 0,
        data.is_enabled ~= false and 1 or 0,
        data.sort_order or 0,
        now,
        now,
    }

    local id, err = db:insert(sql, params)
    if not id then
        return nil, err
    end

    identity.id = id
    identity.created_at = now
    identity.updated_at = now

    -- 如果是默认，撤销其他默认
    if identity.is_default then
        db:execute("UPDATE identities SET is_default = 0 WHERE account_id = ? AND id != ?",
            {self.account_id, id})
    end

    self:_invalidate_cache()

    return identity
end

--- 更新身份
function IdentityManager:update(id, data)
    local db = self:_get_db()
    local now = os.time()

    local fields = {
        "email = ?", "display_name = ?", "organization = ?",
        "reply_to = ?", "bcc_self = ?", "signature = ?",
        "signature_html = ?", "is_enabled = ?", "sort_order = ?",
        "updated_at = ?",
    }

    local params = {
        data.email:lower(),
        data.display_name,
        data.organization,
        data.reply_to,
        data.bcc_self and 1 or 0,
        data.signature,
        data.signature_html,
        data.is_enabled ~= false and 1 or 0,
        data.sort_order or 0,
        now,
        id,
        self.account_id,
    }

    local sql = "UPDATE identities SET " .. table.concat(fields, ", ") ..
        " WHERE id = ? AND account_id = ?"

    local ok, err = db:execute(sql, params)
    if not ok then
        return nil, err
    end

    -- 如果设为默认
    if data.is_default then
        db:execute("UPDATE identities SET is_default = 0 WHERE account_id = ? AND id != ?",
            {self.account_id, id})
    end

    self:_invalidate_cache()
    return self:get(id)
end

--- 删除身份
function IdentityManager:delete(id)
    local db = self:_get_db()

    local ok, err = db:execute(
        "DELETE FROM identities WHERE id = ? AND account_id = ?",
        {id, self.account_id}
    )

    if ok then
        self:_invalidate_cache()
    end

    return ok, err
end

--- 获取身份
function IdentityManager:get(id)
    local db = self:_get_db()

    local sql = "SELECT * FROM identities WHERE id = ? AND account_id = ?"
    local ok, row = db:get(sql, {id, self.account_id})

    if ok and row then
        return Identity.create(row)
    end

    return nil
end

--- 获取所有身份
function IdentityManager:get_all()
    return self:_get_cache()
end

--- 获取启用的身份
function IdentityManager:get_enabled()
    local all = self:_get_cache()
    local enabled = {}

    for _, identity in ipairs(all) do
        if identity.is_enabled then
            table.insert(enabled, identity)
        end
    end

    return enabled
end

--- 获取默认身份
function IdentityManager:get_default()
    local all = self:_get_cache()

    for _, identity in ipairs(all) do
        if identity.is_default then
            return identity
        end
    end

    -- 返回第一个启用的
    for _, identity in ipairs(all) do
        if identity.is_enabled then
            return identity
        end
    end

    return all[1]
end

--- 设置默认身份
function IdentityManager:set_default(id)
    local identity = self:get(id)
    if not identity then
        return false, "Identity not found"
    end

    return self:update(id, {is_default = true})
end

--- 按邮箱获取身份
function IdentityManager:get_by_email(email)
    local all = self:_get_cache()
    local normalized = email:lower()

    for _, identity in ipairs(all) do
        if identity.email:lower() == normalized then
            return identity
        end
    end

    return nil
end

-- ============================================
-- 批量操作
-- ============================================

--- 排序身份
function IdentityManager:reorder(ids)
    local db = self:_get_db()

    for order, id in ipairs(ids) do
        db:execute(
            "UPDATE identities SET sort_order = ? WHERE id = ? AND account_id = ?",
            {order - 1, id, self.account_id}
        )
    end

    self:_invalidate_cache()
    return true
end

--- 批量导入
function IdentityManager:import_all(identities)
    local imported = {}
    local errors = {}

    for i, data in ipairs(identities) do
        local identity, err = self:create(data)
        if identity then
            table.insert(imported, identity)
        else
            table.insert(errors, {
                index = i,
                data = data,
                error = err,
            })
        end
    end

    return {
        imported = imported,
        errors = errors,
    }
end

--- 导出所有
function IdentityManager:export_all()
    local all = self:_get_cache()
    local exported = {}

    for _, identity in ipairs(all) do
        table.insert(exported, {
            email = identity.email,
            display_name = identity.display_name,
            organization = identity.organization,
            reply_to = identity.reply_to,
            bcc_self = identity.bcc_self,
            signature = identity.signature,
            is_default = identity.is_default,
        })
    end

    return exported
end

-- ============================================
-- 快捷方法
-- ============================================

local _manager_cache = {}

--- 获取账户身份管理器
function _M.get_manager(account_id)
    if not _manager_cache[account_id] then
        _manager_cache[account_id] = _M.create_manager(account_id)
    end
    return _manager_cache[account_id]
end

--- 清除缓存
function _M.clear_cache(account_id)
    if account_id then
        _manager_cache[account_id] = nil
    else
        _manager_cache = {}
    end
end

return _M
