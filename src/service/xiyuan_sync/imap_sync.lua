--[[
  xiyuan_sync/imap_sync.lua - IMAP 同步

  提供 IMAP 邮件同步功能
]]

local IMAPSync = {}
IMAPSync.__index = IMAPSync

-- 同步状态
local SYNC_STATE = {
    IDLE = "idle",
    SYNCING = "syncing",
    PAUSED = "paused",
    ERROR = "error",
}

-- 创建同步器
function IMAPSync.new(client, account)
    local self = setmetatable({}, IMAPSync)

    self.client = client
    self.account = account

    -- 同步状态
    self.state = SYNC_STATE.IDLE

    -- 已知的 UIDs
    self.local_uids = {}
    self.remote_uids = {}

    -- 变更
    self.added_uids = {}
    self.removed_uids = {}
    self.updated_uids = {}

    -- 同步配置
    self.config = {
        sync_flags = true,
        sync_body = false,
        sync_headers = true,
        include_uids = true,
    }

    -- 回调
    self.on_sync_start = nil
    self.on_sync_complete = nil
    self.on_mail_added = nil
    self.on_mail_removed = nil
    self.on_mail_updated = nil
    self.on_error = nil

    -- 上次同步时间
    self.last_sync_time = nil

    return self
end

-- 设置配置
function IMAPSync:configure(options)
    for key, value in pairs(options) do
        self.config[key] = value
    end
    return self
end

-- 开始同步
function IMAPSync:sync()
    if not self.client then
        return false, "No client"
    end

    if self.state == SYNC_STATE.SYNCING then
        return false, "Already syncing"
    end

    self.state = SYNC_STATE.SYNCING

    -- 触发开始回调
    if self.on_sync_start then
        self.on_sync_start(self)
    end

    -- 收集本地 UID
    self:_load_local_uids()

    -- 获取远程 UID
    local ok, err = self:_fetch_remote_uids()

    if not ok then
        self.state = SYNC_STATE.ERROR
        if self.on_error then
            self.on_error(self, err)
        end
        return false, err
    end

    -- 计算差异
    self:_calculate_changes()

    -- 应用变更
    self:_apply_changes()

    -- 更新状态
    self.state = SYNC_STATE.IDLE
    self.last_sync_time = os.time()

    -- 触发完成回调
    if self.on_sync_complete then
        self.on_sync_complete(self, {
            added = #self.added_uids,
            removed = #self.removed_uids,
            updated = #self.updated_uids,
        })
    end

    return true
end

-- 加载本地 UID
function IMAPSync:_load_local_uids()
    self.local_uids = {}

    -- 从本地存储获取 UID
    local Storage = require("src.storage.xiyuan_storage")
    local storage = Storage.new({
        data_dir = "~/.xiyuan/data/" .. self.account.id,
    })

    local uids = storage:load("mail_uids")

    if uids and type(uids) == "table" then
        self.local_uids = uids
    end
end

-- 获取远程 UID
function IMAPSync:_fetch_remote_uids()
    local Search = require("src.protocol.xiyuan_imap.search")

    -- 使用 SEARCH 获取所有 UID
    local search = Search.new(self.client)
    local uids, err = search:all():execute()

    if err then
        return false, err
    end

    self.remote_uids = {}
    for _, uid in ipairs(uids) do
        self.remote_uids[uid] = true
    end

    return true
end

-- 计算变更
function IMAPSync:_calculate_changes()
    self.added_uids = {}
    self.removed_uids = {}
    self.updated_uids = {}

    -- 新增的邮件（远程有，本地没有）
    for uid in pairs(self.remote_uids) do
        if not self.local_uids[uid] then
            table.insert(self.added_uids, uid)
        end
    end

    -- 删除的邮件（本地有，远程没有）
    for uid in pairs(self.local_uids) do
        if not self.remote_uids[uid] then
            table.insert(self.removed_uids, uid)
        end
    end
end

-- 应用变更
function IMAPSync:_apply_changes()
    -- 处理新增
    for _, uid in ipairs(self.added_uids) do
        if self.on_mail_added then
            self.on_mail_added(self, uid)
        end
    end

    -- 处理删除
    for _, uid in ipairs(self.removed_uids) do
        -- 从本地存储删除
        self:_remove_local_mail(uid)

        if self.on_mail_removed then
            self.on_mail_removed(self, uid)
        end
    end

    -- 保存更新后的 UID 列表
    self:_save_local_uids()
end

-- 移除本地邮件
function IMAPSync:_remove_local_mail(uid)
    self.local_uids[uid] = nil

    -- 删除本地文件
    local Storage = require("src.storage.xiyuan_storage")
    local storage = Storage.new({
        data_dir = "~/.xiyuan/data/" .. self.account.id,
    })

    storage:delete("mail/" .. uid .. ".eml")
end

-- 保存本地 UID
function IMAPSync:_save_local_uids()
    local Storage = require("src.storage.xiyuan_storage")
    local storage = Storage.new({
        data_dir = "~/.xiyuan/data/" .. self.account.id,
    })

    -- 更新本地 UID 列表
    for uid in pairs(self.remote_uids) do
        self.local_uids[uid] = true
    end

    storage:save("mail_uids", self.local_uids)
end

-- 同步单个邮件
function IMAPSync:sync_mail(uid)
    if not self.client then
        return false, "No client"
    end

    local Message = require("src.protocol.xiyuan_imap.message")
    local message = Message.new(self.client, nil, { uid = uid })

    -- 获取邮件内容
    local options = {
        headers = true,
        flags = self.config.sync_flags,
    }

    if self.config.sync_body then
        options.body = true
    end

    local ok, err = message:fetch(options)

    if not ok then
        return false, err
    end

    return message
end

-- 增量同步
function IMAPSync:incremental_sync(since_uidnext)
    if not self.client then
        return false, "No client"
    end

    -- 获取 UIDNEXT 之后的邮件
    local Search = require("src.protocol.xiyuan_imap.search")

    local search = Search.new(self.client)
    local uids, err = search:uid(since_uidnext .. ":*"):execute()

    if err then
        return false, err
    end

    local messages = {}

    for _, uid in ipairs(uids) do
        local message = self:sync_mail(uid)
        if message then
            table.insert(messages, message)
        end
    end

    return messages
end

-- 同步文件夹列表
function IMAPSync:sync_folders()
    if not self.client then
        return nil, "No client"
    end

    local folders = {}

    -- LIST 所有文件夹
    local Command = require("src.protocol.xiyuan_imap.command")
    local cmd = Command.new("LIST", { "", "*" })

    local ok, response = self.client:send_command(cmd)

    if not ok then
        return nil, response
    end

    local Folder = require("src.protocol.xiyuan_imap.folder")
    local parsed = Folder.new(nil, nil):_parse_list_response(response)

    return parsed
end

-- 获取同步状态
function IMAPSync:get_state()
    return {
        state = self.state,
        local_count = #self.local_uids,
        remote_count = #self.remote_uids,
        added = #self.added_uids,
        removed = #self.removed_uids,
        updated = #self.updated_uids,
        last_sync = self.last_sync_time,
    }
end

-- 暂停同步
function IMAPSync:pause()
    self.state = SYNC_STATE.PAUSED
end

-- 恢复同步
function IMAPSync:resume()
    if self.state == SYNC_STATE.PAUSED then
        self.state = SYNC_STATE.IDLE
        return self:sync()
    end
    return false, "Not paused"
end

IMAPSync.STATE = SYNC_STATE

return IMAPSync
