---
--- 汐源邮箱 Maildir 文件夹管理
--- 支持 Maildir++ 扩展规范
---

local xiyuan_maildir_folder = {}
local _M = xiyuan_maildir_folder

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Maildir Folder"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_path = require("xiyuan.xiyuan_utils").path
local xiyuan_string = require("xiyuan.xiyuan_utils").string

-- ============================================
-- 常量定义
-- ============================================

-- 特殊文件夹
_M.SPECIAL_FOLDERS = {
    INBOX = "INBOX",
    DRAFTS = "Drafts",
    SENT = "Sent",
    TRASH = "Trash",
    SPAM = "Spam",
    STARRED = "Starred",
    ARCHIVE = "Archive",
    ALL_MAIL = "All Mail",
}

-- 文件夹类型
_M.FOLDER_TYPES = {
    INBOX = "inbox",        -- 收件箱
    SENT = "sent",          -- 已发送
    DRAFT = "draft",        -- 草稿
    TRASH = "trash",        -- 垃圾箱
    JUNK = "junk",          -- 垃圾邮件
    ARCHIVE = "archive",    -- 归档
    NORMAL = "normal",      -- 普通文件夹
}

-- 特殊文件夹映射
_M.SPECIAL_MAPPING = {
    -- IMAP 到 Maildir 的映射
    INBOX = { name = "INBOX", path = "INBOX", type = "inbox" },
    [".Drafts"] = { name = "Drafts", path = ".Drafts", type = "draft" },
    [".Sent"] = { name = "Sent", path = ".Sent", type = "sent" },
    [".Trash"] = { name = "Trash", path = ".Trash", type = "trash" },
    [".Spam"] = { name = "Spam", path = ".Spam", type = "junk" },
    [".Archive"] = { name = "Archive", path = ".Archive", type = "archive" },
}

-- ============================================
-- MaildirFolder 类
-- ============================================

local MaildirFolder = {}
MaildirFolder.__index = MaildirFolder

--- 创建 MaildirFolder 实例
function _M.create_folder(root_path, folder_path)
    local self = setmetatable({}, MaildirFolder)

    self.root_path = xiyuan_path.normalize(root_path)
    self.folder_path = folder_path or "INBOX"
    self._store = nil

    return self
end

--- 获取完整路径
function MaildirFolder:get_full_path()
    if self.folder_path == "INBOX" then
        return self.root_path
    end

    -- Maildir++ 使用点号分隔文件夹
    -- 转换为文件系统路径
    local folder_dir = self.folder_path:gsub("%.", "/")

    -- Maildir++ 根目录通常是 .maildir
    return xiyuan_path.join(self.root_path, ".Maildir", folder_dir)
end

--- 获取 Store 实例
function MaildirFolder:get_store()
    if not self._store then
        local xiyuan_maildir = require("storage.xiyuan_maildir.store")
        self._store = xiyuan_maildir.create_store(self:get_full_path())
    end
    return self._store
end

--- 获取显示名称
function MaildirFolder:get_display_name()
    if self.folder_path == "INBOX" then
        return "INBOX"
    end

    -- 移除点号前缀
    local name = self.folder_path:gsub("^%.", "")
    return name
end

--- 检查是否存在
function MaildirFolder:exists()
    return xiyuan_path.exists(self:get_full_path())
end

--- 创建文件夹
function MaildirFolder:create()
    local full_path = self:get_full_path()

    if xiyuan_path.exists(full_path) then
        return false, "Folder already exists"
    end

    -- 创建目录结构
    local ok, err = xiyuan_path.mkdir(full_path)
    if not ok then
        return false, err
    end

    -- 创建 Maildir 子目录
    for _, subdir in ipairs({"new", "cur", "tmp"}) do
        local subdir_path = xiyuan_path.join(full_path, subdir)
        ok, err = xiyuan_path.mkdir(subdir_path)
        if not ok then
            return false, "Failed to create " .. subdir .. ": " .. err
        end
    end

    return true
end

--- 删除文件夹
function MaildirFolder:delete(recursive)
    local full_path = self:get_full_path()

    if not xiyuan_path.exists(full_path) then
        return false, "Folder does not exist"
    end

    if recursive then
        return xiyuan_path.remove(full_path, true)
    else
        -- 检查是否为空
        local files, err = xiyuan_path.list_dir(full_path)
        if err then
            return false, err
        end

        local has_content = false
        for _, f in ipairs(files) do
            if f.name ~= "." and f.name ~= ".." then
                has_content = true
                break
            end
        end

        if has_content then
            return false, "Folder is not empty"
        end

        return xiyuan_path.remove(full_path)
    end
end

--- 重命名文件夹
function MaildirFolder:rename(new_path)
    local old_path = self:get_full_path()
    local new_full_path

    if new_path == "INBOX" then
        new_full_path = self.root_path
    else
        local folder_dir = new_path:gsub("%.", "/")
        new_full_path = xiyuan_path.join(self.root_path, ".Maildir", folder_dir)
    end

    if xiyuan_path.exists(new_full_path) then
        return false, "Target folder already exists"
    end

    local ok, err = xiyuan_path.move(old_path, new_full_path)
    if ok then
        self.folder_path = new_path
    end

    return ok, err
