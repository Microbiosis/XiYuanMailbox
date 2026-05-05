---
--- 汐源邮箱 Maildir 存储模块入口
--- 符合 Maildir/Maildir++ 规范
---

local _M = {
    _VERSION = "2.0.0",
    _NAME = "XiYuan Maildir",
}

-- ============================================
-- 子模块
-- ============================================

_M.store = require("storage.xiyuan_maildir.store")
_M.folder = require("storage.xiyuan_maildir.folder")
_M.lock = require("storage.xiyuan_maildir.lock")

-- ============================================
-- 常量导出
-- ============================================

_M.SUBDIRS = _M.store.SUBDIRS
_M.FLAGS = _M.store.FLAGS
_M.FLAG_ALIASES = _M.store.FLAG_ALIASES
_M.SPECIAL_FOLDERS = _M.folder.SPECIAL_FOLDERS
_M.FOLDER_TYPES = _M.folder.FOLDER_TYPES
_M.LOCK_TYPES = _M.lock.LOCK_TYPES

-- ============================================
-- 便捷函数
-- ============================================

--- 创建邮件存储实例
function _M.create_store(root_path)
    return _M.store.create_store(root_path)
end

--- 创建文件夹管理器
function _M.create_folder_manager(root_path)
    return _M.folder.create_manager(root_path)
end

--- 创建锁
function _M.create_lock(lock_path, options)
    return _M.lock.create(lock_path, options)
end

--- 创建锁并执行（自动释放）
function _M.with_lock(lock_path, func, options)
    return _M.lock.with_lock(lock_path, func, options)
end

-- ============================================
-- 文件名操作
-- ============================================

--- 生成唯一文件名
function _M.generate_unique_id()
    return _M.store.generate_unique_id()
end

--- 生成带标志的文件名
function _M.make_filename(unique_id, flags)
    return _M.store.make_filename(unique_id, flags)
end

--- 解析文件名中的标志
function _M.parse_flags(filename)
    return _M.store.parse_flags(filename)
end

-- ============================================
-- 快速操作
-- ============================================

--- 创建默认 Maildir 目录结构
function _M.initialize(root_path)
    local manager = _M.create_folder_manager(root_path)

    -- 初始化 INBOX
    local inbox = manager:get_inbox()
    if not inbox:exists() then inbox:create() end

    -- 初始化默认文件夹
    manager:initialize_defaults()

    return manager
end

--- 获取文件夹
function _M.get_folder(root_path, folder_name)
    local manager = _M.create_folder_manager(root_path)
    return manager:get_folder(folder_name)
end

--- 列出所有文件夹
function _M.list_folders(root_path, recursive)
    local manager = _M.create_folder_manager(root_path)
    return manager:list_folders(recursive)
end

--- 创建文件夹
function _M.create_folder(root_path, folder_name)
    local manager = _M.create_folder_manager(root_path)
    return manager:create_folder(folder_name)
end

--- 删除文件夹
function _M.delete_folder(root_path, folder_name, recursive)
    local manager = _M.create_folder_manager(root_path)
    return manager:delete_folder(folder_name, recursive)
end

--- 递送邮件
function _M.deliver(root_path, raw_message, folder_name)
    folder_name = folder_name or "INBOX"
    local folder = _M.get_folder(root_path, folder_name)
    local store = folder:get_store()
    return store:deliver(raw_message)
end

--- 获取邮件列表
function _M.list_messages(root_path, folder_name)
    folder_name = folder_name or "INBOX"
    local folder = _M.get_folder(root_path, folder_name)
    return folder:list_all_messages()
end

--- 读取邮件
function _M.read_message(root_path, message_path)
    local folder = _M.get_folder(root_path)
    local store = folder:get_store()
    return store:read_message(message_path)
end

--- 设置邮件标志
function _M.set_flags(root_path, message_path, flags)
    local folder = _M.get_folder(root_path)
    local store = folder:get_store()
    return store:set_flags(message_path, flags)
end

--- 添加邮件标志
function _M.add_flags(root_path, message_path, flags)
    local folder = _M.get_folder(root_path)
    local store = folder:get_store()
    return store:add_flags(message_path, flags)
end

--- 删除邮件
function _M.delete_message(root_path, message_path)
    local folder = _M.get_folder(root_path)
    local store = folder:get_store()
    return store:delete_message(message_path)
end

--- 获取统计信息
function _M.get_stats(root_path, folder_name)
    folder_name = folder_name or "INBOX"
    local folder = _M.get_folder(root_path, folder_name)
    return folder:get_stats()
end

--- 获取文件夹信息
function _M.get_folder_info(root_path, folder_name)
    folder_name = folder_name or "INBOX"
    local folder = _M.get_folder(root_path, folder_name)
    return folder:get_info()
end

return _M
