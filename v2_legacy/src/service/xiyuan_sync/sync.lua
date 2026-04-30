---
--- 汐源邮箱同步服务 - 主同步模块
---

local xiyuan_sync_service = {}
local _M = xiyuan_sync_service

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Sync Service"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_mailbox = require("service.xiyuan_mailbox")
local xiyuan_account = require("service.xiyuan_account")
local xiyuan_index = require("storage.xiyuan_index")
local xiyuan_event = require("xiyuan.xiyuan_event")
local xiyuan_log = require("xiyuan.xiyuan_log")
local xiyuan_time = require("xiyuan.xiyuan_utils").time
local xiyuan_thread = require("xiyuan.xiyuan_thread")

-- ============================================
-- 同步状态
-- ============================================

_M.SYNC_STATUS = {
    IDLE = "idle",
    SYNCING = "syncing",
    ERROR = "error",
}

-- ============================================
-- 同步客户端
-- ============================================

local SyncClient = {}
SyncClient.__index = SyncClient

function _M.create_client(account_id)
    local self = setmetatable({}, SyncClient)

    self.account_id = account_id
    self.account = nil
    self.client = nil
    self.status = _M.SYNC_STATUS.IDLE
    self._log = xiyuan_log.get_logger("sync")
    self._folder_service = nil
    self._indexer = nil
    self._last_sync = nil
    self._idle_enabled = false
    self._idle_callback = nil

    return self
end

--- 初始化
function SyncClient:initialize()
    self.account = xiyuan_account.get_account(self.account_id)
    if not self.account then
        return false, "Account not found"
    end

    self.client = xiyuan_mailbox.create_client(self.account_id)
    self._folder_service = xiyuan_mailbox.create_folder_service(self.account_id)
    self._indexer = xiyuan_index.create_mail_indexer()

    return true
end

-- ============================================
-- 连接管理
-- ============================================

function SyncClient:connect()
    if not self.client then
        self:initialize()
    end

    return self.client:connect()
end

function SyncClient:disconnect()
    if self._idle_enabled then
        self:stop_idle()
    end

    if self.client then
        self.client:disconnect()
    end
end

-- ============================================
-- 同步操作
-- ============================================

--- 同步所有文件夹
function SyncClient:sync_all(options)
    options = options or {}

    self._log:info("Starting full sync for account: " .. self.account_id)
    self.status = _M.SYNC_STATUS.SYNCING

    local ok, err = self:connect()
    if not ok then
        self.status = _M.SYNC_STATUS.ERROR
        return false, err
    end

    local stats = {
        folders_synced = 0,
        messages_added = 0,
        messages_updated = 0,
        messages_deleted = 0,
        errors = {},
    }

    -- 加载文件夹
    local folders, folder_err = self._folder_service:load(self.client)
    if not folders then
        self.status = _M.SYNC_STATUS.ERROR
        return false, folder_err
    end

    -- 同步每个文件夹
    for _, folder in ipairs(folders) do
        local folder_stats, folder_sync_err = self:sync_folder(folder.name, options)

        if folder_stats then
            stats.folders_synced = stats.folders_synced + 1
            stats.messages_added = stats.messages_added + folder_stats.added
            stats.messages_updated = stats.messages_updated + folder_stats.updated
            stats.messages_deleted = stats.messages_deleted + folder_stats.deleted
        else
            table.insert(stats.errors, {
                folder = folder.name,
                error = folder_sync_err,
            })
        end
    end

    self._last_sync = xiyuan_time.time()
    self.status = _M.SYNC_STATUS.IDLE

    self._log:info(string.format(
        "Sync completed: %d folders, +%d -%d ~%d",
        stats.folders_synced,
        stats.messages_added,
        stats.messages_deleted,
        stats.messages_updated
    ))

    xiyuan_event.emit("sync:completed", {
        account_id = self.account_id,
        stats = stats,
    })

    return true, stats
end

