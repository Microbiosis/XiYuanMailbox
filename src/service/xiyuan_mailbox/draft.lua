---
--- 汐源邮箱邮箱服务 - 草稿服务
--- 草稿的创建、编辑、保存等
---

local xiyuan_draft_service = {}
local _M = xiyuan_draft_service

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Draft Service"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_message = require("service.xiyuan_mailbox.message")
local xiyuan_time = require("xiyuan.xiyuan_utils").time
local xiyuan_db = require("storage.xiyuan_db")

-- ============================================
-- 草稿表结构
-- ============================================

_M.SCHEMA = [[
    CREATE TABLE IF NOT EXISTS drafts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL,
        uid TEXT,
        to_addresses TEXT,
        cc_addresses TEXT,
        bcc_addresses TEXT,
        subject TEXT,
        body_text TEXT,
        body_html TEXT,
        priority TEXT DEFAULT 'normal',
        in_reply_to TEXT,
        references TEXT,
        attachments TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
    )
]]

-- ============================================
-- 草稿类
-- ============================================

local Draft = {}
Draft.__index = Draft

function Draft.create(data)
    return setmetatable(data or {}, Draft)
end

--- 转换为消息对象
function Draft:to_message()
    local message = xiyuan_message.Message.create({
        subject = self.subject,
        body_plain = self.body_text,
        body_html = self.body_html,
        priority = self.priority,
        in_reply_to = self.in_reply_to,
        references = self.references,
    })

    -- 解析地址
    message.to = self:_parse_addresses(self.to_addresses)
    message.cc = self:_parse_addresses(self.cc_addresses)
    message.bcc = self:_parse_addresses(self.bcc_addresses)

    -- 附件
    if self.attachments_json then
        message.attachments = self:_parse_attachments(self.attachments_json)
    end

    return message
end

function Draft:_parse_addresses(json)
    if not json then return {} end

    local ok, addresses = pcall(function()
        return require("cjson").decode(json)
    end)

    if not ok then
        return {}
    end

    return addresses or {}
end

function Draft:_parse_attachments(json)
    if not json then return {} end

    local ok, attachments = pcall(function()
        return require("cjson").decode(json)
    end)

    if not ok then
        return {}
    end

    return attachments or {}
end

-- ============================================
-- 草稿管理器
-- ============================================

local DraftManager = {}
DraftManager.__index = DraftManager

function _M.create_manager(account_id)
    local self = setmetatable({}, DraftManager)

    self.account_id = account_id
    self._db = nil

    return self
end

function DraftManager:_get_db()
    if not self._db then
        self._db = xiyuan_db.get_db()
        self:_ensure_table()
    end
    return self._db
end

function DraftManager:_ensure_table()
    self._db:execute(_M.SCHEMA)
end

-- ============================================
-- CRUD 操作
-- ============================================

