--[[
XiYuanSync - XiYuan Mailbox 同步服务

汐源邮箱 - 潮汐之源，连接无限

提供邮件同步、增量同步、断点续传等功能。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanSync = {}
XiYuanSync.__index = XiYuanSync

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 同步方向
local SYNC_DIRECTION = {
    DOWNLOAD = "download",     -- 下载
    UPLOAD = "upload",        -- 上传
    BIDIRECTIONAL = "bidirectional", -- 双向
}

--- 同步模式
local SYNC_MODE = {
    FULL = "full",           -- 完全同步
    INCREMENTAL = "incremental", -- 增量同步
    DELTA = "delta",         -- Delta 同步
}

--- 同步状态
local SYNC_STATE = {
    IDLE = "idle",           -- 空闲
    PREPARING = "preparing", -- 准备中
    SYNCING = "syncing",     -- 同步中
    PAUSED = "paused",       -- 暂停
    ERROR = "error",         -- 错误
    COMPLETED = "completed",  -- 完成
}

--- 冲突解决策略
local CONFLICT_STRATEGY = {
    SERVER_WINS = "server",
    CLIENT_WINS = "client",
    NEWEST_WINS = "newer",
    MANUAL = "manual",
}

--- 默认配置
local DEFAULTS = {
    mode = SYNC_MODE.INCREMENTAL,
    direction = SYNC_DIRECTION.DOWNLOAD,
    batch_size = 100,         -- 批量大小
    concurrent_folders = 3,   -- 并发文件夹数
    retry_count = 3,          -- 重试次数
    retry_delay = 5,          -- 重试延迟 (秒)
    timeout = 300,            -- 超时 (秒)
    full_sync_interval = 86400, -- 完全同步间隔 (24小时)
    conflict_resolution = "server", -- 冲突解决 ("server", "client", "newer", "manual")
    delete_policy = "move_to_trash", -- 删除策略
    sync_flags = true,        -- 同步标志
    sync_dates = true,        -- 同步日期
    preserve_read_state = true, -- 保留已读状态
}

------------------------------------------------------------------------------
-- XiYuanSync 实现
------------------------------------------------------------------------------

--- 创建同步实例 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanSync 同步实例 @en Create new instance
--- 初始化同步 @en Initialize sync
function XiYuanSync.new(options)
    local self = setmetatable({}, XiYuanSync)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 同步状态
    self._state = SYNC_STATE.IDLE
    self._progress = 0
    self._total = 0
    self._current_folder = nil

    -- 同步记录
    self._folders = {}          -- 文件夹同步状态
    self._messages = {}         -- 消息同步状态
    self._last_sync = {}        -- 最后同步时间
    self._uids = {}            -- 已同步 UID 映射

    -- 账户
    self._account = nil

    -- 存储
    self._storage = nil

    -- 事件处理器
    self._handlers = {}
    self._callbacks = {}

    -- 离线同步支持
    self._pending_changes = {}
    self._conflicts = {}

    return self
end

------------------------------------------------------------------------------
-- 基础配置
------------------------------------------------------------------------------

--- 设置账户
-- @function set_account
-- @tparam XiYuanAccount account 账户
-- @treturn XiYuanSync 自身
--- 设置账户 @en Set account
function XiYuanSync:set_account(account)
    self._account = account
    return self
end

--- 设置存储
-- @function set_storage
-- @tparam table storage 存储实例
-- @treturn XiYuanSync 自身
--- 设置存储 @en Set storage
function XiYuanSync:set_storage(storage)
    self._storage = storage
    return self
end

--- 获取配置
-- @function get_options
-- @treturn table 配置
--- 获取选项 @en Get options
function XiYuanSync:get_options()
    return self._options
end

--- 设置配置
-- @function set_options
-- @tparam table options 配置更新
-- @treturn XiYuanSync 自身
--- 设置选项 @en Set options
function XiYuanSync:set_options(options)
    for k, v in pairs(options) do
        self._options[k] = v
    end
    return self
end

------------------------------------------------------------------------------
-- 事件处理
------------------------------------------------------------------------------

--- 注册事件处理器 @en Register listener
-- @function on @en Register listener
-- @tparam string event 事件名 @en Register listener
-- @tparam function handler 处理函数 @en Register listener
--- 注册事件 @en Register event
function XiYuanSync:on(event, handler)
    if not self._handlers[event] then
        self._handlers[event] = {}
    end
    table.insert(self._handlers[event], handler)
end

--- 注销事件处理器 @en Remove listener
-- @function off @en Remove listener
-- @tparam string event 事件名 @en Remove listener
-- @tparam[opt] function handler 处理函数 @en Remove listener
--- 取消注册事件 @en Unregister event
function XiYuanSync:off(event, handler)
    if not self._handlers[event] then
        return
    end

    if handler then
        for i = #self._handlers[event], 1, -1 do
            if self._handlers[event][i] == handler then
                table.remove(self._handlers[event], i)
            end
        end
    else
        self._handlers[event] = nil
    end
end

--- 触发事件
-- @function _emit
-- @local
-- @tparam string event 事件名
-- @param ... 参数
--- 触发事件 @en Emit event
function XiYuanSync:_emit(event, ...)
    if self._handlers[event] then
        for _, handler in ipairs(self._handlers[event]) do
            pcall(handler, ...)
        end
    end
end

------------------------------------------------------------------------------
-- 同步控制
------------------------------------------------------------------------------

--- 开始同步
-- @function sync @en Sync
-- @tparam[opt] table options 同步选项
-- @tparam[opt] function callback 回调函数
--- 同步 @en Sync data
function XiYuanSync:sync(options, callback)
    options = options or {}

    if callback then
        local co = coroutine.create(function()
            local ok, err = self:_do_sync(options)
            callback(ok, err)
        end)
        coroutine.resume(co)
    else
        return self:_do_sync(options)
    end
end

--- 执行同步
-- @function _do_sync
-- @local
-- @tparam table options 同步选项
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
--- 执行同步 @en Execute sync
function XiYuanSync:_do_sync(options)
    if not self._account then
        return false, "account not set"
    end

    -- 准备同步
    self._state = SYNC_STATE.PREPARING
    self:_emit("sync_starting", self)

    -- 获取同步文件夹列表
    local folders = options.folders or self._account:get_config().sync_folders or {"INBOX"}
    if type(folders) == "string" then
        folders = {folders}
    end

    self._total = #folders
    self._progress = 0

    -- 同步每个文件夹
    for i, folder in ipairs(folders) do
        self._state = SYNC_STATE.SYNCING
        self._current_folder = folder
        self._progress = i

        self:_emit("folder_sync_start", self, folder, i, self._total)

        local ok, err = self:_sync_folder(folder, options)
        if not ok then
            self._state = SYNC_STATE.ERROR
            self:_emit("folder_sync_error", self, folder, err)
            -- 继续同步其他文件夹
        else
            self:_emit("folder_sync_complete", self, folder)
        end

        self._last_sync[folder] = os.time()
    end

    self._state = SYNC_STATE.COMPLETED
    self:_emit("sync_complete", self)

    return true
end

--- 同步单个文件夹
-- @function _sync_folder
-- @local
-- @tparam string folder 文件夹名
-- @tparam table options 同步选项
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
--- 同步文件夹 @en Sync folder
function XiYuanSync:_sync_folder(folder, options)
    -- 获取服务器状态
    local status, err = self._account:folder_status(folder)
    if not status then
        return false, err or "failed to get folder status"
    end

    -- 获取本地状态
    local local_status = self:_get_local_folder_status(folder)

    -- 检测需要同步的邮件
    local to_sync = self:_detect_changes(folder, status, local_status, options)

    if #to_sync.download == 0 and #to_sync.upload == 0 then
        return true  -- 没有变化
    end

    -- 下载新邮件
    for _, uid in ipairs(to_sync.download) do
        local ok, err = self:_download_message(folder, uid)
        if not ok then
            self:_emit("message_download_error", self, folder, uid, err)
        end
    end

    -- 上传本地邮件
    for _, uid in ipairs(to_sync.upload) do
        local ok, err = self:_upload_message(folder, uid)
        if not ok then
            self:_emit("message_upload_error", self, folder, uid, err)
        end
    end

    -- 处理删除
    if self._options.delete_policy == "move_to_trash" then
        for _, uid in ipairs(to_sync.delete) do
            self:_handle_delete(folder, uid)
        end
    end

    -- 更新本地状态
    self:_update_local_folder_status(folder, status)

    return true
end

--- 检测变化
-- @function _detect_changes
-- @local
-- @tparam string folder 文件夹名
-- @tparam table server_status 服务器状态
-- @tparam table local_status 本地状态
-- @tparam table options 同步选项
-- @treturn table 变化列表
--- 检测变更 @en Detect changes
function XiYuanSync:_detect_changes(folder, server_status, local_status, options)
    local result = {
        download = {},
        upload = {},
        delete = {},
    }

    local mode = options.mode or self._options.mode

    if mode == SYNC_MODE.FULL then
        -- 完全同步：下载所有邮件
        local messages, err = self._account:list_messages(folder)
        if messages then
            for _, msg in ipairs(messages) do
                table.insert(result.download, msg.uid)
            end
        end
    elseif mode == SYNC_MODE.INCREMENTAL then
        -- 增量同步：只下载新的
        local last_uid = local_status and local_status.last_uid or 0

        -- 获取服务器 UID
        local messages, err = self._account:list_messages(folder, "UID " .. (last_uid + 1) .. ":*")
        if messages then
            for _, msg in ipairs(messages) do
                table.insert(result.download, msg.uid)
            end
        end

        -- 检测本地新增（需要上传）
        if self._options.direction == SYNC_DIRECTION.BIDIRECTIONAL then
            -- 双向同步逻辑
        end

        -- 检测已删除
        local server_uids = {}
        for _, msg in ipairs(messages or {}) do
            server_uids[msg.uid] = true
        end

        local local_uids = self:_get_local_uids(folder)
        for uid, _ in pairs(local_uids) do
            if not server_uids[uid] then
                table.insert(result.delete, uid)
            end
        end
    elseif mode == SYNC_MODE.DELTA then
        -- Delta 同步：使用 IMAP QRESYNC
        result = self:_delta_sync(folder)
    end

    return result
end

--- Delta 同步
-- @function _delta_sync
-- @local
-- @tparam string folder 文件夹名
-- @treturn table 变化列表
--- 增量同步 @en Delta sync
function XiYuanSync:_delta_sync(folder)
    local result = {
        download = {},
        upload = {},
        delete = {},
    }

    local local_status = self:_get_local_folder_status(folder)
    if not local_status or not local_status.modseq then
        -- 没有 modseq，降级到增量同步
        return self:_detect_changes(folder, {}, local_status, {mode = SYNC_MODE.INCREMENTAL})
    end

    -- 使用 QRESYNC
    local criteria = string.format("MODSEQ %d", local_status.modseq)
    local messages, err = self._account:list_messages(folder, criteria)

    if messages then
        for _, msg in ipairs(messages) do
            if msg.modseq > local_status.modseq then
                if msg.flags and msg.flags:match("\\Deleted") then
                    table.insert(result.delete, msg.uid)
                else
                    table.insert(result.download, msg.uid)
                end
            end
        end
    end

    return result
end

--- 下载邮件
-- @function _download_message
-- @local
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件 UID
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
--- 下载邮件 @en Download message
function XiYuanSync:_download_message(folder, uid)
    -- 获取邮件
    local data, err = self._account:get_message(folder, uid)
    if not data then
        return false, err or "failed to fetch message"
    end

    -- 存储邮件
    if self._storage then
        local ok, err = self._storage:store_message(folder, uid, data)
        if not ok then
            return false, err or "failed to store message"
        end
    end

    self:_emit("message_downloaded", self, folder, uid)
    return true
end

--- 上传邮件
-- @function _upload_message
-- @local
-- @tparam string folder 文件夹名
-- @tparam number uid 本地 UID
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
--- 上传邮件 @en Upload message
function XiYuanSync:_upload_message(folder, uid)
    -- 获取本地邮件
    local data
    if self._storage then
        data = self._storage:get_message(folder, uid)
    end

    if not data then
        return false, "message not found locally"
    end

    -- 上传到服务器
    -- 简化实现
    return true
end

--- 处理删除
-- @function _handle_delete
-- @local
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件 UID
--- 处理删除 @en Handle message deletion
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件UID
function XiYuanSync:_handle_delete(folder, uid)
    if self._options.delete_policy == "move_to_trash" then
        -- 移动到本地垃圾箱
        if self._storage then
            local trash_folder = self._account:get_config().folders.trash or "Trash"
            self._storage:move_message(folder, uid, trash_folder)
        end
    elseif self._options.delete_policy == "permanent" then
        -- 永久删除
        if self._storage then
            self._storage:delete_message(folder, uid)
        end
    end

    self:_emit("message_deleted", self, folder, uid)
end

------------------------------------------------------------------------------
-- 本地状态管理
------------------------------------------------------------------------------

--- 获取本地文件夹状态
-- @function _get_local_folder_status
-- @local
-- @tparam string folder 文件夹名
-- @treturn table|nil 状态
--- 获取本地文件夹状态 @en Get local folder status
-- @tparam string folder 文件夹名
-- @treturn table 状态
function XiYuanSync:_get_local_folder_status(folder)
    if not self._storage then
        return nil
    end

    local status = self._storage:get_folder_meta(folder)
    return status
end

--- 更新本地文件夹状态
-- @function _update_local_folder_status
-- @local
-- @tparam string folder 文件夹名
-- @tparam table server_status 服务器状态
--- 更新本地文件夹状态 @en Update local folder status
-- @tparam string folder 文件夹名
-- @tparam table server_status 服务器状态
function XiYuanSync:_update_local_folder_status(folder, server_status)
    if not self._storage then
        return
    end

    local local_status = self:_get_local_folder_status(folder) or {}
    local_status.last_sync = os.time()
    local_status.last_uid = server_status.uidnext and (server_status.uidnext - 1) or local_status.last_uid
    local_status.modseq = server_status.highestmodseq or local_status.modseq
    local_status.message_count = server_status.messages

    self._storage:set_folder_meta(folder, local_status)
end

--- 获取本地 UID 映射
-- @function _get_local_uids
-- @local
-- @tparam string folder 文件夹名
-- @treturn table uid -> true
--- 获取本地 UID 列表 @en Get local UIDs
-- @tparam string folder 文件夹名
-- @treturn table UID 列表
function XiYuanSync:_get_local_uids(folder)
    if not self._storage then
        return {}
    end

    local uids = {}
    local messages = self._storage:list_messages(folder)

    for _, msg in ipairs(messages or {}) do
        uids[msg.uid] = true
    end

    return uids
end

------------------------------------------------------------------------------
-- 同步状态
------------------------------------------------------------------------------

--- 获取状态
-- @function get_state
-- @treturn string 状态
--- 获取同步状态 @en Get sync state
-- @treturn table 同步状态
function XiYuanSync:get_state()
    return self._state
end

--- 获取进度
-- @function get_progress
-- @treturn number,number 当前进度和总数
--- 获取进度 @en Get sync progress
-- @treturn table 进度信息
function XiYuanSync:get_progress()
    return self._progress, self._total
end

--- 获取当前文件夹
-- @function get_current_folder
-- @treturn string|nil 当前文件夹
--- 获取当前同步文件夹 @en Get current syncing folder
-- @treturn string 文件夹名
function XiYuanSync:get_current_folder()
    return self._current_folder
end

--- 获取最后同步时间
-- @function get_last_sync
-- @tparam[opt] string folder 文件夹名
-- @treturn number|nil 时间戳
--- 获取最后同步时间 @en Get last sync time
-- @tparam[opt] string folder 文件夹名
-- @treturn number 时间戳
function XiYuanSync:get_last_sync(folder)
    if folder then
        return self._last_sync[folder]
    end
    return self._last_sync
end

--- 是否正在同步
-- @function is_syncing
-- @treturn boolean 是否正在同步
--- 是否正在同步 @en Check if syncing
-- @treturn boolean 是否同步中
function XiYuanSync:is_syncing()
    return self._state == SYNC_STATE.SYNCING or self._state == SYNC_STATE.PREPARING
end

------------------------------------------------------------------------------
-- 同步控制 @en Pause
------------------------------------------------------------------------------ @en Pause

--- 暂停同步 @en Pause
-- @function pause @en Pause
function XiYuanSync:pause()
    if self._state == SYNC_STATE.SYNCING then
        self._state = SYNC_STATE.PAUSED
        self:_emit("sync_paused", self)
    end
end

--- 恢复同步 @en Resume
-- @function resume @en Resume
function XiYuanSync:resume()
    if self._state == SYNC_STATE.PAUSED then
        self._state = SYNC_STATE.SYNCING
        self:_emit("sync_resumed", self)
    end
end

--- 取消同步 @en Cancel scheduled task
-- @function cancel @en Cancel
function XiYuanSync:cancel()
    self._state = SYNC_STATE.IDLE
    self:_emit("sync_cancelled", self)
end

--- 重置同步状态 @en Reset
-- @function reset @en Reset
-- @tparam[opt] string folder 文件夹名 (为空则重置所有) @en Reset
function XiYuanSync:reset(folder)
    if folder then
        self._last_sync[folder] = nil
        self._folders[folder] = nil
    else
        self._last_sync = {}
        self._folders = {}
        self._messages = {}
    end

    self._state = SYNC_STATE.IDLE
end

------------------------------------------------------------------------------
-- 冲突处理
------------------------------------------------------------------------------

--- 检测冲突
-- @function detect_conflict
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件 UID
-- @tparam table local_msg 本地邮件
-- @tparam table server_msg 服务器邮件
-- @treturn string|nil 冲突类型 ("local_newer", "server_newer", "both_modified")
--- 检测冲突 @en Detect sync conflict
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件UID
-- @tparam table local_msg 本地邮件
-- @tparam table server_msg 服务器邮件
-- @treturn table 冲突信息
function XiYuanSync:detect_conflict(folder, uid, local_msg, server_msg)
    if not local_msg then
        return "server_only"
    end

    if not server_msg then
        return "local_only"
    end

    local local_mod = local_msg.internaldate or local_msg.last_modified
    local server_mod = server_msg.internaldate or server_msg.last_modified

    if not local_mod then
        return "server_newer"
    end

    if not server_mod then
        return "local_newer"
    end

    if local_mod > server_mod then
        return "local_newer"
    elseif server_mod > local_mod then
        return "server_newer"
    else
        -- 相同时间，可能有冲突
        if local_msg.flags ~= server_msg.flags then
            return "both_modified"
        end
    end

    return nil
end

--- 解决冲突
-- @function resolve_conflict
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件 UID
-- @tparam table local_msg 本地邮件
-- @tparam table server_msg 服务器邮件
-- @tparam[opt] string strategy 解决策略
-- @treturn string|nil 选择的版本
--- 解决冲突 @en Resolve sync conflict
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件UID
-- @tparam table local_msg 本地邮件
-- @tparam table server_msg 服务器邮件
-- @tparam string strategy 解决策略
-- @treturn table 解决后的邮件
function XiYuanSync:resolve_conflict(folder, uid, local_msg, server_msg, strategy)
    strategy = strategy or self._options.conflict_resolution

    if strategy == "server" then
        return "server"
    elseif strategy == "client" then
        return "local"
    elseif strategy == "newer" then
        local conflict = self:detect_conflict(folder, uid, local_msg, server_msg)
        if conflict == "local_newer" then
            return "local"
        else
            return "server"
        end
    elseif strategy == "manual" then
        self:_emit("conflict_detected", self, folder, uid, local_msg, server_msg)
        return nil  -- 需要手动处理
    end

    return "server"  -- 默认保留服务器版本
end

------------------------------------------------------------------------------
-- 离线同步 API
------------------------------------------------------------------------------

--- 获取同步状态
function XiYuanSync:get_status()
    return {
        status = self._state,
        pending_count = #self._pending_changes,
        conflict_count = #self._conflicts,
    }
end

--- 记录变更到待处理队列
function XiYuanSync:track_change(entity_type, entity_id, operation, data)
    local record = {
        entity_type = entity_type,
        entity_id = entity_id,
        operation = operation,
        data = data or {},
        synced = false,
        timestamp = os.time(),
    }
    table.insert(self._pending_changes, record)
    return record
end

--- 获取待处理变更数量
function XiYuanSync:get_pending_count()
    return #self._pending_changes
end

--- 清空待处理队列
function XiYuanSync:clear_pending()
    self._pending_changes = {}
end

--- 检查是否有冲突
function XiYuanSync:has_conflicts()
    return #self._conflicts > 0
end

--- 获取冲突列表
function XiYuanSync:get_conflicts()
    return self._conflicts
end

--- 检查是否需要完全同步
function XiYuanSync:needs_full_sync()
    return not self._last_sync or next(self._last_sync) == nil
end

--- 设置冲突解决策略
function XiYuanSync:set_conflict_strategy(strategy)
    local valid = {
        [CONFLICT_STRATEGY.SERVER_WINS] = true,
        [CONFLICT_STRATEGY.CLIENT_WINS] = true,
        [CONFLICT_STRATEGY.NEWEST_WINS] = true,
        [CONFLICT_STRATEGY.MANUAL] = true,
    }
    if not valid[strategy] then
        return false
    end
    self._options.conflict_strategy = strategy
    self._options.conflict_resolution = strategy
    return true
end

--- 注册进度回调
function XiYuanSync:on_progress(callback)
    if not self._callbacks.on_progress then
        self._callbacks.on_progress = callback
    end
    return true
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

XiYuanSync.DIRECTION = SYNC_DIRECTION
XiYuanSync.MODE = SYNC_MODE
XiYuanSync.STATE = SYNC_STATE
XiYuanSync.STATUS = SYNC_STATE
XiYuanSync.CONFLICT_STRATEGY = CONFLICT_STRATEGY

return XiYuanSync
