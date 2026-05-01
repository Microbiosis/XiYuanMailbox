--- XiYuanNotifyCore.lua - 通知核心管理器
--- 包含通知发送、过滤、聚合、渠道处理等核心功能
-- @module XiYuanNotifyCore
-- @release v3.2.0

-- 加载子模块
local XiYuanNotifyTypes = require("xiyan.ui.XiYuanNotifyTypes")
local XiYuanNotifyDesktop = require("xiyan.ui.XiYuanNotifyDesktop")

-- 类定义
local XiYuanNotifyCore = {}
XiYuanNotifyCore.__index = XiYuanNotifyCore

-- 模块级别的计数器，用于生成唯一ID
local _id_counter = 0

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建通知管理器
---@param options table|nil 配置选项
---@return table
function XiYuanNotifyCore.new(options)
    local self = setmetatable({}, XiYuanNotifyCore)

    -- 合并配置
    self._config = {}
    for k, v in pairs(XiYuanNotifyTypes.DEFAULT_CONFIG) do
        self._config[k] = v
    end
    if options then
        for k, v in pairs(options) do
            self._config[k] = v
        end
    end

    -- 通知存储
    self._notifications = {}
    self._unread_count = 0
    self._running = false

    -- 过滤器
    self._filters = {}
    for k, v in pairs(XiYuanNotifyTypes.DEFAULT_FILTERS) do
        self._filters[k] = v
    end

    -- 聚合
    self._aggregation = {}
    for k, v in pairs(XiYuanNotifyTypes.DEFAULT_AGGREGATION) do
        self._aggregation[k] = v
    end
    self._pending_aggregations = {}

    -- 渠道
    self._channels = self:_init_channels()

    -- 联系人
    self._contacts = {}

    -- 统计
    self._stats = {
        total_sent = 0,
        total_received = 0,
        total_read = 0,
        total_dismissed = 0,
        total_filtered = 0,
        total_aggregated = 0,
        by_type = {},
        by_priority = {},
    }

    -- 事件回调
    self._callbacks = {}

    -- 桌面通知后端
    self._desktop = XiYuanNotifyDesktop.new({
        force_backend = self._config.force_backend,
        timeout = self._config.desktop_timeout,
        default_icon = self._config.default_icon,
    })

    return self
end

------------------------------------------------------------------------------
-- 渠道初始化
------------------------------------------------------------------------------

function XiYuanNotifyCore:_init_channels()
    return {
        [XiYuanNotifyTypes.CHANNEL.DESKTOP] = {
            enabled = self._config.desktop_enabled,
            config = {},
        },
        [XiYuanNotifyTypes.CHANNEL.SOUND] = {
            enabled = self._config.sound_enabled,
            config = {},
        },
        [XiYuanNotifyTypes.CHANNEL.BADGE] = {
            enabled = self._config.badge_enabled,
            config = {},
        },
        [XiYuanNotifyTypes.CHANNEL.EMAIL_NOTIFY] = {
            enabled = false,
            config = {},
        },
    }
end

------------------------------------------------------------------------------
-- 核心通知方法
------------------------------------------------------------------------------

--- 发送通知
---@param notification table|string 通知对象或消息字符串
---@param options table|nil 选项
---@return string|nil 通知ID
function XiYuanNotifyCore:notify(notification, options)
    options = options or {}

    -- 字符串快捷方式
    if type(notification) == "string" then
        notification = {
            title = "通知",
            body = notification,
            type = XiYuanNotifyTypes.TYPE.INFO,
            level = XiYuanNotifyTypes.PRIORITY.NORMAL,
        }
    end

    -- 验证通知
    notification = self:_validate_notification(notification)
    if not notification then
        return nil
    end

    -- 应用过滤器
    if not self:_should_notify(notification) then
        self:_update_stats("filtered", notification)
        return nil
    end

    -- 处理聚合
    local group_id = self:_generate_group_id(notification)
    if self._aggregation.enabled and notification.type ~= XiYuanNotifyTypes.TYPE.URGENT then
        local existing = self:_find_similar_notification(group_id)
        if existing then
            return self:_update_grouped_notification(existing, notification)
        end
        notification.group_id = group_id
    end

    -- 检查免打扰
    if notification.level ~= XiYuanNotifyTypes.PRIORITY.URGENT and self:is_quiet_hours() then
        self:_queue_quiet_notification(notification)
        return notification.id
    end

    -- 发送通知
    return self:_send_notification(notification)
