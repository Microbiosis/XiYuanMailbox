--[[
XiYuanNotify - XiYuan Mailbox 通知系统

汐源邮箱 - 潮汐之源，连接无限

提供系统通知、桌面通知、邮件提醒等功能。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanNotify = {}
XiYuanNotify.__index = XiYuanNotify

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 通知类型
local NOTIFY_TYPE = {
    INFO = "info",
    SUCCESS = "success",
    WARNING = "warning",
    ERROR = "error",
    EMAIL = "email",
    CALENDAR = "calendar",
    SYSTEM = "system",
}

--- 通知级别
local NOTIFY_LEVEL = {
    LOW = "low",
    NORMAL = "normal",
    HIGH = "high",
    URGENT = "urgent",
}

--- 通知渠道
local NOTIFY_CHANNEL = {
    TOAST = "toast",
    BANNER = "banner",
    BADGE = "badge",
    DOCK = "dock",
    SOUND = "sound",
    EMAIL_NOTIFY = "email",
}

--- 默认配置
local DEFAULTS = {
    enabled = true,
    sound_enabled = true,
    badge_enabled = true,
    desktop_enabled = true,
    email_notify_enabled = true,
    quiet_hours_enabled = false,
    quiet_hours_start = 22,  -- 10 PM
    quiet_hours_end = 8,     -- 8 AM
    max_notifications = 50,
    auto_dismiss_delay = 5,  -- 秒
    group_similar = true,
    group_window = 300,       -- 5 分钟内相同通知合并
}

------------------------------------------------------------------------------
-- 通知对象
------------------------------------------------------------------------------

---@class Notification
---@field id string 通知 ID
---@field type string 通知类型
---@field level string 通知级别
---@field title string 标题
---@field body string 内容
---@field icon string 图标
---@field icon_path string 图标路径
---@field action string 操作类型
---@field action_data table 操作数据
---@field url string 链接 URL
---@field thread_id string 线程 ID
---@field message_id string 邮件 ID
---@field sender_id string 发送者 ID
---@field timestamp number 时间戳
---@field expires_at number 过期时间
---@field is_read boolean 是否已读
---@field is_dismissed boolean 是否已忽略
---@field is_pinned boolean 是否固定
---@field group_id string 组 ID
---@field metadata table 元数据

---@class NotificationChannel
---@field name string 渠道名
---@field enabled boolean 是否启用
---@field config table 渠道配置

------------------------------------------------------------------------------
-- XiYuanNotify 实现
------------------------------------------------------------------------------

--- 创建通知管理器
-- @function new
-- @tparam[opt] table options 配置选项
-- @treturn XiYuanNotify 通知管理器
function XiYuanNotify.new(options)
    local self = setmetatable({}, XiYuanNotify)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 通知存储
    self._notifications = {}   -- id -> Notification
    self._recent = {}         -- 最近通知 (用于合并)
    self._unread_count = 0

    -- 渠道
    self._channels = {
        [NOTIFY_CHANNEL.TOAST] = { name = "Toast", enabled = true, config = {} },
        [NOTIFY_CHANNEL.BANNER] = { name = "Banner", enabled = true, config = {} },
        [NOTIFY_CHANNEL.BADGE] = { name = "Badge", enabled = true, config = {} },
        [NOTIFY_CHANNEL.DOCK] = { name = "Dock", enabled = true, config = {} },
        [NOTIFY_CHANNEL.SOUND] = { name = "Sound", enabled = true, config = {} },
        [NOTIFY_CHANNEL.EMAIL_NOTIFY] = { name = "Email", enabled = true, config = {} },
    }

    -- 事件回调
    self._callbacks = {}

    -- 统计
    self._stats = {
        total_sent = 0,
        total_read = 0,
        total_dismissed = 0,
        by_type = {},
    }

    return self
end

------------------------------------------------------------------------------
-- 通知发送
------------------------------------------------------------------------------

--- 发送通知
-- @function notify
-- @tparam table notification 通知数据
-- @treturn string 通知 ID
function XiYuanNotify:notify(notification)
    if not self._options.enabled then
        return nil
    end

    -- 检查安静时段
    if self:_is_quiet_hours() and notification.level ~= NOTIFY_LEVEL.URGENT then
        -- 延迟到安静时段结束
        notification._delayed = true
        self:_schedule_delayed(notification)
        return nil
    end

    -- 生成 ID
    local id = "notif_" .. os.time() .. "_" .. math.random(10000, 99999)

    -- 创建通知对象
    local notif = {
        id = id,
        type = notification.type or NOTIFY_TYPE.INFO,
        level = notification.level or NOTIFY_LEVEL.NORMAL,
        title = notification.title or "",
        body = notification.body or "",
        icon = notification.icon or nil,
        icon_path = notification.icon_path or nil,
        action = notification.action or nil,
        action_data = notification.action_data or {},
        url = notification.url or nil,
        thread_id = notification.thread_id or nil,
        message_id = notification.message_id or nil,
        sender_id = notification.sender_id or nil,
        timestamp = os.time(),
        expires_at = notification.expires_at or (os.time() + 86400),
        is_read = false,
        is_dismissed = false,
        is_pinned = notification.is_pinned or false,
        group_id = notification.group_id or nil,
        metadata = notification.metadata or {},
    }

    -- 检查是否合并
    if self._options.group_similar then
        local group_id = self:_generate_group_id(notif)
        local existing = self:_find_similar_notification(group_id)
        if existing then
            return self:_update_grouped_notification(existing, notif)
        end
        notif.group_id = group_id
    end

    -- 存储
    self:_add_notification(notif)

    -- 统计
    self._stats.total_sent = self._stats.total_sent + 1
    self._stats.by_type[notif.type] = (self._stats.by_type[notif.type] or 0) + 1

    -- 发送
    self:_send_to_channels(notif)

    -- 触发事件
    self:_emit("notification", notif)

    return id
end

--- 发送邮件通知
-- @function notify_email
-- @tparam table email 邮件数据
-- @tparam[opt] table options 选项
-- @treturn string 通知 ID
function XiYuanNotify:notify_email(email, options)
    options = options or {}

    return self:notify({
        type = NOTIFY_TYPE.EMAIL,
        level = options.level or NOTIFY_LEVEL.NORMAL,
        title = email.from_name or email.from or "新邮件",
        body = email.subject or "您有一封新邮件",
        icon = "mail",
        action = "open_email",
        action_data = { uid = email.uid, thread_id = email.thread_id },
        thread_id = email.thread_id,
        message_id = email.uid,
        sender_id = email.from,
        metadata = {
            from = email.from,
            subject = email.subject,
            snippet = email.snippet or "",
            has_attachment = email.has_attachment or false,
        },
    })
end

--- 批量发送邮件通知
-- @function notify_emails
-- @tparam table emails 邮件列表
-- @tparam[opt] table options 选项
-- @treturn string 通知 ID
function XiYuanNotify:notify_emails(emails, options)
    options = options or {}

    if #emails == 0 then
        return nil
    end

    if #emails == 1 then
        return self:notify_email(emails[1], options)
    end

    -- 批量通知
    local count = #emails
    local from = emails[1].from_name or emails[1].from

    return self:notify({
        type = NOTIFY_TYPE.EMAIL,
        level = options.level or NOTIFY_LEVEL.NORMAL,
        title = string.format("您有 %d 封新邮件", count),
        body = string.format("来自 %s 的 %d 封邮件", from, count),
        icon = "mail",
        action = "open_inbox",
        action_data = { count = count },
        metadata = {
            count = count,
            senders = self:_extract_senders(emails),
        },
    })
end

--- 发送成功通知
-- @function notify_success
-- @tparam string title 标题
-- @tparam[opt] string body 内容
function XiYuanNotify:notify_success(title, body)
    return self:notify({
        type = NOTIFY_TYPE.SUCCESS,
        title = title,
        body = body or "",
        level = NOTIFY_LEVEL.LOW,
    })
end

--- 发送错误通知
-- @function notify_error
-- @tparam string title 标题
-- @tparam[opt] string body 内容
function XiYuanNotify:notify_error(title, body)
    return self:notify({
        type = NOTIFY_TYPE.ERROR,
        title = title,
        body = body or "",
        level = NOTIFY_LEVEL.HIGH,
    })
end

--- 发送警告通知
-- @function notify_warning
-- @tparam string title 标题
-- @tparam[opt] string body 内容
function XiYuanNotify:notify_warning(title, body)
    return self:notify({
        type = NOTIFY_TYPE.WARNING,
        title = title,
        body = body or "",
        level = NOTIFY_LEVEL.NORMAL,
    })
end

--- 发送信息通知
-- @function notify_info
-- @tparam string title 标题
-- @tparam[opt] string body 内容
function XiYuanNotify:notify_info(title, body)
    return self:notify({
        type = NOTIFY_TYPE.INFO,
        title = title,
        body = body or "",
        level = NOTIFY_LEVEL.LOW,
    })
end

------------------------------------------------------------------------------
-- 通知管理
------------------------------------------------------------------------------

--- 获取通知
-- @function get
-- @tparam string id 通知 ID
-- @treturn table|nil 通知
function XiYuanNotify:get(id)
    return self._notifications[id]
end

--- 列出通知
-- @function list
-- @tparam[opt] table options 选项
-- @treturn table 通知列表
function XiYuanNotify:list(options)
    options = options or {}

    local notifications = {}

    for _, notif in pairs(self._notifications) do
        if self:_notification_matches_filter(notif, options) then
            table.insert(notifications, notif)
        end
    end

    -- 排序
    table.sort(notifications, function(a, b)
        if a.is_pinned ~= b.is_pinned then
            return a.is_pinned
        end
        if a.is_read ~= b.is_read then
            return not a.is_read
        end
        return a.timestamp > b.timestamp
    end)

    -- 分页
    if options.limit then
        local offset = options.offset or 0
        local sliced = {}
        for i = offset + 1, math.min(offset + options.limit, #notifications) do
            table.insert(sliced, notifications[i])
        end
        notifications = sliced
    end

    return notifications
end

--- 标记已读
-- @function mark_read
-- @tparam string id 通知 ID
function XiYuanNotify:mark_read(id)
    local notif = self._notifications[id]
    if notif and not notif.is_read then
        notif.is_read = true
        self._unread_count = math.max(0, self._unread_count - 1)
        self._stats.total_read = self._stats.total_read + 1
        self:_emit("notification_read", notif)
    end
end

--- 标记未读
-- @function mark_unread
-- @tparam string id 通知 ID
function XiYuanNotify:mark_unread(id)
    local notif = self._notifications[id]
    if notif and notif.is_read then
        notif.is_read = false
        self._unread_count = self._unread_count + 1
        self:_emit("notification_unread", notif)
    end
end

--- 忽略通知
-- @function dismiss
-- @tparam string id 通知 ID
function XiYuanNotify:dismiss(id)
    local notif = self._notifications[id]
    if notif and not notif.is_dismissed then
        notif.is_dismissed = true
        if not notif.is_read then
            self._unread_count = math.max(0, self._unread_count - 1)
        end
        self._stats.total_dismissed = self._stats.total_dismissed + 1
        self:_send_dismiss(notif)
        self:_emit("notification_dismissed", notif)
    end
end

--- 删除通知
-- @function delete
-- @tparam string id 通知 ID
function XiYuanNotify:delete(id)
    local notif = self._notifications[id]
    if notif then
        if not notif.is_read then
            self._unread_count = math.max(0, self._unread_count - 1)
        end
        self._notifications[id] = nil
        self:_emit("notification_deleted", notif)
    end
end

--- 清空所有通知
-- @function clear
function XiYuanNotify:clear()
    self._notifications = {}
    self._unread_count = 0
    self:_send_clear_all()
    self:_emit("notifications_cleared")
end

--- 标记全部已读
-- @function mark_all_read
function XiYuanNotify:mark_all_read()
    for _, notif in pairs(self._notifications) do
        if not notif.is_read then
            notif.is_read = true
        end
    end
    self._unread_count = 0
    self._stats.total_read = self._stats.total_read + 1
    self:_emit("all_notifications_read")
end

--- 获取未读数
-- @function get_unread_count
-- @tparam[opt] string type 通知类型
-- @treturn number 未读数
function XiYuanNotify:get_unread_count(type)
    if type then
        local count = 0
        for _, notif in pairs(self._notifications) do
            if not notif.is_read and not notif.is_dismissed and notif.type == type then
                count = count + 1
            end
        end
        return count
    end

    return self._unread_count
end

--- 更新徽标
-- @function update_badge
-- @tparam[opt] number count 数量
function XiYuanNotify:update_badge(count)
    if self._channels[NOTIFY_CHANNEL.BADGE].enabled then
        self:_send_badge_update(count or self._unread_count)
    end
end

------------------------------------------------------------------------------
-- 渠道管理
------------------------------------------------------------------------------

--- 启用渠道
-- @function enable_channel
-- @tparam string channel 渠道名
-- @tparam[opt] table config 渠道配置
function XiYuanNotify:enable_channel(channel, config)
    if self._channels[channel] then
        self._channels[channel].enabled = true
        if config then
            self._channels[channel].config = config
        end
        self:_emit("channel_enabled", channel)
    end
end

--- 禁用渠道
-- @function disable_channel
-- @tparam string channel 渠道名
function XiYuanNotify:disable_channel(channel)
    if self._channels[channel] then
        self._channels[channel].enabled = false
        self:_emit("channel_disabled", channel)
    end
end

--- 获取渠道状态
-- @function get_channel_status
-- @tparam string channel 渠道名
-- @treturn table 渠道信息
function XiYuanNotify:get_channel_status(channel)
    return self._channels[channel] or nil
end

--- 列出渠道
-- @function list_channels
-- @treturn table 渠道列表
function XiYuanNotify:list_channels()
    local channels = {}
    for name, channel in pairs(self._channels) do
        table.insert(channels, {
            name = name,
            enabled = channel.enabled,
            config = channel.config,
        })
    end
    return channels
end

------------------------------------------------------------------------------
-- 安静时段
------------------------------------------------------------------------------

--- 设置安静时段
-- @function set_quiet_hours
-- @tparam number start 开始小时 (0-23)
-- @tparam number end_hour 结束小时 (0-23)
-- @tparam[opt] boolean enabled 是否启用
function XiYuanNotify:set_quiet_hours(start, end_hour, enabled)
    self._options.quiet_hours_start = start
    self._options.quiet_hours_end = end_hour
    if enabled ~= nil then
        self._options.quiet_hours_enabled = enabled
    end
end

--- 是否安静时段
-- @function is_quiet_hours
-- @treturn boolean 是否安静时段
function XiYuanNotify:is_quiet_hours()
    return self._options.quiet_hours_enabled and self:_is_quiet_hours()
end

--- 是否安静时段
-- @function _is_quiet_hours
-- @local
-- @treturn boolean
function XiYuanNotify:_is_quiet_hours()
    local now = os.date("*t")
    local hour = now.hour

    local start = self._options.quiet_hours_start
    local end_hour = self._options.quiet_hours_end

    if start < end_hour then
        -- 同一天: 22:00 - 23:59 或 00:00 - 08:00
        return hour >= start and hour < end_hour
    else
        -- 跨天: 22:00 - 23:59 或 00:00 - 08:00
        return hour >= start or hour < end_hour
    end
end

------------------------------------------------------------------------------
-- 事件系统
------------------------------------------------------------------------------

--- 注册事件
-- @function on
-- @tparam string event 事件名
-- @tparam function callback 回调
function XiYuanNotify:on(event, callback)
    if not self._callbacks[event] then
        self._callbacks[event] = {}
    end
    table.insert(self._callbacks[event], callback)
end

--- 触发事件
-- @function _emit
-- @local
function XiYuanNotify:_emit(event, ...)
    local callbacks = self._callbacks[event]
    if callbacks then
        for _, callback in ipairs(callbacks) do
            pcall(callback, ...)
        end
    end
end

------------------------------------------------------------------------------
-- 渠道发送
------------------------------------------------------------------------------

function XiYuanNotify:_send_to_channels(notif)
    for channel_name, channel in pairs(self._channels) do
        if channel.enabled then
            self:_send_to_channel(channel_name, notif)
        end
    end
end

function XiYuanNotify:_send_to_channel(channel, notif)
    -- 占位实现，实际发送逻辑由具体平台实现
end

function XiYuanNotify:_send_dismiss(notif)
    -- 占位实现
end

function XiYuanNotify:_send_clear_all()
    -- 占位实现
end

function XiYuanNotify:_send_badge_update(count)
    -- 占位实现
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

function XiYuanNotify:_add_notification(notif)
    self._notifications[notif.id] = notif
    self._unread_count = self._unread_count + 1

    -- 清理过期通知
    self:_cleanup_expired()

    -- 限制数量
    self:_enforce_limit()
end

function XiYuanNotify:_cleanup_expired()
    local now = os.time()
    for id, notif in pairs(self._notifications) do
        if notif.expires_at and notif.expires_at < now then
            self._notifications[id] = nil
        end
    end
end

function XiYuanNotify:_enforce_limit()
    local count = 0
    for _ in pairs(self._notifications) do
        count = count + 1
    end

    while count > self._options.max_notifications do
        -- 找到最旧的非固定通知
        local oldest = nil
        local oldest_time = math.huge

        for _, notif in pairs(self._notifications) do
            if not notif.is_pinned and notif.timestamp < oldest_time then
                oldest = notif.id
                oldest_time = notif.timestamp
            end
        end

        if oldest then
            self._notifications[oldest] = nil
            count = count - 1
        else
            break
        end
    end
end

function XiYuanNotify:_generate_group_id(notif)
    return string.format("%s_%s_%s", notif.type, notif.action or "", notif.sender_id or "")
end

function XiYuanNotify:_find_similar_notification(group_id)
    local now = os.time()
    local window = self._options.group_window

    for _, notif in pairs(self._notifications) do
        if notif.group_id == group_id and (now - notif.timestamp) < window then
            return notif
        end
    end

    return nil
end

function XiYuanNotify:_update_grouped_notification(existing, new_notif)
    existing.metadata.count = (existing.metadata.count or 1) + 1
    existing.body = string.format("您有 %d 条新通知", existing.metadata.count)
    existing.timestamp = os.time()

    self:_emit("notification_grouped", existing, new_notif)

    return existing.id
end

function XiYuanNotify:_notification_matches_filter(notif, options)
    if options.type and notif.type ~= options.type then
        return false
    end

    if options.level and notif.level ~= options.level then
        return false
    end

    if options.is_read == true and not notif.is_read then
        return false
    end

    if options.is_read == false and notif.is_read then
        return false
    end

    if options.is_dismissed == false and notif.is_dismissed then
        return false
    end

    return true
end

function XiYuanNotify:_extract_senders(emails)
    local senders = {}
    local seen = {}

    for _, email in ipairs(emails) do
        local from = email.from or ""
        if not seen[from] then
            seen[from] = true
            table.insert(senders, {
                name = email.from_name,
                address = from,
            })
        end
    end

    return senders
end

function XiYuanNotify:_schedule_delayed(notification)
    -- 占位实现，延迟通知调度
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 获取统计
-- @function get_stats
-- @treturn table 统计
function XiYuanNotify:get_stats()
    return {
        total_sent = self._stats.total_sent,
        total_read = self._stats.total_read,
        total_dismissed = self._stats.total_dismissed,
        unread_count = self._unread_count,
        by_type = self._stats.by_type,
        active_channels = self:_count_enabled_channels(),
    }
end

function XiYuanNotify:_count_enabled_channels()
    local count = 0
    for _, channel in pairs(self._channels) do
        if channel.enabled then
            count = count + 1
        end
    end
    return count
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanNotify.new,

    -- 常量
    TYPE = NOTIFY_TYPE,
    LEVEL = NOTIFY_LEVEL,
    CHANNEL = NOTIFY_CHANNEL,
}
