---
--- 汐源邮箱邮箱服务 - 文件夹服务
--- 文件夹管理、特殊文件夹映射等
---

local xiyuan_folder_service = {}
local _M = xiyuan_folder_service

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Folder Service"

-- ============================================
-- 特殊文件夹定义
-- ============================================

_M.SPECIAL_FOLDERS = {
    INBOX = {
        name = "INBOX",
        display_name = "收件箱",
        icon = "inbox",
        type = "inbox",
        can_delete = false,
        can_rename = false,
    },

    DRAFTS = {
        name = "[Gmail]/Drafts",
        alt_names = {"Drafts", "草稿箱"},
        display_name = "草稿箱",
        icon = "draft",
        type = "draft",
        can_delete = false,
    },

    SENT = {
        name = "[Gmail]/Sent Mail",
        alt_names = {"Sent", "已发送", "发件箱"},
        display_name = "已发送",
        icon = "sent",
        type = "sent",
        can_delete = false,
    },

    TRASH = {
        name = "[Gmail]/Trash",
        alt_names = {"Trash", "Bin", "已删除", "垃圾箱"},
        display_name = "垃圾箱",
        icon = "trash",
        type = "trash",
        can_delete = false,
    },

    SPAM = {
        name = "[Gmail]/Spam",
        alt_names = {"Spam", "Junk", "垃圾邮件"},
        display_name = "垃圾邮件",
        icon = "spam",
        type = "junk",
        can_delete = false,
    },

    ARCHIVE = {
        name = "[Gmail]/All Mail",
        alt_names = {"Archive", "All Mail", "所有邮件", "归档"},
        display_name = "所有邮件",
        icon = "archive",
        type = "archive",
    },

    STARRED = {
        name = "[Gmail]/Starred",
        alt_names = {"Starred", "已加星标"},
        display_name = "已加星标",
        icon = "star",
        type = "starred",
        is_virtual = true,
    },

    IMPORTANT = {
        name = "[Gmail]/Important",
        alt_names = {"Important"},
        display_name = "重要邮件",
        icon = "important",
        type = "important",
        is_virtual = true,
    },
}

-- ============================================
-- 文件夹类
-- ============================================

local Folder = {}
Folder.__index = Folder

function Folder.create(data)
    return setmetatable(data or {}, Folder)
end

--- 获取显示名称
function Folder:get_display_name()
    if self.display_name then
        return self.display_name
    end

    -- 移除命名空间前缀
    local name = self.name
    if name:match("^%[.+%]/") then
        name = name:match("^%[.+%]/(.+)$")
    end

    return name
end

--- 检查是否是特殊文件夹
function Folder:is_special()
    return self.special_type ~= nil
end

--- 获取图标
function Folder:get_icon()
    return self.icon or "folder"
end

--- 获取未读数
function Folder:get_unread_count()
    return self.unread or 0
end

--- 获取邮件总数
function Folder:get_total_count()
    return self.total or 0
end

-- ============================================
-- 文件夹服务
-- ============================================

local FolderService = {}
FolderService.__index = FolderService

function _M.create_service(account_id)
    local self = setmetatable({}, FolderService)

    self.account_id = account_id
    self._folders = {}
    self._special_mapping = {}

    return self
end

--- 加载文件夹列表
function FolderService:load(client)
    self._folders = {}
    self._special_mapping = {}

    local folders, err = client:list_folders()
    if not folders then
        return nil, err
    end

    for _, folder_data in ipairs(folders) do
        local folder = Folder.create(folder_data)

        -- 检测特殊文件夹
        local special = self:_detect_special_folder(folder)
        if special then
            folder.special_type = special.type
            folder.display_name = special.display_name
            folder.icon = special.icon
            folder.can_delete = special.can_delete
            folder.can_rename = special.can_rename
            self._special_mapping[special.type] = folder
        end

        table.insert(self._folders, folder)
    end

    return self._folders
end

--- 检测特殊文件夹
function FolderService:_detect_special_folder(folder)
    local name = folder.name
    local upper_name = name:upper()

    for type_name, special in pairs(_M.SPECIAL_FOLDERS) do
        -- 检查主名称
        if upper_name == special.name:upper() then
            return special
        end

        -- 检查备用名称
        if special.alt_names then
            for _, alt in ipairs(special.alt_names) do
                if upper_name == alt:upper() then
                    return special
                end
            end
        end
    end

    return nil