end

--- 验证通知
---@param notification table
---@return table|nil
function XiYuanNotifyCore:_validate_notification(notification)
    if not notification or type(notification) ~= "table" then
        return nil
    end

    notification.id = notification.id or self:_generate_id()
    notification.timestamp = notification.timestamp or os.time()
    notification.type = notification.type or XiYuanNotifyTypes.TYPE.INFO
    notification.level = notification.level or XiYuanNotifyTypes.PRIORITY.NORMAL
    notification.is_read = false
    notification.is_dismissed = false
    notification.metadata = notification.metadata or {}

    return notification
end

--- 生成通知ID
---@return string
function XiYuanNotifyCore:_generate_id()
    _id_counter = _id_counter + 1
    local time = os.time()
    -- 使用时间戳 + 计数器确保唯一性
    return string.format("notif_%d_%08x", time, _id_counter)
end

--- 发送通知
---@param notification table
---@return string
function XiYuanNotifyCore:_send_notification(notification)
    -- 存储通知
    self:_add_notification(notification)
    self:_update_stats("received", notification)

    -- 发送到各渠道
    self:_send_to_channels(notification)

    self:_update_stats("sent", notification)
    self:_emit("notification_sent", notification)

    return notification.id
end

------------------------------------------------------------------------------
-- 快捷通知方法
------------------------------------------------------------------------------

--- 新邮件通知
---@param email table
function XiYuanNotifyCore:notify_new_mail(email)
    local notif = {
        title = "新邮件",
        body = string.format("来自: %s\n主题: %s",
            email.from_name or email.from or "未知发件人",
            email.subject or "(无主题)"
        ),
        type = XiYuanNotifyTypes.TYPE.NEW_MAIL,
        level = XiYuanNotifyTypes.PRIORITY.NORMAL,
        metadata = {
            sender_name = email.from_name,
            sender_email = email.from,
            subject = email.subject,
            message_id = email.message_id,
        },
    }

    -- 分类
    notif.category = self:_categorize(notif)

    return self:notify(notif)
end

--- 成功通知
---@param message string
function XiYuanNotifyCore:notify_success(message)
    return self:notify({
        title = "成功",
        body = message,
        type = XiYuanNotifyTypes.TYPE.INFO,
        level = XiYuanNotifyTypes.PRIORITY.LOW,
        icon = XiYuanNotifyTypes.ICON.SUCCESS,
    })
end

--- 错误通知
---@param message string
function XiYuanNotifyCore:notify_error(message)
    return self:notify({
        title = "错误",
        body = message,
        type = XiYuanNotifyTypes.TYPE.ERROR,
        level = XiYuanNotifyTypes.PRIORITY.URGENT,
        icon = XiYuanNotifyTypes.ICON.ERROR,
    })
end

--- 警告通知
---@param message string
function XiYuanNotifyCore:notify_warning(message)
    return self:notify({
        title = "警告",
        body = message,
        type = XiYuanNotifyTypes.TYPE.WARNING,
        level = XiYuanNotifyTypes.PRIORITY.HIGH,
        icon = XiYuanNotifyTypes.ICON.WARNING,
    })
end

--- 信息通知
---@param message string
function XiYuanNotifyCore:notify_info(message)
    return self:notify({
        title = "提示",
        body = message,
        type = XiYuanNotifyTypes.TYPE.INFO,
        level = XiYuanNotifyTypes.PRIORITY.NORMAL,
        icon = XiYuanNotifyTypes.ICON.INFO,
    })
end

--- 进度通知
---@param task_id string
---@param progress number 0-100
---@param message string
function XiYuanNotifyCore:notify_progress(task_id, progress, message)
    local notif = {
        id = task_id,
        title = "进度",
        body = message or string.format("%d%%", progress),
        type = XiYuanNotifyTypes.TYPE.INFO,
        level = XiYuanNotifyTypes.PRIORITY.LOW,
        metadata = {
            progress = progress,
        },
    }

    return self:notify(notif)
