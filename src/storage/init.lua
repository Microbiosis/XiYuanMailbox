---
--- 汐源邮箱数据存储层入口
---

local _M = {
    _VERSION = "2.0.0",
    _NAME = "XiYuan Storage",
}

-- ============================================
-- 子模块
-- ============================================

_M.maildir = require("storage.xiyuan_maildir")
_M.cache = require("storage.xiyuan_cache")
_M.index = require("storage.xiyuan_index")
_M.db = require("storage.xiyuan_db")

-- ============================================
-- 存储管理器
-- ============================================

local StorageManager = {}
StorageManager.__index = StorageManager

_M._manager = nil

--- 创建存储管理器
function _M.create_manager(options)
    local self = setmetatable({}, StorageManager)

    options = options or {}
    options.data_path = options.data_path or "./data"

    self.options = options

    -- Maildir 存储
    self._maildir_root = options.maildir_path or (options.data_path .. "/maildir")

    -- 缓存
    self._cache = nil

    -- 索引
    self._indexer = nil

    -- 数据库
    self._db = nil

    -- 已初始化
    self._initialized = false

    return self
end

--- 获取全局管理器
function _M.get_manager()
    if not _M._manager then
        _M._manager = _M.create_manager()
    end
    return _M._manager
end

--- 初始化存储系统
function StorageManager:initialize(options)
    if self._initialized then
        return true
    end

    options = options or self.options

    -- 初始化 Maildir
    _M.maildir.initialize(self._maildir_root)

    -- 初始化数据库
    self._db = _M.db.init({
        path = (options.data_path or "./data") .. "/xiyuan.db",
    })

    -- 初始化索引
    self._indexer = _M.index.create_mail_indexer(
        (options.data_path or "./data") .. "/index"
    )

    -- 初始化缓存
    self._cache = _M.cache.create({
        name = "storage_cache",
        max_size = 1000,
        default_ttl = 300,
    })

    self._initialized = true
    return true
end

--- 确保已初始化
function StorageManager:ensure_init()
    if not self._initialized then
        self:initialize()
    end
end

-- ============================================
-- 邮件存储访问
-- ============================================

--- 获取 Maildir 根路径
function StorageManager:get_maildir_root()
    return self._maildir_root
end

--- 获取文件夹管理器
function StorageManager:get_folder_manager()
    self:ensure_init()
    return _M.maildir.create_folder_manager(self._maildir_root)
end

--- 获取文件夹
function StorageManager:get_folder(folder_name)
    local manager = self:get_folder_manager()
    return manager:get_folder(folder_name)
end

--- 获取 INBOX
function StorageManager:get_inbox()
    local manager = self:get_folder_manager()
    return manager:get_inbox()
end

--- 列出文件夹
function StorageManager:list_folders(recursive)
    local manager = self:get_folder_manager()
    return manager:list_folders(recursive)
end

--- 创建文件夹
function StorageManager:create_folder(folder_name)
    local manager = self:get_folder_manager()
    return manager:create_folder(folder_name)
end

--- 删除文件夹
function StorageManager:delete_folder(folder_name, recursive)
    local manager = self:get_folder_manager()
    return manager:delete_folder(folder_name, recursive)
end

--- 递送邮件
function StorageManager:deliver_message(raw_message, folder_name)
    folder_name = folder_name or "INBOX"
    return _M.maildir.deliver(self._maildir_root, raw_message, folder_name)
end

--- 获取邮件列表
function StorageManager:list_messages(folder_name)
    return _M.maildir.list_messages(self._maildir_root, folder_name)
end

--- 读取邮件
function StorageManager:read_message(message_path)
    return _M.maildir.read_message(self._maildir_root, message_path)
end

--- 设置邮件标志
function StorageManager:set_message_flags(message_path, flags)
    return _M.maildir.set_flags(self._maildir_root, message_path, flags)
end

--- 删除邮件
function StorageManager:delete_message(message_path)
    return _M.maildir.delete_message(self._maildir_root, message_path)
end

--- 获取文件夹统计
function StorageManager:get_folder_stats(folder_name)
    return _M.maildir.get_stats(self._maildir_root, folder_name)
end

-- ============================================
-- 索引访问
-- ============================================

--- 获取索引器
function StorageManager:get_indexer()
    self:ensure_init()
    return self._indexer
end

--- 索引邮件
function StorageManager:index_message(message)
    local indexer = self:get_indexer()
    return indexer:index_message(message)
end

--- 批量索引
function StorageManager:index_messages(messages)
    local indexer = self:get_indexer()
    return _M.index.index_messages(indexer, messages)
end

--- 搜索邮件
function StorageManager:search_messages(query)
    local indexer = self:get_indexer()
    return indexer:search(query)
end

--- 高级搜索
function StorageManager:advanced_search(params)
    local indexer = self:get_indexer()
    return _M.index.advanced_search(indexer, params)
end

--- 删除索引
function StorageManager:remove_from_index(uid)
    local indexer = self:get_indexer()
    return indexer:remove_message(uid)
end

--- 保存索引
function StorageManager:save_index()
    local indexer = self:get_indexer()
    return indexer:save()
end

--- 加载索引
function StorageManager:load_index()
    local indexer = self:get_indexer()
    return indexer:load()
end

-- ============================================
-- 缓存访问
-- ============================================

--- 获取缓存
function StorageManager:get_cache()
    self:ensure_init()
    return self._cache
end

--- 缓存获取
function StorageManager:cache_get(key)
    local cache = self:get_cache()
    return cache:get(key)
end

--- 缓存设置
function StorageManager:cache_set(key, value, ttl)
    local cache = self:get_cache()
    return cache:set(key, value, ttl)
end

--- 缓存删除
function StorageManager:cache_delete(key)
    local cache = self:get_cache()
    return cache:delete(key)
end

--- 缓存清理
function StorageManager:cache_clear()
    local cache = self:get_cache()
    return cache:clear()
end

-- ============================================
-- 数据库访问
-- ============================================

--- 获取数据库
function StorageManager:get_db()
    self:ensure_init()
    return self._db
end

--- 获取账户 DAO
function StorageManager:get_accounts()
    self:ensure_init()
    return _M.db.get_account_dao()
end

--- 获取联系人 DAO
function StorageManager:get_contacts()
    self:ensure_init()
    return _M.db.get_contact_dao()
end

-- ============================================
-- 统计信息
-- ============================================

--- 获取存储统计
function StorageManager:get_stats()
    self:ensure_init()

    local folder_manager = self:get_folder_manager()
    local folders = folder_manager:list_folders()

    local total_messages = 0
    local total_size = 0

    for _, folder in ipairs(folders) do
        local stats = self:get_folder_stats(folder.name)
        if stats then
            total_messages = total_messages + stats.total
            total_size = total_size + stats.total_size
        end
    end

    return {
        folders = #folders,
        messages = total_messages,
        size = total_size,
        cache = self._cache and self._cache:get_stats() or {},
        index = self._indexer and self._indexer:get_stats() or {},
    }
end

-- ============================================
-- 便捷函数
-- ============================================

--- 初始化存储系统
function _M.initialize(options)
    local manager = _M.get_manager()
    return manager:initialize(options)
end

--- 获取管理器
function _M.manager()
    return _M.get_manager()
end

return _M