end

--- 获取所有文件夹
function FolderService:get_all()
    return self._folders
end

--- 获取文件夹
function FolderService:get(name)
    for _, folder in ipairs(self._folders) do
        if folder.name == name then
            return folder
        end
    end
    return nil
end

--- 按类型获取特殊文件夹
function FolderService:get_special(type)
    return self._special_mapping[type]
end

--- 获取 INBOX
function FolderService:get_inbox()
    return self:get_special("inbox")
end

--- 获取已发送
function FolderService:get_sent()
    return self:get_special("sent")
end

--- 获取草稿箱
function FolderService:get_drafts()
    return self:get_special("draft")
end

--- 获取垃圾箱
function FolderService:get_trash()
    return self:get_special("trash")
end

--- 获取垃圾邮件
function FolderService:get_spam()
    return self:get_special("junk")
end

--- 获取星标
function FolderService:get_starred()
    return self:get_special("starred")
end

--- 获取归档
function FolderService:get_archive()
    return self:get_special("archive")
end

--- 获取用户文件夹（排除特殊文件夹）
function FolderService:get_user_folders()
    local folders = {}
    for _, folder in ipairs(self._folders) do
        if not folder.special_type then
            table.insert(folders, folder)
        end
    end
    return folders
end

--- 创建文件夹
function FolderService:create(name, client)
    if not client then
        return false, "Client required"
    end

    local ok, err = client:create_folder(name)
    if not ok then
        return false, err
    end

    -- 重新加载
    self:load(client)

    return true
end

--- 删除文件夹
function FolderService:delete(name, client)
    local folder = self:get(name)
    if not folder then
        return false, "Folder not found"
    end

    if folder.special_type then
        return false, "Cannot delete special folder"
    end

    if folder.can_delete == false then
        return false, "Cannot delete this folder"
    end

    if not client then
        return false, "Client required"
    end

    local ok, err = client:delete_folder(name)
    if ok then
        -- 从列表移除
        for i, f in ipairs(self._folders) do
            if f.name == name then
                table.remove(self._folders, i)
                break
            end
        end
    end

    return ok, err
end

--- 重命名文件夹
function FolderService:rename(old_name, new_name, client)
    local folder = self:get(old_name)
    if not folder then
        return false, "Folder not found"
    end

    if folder.special_type then
        return false, "Cannot rename special folder"
    end

    if folder.can_rename == false then
        return false, "Cannot rename this folder"
    end

    if not client then
        return false, "Client required"
    end

    local ok, err = client:rename_folder(old_name, new_name)
    if ok then
        -- 更新列表
        folder.name = new_name
    end

    return ok, err
end

--- 订阅/取消订阅
function FolderService:subscribe(name, subscribe, client)
    if not client then
        return false, "Client required"
    end

    if subscribe then
        return client._imap:subscribe(name)
    else
        return client._imap:unsubscribe(name)
    end
end

--- 获取文件夹树
function FolderService:get_tree()
    local tree = {
        {
            name = "收件箱",
            icon = "inbox",
            children = {},
        },
        {
            name = "用户文件夹",
            icon = "folder",
            children = {},
        },
    }

    for _, folder in ipairs(self._folders) do
        if folder.special_type == "inbox" then
            tree[1].children = {folder}
        elseif folder.special_type then
            -- 其他特殊文件夹
        else
            table.insert(tree[2].children, folder)
        end
    end

    return tree
end

-- ============================================
-- 文件夹统计
-- ============================================

--- 更新文件夹统计
function FolderService:update_stats(client)
    for _, folder in ipairs(self._folders) do
        local status, err = client:get_folder_status(folder.name)
        if status then
            folder.total = status.messages or 0
            folder.unread = status.unseen or 0
            folder.recent = status.recent or 0
        end
    end
end

--- 获取总未读数
function FolderService:get_total_unread()
    local total = 0
    for _, folder in ipairs(self._folders) do
        total = total + (folder.unread or 0)
    end
    return total
end

return _M