end

--- 同步完成通知
---@param count number
function XiYuanNotifyCore:notify_sync_complete(count)
    return self:notify({
        title = "同步完成",
        body = string.format("已同步 %d 封新邮件", count),
        type = XiYuanNotifyTypes.TYPE.SYNC_COMPLETE,
        level = XiYuanNotifyTypes.PRIORITY.NORMAL,
        icon = XiYuanNotifyTypes.ICON.SYNC,
    })
end

--- 同步错误通知
---@param error_msg string
function XiYuanNotifyCore:notify_sync_error(error_msg)
    return self:notify({
        title = "同步失败",
        body = error_msg,
        type = XiYuanNotifyTypes.TYPE.SYNC_ERROR,
        level = XiYuanNotifyTypes.PRIORITY.HIGH,
        icon = XiYuanNotifyTypes.ICON.ERROR,
    })
end

--- 发送完成通知
---@param recipient string
function XiYuanNotifyCore:notify_send_complete(recipient)
    return self:notify({
        title = "发送成功",
        body = string.format("邮件已发送给 %s", recipient),
        type = XiYuanNotifyTypes.TYPE.SEND_COMPLETE,
        level = XiYuanNotifyTypes.PRIORITY.LOW,
        icon = XiYuanNotifyTypes.ICON.SEND,
    })
end

--- 发送失败通知
---@param error_msg string
function XiYuanNotifyCore:notify_send_failed(error_msg)
    return self:notify({
        title = "发送失败",
        body = error_msg,
        type = XiYuanNotifyTypes.TYPE.SEND_FAILED,
        level = XiYuanNotifyTypes.PRIORITY.HIGH,
        icon = XiYuanNotifyTypes.ICON.ERROR,
    })
end

--- 配额警告
---@param usage number 当前使用量 (字节)
---@param quota number 配额 (字节)
function XiYuanNotifyCore:notify_quota_warning(usage, quota)
    local percent = math.floor((usage / quota) * 100)
    return self:notify({
        title = "存储空间警告",
        body = string.format("邮箱已使用 %d%%，请及时清理", percent),
        type = XiYuanNotifyTypes.TYPE.QUOTA_WARNING,
        level = percent >= 90 and XiYuanNotifyTypes.PRIORITY.URGENT or XiYuanNotifyTypes.PRIORITY.HIGH,
        icon = XiYuanNotifyTypes.ICON.WARNING,
    })
end

--- 安全警告
---@param message string
function XiYuanNotifyCore:notify_security_alert(message)
    return self:notify({
        title = "安全警告",
        body = message,
        type = XiYuanNotifyTypes.TYPE.SECURITY_ALERT,
        level = XiYuanNotifyTypes.PRIORITY.URGENT,
        icon = XiYuanNotifyTypes.ICON.SECURITY,
    })
end

------------------------------------------------------------------------------
-- 过滤逻辑
------------------------------------------------------------------------------

--- 是否应发送通知
---@param notification table
---@return boolean
function XiYuanNotifyCore:_should_notify(notification)
    -- 检查总开关
    if not self._config.enabled then
        return false
    end

    -- 按类型过滤
    if self._filters.by_type[notification.type] == false then
        return false
    end

    -- 按优先级过滤
    if notification.level < self._filters.min_priority then
        return false
    end

    -- 免打扰期间仅允许紧急通知
    if self:is_quiet_hours() and notification.level < XiYuanNotifyTypes.PRIORITY.HIGH then
        if not self._config.allow_urgent_in_quiet then
            return false
        end
    end

    -- 静默发件人检查
    if notification.metadata and notification.metadata.sender_email then
        if self._filters.silent_senders[notification.metadata.sender_email] then
            return false
        end
    end

    return true
end

--- 过滤匹配
---@param notification table
---@param filter_options table
---@return boolean
function XiYuanNotifyCore:_notification_matches_filter(notification, filter_options)
    if filter_options.type and notification.type ~= filter_options.type then
        return false
    end

    if filter_options.level and notification.level ~= filter_options.level then
        return false
    end

    if filter_options.priority and notification.priority ~= filter_options.priority then
        return false
    end

    if filter_options.is_read == true and not notification.is_read then
        return false
    end

    if filter_options.is_read == false and notification.is_read then
        return false
    end

    if filter_options.is_dismissed == false and notification.is_dismissed then
        return false
    end

    return true
