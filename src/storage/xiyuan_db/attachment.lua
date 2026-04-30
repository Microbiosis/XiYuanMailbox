---
--- 汐源邮箱数据库 - 附件管理
---

local xiyuan_db_attachment = {}
local _M = xiyuan_db_attachment

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Attachment DAO"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_time = require("xiyuan.xiyuan_utils").time

-- ============================================
-- 附件 DAO
-- ============================================

local AttachmentDAO = {}
AttachmentDAO.__index = AttachmentDAO

--- 创建 AttachmentDAO
function _M.create_dao(db)
    local self = setmetatable({}, AttachmentDAO)
    self.db = db
    return self
end

-- ============================================
-- 附件操作
-- ============================================

--- 创建附件记录
function AttachmentDAO:create(attachment)
    local now = xiyuan_time.time()

    local sql = [[
        INSERT INTO attachments (
            mail_id, filename, content_type, size, disposition,
            content_id, content_location, hash, local_path,
            is_downloaded, downloaded_at, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]]

    local params = {
        attachment.mail_id,
        attachment.filename,
        attachment.content_type or "application/octet-stream",
        attachment.size or 0,
        attachment.disposition,
        attachment.content_id,
        attachment.content_location,
        attachment.hash,
        attachment.local_path,
        attachment.is_downloaded and 1 or 0,
        attachment.downloaded_at,
        now,
    }

    local id, err = self.db:insert(sql, params)
    if not id then
        return nil, err
    end

    return self:get_by_id(id)
end

--- 按 ID 获取附件
function AttachmentDAO:get_by_id(id)
    local sql = "SELECT * FROM attachments WHERE id = ?"
    return self.db:query_one(sql, { id })
end

--- 按邮件获取所有附件
function AttachmentDAO:get_by_mail(mail_id)
    local sql = "SELECT * FROM attachments WHERE mail_id = ? ORDER BY id ASC"
    return self.db:query(sql, { mail_id })
end

--- 更新附件
function AttachmentDAO:update(id, attachment)
    local fields = {}
    local params = {}

    local update_fields = {
        "filename", "content_type", "size", "disposition",
        "content_id", "content_location", "hash", "local_path",
        "is_downloaded", "downloaded_at",
    }

    for _, field in ipairs(update_fields) do
        if attachment[field] ~= nil then
            table.insert(fields, field .. " = ?")
            local value = attachment[field]
            if type(value) == "boolean" then
                value = value and 1 or 0
            end
            table.insert(params, value)
        end
    end

    if #fields == 0 then
        return false, "No fields to update"
    end

    table.insert(params, id)

    local sql = "UPDATE attachments SET " .. table.concat(fields, ", ") .. " WHERE id = ?"
    local ok, err = self.db:execute(sql, params)
    if not ok then
        return false, err
    end

    return self:get_by_id(id)
end

--- 删除附件
function AttachmentDAO:delete(id)
    local sql = "DELETE FROM attachments WHERE id = ?"
    return self.db:execute(sql, { id })
end

--- 标记为已下载
function AttachmentDAO:mark_downloaded(id, local_path)
    local now = xiyuan_time.time()
    local sql = "UPDATE attachments SET is_downloaded = 1, downloaded_at = ?, local_path = ? WHERE id = ?"
    return self.db:execute(sql, { now, local_path, id })
end

--- 获取未下载的附件
function AttachmentDAO:get_undownloaded(mail_id)
    local sql = "SELECT * FROM attachments WHERE mail_id = ? AND is_downloaded = 0"
    return self.db:query(sql, { mail_id })
end

--- 批量创建附件
function AttachmentDAO:batch_create(attachments)
    local results = {}
    for _, attachment in ipairs(attachments) do
        local created, err = self:create(attachment)
        if created then
            table.insert(results, created)
        end
    end
    return results
end

--- 统计邮件附件数
function AttachmentDAO:count_by_mail(mail_id)
    local sql = "SELECT COUNT(*) as count FROM attachments WHERE mail_id = ?"
    local result = self.db:query_one(sql, { mail_id })
    return result and result.count or 0
end

--- 获取附件总大小
function AttachmentDAO:get_total_size(mail_id)
    local sql = "SELECT SUM(size) as total FROM attachments WHERE mail_id = ?"
    local result = self.db:query_one(sql, { mail_id })
    return result and result.total or 0
end

--- 按内容类型统计
function AttachmentDAO:count_by_type(account_id, content_type_pattern)
    local sql = [[
        SELECT content_type, COUNT(*) as count, SUM(size) as total_size
        FROM attachments a
        JOIN mails m ON a.mail_id = m.id
        WHERE m.account_id = ? AND a.content_type LIKE ?
        GROUP BY content_type
    ]]
    return self.db:query(sql, { account_id, "%" .. content_type_pattern .. "%" })
end

--- 清理已删除邮件的附件
function AttachmentDAO:purge_by_deleted_mails()
    local sql = [[
        DELETE FROM attachments
        WHERE mail_id IN (SELECT id FROM mails WHERE is_deleted = 1)
    ]]
    return self.db:execute(sql)
end

return _M
