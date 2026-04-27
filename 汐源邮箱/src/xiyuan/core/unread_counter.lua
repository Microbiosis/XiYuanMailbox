--[[
    Unread Counter Module - Real-time Unread Statistics
    未读计数模块 - 实时未读统计
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides real-time unread count tracking with folder and tag
    categorization, synchronization, and notification support.
    提供实时未读计数追踪，支持按文件夹和标签分类统计，
    支持未读状态同步和提醒通知功能。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local ok, error_codes = pcall(require, "xiyuan.core.error_codes")
if not ok or not error_codes then
    -- Fallback when error_codes module not available
    -- 当error_codes模块不可用时的回退
    error_codes = {
        new = function(code, msg, ctx)
            return {code = code, message = msg or code, context = ctx or {}}
        end
    }
end
local _, logger = pcall(require, "xiyuan.core.logger")
if not _ then
    -- Fallback when logger module not available
    -- 当logger模块不可用时的回退
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
-- Default folders / 默认文件夹
local DefaultFolder = {
    INBOX = "INBOX",
    SENT = "SENT",
    DRAFTS = "DRAFTS",
    TRASH = "TRASH",
    SPAM = "SPAM",
    ARCHIVE = "ARCHIVE"
}
-- Notification types / 通知类型
local NotifyType = {
    FOLDER = "folder",         -- Folder unread change / 文件夹未读变化
    TAG = "tag",               -- Tag unread change / 标签未读变化
    TOTAL = "total",           -- Total unread change / 总未读变化
    THRESHOLD = "threshold"    -- Threshold exceeded / 超过阈值
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis"
}
-- Default configuration / 默认配置
local default_config = {
    -- Enable real-time sync / 启用实时同步
    realtime_sync = true,
    -- Sync interval in seconds / 同步间隔（秒）
    sync_interval = 60,
    -- Enable notifications / 启用通知
    notifications_enabled = true,
    -- Unread threshold for notification / 通知未读阈值
    unread_threshold = 100,
    -- Enable tag counting / 启用标签统计
    enable_tag_counting = true,
    -- Cache expiration in seconds / 缓存过期时间（秒）
    cache_expiration = 300,
    -- Maximum cached entries / 最大缓存条目数
    max_cache_entries = 1000
}
-- Current configuration / 当前配置
local config = {}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
local state = {
    -- Unread counts by user: user_id -> folder_counts
    -- 用户未读计数：用户ID -> 文件夹计数
    user_counts = {},
    -- Tag counts by user: user_id -> tag_counts
    -- 用户标签计数：用户ID -> 标签计数
    user_tag_counts = {},
    -- Unread mail IDs by user: user_id -> folder -> {mail_ids}
    -- 用户未读邮件ID：用户ID -> 文件夹 -> {邮件ID}
    user_unread_mails = {},
    -- Notification callbacks: user_id -> {callbacks}
    -- 通知回调：用户ID -> {回调函数}
    notification_callbacks = {},
    -- Sync timers: user_id -> timer
    -- 同步定时器：用户ID -> 定时器
    sync_timers = {},
    -- Last sync time by user: user_id -> timestamp
    -- 用户上次同步时间：用户ID -> 时间戳
    last_sync = {},
    -- Is initialized / 是否已初始化
    initialized = false,
    -- Cache: user_id -> folder -> cached_count
    -- 缓存：用户ID -> 文件夹 -> 缓存计数
    cache = {}
}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    Generate cache key / 生成缓存键
    @param user_id string User ID / 用户ID
    @param folder string Folder name / 文件夹名
    @param tag string Tag name / 标签名
    @return string Cache key / 缓存键
]]
-- cache key maker was removed, using inline concat instead
--[[
local function make_cache_key(user_id, folder, tag)
    if tag then
        return user_id .. ":" .. (folder or "ALL") .. ":" .. tag
    else
        return user_id .. ":" .. (folder or "ALL")
    end
end
--]]
local function deep_copy(orig)
    if type(orig) ~= "table" then
        return orig
    end

    local copy = {}
    for k, v in pairs(orig) do
        copy[k] = deep_copy(v)
    end
    return copy