end

------------------------------------------------------------------------------
-- 聚合逻辑
------------------------------------------------------------------------------

--- 生成组ID
---@param notification table
---@return string
function XiYuanNotifyCore:_generate_group_id(notification)
    local strategy = self._aggregation.strategy

    if strategy == XiYuanNotifyTypes.AGGREGATION.SENDER then
        return notification.metadata and notification.metadata.sender_email or "unknown"
    elseif strategy == XiYuanNotifyTypes.AGGREGATION.THREAD then
        return notification.metadata and notification.metadata.thread_id or notification.id
    elseif strategy == XiYuanNotifyTypes.AGGREGATION.TIME then
        local time_bucket = math.floor(os.time() / self._aggregation.window) * self._aggregation.window
        return tostring(time_bucket)
    else
        return notification.type
    end
end

--- 查找相似通知
---@param group_id string
---@return table|nil
function XiYuanNotifyCore:_find_similar_notification(group_id)
    local now = os.time()
    local window = self._aggregation.window

    for _, notif in pairs(self._notifications) do
        if notif.group_id == group_id and (now - notif.timestamp) < window then
            return notif
        end
    end

    return nil
end

--- 更新聚合通知
---@param existing table
---@param new_notif table
---@return string
function XiYuanNotifyCore:_update_grouped_notification(existing, new_notif)
    existing.metadata.count = (existing.metadata.count or 1) + 1
    existing.group_count = existing.metadata.count
    existing.body = string.format("您有 %d 条新通知", existing.metadata.count)
    existing.timestamp = os.time()

    self:_update_stats("aggregated", existing)
    self:_emit("notification_grouped", existing, new_notif)

    return existing.id
end

--- 刷新聚合
function XiYuanNotifyCore:flush_aggregations()
    for _, notif in pairs(self._pending_aggregations) do
        self:_send_notification(notif)
    end
    self._pending_aggregations = {}
end

--- 队列免打扰通知
---@param notification table
function XiYuanNotifyCore:_queue_quiet_notification(notification)
    table.insert(self._pending_aggregations, notification)
end

------------------------------------------------------------------------------
-- 渠道处理
------------------------------------------------------------------------------

--- 发送至所有渠道
---@param notification table
function XiYuanNotifyCore:_send_to_channels(notification)
    for channel_name, channel in pairs(self._channels) do
        if channel.enabled then
            self:_send_to_channel(channel_name, notification)
        end
    end
end

--- 发送至单个渠道
---@param channel string
---@param notification table
function XiYuanNotifyCore:_send_to_channel(channel, notification)
    if channel == XiYuanNotifyTypes.CHANNEL.DESKTOP then
        self:_send_desktop_notification(notification)
    elseif channel == XiYuanNotifyTypes.CHANNEL.SOUND then
        self:_play_notification_sound(notification)
    elseif channel == XiYuanNotifyTypes.CHANNEL.BADGE then
        self:_send_badge_update(self._unread_count)
    end
end

--- 发送桌面通知
---@param notification table
function XiYuanNotifyCore:_send_desktop_notification(notification)
    local desktop_notif = {
        title = notification.title,
        body = notification.body,
        icon = notification.icon,
        level = notification.level,
        timeout = self._config.desktop_timeout,
    }

    local success, err = self._desktop:send(desktop_notif)
    if not success then
        self:_emit("desktop_send_failed", err)
    end
end

--- 播放通知声音
---@param notification table
function XiYuanNotifyCore:_play_notification_sound(notification)
    if not self._config.sound_enabled then
        return
    end

    local sound_name
    if notification.level == XiYuanNotifyTypes.PRIORITY.URGENT then
        sound_name = "Bell"
    elseif notification.type == XiYuanNotifyTypes.TYPE.ERROR then
        sound_name = "Basso"
    else
        sound_name = "Pop"
    end

    self._desktop:play_sound(sound_name)
end

--- 更新徽章
---@param count number
function XiYuanNotifyCore:_send_badge_update(count)
    self._desktop:get_badge_icon(count)
end