--- 创建草稿
function DraftManager:create(data)
    data = data or {}

    local db = self:_get_db()
    local now = os.time()

    local draft = Draft.create({
        account_id = self.account_id,
        subject = data.subject or "",
        body_text = data.body_text,
        body_html = data.body_html,
        priority = data.priority or "normal",
        in_reply_to = data.in_reply_to,
        references = data.references,
        created_at = now,
        updated_at = now,
    })

    -- 序列化地址
    draft.to_addresses = self:_serialize_addresses(data.to)
    draft.cc_addresses = self:_serialize_addresses(data.cc)
    draft.bcc_addresses = self:_serialize_addresses(data.bcc)
    draft.attachments_json = self:_serialize_attachments(data.attachments)

    local sql = [[
        INSERT INTO drafts (
            account_id, uid, to_addresses, cc_addresses, bcc_addresses,
            subject, body_text, body_html, priority,
            in_reply_to, references, attachments,
            created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]]

    local params = {
        self.account_id,
        draft.uid,
        draft.to_addresses,
        draft.cc_addresses,
        draft.bcc_addresses,
        draft.subject,
        draft.body_text,
        draft.body_html,
        draft.priority,
        draft.in_reply_to,
        self:_serialize_table(draft.references),
        draft.attachments_json,
        draft.created_at,
        draft.updated_at,
    }

    local id, err = db:insert(sql, params)
    if not id then
        return nil, err
    end

    draft.id = id
    return draft
end

--- 更新草稿
function DraftManager:update(id, data)
    local db = self:_get_db()
    local now = os.time()

    local fields = {
        "subject = ?", "body_text = ?", "body_html = ?",
        "priority = ?", "in_reply_to = ?", "references = ?",
        "attachments = ?", "updated_at = ?",
    }

    local params = {
        data.subject,
        data.body_text,
        data.body_html,
        data.priority,
        data.in_reply_to,
        self:_serialize_table(data.references),
        self:_serialize_attachments(data.attachments),
        now,
        id,
        self.account_id,
    }

    if data.to then
        table.insert(fields, "to_addresses = ?")
        table.insert(params, self:_serialize_addresses(data.to))
    end

    if data.cc then
        table.insert(fields, "cc_addresses = ?")
        table.insert(params, self:_serialize_addresses(data.cc))
    end

    if data.bcc then
        table.insert(fields, "bcc_addresses = ?")
        table.insert(params, self:_serialize_addresses(data.bcc))
    end

    local sql = "UPDATE drafts SET " .. table.concat(fields, ", ") ..
        " WHERE id = ? AND account_id = ?"

    local ok, err = db:execute(sql, params)
    if not ok then
        return nil, err
    end

    return self:get(id)
end

--- 删除草稿
function DraftManager:delete(id)
    local db = self:_get_db()

    return db:execute(
        "DELETE FROM drafts WHERE id = ? AND account_id = ?",
        {id, self.account_id}
    )
end

--- 获取草稿
function DraftManager:get(id)
    local db = self:_get_db()

    local sql = "SELECT * FROM drafts WHERE id = ? AND account_id = ?"
    local ok, row = db:get(sql, {id, self.account_id})

    if ok and row then
        return Draft.create(row)
    end

    return nil
end

--- 获取所有草稿
function DraftManager:get_all()
    local db = self:_get_db()

    local sql = "SELECT * FROM drafts WHERE account_id = ? ORDER BY updated_at DESC"
    local ok, rows = db:query(sql, {self.account_id})

    if not ok then
        return {}
    end

    local drafts = {}
    for _, row in ipairs(rows) do
        table.insert(drafts, Draft.create(row))
    end

    return drafts
end

--- 获取草稿数量
function DraftManager:count()
    local db = self:_get_db()

    return db:fetch(
        "SELECT COUNT(*) FROM drafts WHERE account_id = ?",
        {self.account_id}
    ) or 0
end

-- ============================================
-- 辅助方法
-- ============================================

function DraftManager:_serialize_addresses(addresses)
    if not addresses or #addresses == 0 then
        return nil
    end

    return self:_serialize_table(addresses)
end

function DraftManager:_serialize_table(t)
    if not t then return nil end

    -- 简单序列化
    if type(t) == "table" then
        local parts = {}
        for _, v in ipairs(t) do
            if type(v) == "table" then
                table.insert(parts, v.email or tostring(v))
            else
                table.insert(parts, tostring(v))
            end
        end
        return table.concat(parts, ",")
    end

    return tostring(t)
end

function DraftManager:_serialize_attachments(attachments)
    if not attachments then return nil end

    -- 简化为 JSON
    local parts = {}
    for _, att in ipairs(attachments) do
        table.insert(parts, {
            name = att.name,
            content_type = att.content_type,
            size = att.size,
        })
    end

    return self:_serialize_json(parts)
end

function DraftManager:_serialize_json(t)
    -- 简单的 JSON 序列化
    if t == nil then return "null" end
    if type(t) == "string" then
        return '"' .. t:gsub("\\", "\\\\"):gsub('"', '\\"') .. '"'
    end
    if type(t) == "number" then return tostring(t) end
    if type(t) == "boolean" then return t and "true" or "false" end
    if type(t) == "table" then
        local items = {}
        for k, v in pairs(t) do
            table.insert(items, tostring(k) .. ":" .. self:_serialize_json(v))
        end
        return "{" .. table.concat(items, ",") .. "}"
    end
    return "null"
end

-- ============================================
-- 发送时保存草稿
-- ============================================

--- 发送前保存
function DraftManager:save_before_send(message_data)
    local draft = self:create(message_data)
    return draft
end

--- 发送后删除
function DraftManager:delete_after_send(draft_id)
    if draft_id then
        return self:delete(draft_id)
    end
    return true
end

--- 同步到服务器
function DraftManager:sync_to_server(draft_id, client)
    local draft = self:get(draft_id)
    if not draft then
        return false, "Draft not found"
    end

    -- 转换消息
    local message = draft:to_message()

    -- 发送到草稿箱
    local ok, err = client:save_draft(message)
    if not ok then
        return false, err
    end

    -- 更新本地记录
    -- 实际上我们不需要存储 IMAP UID，因为我们可能随时重新同步

    return true
end

return _M
