---
--- 汐源邮箱数据库 - 邮件管理
---

local xiyuan_db_mail = {}
local _M = xiyuan_db_mail

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Mail DAO"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_time = require("xiyuan.xiyuan_utils").time

-- ============================================
-- 邮件 DAO
-- ============================================

local MailDAO = {}
MailDAO.__index = MailDAO

--- 创建 MailDAO
function _M.create_dao(db)
    local self = setmetatable({}, MailDAO)
    self.db = db
    return self
end

-- ============================================
-- 邮件操作
-- ============================================

--- 插入邮件
function MailDAO:insert(mail)
    local now = xiyuan_time.time()

    local sql = [[
        INSERT INTO mails (
            account_id, folder_id, uid, message_id, thread_id,
            subject, sender, recipients, date, size,
            flags, is_read, is_starred, is_draft, is_deleted,
            has_attachments, snippet, raw_headers, raw_body,
            envelope_from, envelope_to, envelope_date,
            references_, in_reply_to,
            content_type, content_transfer_encoding,
            charset, language, priority,
            created_at, updated_at, synced_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]]

    local params = {
        mail.account_id,
        mail.folder_id,
        mail.uid,
        mail.message_id,
        mail.thread_id,
        mail.subject,
        mail.sender,
        mail.recipients,
        mail.date,
        mail.size or 0,
        mail.flags or "",
        mail.is_read and 1 or 0,
        mail.is_starred and 1 or 0,
        mail.is_draft and 1 or 0,
        mail.is_deleted and 1 or 0,
        mail.has_attachments and 1 or 0,
        mail.snippet or "",
        mail.raw_headers or "",
        mail.raw_body or "",
        mail.envelope_from,
        mail.envelope_to,
        mail.envelope_date,
        mail.references_,
        mail.in_reply_to,
        mail.content_type or "text/plain",
        mail.content_transfer_encoding or "7bit",
        mail.charset or "UTF-8",
        mail.language or "zh-CN",
        mail.priority or "normal",
        now,
        now,
        now,
    }

    local id, err = self.db:insert(sql, params)
    if not id then
        return nil, err
    end

    return self:get_by_id(id)
end

--- 按 ID 获取邮件
function MailDAO:get_by_id(id)
    local sql = "SELECT * FROM mails WHERE id = ?"
    return self.db:query_one(sql, { id })
end

--- 按 message_id 获取邮件
function MailDAO:get_by_message_id(account_id, message_id)
    local sql = "SELECT * FROM mails WHERE account_id = ? AND message_id = ?"
    return self.db:query_one(sql, { account_id, message_id })
end

--- 按 UID 获取邮件
function MailDAO:get_by_uid(folder_id, uid)
    local sql = "SELECT * FROM mails WHERE folder_id = ? AND uid = ?"
    return self.db:query_one(sql, { folder_id, uid })
end

--- 更新邮件
function MailDAO:update(id, mail)
    local now = xiyuan_time.time()

    local fields = {}
    local params = {}

    local update_fields = {
        "folder_id", "uid", "thread_id", "subject", "sender",
        "recipients", "date", "size", "flags", "is_read",
        "is_starred", "is_draft", "is_deleted", "has_attachments",
        "snippet", "raw_headers", "raw_body", "envelope_from",
        "envelope_to", "envelope_date", "references_", "in_reply_to",
        "content_type", "content_transfer_encoding", "charset",
        "language", "priority",
    }

    for _, field in ipairs(update_fields) do
        if mail[field] ~= nil then
            table.insert(fields, field .. " = ?")
            local value = mail[field]
            if type(value) == "boolean" then
                value = value and 1 or 0
            end
            table.insert(params, value)
        end
    end

    if #fields == 0 then
        return false, "No fields to update"
    end

    table.insert(fields, "updated_at = ?")
    table.insert(params, now)
    table.insert(params, id)

    local sql = "UPDATE mails SET " .. table.concat(fields, ", ") .. " WHERE id = ?"
    local ok, err = self.db:execute(sql, params)
    if not ok then
        return false, err
    end

    return self:get_by_id(id)
end

--- 删除邮件
function MailDAO:delete(id)
    local sql = "DELETE FROM mails WHERE id = ?"
    return self.db:execute(sql, { id })
end

--- 标记为已读
function MailDAO:mark_read(id)
    return self:update(id, { is_read = true })
end

--- 标记为未读
function MailDAO:mark_unread(id)
    return self:update(id, { is_read = false })
end

--- 标记为已删除
function MailDAO:mark_deleted(id)
    return self:update(id, { is_deleted = true })
end

--- 切换星标
function MailDAO:toggle_starred(id)
    local mail = self:get_by_id(id)
    if not mail then
        return false, "Mail not found"
    end
    return self:update(id, { is_starred = not mail.is_starred })
end

-- ============================================
-- 查询操作
-- ============================================

--- 获取文件夹中的邮件列表
function MailDAO:get_by_folder(folder_id, options)
    options = options or {}
    local limit = options.limit or 50
    local offset = options.offset or 0
    local order = options.order or "date DESC"

    local sql = string.format(
        "SELECT * FROM mails WHERE folder_id = ? ORDER BY %s LIMIT ? OFFSET ?",
        order
    )
    return self.db:query(sql, { folder_id, limit, offset })
end

--- 获取线程中的邮件
function MailDAO:get_thread(thread_id)
    local sql = "SELECT * FROM mails WHERE thread_id = ? ORDER BY date ASC"
    return self.db:query(sql, { thread_id })
end

--- 搜索邮件
function MailDAO:search(query, options)
    options = options or {}
    local account_id = options.account_id
    local folder_id = options.folder_id
    local limit = options.limit or 50
    local offset = options.offset or 0

    local conditions = { "1=1" }
    local params = {}

    if account_id then
        table.insert(conditions, "account_id = ?")
        table.insert(params, account_id)
    end

    if folder_id then
        table.insert(conditions, "folder_id = ?")
        table.insert(params, folder_id)
    end

    if query then
        local search_term = "%" .. query .. "%"
        table.insert(conditions, "(subject LIKE ? OR sender LIKE ? OR recipients LIKE ? OR snippet LIKE ?)")
        table.insert(params, search_term)
        table.insert(params, search_term)
        table.insert(params, search_term)
        table.insert(params, search_term)
    end

    local sql = string.format(
        "SELECT * FROM mails WHERE %s ORDER BY date DESC LIMIT ? OFFSET ?",
        table.concat(conditions, " AND ")
    )
    table.insert(params, limit)
    table.insert(params, offset)

    return self.db:query(sql, params)
end

--- 统计文件夹邮件数
function MailDAO:count_by_folder(folder_id)
    local sql = "SELECT COUNT(*) as count FROM mails WHERE folder_id = ? AND is_deleted = 0"
    local result = self.db:query_one(sql, { folder_id })
    return result and result.count or 0
end

--- 统计未读邮件数
function MailDAO:count_unread(account_id)
    local sql = "SELECT COUNT(*) as count FROM mails WHERE account_id = ? AND is_read = 0 AND is_deleted = 0"
    local result = self.db:query_one(sql, { account_id })
    return result and result.count or 0
end

--- 统计文件夹未读邮件数
function MailDAO:count_folder_unread(folder_id)
    local sql = "SELECT COUNT(*) as count FROM mails WHERE folder_id = ? AND is_read = 0 AND is_deleted = 0"
    local result = self.db:query_one(sql, { folder_id })
    return result and result.count or 0
end

--- 获取带附件的邮件
function MailDAO:get_with_attachments(folder_id, options)
    options = options or {}
    local limit = options.limit or 50
    local offset = options.offset or 0

    local sql = "SELECT * FROM mails WHERE folder_id = ? AND has_attachments = 1 ORDER BY date DESC LIMIT ? OFFSET ?"
    return self.db:query(sql, { folder_id, limit, offset })
end

--- 获取草稿
function MailDAO:get_drafts(account_id)
    local sql = "SELECT * FROM mails WHERE account_id = ? AND is_draft = 1 ORDER BY updated_at DESC"
    return self.db:query(sql, { account_id })
end

--- 获取已发送邮件
function MailDAO:get_sent(account_id, options)
    options = options or {}
    local limit = options.limit or 50
    local offset = options.offset or 0

    local sql = "SELECT * FROM mails WHERE account_id = ? AND folder_id IN (SELECT id FROM folders WHERE name = 'Sent' OR special_use = 'sent') ORDER BY date DESC LIMIT ? OFFSET ?"
    return self.db:query(sql, { account_id, limit, offset })
end

--- 清理已删除邮件
function MailDAO:purge_deleted(account_id, before_time)
    local sql = "DELETE FROM mails WHERE account_id = ? AND is_deleted = 1 AND updated_at < ?"
    return self.db:execute(sql, { account_id, before_time })
end

--- 批量更新邮件
function MailDAO:batch_update(ids, updates)
    if #ids == 0 then
        return true
    end

    local fields = {}
    local params = {}

    for field, value in pairs(updates) do
        table.insert(fields, field .. " = ?")
        if type(value) == "boolean" then
            value = value and 1 or 0
        end
        table.insert(params, value)
    end

    if #fields == 0 then
        return true
    end

    local placeholders = {}
    for _ in ipairs(ids) do
        table.insert(placeholders, "?")
    end

    local sql = string.format(
        "UPDATE mails SET %s WHERE id IN (%s)",
        table.concat(fields, ", "),
        table.concat(placeholders, ", ")
    )

    for _, id in ipairs(ids) do
        table.insert(params, id)
    end

    return self.db:execute(sql, params)
end

--- 移动邮件到文件夹
function MailDAO:move_to_folder(ids, target_folder_id)
    return self:batch_update(ids, { folder_id = target_folder_id })
end

return _M