------------------------------------------------------------------------------
-- 通知管理
------------------------------------------------------------------------------

--- 添加通知
---@param notification table
function XiYuanNotifyCore:_add_notification(notification)
    self._notifications[notification.id] = notification
    self._unread_count = self._unread_count + 1
    self:_cleanup_expired()
    self:_enforce_limit()
end

--- 清理过期通知
function XiYuanNotifyCore:_cleanup_expired()
    local now = os.time()
    for id, notif in pairs(self._notifications) do
        if notif.expires_at and notif.expires_at < now then
            self._notifications[id] = nil
        end
    end
end

--- 强制限制数量
function XiYuanNotifyCore:_enforce_limit()
    local count = 0
    for _ in pairs(self._notifications) do
        count = count + 1
    end

    while count > self._config.max_notifications do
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

--- 获取通知
---@param options table|nil 过滤选项
---@return table[]
function XiYuanNotifyCore:get_notifications(options)
    local results = {}
    options = options or {}

    for _, notif in pairs(self._notifications) do
        if self:_notification_matches_filter(notif, options) then
            table.insert(results, notif)
        end
    end

    return results
end

--- 获取单个通知
---@param id string
---@return table|nil
function XiYuanNotifyCore:get_notification(id)
    return self._notifications[id]
end

--- 标记已读
---@param id string
function XiYuanNotifyCore:mark_read(id)
    local notif = self._notifications[id]
    if notif and not notif.is_read then
        notif.is_read = true
        self._unread_count = math.max(0, self._unread_count - 1)
        self:_update_stats("read", notif)
        self:_emit("notification_read", notif)
    end
end

--- 标记全部已读
function XiYuanNotifyCore:mark_all_read()
    for _, notif in pairs(self._notifications) do
        if not notif.is_read then
            notif.is_read = true
        end
    end
    self._unread_count = 0
    self:_emit("all_read")
end

--- 关闭通知
---@param id string
function XiYuanNotifyCore:dismiss(id)
    local notif = self._notifications[id]
    if notif then
        notif.is_dismissed = true
        if not notif.is_read then
            self._unread_count = math.max(0, self._unread_count - 1)
        end
        self:_update_stats("dismissed", notif)
        self:_emit("notification_dismissed", notif)
    end
end

--- 清除所有
function XiYuanNotifyCore:clear_all()
    for id, _ in pairs(self._notifications) do
        self._notifications[id] = nil
    end
    self._unread_count = 0
    self:_emit("all_cleared")
end

--- 删除通知
---@param id string
function XiYuanNotifyCore:delete(id)
    local notif = self._notifications[id]
    if notif then
        if not notif.is_read then
            self._unread_count = math.max(0, self._unread_count - 1)
        end
        self._notifications[id] = nil
        self:_emit("notification_deleted", notif)
    end
end

--- 获取未读数
---@return number
function XiYuanNotifyCore:get_unread_count()
    return self._unread_count
end

------------------------------------------------------------------------------
-- 免打扰
------------------------------------------------------------------------------

--- 设置免打扰
---@param preset string 预设
---@param start number|nil 开始时间
---@param end_hour number|nil 结束时间
function XiYuanNotifyCore:set_dnd(preset, start, end_hour)
    if preset == XiYuanNotifyTypes.DND_PRESET.OFF then
        self._config.quiet_hours_enabled = false
    elseif preset == XiYuanNotifyTypes.DND_PRESET.SLEEP then
        self._config.quiet_hours_enabled = true
        self._config.quiet_hours_start = 22
        self._config.quiet_hours_end = 8
        self._config.allow_urgent_in_quiet = true
    elseif preset == XiYuanNotifyTypes.DND_PRESET.MEETING then
        self._config.quiet_hours_enabled = true
        self._config.quiet_hours_start = start or 9
        self._config.quiet_hours_end = end_hour or 10
        self._config.allow_urgent_in_quiet = true
    elseif preset == XiYuanNotifyTypes.DND_PRESET.FOCUS then
        self._config.quiet_hours_enabled = true
        self._config.quiet_hours_start = start or 14
        self._config.quiet_hours_end = end_hour or 18
        self._config.allow_urgent_in_quiet = false
    elseif preset == XiYuanNotifyTypes.DND_PRESET.CUSTOM then
        self._config.quiet_hours_enabled = true
        self._config.quiet_hours_start = start
        self._config.quiet_hours_end = end_hour
        self._config.allow_urgent_in_quiet = false
    end