--- 同步单个文件夹
function SyncClient:sync_folder(folder_name, options)
    options = options or {}

    self._log:debug("Syncing folder: " .. folder_name)

    -- 选择文件夹
    local ok, err = self.client:select_folder(folder_name)
    if not ok then
        return nil, err
    end

    local stats = {
        added = 0,
        updated = 0,
        deleted = 0,
    }

    -- 获取服务器状态
    local status, status_err = self.client:get_folder_status(folder_name)
    if not status then
        return nil, status_err
    end

    -- 获取本地已知的 UIDs
    local local_uids = self:_get_local_uids(folder_name)

    -- 获取服务器所有邮件
    local server_uids = self.client:search("ALL")
    if not server_uids then
        return nil, "Search failed"
    end

    -- 比较并同步
    local server_uid_set = {}
    for _, uid in ipairs(server_uids) do
        server_uid_set[tostring(uid)] = true
    end

    -- 新增和更新的邮件
    for _, uid in ipairs(server_uids) do
        local uid_str = tostring(uid)

        if not local_uids[uid_str] then
            -- 新邮件
            self:_sync_message(uid, folder_name)
            stats.added = stats.added + 1
        elseif options.force_update then
            -- 强制更新
            self:_sync_message(uid, folder_name)
            stats.updated = stats.updated + 1
        end
    end

    -- 删除的邮件（本地有但服务器没有）
    for uid_str, local_data in pairs(local_uids) do
        if not server_uid_set[uid_str] then
            self:_remove_local_message(uid_str, folder_name)
            stats.deleted = stats.deleted + 1
        end
    end

    return stats
end

--- 同步单个邮件
function SyncClient:_sync_message(uid, folder_name)
    local message_data = self.client:get_message(uid)
    if not message_data then
        return false
    end

    -- 解析邮件
    local parser = xiyuan_mailbox.create_parser()
    local message = parser:parse(message_data.raw)

    if message then
        -- 添加元数据
        message.folder = folder_name
        message.account_id = self.account_id

        -- 索引
        self._indexer:index_message(message)

        -- 存储本地副本
        self:_save_local_message(message, message_data.raw, folder_name)
    end

    return true
end

--- 获取本地 UIDs
function SyncClient:_get_local_uids(folder_name)
    -- 从索引获取
    local results = self._indexer:search_by_field("folder", folder_name)
    local uids = {}

    for _, msg in ipairs(results) do
        uids[tostring(msg.uid)] = msg
    end

    return uids
end

--- 保存本地消息
function SyncClient:_save_local_message(message, raw, folder_name)
    -- 使用 Maildir 存储
    local maildir = require("storage.xiyuan_maildir")
    maildir.deliver(self.client.account_id, raw, folder_name)
end

--- 删除本地消息
function SyncClient:_remove_local_message(uid, folder_name)
    self._indexer:remove_message(uid)
end

-- ============================================
-- IDLE 支持
-- ============================================

--- 启动 IDLE
function SyncClient:start_idle(folder_name, callback)
    folder_name = folder_name or "INBOX"

    local ok, err = self.client:idle_start(folder_name, function(data)
        -- 处理 IDLE 响应
        if data.type == "EXISTS" or data.type == "RECENT" then
            -- 新邮件到达
            self:_handle_new_messages(folder_name)
        elseif data.type == "EXPUNGE" then
            -- 邮件被删除
            self:_handle_deleted_messages(folder_name)
        end

        -- 调用用户回调
        if callback then
            callback(data)
        end

        xiyuan_event.emit("mailbox:idle", {
            account_id = self.account_id,
            folder = folder_name,
            data = data,
        })
    end)

    if ok then
        self._idle_enabled = true
        self._idle_folder = folder_name
        self._idle_callback = callback
    end

    return ok, err
end

--- 停止 IDLE
function SyncClient:stop_idle()
    if self.client then
        self.client:idle_stop()
    end
    self._idle_enabled = false
    self._idle_folder = nil
    self._idle_callback = nil
end

function SyncClient:_handle_new_messages(folder_name)
    self:sync_folder(folder_name)
end

function SyncClient:_handle_deleted_messages(folder_name)
    -- 重新同步以更新本地状态
    self:sync_folder(folder_name)
end

-- ============================================
-- 状态
-- ============================================

function SyncClient:get_status()
    return {
        status = self.status,
        last_sync = self._last_sync,
        idle_enabled = self._idle_enabled,
        idle_folder = self._idle_folder,
    }
end

return _M