end

--- 获取邮件列表
function MaildirFolder:list_messages(subdir)
    local store = self:get_store()
    return store:list_messages(subdir)
end

--- 获取所有邮件
function MaildirFolder:list_all_messages()
    local store = self:get_store()
    return store:list_all_messages()
end

--- 获取统计信息
function MaildirFolder:get_stats()
    local store = self:get_store()
    return store:get_stats()
end

--- 获取文件夹信息
function MaildirFolder:get_info()
    local full_path = self:get_full_path()
    local stat = xiyuan_path.stat(full_path)

    return {
        name = self.folder_path,
        display_name = self:get_display_name(),
        path = full_path,
        exists = xiyuan_path.exists(full_path),
        type = self:_detect_folder_type(),
        mtime = stat and stat.mtime or nil,
    }
end

--- 检测文件夹类型
function MaildirFolder:_detect_folder_type()
    if self.folder_path == "INBOX" then
        return _M.FOLDER_TYPES.INBOX
    end

    for imap_path, info in pairs(_M.SPECIAL_MAPPING) do
        if self.folder_path == imap_path or self.folder_path == info.name then
            return info.type
        end
    end

    return _M.FOLDER_TYPES.NORMAL
end

-- ============================================
-- MaildirFolderManager 类
-- ============================================

local MaildirFolderManager = {}
MaildirFolderManager.__index = MaildirFolderManager

--- 创建文件夹管理器
function _M.create_manager(root_path)
    local self = setmetatable({}, MaildirFolderManager)

    self.root_path = xiyuan_path.normalize(root_path)

    return self
end

--- 获取文件夹实例
function MaildirFolderManager:get_folder(folder_path)
    return _M.create_folder(self.root_path, folder_path)
end

--- 获取 INBOX
function MaildirFolderManager:get_inbox()
    return self:get_folder("INBOX")
end

--- 列出所有文件夹
function MaildirFolderManager:list_folders(recursive)
    local folders = {}

    -- 添加 INBOX
    local inbox = self:get_inbox()
    if inbox:exists() then
        table.insert(folders, inbox:get_info())
    end

    -- 扫描 Maildir++ 目录
    local maildir_path = xiyuan_path.join(self.root_path, ".Maildir")
    if xiyuan_path.exists(maildir_path) then
        self:_scan_folders(maildir_path, "", folders, recursive)
    end

    return folders
end

--- 递归扫描文件夹
function MaildirFolderManager:_scan_folders(base_path, prefix, folders, recursive)
    local entries, err = xiyuan_path.list_dir(base_path)
    if not entries then
        return
    end

    for _, entry in ipairs(entries) do
        if entry.name == "." or entry.name == ".." then
            -- 跳过
        elseif entry.name == "new" or entry.name == "cur" or entry.name == "tmp" then
            -- Maildir 子目录，跳过
        elseif entry.type == "directory" then
            local folder_name
            if prefix == "" then
                folder_name = "." .. entry.name
            else
                folder_name = prefix .. "." .. entry.name
            end

            local folder = self:get_folder(folder_name)
            if folder:exists() then
                table.insert(folders, folder:get_info())

                if recursive then
                    self:_scan_folders(
                        xiyuan_path.join(base_path, entry.name),
                        folder_name,
                        folders,
                        true
                    )
                end
            end
        end
    end
end

--- 创建文件夹
function MaildirFolderManager:create_folder(folder_path)
    local folder = self:get_folder(folder_path)
    return folder:create()
end

--- 删除文件夹
function MaildirFolderManager:delete_folder(folder_path, recursive)
    local folder = self:get_folder(folder_path)
    return folder:delete(recursive)
end

--- 重命名文件夹
function MaildirFolderManager:rename_folder(old_path, new_path)
    local folder = self:get_folder(old_path)
    return folder:rename(new_path)
end

--- 初始化默认文件夹结构
function MaildirFolderManager:initialize_defaults()
    local defaults = {
        _M.SPECIAL_FOLDERS.DRAFTS,
        _M.SPECIAL_FOLDERS.SENT,
        _M.SPECIAL_FOLDERS.TRASH,
        _M.SPECIAL_FOLDERS.SPAM,
        _M.SPECIAL_FOLDERS.ARCHIVE,
    }

    local created = {}
    for _, folder_name in ipairs(defaults) do
        local folder = self:get_folder(folder_name)
        if not folder:exists() then
            local ok, err = folder:create()
            if ok then
                table.insert(created, folder_name)
            end
        end
    end

    return created
end

--- 检查是否是特殊文件夹
function MaildirFolderManager:is_special_folder(folder_path)
    for _, name in pairs(_M.SPECIAL_FOLDERS) do
        if folder_path == name or folder_path == "." .. name then
            return true
        end
    end
    return folder_path == "INBOX"
end

--- 获取特殊文件夹路径
function MaildirFolderManager:get_special_folder(folder_type)
    for imap_path, info in pairs(_M.SPECIAL_MAPPING) do
        if info.type == folder_type then
            return self:get_folder(imap_path)
        end
    end
    return nil
end

return _M