end

--- 是否免打扰
---@return boolean
function XiYuanNotifyCore:is_quiet_hours()
    return self._config.quiet_hours_enabled and self:_check_quiet_hours()
end

--- 检查免打扰时段
---@return boolean
function XiYuanNotifyCore:_check_quiet_hours()
    local now = os.date("*t")
    local current_hour = now.hour

    local start = self._config.quiet_hours_start or 22
    local end_hour = self._config.quiet_hours_end or 8

    if start <= end_hour then
        return current_hour >= start and current_hour < end_hour
    else
        return current_hour >= start or current_hour < end_hour
    end
end

------------------------------------------------------------------------------
-- 联系人管理
------------------------------------------------------------------------------

--- 添加联系人
---@param contact table
function XiYuanNotifyCore:add_contact(contact)
    if contact and contact.email then
        self._contacts[contact.email] = contact
    end
end

--- 是否联系人
---@param email string
---@return boolean
function XiYuanNotifyCore:is_contact(email)
    return self._contacts[email] ~= nil
end

------------------------------------------------------------------------------
-- 渠道管理
------------------------------------------------------------------------------

--- 启用渠道
---@param channel string
---@param config table|nil
function XiYuanNotifyCore:enable_channel(channel, config)
    if self._channels[channel] then
        self._channels[channel].enabled = true
        if config then
            self._channels[channel].config = config
        end
        self:_emit("channel_enabled", channel)
    end
end

--- 禁用渠道
---@param channel string
function XiYuanNotifyCore:disable_channel(channel)
    if self._channels[channel] then
        self._channels[channel].enabled = false
        self:_emit("channel_disabled", channel)
    end
end

--- 获取渠道状态
---@param channel string
---@return table|nil
function XiYuanNotifyCore:get_channel_status(channel)
    return self._channels[channel]
end

--- 列出渠道
---@return table[]
function XiYuanNotifyCore:list_channels()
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
-- 分类
------------------------------------------------------------------------------

--- 分类通知
---@param notification table
---@return string
function XiYuanNotifyCore:_categorize(notification)
    for category, rules in pairs(XiYuanNotifyTypes.CATEGORY_RULES) do
        if rules.type and notification.type == rules.type then
            return category
        end
        if rules.keyword and notification.body and notification.body:find(rules.keyword) then
            return category
        end
    end
    return "other"
end

--- 提取发件人
---@param emails table[]
---@return table[]
function XiYuanNotifyCore:_extract_senders(emails)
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

------------------------------------------------------------------------------
-- 事件系统
------------------------------------------------------------------------------

--- 注册事件
---@param event string
---@param callback function
function XiYuanNotifyCore:on(event, callback)
    if not self._callbacks[event] then
        self._callbacks[event] = {}
    end
    table.insert(self._callbacks[event], callback)
end

--- 触发事件
---@param event string
---@param ... any
function XiYuanNotifyCore:_emit(event, ...)
    local callbacks = self._callbacks[event]
    if callbacks then
        for _, callback in ipairs(callbacks) do
            pcall(callback, ...)
        end
    end
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 更新统计
---@param action string
---@param notification table
function XiYuanNotifyCore:_update_stats(action, notification)
    local type_key = notification.type
    local priority_key = tostring(notification.level)

    if not self._stats.by_type[type_key] then
        self._stats.by_type[type_key] = { received = 0, shown = 0 }
    end
    if not self._stats.by_priority[priority_key] then
        self._stats.by_priority[priority_key] = { received = 0, shown = 0 }
    end

    if action == "received" or action == "sent" then
        self._stats.total_received = self._stats.total_received + 1
        self._stats.by_type[type_key].received = self._stats.by_type[type_key].received + 1
        self._stats.by_priority[priority_key].received = self._stats.by_priority[priority_key].received + 1
    elseif action == "filtered" then
        self._stats.total_filtered = self._stats.total_filtered + 1
    elseif action == "aggregated" then
        self._stats.total_aggregated = self._stats.total_aggregated + 1
    elseif action == "read" then
        self._stats.total_read = self._stats.total_read + 1
    elseif action == "dismissed" then
        self._stats.total_dismissed = self._stats.total_dismissed + 1
    end
