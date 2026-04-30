---
--- 汐源邮箱数据库 - 文件夹管理
---

local xiyuan_db_folder = {}
local _M = xiyuan_db_folder

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Folder DAO"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_time = require("xiyuan.xiyuan_utils").time

-- ============================================
-- 文件夹类型常量
-- ============================================

_M.SPECIAL_USES = {
    INBOX = "inbox",
    DRAFTS = "drafts",
    SENT = "sent",
    TRASH = "trash",
    JUNK = "junk",
    ARCHIVE = "archive",
    STARRED = "starred",
    IMPORTANT = "important",
    ALL_MAIL = "all_mail",
}

_M.FOLDER_TYPES = {
    SYSTEM = "system",
    USER = "user",
    VIRTUAL = "virtual",
}

-- ============================================
-- 文件夹 DAO
-- ============================================

local FolderDAO = {}
FolderDAO.__index = FolderDAO

--- 创建 FolderDAO
function _M.create_dao(db)
    local self = setmetatable({}, FolderDAO)
    self.db = db
    return self
end

-- ============================================
-- 文件夹操作
-- ============================================

--- 创建文件夹
function FolderDAO:create(folder)
    local now = xiyuan_time.time()

    -- 检查是否已存在
    local existing = self:get_by_path(folder.account_id, folder.path)
    if existing then
        return existing
    end

    local sql = [[
        INSERT INTO folders (
            account_id, parent_id, name, path, delimiter,
            special_use, folder_type, visible, subscribed,
            total_messages, unread_messages, recent_messages, next_uid,
            highest_modseq, journal, last_sync,
            created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]]

    local params = {
        folder.account_id,
        folder.parent_id,
        folder.name,
        folder.path,
        folder.delimiter or "/",
        folder.special_use,
        folder.folder_type or _M.FOLDER_TYPES.USER,
        folder.visible and 1 or 1,
        folder.subscribed and 1 or 1,
        folder.total_messages or 0,
        folder.unread_messages or 0,
        folder.recent_messages or 0,
        folder.next_uid or 1,
        folder.highest_modseq or 0,
        folder.journal and 1 or 0,
        folder.last_sync,
        now,
        now,
    }

    local id, err = self.db:insert(sql, params)
    if not id then
        return nil, err
    end

    return self:get_by_id(id)
end

--- 按 ID 获取文件夹
function FolderDAO:get_by_id(id)
    local sql = "SELECT * FROM folders WHERE id = ?"
    return self.db:query_one(sql, { id })
end

--- 按路径获取文件夹
function FolderDAO:get_by_path(account_id, path)
    local sql = "SELECT * FROM folders WHERE account_id = ? AND path = ?"
    return self.db:query_one(sql, { account_id, path })
end

--- 按名称获取文件夹（同级目录）
function FolderDAO:get_by_name(account_id, parent_id, name)
    local sql = "SELECT * FROM folders WHERE account_id = ? AND parent_id = ? AND name = ?"
    return self.db:query_one(sql, { account_id, parent_id or 0, name })
end

--- 更新文件夹
function FolderDAO:update(id, folder)
    local now = xiyuan_time.time()

    local fields = {}
    local params = {}

    local update_fields = {
        "parent_id", "name", "path", "delimiter",
        "special_use", "folder_type", "visible", "subscribed",
        "total_messages", "unread_messages", "recent_messages", "next_uid",
        "highest_modseq", "journal", "last_sync",
    }

    for _, field in ipairs(update_fields) do
        if folder[field] ~= nil then
            table.insert(fields, field .. " = ?")
            local value = folder[field]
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

    local sql = "UPDATE folders SET " .. table.concat(fields, ", ") .. " WHERE id = ?"
    local ok, err = self.db:execute(sql, params)
    if not ok then
        return false, err
    end

    return self:get_by_id(id)
end

--- 删除文件夹
function FolderDAO:delete(id)
    -- 先删除所有子文件夹
    local children = self:get_children(id)
    for _, child in ipairs(children) do
        self:delete(child.id)
    end

    local sql = "DELETE FROM folders WHERE id = ?"
    return self.db:execute(sql, { id })
end

--- 重命名文件夹
function FolderDAO:rename(id, new_name)
    local folder = self:get_by_id(id)
    if not folder then
        return false, "Folder not found"
    end

    -- 计算新路径
    local parent_path = ""
    if folder.parent_id and folder.parent_id > 0 then
        local parent = self:get_by_id(folder.parent_id)
        if parent then
            parent_path = parent.path
        end
    end
    local new_path = parent_path .. folder.delimiter .. new_name

    return self:update(id, { name = new_name, path = new_path })
end

-- ============================================
-- 查询操作
-- ============================================

--- 获取账户的所有文件夹
function FolderDAO:get_all(account_id, options)
    options = options or {}
    local include_hidden = options.include_hidden or false

    local sql
    if include_hidden then
        sql = "SELECT * FROM folders WHERE account_id = ? ORDER BY path ASC"
        return self.db:query(sql, { account_id })
    else
        sql = "SELECT * FROM folders WHERE account_id = ? AND visible = 1 ORDER BY path ASC"
        return self.db:query(sql, { account_id })
    end
end

--- 获取顶级文件夹
function FolderDAO:get_root_folders(account_id)
    local sql = "SELECT * FROM folders WHERE account_id = ? AND parent_id IS NULL ORDER BY name ASC"
    return self.db:query(sql, { account_id })
end

--- 获取子文件夹
function FolderDAO:get_children(parent_id)
    local sql = "SELECT * FROM folders WHERE parent_id = ? ORDER BY name ASC"
    return self.db:query(sql, { parent_id })
end

--- 获取特殊用途文件夹
function FolderDAO:get_special_folder(account_id, special_use)
    local sql = "SELECT * FROM folders WHERE account_id = ? AND special_use = ? LIMIT 1"
    return self.db:query_one(sql, { account_id, special_use })
end

--- 获取所有特殊文件夹
function FolderDAO:get_special_folders(account_id)
    local sql = "SELECT * FROM folders WHERE account_id = ? AND special_use IS NOT NULL ORDER BY special_use ASC"
    return self.db:query(sql, { account_id })
end

--- 获取订阅的文件夹
function FolderDAO:get_subscribed(account_id)
    local sql = "SELECT * FROM folders WHERE account_id = ? AND subscribed = 1 ORDER BY path ASC"
    return self.db:query(sql, { account_id })
end

--- 搜索文件夹
function FolderDAO:search(account_id, query)
    local sql = "SELECT * FROM folders WHERE account_id = ? AND name LIKE ? ORDER BY path ASC"
    local pattern = "%" .. query .. "%"
    return self.db:query(sql, { account_id, pattern })
end

--- 统计账户文件夹数
function FolderDAO:count(account_id)
    local sql = "SELECT COUNT(*) as count FROM folders WHERE account_id = ?"
    local result = self.db:query_one(sql, { account_id })
    return result and result.count or 0
end

-- ============================================
-- 同步操作
-- ============================================

--- 更新同步状态
function FolderDAO:update_sync_status(id, status)
    local updates = {
        total_messages = status.total_messages,
        unread_messages = status.unread_messages,
        recent_messages = status.recent_messages,
        next_uid = status.next_uid,
        highest_modseq = status.highest_modseq,
        last_sync = xiyuan_time.time(),
    }
    return self:update(id, updates)
end

--- 更新未读计数
function FolderDAO:update_unread_count(id, unread_count)
    return self:update(id, { unread_messages = unread_count })
end

--- 递增/递减未读计数
function FolderDAO:increment_unread(id, delta)
    delta = delta or 1
    local folder = self:get_by_id(id)
    if not folder then
        return false, "Folder not found"
    end

    local new_count = math.max(0, (folder.unread_messages or 0) + delta)
    return self:update(id, { unread_messages = new_count })
end

--- 批量创建文件夹
function FolderDAO:batch_create(folders)
    local results = {}
    for _, folder in ipairs(folders) do
        local created, err = self:create(folder)
        if created then
            table.insert(results, created)
        end
    end
    return results
end

--- 同步文件夹列表
function FolderDAO:sync(account_id, server_folders)
    local existing = self:get_all(account_id)
    local existing_paths = {}
    for _, f in ipairs(existing) do
        existing_paths[f.path] = f
    end

    local created = {}
    local updated = {}
    local deleted = {}

    for _, server_folder in ipairs(server_folders) do
        server_folder.account_id = account_id

        if existing_paths[server_folder.path] then
            -- 更新已存在的文件夹
            local existing_folder = existing_paths[server_folder.path]
            self:update(existing_folder.id, server_folder)
            table.insert(updated, existing_folder.id)
        else
            -- 创建新文件夹
            local new_folder, err = self:create(server_folder)
            if new_folder then
                table.insert(created, new_folder.id)
            end
        end
        existing_paths[server_folder.path] = nil
    end

    -- 删除服务器上不再存在的文件夹
    for path, folder in pairs(existing_paths) do
        if folder.folder_type ~= _M.FOLDER_TYPES.SYSTEM then
            self:delete(folder.id)
            table.insert(deleted, folder.id)
        end
    end

    return {
        created = created,
        updated = updated,
        deleted = deleted,
    }
end

--- 订阅文件夹
function FolderDAO:subscribe(id)
    return self:update(id, { subscribed = true })
end

--- 取消订阅文件夹
function FolderDAO:unsubscribe(id)
    return self:update(id, { subscribed = false })
end

--- 切换可见性
function FolderDAO:toggle_visible(id)
    local folder = self:get_by_id(id)
    if not folder then
        return false, "Folder not found"
    end
    return self:update(id, { visible = not folder.visible })
end

return _M