end
--[[
--[[
local function merge_counts(counts1, counts2)
    local result = deep_copy(counts1)

    for k, v in pairs(counts2) do
        if type(v) == "number" then
            result[k] = (result[k] or 0) + v
        elseif type(v) == "table" then
            result[k] = result[k] or {}
            result[k] = merge_counts(result[k], v)
        end
    end

    return result
end
--]]
-- ============================================================================
-- Core Functions / 核心功能
-- ============================================================================
--[[
    Initialize the unread counter
    初始化未读计数器
    @param cfg table Configuration / 配置
    @return boolean Success / 是否成功
]]
function _M.init(cfg)
    for k, v in pairs(default_config) do
        config[k] = v
    end
    if cfg then
        for k, v in pairs(cfg) do
            config[k] = v
        end
    end

    state.initialized = true
    logger.info("Unread counter initialized", {
        realtime_sync = config.realtime_sync,
        notifications = config.notifications_enabled
    })

    return true
end
--[[
    Register a user / 注册用户
    @param user_id string User ID / 用户ID
    @return boolean Success / 是否成功
]]
function _M.register_user(user_id)
    if not state.initialized then
        return false
    end

    if not state.user_counts[user_id] then
        state.user_counts[user_id] = {}
        state.user_tag_counts[user_id] = {}
        state.user_unread_mails[user_id] = {}
        state.notification_callbacks[user_id] = {}
        state.cache[user_id] = {}

        -- Initialize default folders / 初始化默认文件夹
        for _, folder in pairs(DefaultFolder) do
            state.user_counts[user_id][folder] = 0
            state.user_unread_mails[user_id][folder] = {}
        end

        logger.debug("User registered", {user_id = user_id})
    end

    return true
end
--[[
    Unregister a user / 注销用户
    @param user_id string User ID / 用户ID
    @return boolean Success / 是否成功
]]
function _M.unregister_user(user_id)
    state.user_counts[user_id] = nil
    state.user_tag_counts[user_id] = nil
    state.user_unread_mails[user_id] = nil
    state.notification_callbacks[user_id] = nil
    state.sync_timers[user_id] = nil
    state.last_sync[user_id] = nil
    state.cache[user_id] = nil

    logger.debug("User unregistered", {user_id = user_id})

    return true
end
--[[
    Set unread count for a folder / 设置文件夹未读计数
    @param user_id string User ID / 用户ID
    @param folder string Folder name / 文件夹名
    @param count number Unread count / 未读计数
    @param mail_ids table Optional mail IDs / 可选的邮件ID列表
    @return boolean Success / 是否成功
]]
function _M.set_unread_count(user_id, folder, count, mail_ids)
    if not state.initialized then
        return false
    end

    if not state.user_counts[user_id] then
        _M.register_user(user_id)
    end

    local old_count = state.user_counts[user_id][folder] or 0

    state.user_counts[user_id][folder] = count

    if mail_ids then
        state.user_unread_mails[user_id][folder] = mail_ids
    end

    -- Clear cache / 清除缓存
    state.cache[user_id] = state.cache[user_id] or {}
    state.cache[user_id][folder] = nil

    -- Trigger notification if count changed / 如果计数变化则触发通知
    if old_count ~= count and config.notifications_enabled then
        _M.trigger_notification(user_id, NotifyType.FOLDER, {
            folder = folder,
            old_count = old_count,
            new_count = count,
            delta = count - old_count
        })
    end

    logger.debug("Unread count set", {
        user_id = user_id,
        folder = folder,
        count = count
    })

    return true
end
--[[
    Increment unread count / 增加未读计数
    @param user_id string User ID / 用户ID
    @param folder string Folder name / 文件夹名
    @param mail_id string Mail ID / 邮件ID
    @param tags table Optional tags / 可选标签
    @return number New count / 新计数
]]
function _M.increment_unread(user_id, folder, mail_id, tags)
    if not state.initialized then
        return 0
    end

    if not state.user_counts[user_id] then
        _M.register_user(user_id)
    end

    -- Initialize folder if not exists / 如果文件夹不存在则初始化
    if not state.user_counts[user_id][folder] then
        state.user_counts[user_id][folder] = 0
        state.user_unread_mails[user_id][folder] = {}
    end

    -- Check if mail already counted / 检查邮件是否已计数
    local mail_exists = false
    for _, mid in ipairs(state.user_unread_mails[user_id][folder]) do
        if mid == mail_id then
            mail_exists = true
            break
        end
    end

    if not mail_exists then
        -- Add mail to unread list / 将邮件添加到未读列表
        table.insert(state.user_unread_mails[user_id][folder], mail_id)
        state.user_counts[user_id][folder] = state.user_counts[user_id][folder] + 1

        -- Update tag counts / 更新标签计数
        if tags and config.enable_tag_counting then
            for _, tag in ipairs(tags) do
                state.user_tag_counts[user_id][tag] = (state.user_tag_counts[user_id][tag] or 0) + 1
            end
        end

        -- Clear cache / 清除缓存
        state.cache[user_id] = state.cache[user_id] or {}
        state.cache[user_id][folder] = nil

        -- Trigger notification / 触发通知
        if config.notifications_enabled then
            _M.trigger_notification(user_id, NotifyType.FOLDER, {
                folder = folder,
                mail_id = mail_id,
                delta = 1
            })

            -- Check threshold / 检查阈值
            local total = _M.get_total_unread(user_id)
            if total >= config.unread_threshold then
                _M.trigger_notification(user_id, NotifyType.THRESHOLD, {
                    total = total,
                    threshold = config.unread_threshold
                })
            end
        end
    end

    return state.user_counts[user_id][folder]
end
--[[
    Decrement unread count / 减少未读计数
    @param user_id string User ID / 用户ID
    @param folder string Folder name / 文件夹名
    @param mail_id string Mail ID / 邮件ID
    @param tags table Optional tags / 可选标签
    @return number New count / 新计数
]]
function _M.decrement_unread(user_id, folder, mail_id, tags)
    if not state.initialized then
        return 0
    end

    if not state.user_counts[user_id] or not state.user_counts[user_id][folder] then
        return 0
    end

    -- Remove mail from unread list / 从未读列表删除邮件
    local new_unread_list = {}
    for _, mid in ipairs(state.user_unread_mails[user_id][folder]) do
        if mid ~= mail_id then
            table.insert(new_unread_list, mid)
        end
    end
    state.user_unread_mails[user_id][folder] = new_unread_list

    local old_count = state.user_counts[user_id][folder]
    state.user_counts[user_id][folder] = math.max(0, #new_unread_list)

    -- Update tag counts / 更新标签计数
    if tags and config.enable_tag_counting then
        for _, tag in ipairs(tags) do
            state.user_tag_counts[user_id][tag] = math.max(0,
                (state.user_tag_counts[user_id][tag] or 0) - 1)
        end
    end

    -- Clear cache / 清除缓存
    state.cache[user_id] = state.cache[user_id] or {}
    state.cache[user_id][folder] = nil

    -- Trigger notification if count changed / 如果计数变化则触发通知
    if old_count ~= state.user_counts[user_id][folder] and config.notifications_enabled then
        _M.trigger_notification(user_id, NotifyType.FOLDER, {
            folder = folder,
            mail_id = mail_id,
            old_count = old_count,
            new_count = state.user_counts[user_id][folder],
            delta = -1
        })
    end

    return state.user_counts[user_id][folder]
end
--[[
    Mark mail as read / 标记邮件为已读
    @param user_id string User ID / 用户ID
    @param folder string Folder name / 文件夹名
    @param mail_id string Mail ID / 邮件ID
    @param tags table Optional tags / 可选标签
    @return boolean Success / 是否成功
]]
function _M.mark_as_read(user_id, folder, mail_id, tags)
    return _M.decrement_unread(user_id, folder, mail_id, tags) >= 0
end
--[[
    Mark mail as unread / 标记邮件为未读
    @param user_id string User ID / 用户ID
    @param folder string Folder name / 文件夹名
    @param mail_id string Mail ID / 邮件ID
    @param tags table Optional tags / 可选标签
    @return number New count / 新计数
]]
function _M.mark_as_unread(user_id, folder, mail_id, tags)
    -- Check if already unread / 检查是否已经是未读
    if not state.user_unread_mails[user_id] or
       not state.user_unread_mails[user_id][folder] then
        return _M.increment_unread(user_id, folder, mail_id, tags)
    end

    for _, mid in ipairs(state.user_unread_mails[user_id][folder]) do
        if mid == mail_id then
            -- Already unread / 已经是未读
            return state.user_counts[user_id][folder] or 0
        end
    end

    return _M.increment_unread(user_id, folder, mail_id, tags)
end
--[[
    Mark all as read in folder / 标记文件夹中所有邮件为已读
    @param user_id string User ID / 用户ID
    @param folder string Folder name / 文件夹名
    @return number Number of mails marked / 标记的邮件数
]]
function _M.mark_all_as_read(user_id, folder)
    if not state.initialized or not state.user_counts[user_id] then
        return 0
    end

    local old_count = state.user_counts[user_id][folder] or 0

    state.user_counts[user_id][folder] = 0
    state.user_unread_mails[user_id][folder] = {}

    -- Clear cache / 清除缓存
    state.cache[user_id] = state.cache[user_id] or {}
    state.cache[user_id][folder] = nil

    -- Trigger notification / 触发通知
    if old_count > 0 and config.notifications_enabled then
        _M.trigger_notification(user_id, NotifyType.FOLDER, {
            folder = folder,
            old_count = old_count,
            new_count = 0,
            delta = -old_count
        })
    end

    logger.debug("All marked as read", {
        user_id = user_id,
        folder = folder,
        count = old_count
    })

    return old_count
end
--[[
    Get unread count for a folder / 获取文件夹未读计数
    @param user_id string User ID / 用户ID
    @param folder string Folder name / 文件夹名
    @param use_cache boolean Use cached value / 使用缓存值
    @return number Unread count / 未读计数
]]
function _M.get_unread_count(user_id, folder, use_cache)
    if not state.initialized then
        return 0
    end

    use_cache = use_cache ~= false -- Default to true / 默认为true

    if use_cache then
        local cached = state.cache[user_id] and state.cache[user_id][folder]
        if cached then
            local age = os.time() - cached.timestamp
            if age < config.cache_expiration then
                return cached.count
            end
        end
    end

    local count = 0
    if state.user_counts[user_id] then
        count = state.user_counts[user_id][folder] or 0
    end

    -- Update cache / 更新缓存
    state.cache[user_id] = state.cache[user_id] or {}
    state.cache[user_id][folder] = {
        count = count,
        timestamp = os.time()
    }

    return count
end
--[[
    Get total unread count / 获取总未读计数
    @param user_id string User ID / 用户ID
    @param exclude_folders table Folders to exclude / 要排除的文件夹
    @return number Total unread count / 总未读计数
]]
function _M.get_total_unread(user_id, exclude_folders)
    if not state.initialized then
        return 0
    end

    exclude_folders = exclude_folders or {
        [DefaultFolder.SENT] = true,
        [DefaultFolder.DRAFTS] = true,
        [DefaultFolder.TRASH] = true
    }

    local total = 0
    if state.user_counts[user_id] then
        for folder, count in pairs(state.user_counts[user_id]) do
            if not exclude_folders[folder] then
                total = total + count
            end
        end
    end

    return total
end
--[[
    Get folder unread counts / 获取所有文件夹未读计数
    @param user_id string User ID / 用户ID
    @return table Folder counts / 文件夹计数
]]
function _M.get_folder_counts(user_id)
    if not state.initialized or not state.user_counts[user_id] then
        return {}
    end

    return deep_copy(state.user_counts[user_id])
end
--[[
    Get tag unread counts / 获取标签未读计数
    @param user_id string User ID / 用户ID
    @return table Tag counts / 标签计数
]]
function _M.get_tag_counts(user_id)
    if not state.initialized or not state.user_tag_counts[user_id] then
        return {}
    end

    return deep_copy(state.user_tag_counts[user_id])
end
--[[
    Get unread count for a tag / 获取标签未读计数
    @param user_id string User ID / 用户ID
    @param tag string Tag name / 标签名
    @return number Unread count / 未读计数
]]
function _M.get_tag_unread_count(user_id, tag)
    if not state.initialized or not state.user_tag_counts[user_id] then
        return 0
    end

    return state.user_tag_counts[user_id][tag] or 0
end
--[[
    Get all unread mail IDs in a folder / 获取文件夹中所有未读邮件ID
    @param user_id string User ID / 用户ID
    @param folder string Folder name / 文件夹名
    @return table Mail IDs / 邮件ID列表
]]
function _M.get_unread_mail_ids(user_id, folder)
    if not state.initialized or
       not state.user_unread_mails[user_id] or
       not state.user_unread_mails[user_id][folder] then
        return {}
    end

    return deep_copy(state.user_unread_mails[user_id][folder])
end
--[[
    Batch mark as read / 批量标记为已读
    @param user_id string User ID / 用户ID
    @param folder string Folder name / 文件夹名
    @param mail_ids table Mail IDs / 邮件ID列表
    @return number Number of mails marked / 标记的邮件数
]]
function _M.batch_mark_as_read(user_id, folder, mail_ids)
    if not state.initialized or not mail_ids then
        return 0
    end

    local marked = 0
    for _, mail_id in ipairs(mail_ids) do
        if _M.mark_as_read(user_id, folder, mail_id) then
            marked = marked + 1
        end
    end

    return marked
end
--[[
    Batch mark as unread / 批量标记为未读
    @param user_id string User ID / 用户ID
    @param folder string Folder name / 文件夹名
    @param mail_ids table Mail IDs / 邮件ID列表
    @return number Number of mails marked / 标记的邮件数
]]
function _M.batch_mark_as_unread(user_id, folder, mail_ids)
    if not state.initialized or not mail_ids then
        return 0
    end

    local marked = 0
    for _, mail_id in ipairs(mail_ids) do
        if _M.mark_as_unread(user_id, folder, mail_id) then
            marked = marked + 1
        end
    end

    return marked
end
-- ============================================================================
-- Synchronization Functions / 同步功能
-- ============================================================================
--[[
    Sync unread counts with server / 与服务器同步未读计数
    @param user_id string User ID / 用户ID
    @param server_counts table Server counts / 服务器计数
    @return table Sync results / 同步结果
]]
function _M.sync_with_server(user_id, server_counts)
    if not state.initialized then
        return {success = false, error = "Not initialized"}
    end

    local results = {
        success = true,
        changes = {},
        added = {},
        removed = {}
    }

    -- Ensure user is registered / 确保用户已注册
    if not state.user_counts[user_id] then
        _M.register_user(user_id)
    end

    local current_counts = state.user_counts[user_id]

    -- Compare and update / 比较并更新
    for folder, server_count in pairs(server_counts) do
        local local_count = current_counts[folder] or 0

        if server_count ~= local_count then
            table.insert(results.changes, {
                folder = folder,
                old_count = local_count,
                new_count = server_count,
                delta = server_count - local_count
            })

            -- Update local count / 更新本地计数
            state.user_counts[user_id][folder] = server_count
        end
    end

    -- Check for folders on server not in local / 检查服务器上有但本地没有的文件夹
    for folder, server_count in pairs(server_counts) do
        if current_counts[folder] == nil then
            state.user_counts[user_id][folder] = server_count
            table.insert(results.added, {folder = folder, count = server_count})
        end
    end

    -- Clear all cache on sync / 同步时清除所有缓存
    state.cache[user_id] = {}

    state.last_sync[user_id] = os.time()

    -- Trigger total notification / 触发总数通知
    if config.notifications_enabled then
        local total = _M.get_total_unread(user_id)
        _M.trigger_notification(user_id, NotifyType.TOTAL, {
            total = total
        })
    end

    logger.info("Unread counts synced", {
        user_id = user_id,
        changes = #results.changes
    })

    return results
end
--[[
    Get last sync time / 获取上次同步时间
    @param user_id string User ID / 用户ID
    @return number Timestamp / 时间戳
]]
function _M.get_last_sync_time(user_id)
    return state.last_sync[user_id] or 0
end
-- ============================================================================
-- Notification Functions / 通知功能
-- ============================================================================
--[[
    Register notification callback / 注册通知回调
    @param user_id string User ID / 用户ID
    @param notify_type string Notification type / 通知类型
    @param callback function Callback function / 回调函数
    @return boolean Success / 是否成功
]]
function _M.register_callback(user_id, notify_type, callback)
    if not state.initialized then
        return false
    end

    if not state.notification_callbacks[user_id] then
        state.notification_callbacks[user_id] = {}
    end

    if not state.notification_callbacks[user_id][notify_type] then
        state.notification_callbacks[user_id][notify_type] = {}
    end

    table.insert(state.notification_callbacks[user_id][notify_type], callback)

    return true
end
--[[
    Unregister notification callback / 注销通知回调
    @param user_id string User ID / 用户ID
    @param notify_type string Notification type / 通知类型
    @param callback function Callback function / 回调函数
    @return boolean Success / 是否成功
]]
function _M.unregister_callback(user_id, notify_type, callback)
    if not state.notification_callbacks[user_id] or
       not state.notification_callbacks[user_id][notify_type] then
        return false
    end

    local callbacks = state.notification_callbacks[user_id][notify_type]
    local new_callbacks = {}

    for _, cb in ipairs(callbacks) do
        if cb ~= callback then
            table.insert(new_callbacks, cb)
        end
    end

    state.notification_callbacks[user_id][notify_type] = new_callbacks

    return true
end
--[[
    Trigger notification / 触发通知
    @param user_id string User ID / 用户ID
    @param notify_type string Notification type / 通知类型
    @param data table Notification data / 通知数据
]]
local function trigger_notification(user_id, notify_type, data)
    if not config.notifications_enabled then
        return
    end

    local callbacks = state.notification_callbacks[user_id]
    if not callbacks then
        return
    end

    -- Trigger specific type callbacks / 触发特定类型回调
    local type_callbacks = callbacks[notify_type]
    if type_callbacks then
        for _, callback in ipairs(type_callbacks) do
            local _, err = pcall(callback, notify_type, data)
            if not ok or not error_codes then
                logger.error("Notification callback failed", {
                    user_id = user_id,
                    type = notify_type,
                    error = err
                })
            end
        end
    end

    -- Trigger ALL callbacks / 触发ALL回调
    local all_callbacks = callbacks["*"]
    if all_callbacks then
        for _, callback in ipairs(all_callbacks) do
            local _, err = pcall(callback, notify_type, data)
            if not ok or not error_codes then
                logger.error("Notification callback failed", {
                    user_id = user_id,
                    type = "*",
                    error = err
                })
            end
        end
    end
end
_M.trigger_notification = trigger_notification
--[[
    Check and trigger threshold notification / 检查并触发阈值通知
    @param user_id string User ID / 用户ID
]]
function _M.check_threshold(user_id)
    local total = _M.get_total_unread(user_id)
    if total >= config.unread_threshold then
        trigger_notification(user_id, NotifyType.THRESHOLD, {
            total = total,
            threshold = config.unread_threshold
        })
    end
end
-- ============================================================================
-- Statistics Functions / 统计功能
-- ============================================================================
--[[
    Get unread statistics / 获取未读统计信息
    @param user_id string User ID / 用户ID
    @return table Statistics / 统计信息
]]
function _M.get_stats(user_id)
    local stats = {
        total_unread = 0,
        folder_counts = {},
        tag_counts = {},
        last_sync = state.last_sync[user_id] or 0,
        top_folders = {},
        top_tags = {}
    }

    -- Get folder counts / 获取文件夹计数
    stats.folder_counts = _M.get_folder_counts(user_id)

    -- Calculate total / 计算总数
    for _, count in pairs(stats.folder_counts) do
        stats.total_unread = stats.total_unread + count
    end

    -- Get tag counts / 获取标签计数
    if config.enable_tag_counting then
        stats.tag_counts = _M.get_tag_counts(user_id)
    end

    -- Find top folders / 找出未读最多的文件夹
    local folder_list = {}
    for folder, count in pairs(stats.folder_counts) do
        table.insert(folder_list, {folder = folder, count = count})
    end
    table.sort(folder_list, function(a, b) return a.count > b.count end)

    for i = 1, math.min(5, #folder_list) do
        table.insert(stats.top_folders, folder_list[i])
    end

    -- Find top tags / 找出未读最多的标签
    if config.enable_tag_counting then
        local tag_list = {}
        for tag, count in pairs(stats.tag_counts) do
            table.insert(tag_list, {tag = tag, count = count})
        end
        table.sort(tag_list, function(a, b) return a.count > b.count end)

        for i = 1, math.min(5, #tag_list) do
            table.insert(stats.top_tags, tag_list[i])
        end
    end

    return stats
end
--[[
    Clear all unread counts for user / 清除用户所有未读计数
    @param user_id string User ID / 用户ID
    @param folder string Optional folder / 可选文件夹
    @return boolean Success / 是否成功
]]
function _M.clear_all(user_id, folder)
    if not state.initialized then
        return false
    end

    if folder then
        state.user_counts[user_id][folder] = 0
        state.user_unread_mails[user_id][folder] = {}
        state.cache[user_id] = state.cache[user_id] or {}
        state.cache[user_id][folder] = nil
    else
        state.user_counts[user_id] = {}
        state.user_unread_mails[user_id] = {}
        state.cache[user_id] = {}

        -- Reinitialize default folders / 重新初始化默认文件夹
        for _, f in pairs(DefaultFolder) do
            state.user_counts[user_id][f] = 0
            state.user_unread_mails[user_id][f] = {}
        end
    end

    return true
end
-- ============================================================================
-- Configuration Functions / 配置功能
-- ============================================================================
--[[
    Get configuration / 获取配置
    @return table Current configuration / 当前配置
]]
function _M.get_config()
    return deep_copy(config)
end
--[[
    Update configuration / 更新配置
    @param cfg table New configuration / 新配置
    @return boolean Success / 是否成功
]]
function _M.update_config(cfg)
    if not cfg then
        return false
    end

    for k, v in pairs(cfg) do
        if default_config[k] ~= nil then
            config[k] = v
        end
    end

    return true
end
--[[
    Shutdown the unread counter / 关闭未读计数器
    @return boolean Success / 是否成功
]]
function _M.shutdown()
    -- Stop all timers / 停止所有定时器
    for user_id, _ in pairs(state.sync_timers) do
        state.sync_timers[user_id] = nil
    end

    state.initialized = false
    logger.info("Unread counter shutdown")

    return true
end
-- ============================================================================
-- Module Exports / 模块导出
-- ============================================================================
return _M