end

--- 获取统计
---@return table
function XiYuanNotifyCore:get_stats()
    return {
        total_sent = self._stats.total_sent,
        total_received = self._stats.total_received,
        total_read = self._stats.total_read,
        total_dismissed = self._stats.total_dismissed,
        total_filtered = self._stats.total_filtered,
        total_aggregated = self._stats.total_aggregated,
        unread_count = self._unread_count,
        by_type = self._stats.by_type,
        by_priority = self._stats.by_priority,
        active_channels = self:_count_enabled_channels(),
    }
end

function XiYuanNotifyCore:_count_enabled_channels()
    local count = 0
    for _, channel in pairs(self._channels) do
        if channel.enabled then
            count = count + 1
        end
    end
    return count
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

--- 获取配置
---@return table
function XiYuanNotifyCore:get_config()
    return {
        config = self._config,
        filters = self._filters,
        aggregation = self._aggregation,
    }
end

--- 更新配置
---@param new_config table
function XiYuanNotifyCore:update_config(new_config)
    if new_config.config then
        for k, v in pairs(new_config.config) do
            self._config[k] = v
        end
    end
    if new_config.filters then
        for k, v in pairs(new_config.filters) do
            self._filters[k] = v
        end
    end
    if new_config.aggregation then
        for k, v in pairs(new_config.aggregation) do
            self._aggregation[k] = v
        end
    end
end

--- 合并配置
---@param target table
---@param source table
function XiYuanNotifyCore:_merge_config(target, source)
    for k, v in pairs(source) do
        if type(v) == "table" then
            target[k] = target[k] or {}
            self:_merge_config(target[k], v)
        else
            target[k] = v
        end
    end
end

--- 启用/禁用通知
---@param enabled boolean
function XiYuanNotifyCore:set_enabled(enabled)
    self._config.enabled = enabled
end

--- 获取桌面后端信息
---@return table
function XiYuanNotifyCore:get_desktop_backend()
    return self._desktop:get_backend_info()
end

------------------------------------------------------------------------------
-- 运行状态
------------------------------------------------------------------------------

--- 启动
function XiYuanNotifyCore:start()
    self._running = true
    self:_emit("started")
end

--- 停止
function XiYuanNotifyCore:stop()
    self._running = false
    self:flush_aggregations()
    self:_emit("stopped")
end

--- 是否运行中
---@return boolean
function XiYuanNotifyCore:is_running()
    return self._running
end

------------------------------------------------------------------------------
-- 模板方法
------------------------------------------------------------------------------

--- 从模板创建通知
---@param template_name string
---@param params table
---@return table
function XiYuanNotifyCore.from_template(template_name, params)
    local template = XiYuanNotifyTypes.TEMPLATE[template_name]
    if not template then
        return nil
    end

    return {
        title = template.title:gsub("{{([^}]+)}}", function(key)
            return params[key] or key
        end),
        body = template.body:gsub("{{([^}]+)}}", function(key)
            return params[key] or key
        end),
        type = template.type,
        level = template.level,
        icon = template.icon,
        metadata = params,
    }
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    -- 类引用
    _class = XiYuanNotifyCore,

    -- 实例方法
    new = XiYuanNotifyCore.new,
    from_template = XiYuanNotifyCore.from_template,

    -- 常量
    TYPE = XiYuanNotifyTypes.TYPE,
    PRIORITY = XiYuanNotifyTypes.PRIORITY,
    LEVEL = XiYuanNotifyTypes.PRIORITY,
    CHANNEL = XiYuanNotifyTypes.CHANNEL,
    DND_PRESET = XiYuanNotifyTypes.DND_PRESET,
    AGGREGATION = XiYuanNotifyTypes.AGGREGATION,
    BACKEND = XiYuanNotifyDesktop.BACKEND,
    ICON = XiYuanNotifyTypes.ICON,
    TEMPLATE = XiYuanNotifyTypes.TEMPLATE,
    CATEGORY_RULES = XiYuanNotifyTypes.CATEGORY_RULES,
}
