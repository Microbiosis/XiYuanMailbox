--[[
    XiYuanNotifier - 通知管理器
    汐源邮箱 - 潮汐之源，连接无限

    统一管理所有通知，支持智能过滤、免打扰、聚合等功能。
]]

local XiYuanNotification = require("xiyan.service.XiYuanNotification")

local XiYuanNotifier = {}
XiYuanNotifier.__index = XiYuanNotifier

-- 默认配置
XiYuanNotifier.DEFAULT_CONFIG = {
    -- 启用状态
    enabled = true,
    enabled_channels = {
        [XiYuanNotification.CHANNEL.DESKTOP] = true,
        [XiYuanNotification.CHANNEL.SOUND] = true,
        [XiYuanNotification.CHANNEL.BADGE] = true,
        [XiYuanNotification.CHANNEL.EMAIL] = false,
        [XiYuanNotification.CHANNEL.SMS] = false
    },

    -- 免打扰
    dnd = {
        preset = XiYuanNotification.DND_PRESET.OFF,
        start_hour = nil,
        end_hour = nil,
        allow_urgent = false
    },

    -- 聚合设置
    aggregation = {
        enabled = true,
        strategy = XiYuanNotification.AGGREGATION.SENDER,
        time_window = 300  -- 5分钟内聚合
    },

    -- 过滤规则
    filters = {
        notify_starred = true,      -- 标记为重要的邮件
        notify_from_contacts = true, -- 来自联系人的邮件
        notify_from_strangers = true, -- 来自陌生人的邮件
        notify_from_newsletter = false, -- 订阅邮件
        notify_from_promo = false,   -- 促销邮件
        notify_threads = true,       -- 会话通知
        max_subject_length = 100    -- 主题最大显示长度
    },

    -- 通知限制
    limits = {
        max_notifications = 50,     -- 最大通知数
        max_per_sender = 10,         -- 每发件人最大通知数
        cooldown = 5000              -- 冷却时间(ms)
    },

    -- 声音设置
    sound = {
        enabled = true,
        volume = 80,
        new_mail_sound = "new_mail.wav",
        important_sound = "important.wav",
        error_sound = "error.wav"
    },

    -- 角标设置
    badge = {
        enabled = true,
        show_count = true,
        max_count = 99
    }
}

-- 创建通知管理器实例
function XiYuanNotifier.new(config)
    local self = setmetatable({}, XiYuanNotifier)

    -- 合并配置
    self._config = XiYuanNotifier.merge_config(XiYuanNotifier.DEFAULT_CONFIG, config or {})

    -- 通知存储
    self._notifications = {}        -- 所有通知
    self._pending_queue = {}        -- 待处理队列
    self._aggregation_buffer = {}  -- 聚合缓冲

    -- 通知处理器
    self._handlers = {
        [XiYuanNotification.CHANNEL.DESKTOP] = nil,
        [XiYuanNotification.CHANNEL.SOUND] = nil,
        [XiYuanNotification.CHANNEL.BADGE] = nil,
        [XiYuanNotification.CHANNEL.EMAIL] = nil,
        [XiYuanNotification.CHANNEL.SMS] = nil
    }

    -- 回调函数
    self._callbacks = {
        on_notification = nil,      -- 通知触发回调
        on_aggregation = nil,       -- 聚合回调
        on_filtered = nil,           -- 过滤回调
        on_error = nil               -- 错误回调
    }

    -- 统计
    self._stats = {
        total_received = 0,
        total_shown = 0,
        total_filtered = 0,
        total_aggregated = 0,
        last_notification = nil,
        by_type = {},
        by_priority = {}
    }

    -- 冷却追踪
    self._cooldowns = {}

    -- 联系人缓存
    self._contacts = {}

    -- 运行状态
    self._running = false

    return self
end

-- 合并配置
function XiYuanNotifier.merge_config(default, custom)
    local result = {}

    -- 先复制 default 的所有键
    for k, v in pairs(default) do
        if type(v) == "table" then
            result[k] = XiYuanNotifier.merge_config(v, custom[k] or {})
        else
            result[k] = v
        end
    end

    -- 再用 custom 的值覆盖
    for k, v in pairs(custom) do
        if type(v) == "table" and type(result[k]) == "table" then
            -- 两者都是表，递归合并
            result[k] = XiYuanNotifier.merge_config(result[k], v)
        else
            result[k] = v
        end
    end

    return result
end

-- 注册通知处理器
function XiYuanNotifier:register_handler(channel, handler)
    -- 检查 channel 是否为有效的通知渠道
    local valid = false
    for _, valid_channel in pairs(XiYuanNotification.CHANNEL) do
        if channel == valid_channel then
            valid = true
            break
        end
    end

    if not valid then
        return false, "Unknown channel: " .. tostring(channel)
    end

    self._handlers[channel] = handler
    return true
end

-- 注册回调函数
function XiYuanNotifier:on(event, callback)
    -- 检查 event 是否为有效的事件名
    local valid = false
    for _, valid_event in pairs({"on_notification", "on_aggregation", "on_filtered", "on_error"}) do
        if event == valid_event then
            valid = true
            break
        end
    end

    if not valid then
        return false, "Unknown event: " .. tostring(event)
    end

    self._callbacks[event] = callback
    return true
end

-- 设置联系人数据
function XiYuanNotifier:set_contacts(contacts)
    self._contacts = {}
    for _, contact in ipairs(contacts or {}) do
        self._contacts[contact.email] = contact
    end
end

-- 添加联系人
function XiYuanNotifier:add_contact(contact)
    if contact and contact.email then
        self._contacts[contact.email] = contact
    end
end

-- 检查是否在联系人列表
function XiYuanNotifier:is_contact(email)
    return self._contacts[email] ~= nil
end

-- 发送通知
function XiYuanNotifier:notify(notification_or_data)
    self._stats.total_received = self._stats.total_received + 1

    -- 转换数据为通知对象
    local notification
    if type(notification_or_data) == "table" and notification_or_data.id then
        notification = notification_or_data
    else
        notification = XiYuanNotification.new(notification_or_data)
    end

    -- 更新统计
    self:_update_stats("received", notification)

    -- 检查是否启用
    if not self._config.enabled then
        return false, "Notifications disabled"
    end

    -- 应用分类规则
    notification = XiYuanNotification.apply_category_rules(notification)

    -- 过滤检查
    local filtered, reason = self:_filter(notification)
    if filtered then
        self._stats.total_filtered = self._stats.total_filtered + 1
        self:_trigger_callback("on_filtered", notification, reason)
        return false, reason
    end

    -- 免打扰检查
    if self:_is_in_dnd(notification) then
        return false, "In DND mode"
    end

    -- 冷却检查
    if self:_is_in_cooldown(notification) then
        return false, "In cooldown"
    end

    -- 聚合检查
    if self._config.aggregation.enabled then
        local aggregated = self:_try_aggregate(notification)
        if aggregated then
            self._stats.total_aggregated = self._stats.total_aggregated + 1
            return true, "Aggregated"
        end
    end

    -- 添加到队列
    table.insert(self._pending_queue, notification)

    -- 触发回调
    self:_trigger_callback("on_notification", notification)

    return true, notification
end

-- 过滤通知
function XiYuanNotifier:_filter(notification)
    local filters = self._config.filters

    -- 根据类型过滤
    if notification.type == XiYuanNotification.TYPE.NEW_MAIL then
        -- 检查是否为订阅/促销邮件
        if notification.category == "促销" and not filters.notify_from_promo then
            return true, "Promotional mail filtered"
        end
        if notification.category == "社交" and not filters.notify_from_newsletter then
            return true, "Newsletter filtered"
        end

        -- 检查联系人
        if self:is_contact(notification.sender) then
            if not filters.notify_from_contacts then
                return true, "Contact mail filtered"
            end
        else
            if not filters.notify_from_strangers then
                return true, "Unknown sender filtered"
            end
        end

        -- 检查标记
        if notification.tags and notification.tags.starred then
            if not filters.notify_starred then
                return true, "Starred mail filtered"
            end
        end
    end

    -- 检查通知限制
    local sender_count = self:_count_by_sender(notification.sender)
    if sender_count >= self._config.limits.max_per_sender then
        return true, "Too many from sender"
    end

    if #self._notifications >= self._config.limits.max_notifications then
        return true, "Notification limit reached"
    end

    return false
end

-- 检查免打扰
function XiYuanNotifier:_is_in_dnd(notification)
    local dnd_config = self._config.dnd

    if not dnd_config or dnd_config.preset == XiYuanNotification.DND_PRESET.OFF then
        return false
    end

    -- 检查紧急通知是否允许
    if notification.priority == XiYuanNotification.PRIORITY.URGENT then
        if dnd_config.allow_urgent then
            return false
        end
    end

    -- 检查是否在免打扰时段
    return XiYuanNotification.is_in_dnd(dnd_config)
end

-- 检查冷却时间
function XiYuanNotifier:_is_in_cooldown(notification)
    local sender = notification.sender or "unknown"
    local now = os.time() * 1000

    if self._cooldowns[sender] then
        if now - self._cooldowns[sender] < self._config.limits.cooldown then
            return true
        end
    end

    self._cooldowns[sender] = now
    return false
end

-- 尝试聚合通知
function XiYuanNotifier:_try_aggregate(notification)
    local strategy = self._config.aggregation.strategy
    local key = self:_get_aggregation_key(notification, strategy)

    if not key then
        return false
    end

    local now = os.time()

    -- 查找或创建聚合组
    if self._aggregation_buffer[key] then
        local group = self._aggregation_buffer[key]
        if now - group.created_at <= self._config.aggregation.time_window then
            -- 聚合到现有组
            group.count = group.count + 1
            group.notifications[#group.notifications + 1] = notification

            -- 更新聚合通知
            group.notification.group_count = group.count
            group.notification.body = self:_format_aggregated_body(group)

            return true
        else
            -- 超时，刷新聚合组
            self:_flush_aggregation_group(key)
        end
    end

    -- 创建新聚合组
    local aggregated = XiYuanNotification.new({
        type = notification.type,
        title = notification.title,
        body = notification.body,
        sender = notification.sender,
        priority = notification.priority,
        group_count = 1,
        aggregation_key = key
    })

    self._aggregation_buffer[key] = {
        created_at = now,
        count = 1,
        notifications = {notification},
        notification = aggregated
    }

    return false
end

-- 获取聚合键
function XiYuanNotifier:_get_aggregation_key(notification, strategy)
    if strategy == XiYuanNotification.AGGREGATION.SENDER then
        return "sender:" .. (notification.sender or "unknown")
    elseif strategy == XiYuanNotification.AGGREGATION.THREAD then
        return "thread:" .. (notification.thread_id or notification.mail_id or "none")
    elseif strategy == XiYuanNotification.AGGREGATION.TIME then
        local minute = math.floor(os.time() / 60)
        return "time:" .. minute
    end
    return nil
end

-- 格式化聚合后的内容
function XiYuanNotifier:_format_aggregated_body(group)
    if group.count == 1 then
        return group.notifications[1].body
    end

    local senders = {}
    for _, n in ipairs(group.notifications) do
        if n.sender and not senders[n.sender] then
            senders[n.sender] = true
        end
    end

    local sender_count = 0
    for _ in pairs(senders) do sender_count = sender_count + 1 end

    if sender_count == 1 then
        return string.format("来自 %s 的 %d 封新邮件", next(senders), group.count)
    else
        return string.format("%d 封新邮件", group.count)
    end
end

-- 刷新聚合组
function XiYuanNotifier:_flush_aggregation_group(key)
    local group = self._aggregation_buffer[key]
    if group then
        table.insert(self._pending_queue, group.notification)
        self._aggregation_buffer[key] = nil
    end
end

-- 刷新所有聚合组
function XiYuanNotifier:flush_aggregations()
    for key, _ in pairs(self._aggregation_buffer) do
        self:_flush_aggregation_group(key)
    end
end

-- 处理待处理队列
function XiYuanNotifier:process_queue()
    self:flush_aggregations()

    local processed = 0
    while #self._pending_queue > 0 do
        local notification = table.remove(self._pending_queue, 1)
        self:_show_notification(notification)
        processed = processed + 1
    end

    return processed
end

-- 显示通知
function XiYuanNotifier:_show_notification(notification)
    -- 调用各渠道处理器
    for _, channel in ipairs(notification.channels) do
        if self._config.enabled_channels[channel] then
            local handler = self._handlers[channel]
            if handler then
                local success, err = pcall(handler.show, handler, notification)
                if not success then
                    self:_trigger_callback("on_error", "Handler error: " .. tostring(err))
                end
            end
        end
    end

    -- 标记为已展示
    notification:mark_shown()

    -- 添加到历史
    table.insert(self._notifications, notification)

    -- 更新统计
    self._stats.total_shown = self._stats.total_shown + 1
    self._stats.last_notification = notification
    self:_update_stats("shown", notification)
end

-- 更新统计
function XiYuanNotifier:_update_stats(action, notification)
    local type_key = notification.type
    local priority_key = tostring(notification.priority)

    if not self._stats.by_type[type_key] then
        self._stats.by_type[type_key] = {received = 0, shown = 0}
    end
    if not self._stats.by_priority[priority_key] then
        self._stats.by_priority[priority_key] = {received = 0, shown = 0}
    end

    if action == "received" then
        self._stats.by_type[type_key].received = self._stats.by_type[type_key].received + 1
        self._stats.by_priority[priority_key].received = self._stats.by_priority[priority_key].received + 1
    elseif action == "shown" then
        self._stats.by_type[type_key].shown = self._stats.by_type[type_key].shown + 1
        self._stats.by_priority[priority_key].shown = self._stats.by_priority[priority_key].shown + 1
    end
end

-- 触发回调
function XiYuanNotifier:_trigger_callback(event, ...)
    local callback = self._callbacks[event]
    if callback then
        pcall(callback, ...)
    end
end

-- 获取通知数量
function XiYuanNotifier:_count_by_sender(sender)
    local count = 0
    for _, n in ipairs(self._notifications) do
        if n.sender == sender then
            count = count + 1
        end
    end
    return count
end

-- 获取未读通知数
function XiYuanNotifier:get_unread_count()
    local count = 0
    for _, n in ipairs(self._notifications) do
        if n.status ~= XiYuanNotification.STATUS.DISMISSED and
           n.status ~= XiYuanNotification.STATUS.ACTIONED then
            count = count + 1
        end
    end
    return count
end

-- 获取所有通知
function XiYuanNotifier:get_notifications(options)
    options = options or {}
    local result = {}

    for _, n in ipairs(self._notifications) do
        local include = true

        if options.type and n.type ~= options.type then
            include = false
        end

        if options.priority and n.priority ~= options.priority then
            include = false
        end

        if options.status and n.status ~= options.status then
            include = false
        end

        if options.since and n.created_at < options.since then
            include = false
        end

        if options.limit and #result >= options.limit then
            break
        end

        if include then
            table.insert(result, n)
        end
    end

    return result
end

-- 标记通知为已操作
function XiYuanNotifier:mark_actioned(notification_id)
    for _, n in ipairs(self._notifications) do
        if n.id == notification_id then
            n:mark_actioned()
            return true
        end
    end
    return false
end

-- 标记所有通知为已读
function XiYuanNotifier:mark_all_read()
    for _, n in ipairs(self._notifications) do
        if n.status == XiYuanNotification.STATUS.SHOWN then
            n:mark_actioned()
        end
    end
    return true
end

-- 清除历史通知
function XiYuanNotifier:clear_history()
    self._notifications = {}
    return true
end

-- 设置免打扰
function XiYuanNotifier:set_dnd(preset, start_hour, end_hour)
    self._config.dnd = XiYuanNotification.set_dnd_preset(preset, start_hour, end_hour)
    return self._config.dnd
end

-- 启用/禁用通知
function XiYuanNotifier:set_enabled(enabled)
    self._config.enabled = enabled
end

-- 启用/禁用渠道
function XiYuanNotifier:set_channel_enabled(channel, enabled)
    self._config.enabled_channels[channel] = enabled
end

-- 获取统计信息
function XiYuanNotifier:get_stats()
    return {
        total_received = self._stats.total_received,
        total_shown = self._stats.total_shown,
        total_filtered = self._stats.total_filtered,
        total_aggregated = self._stats.total_aggregated,
        last_notification = self._stats.last_notification and self._stats.last_notification:get_summary(),
        by_type = self._stats.by_type,
        by_priority = self._stats.by_priority,
        pending_count = #self._pending_queue
    }
end

-- 获取配置
function XiYuanNotifier:get_config()
    return self._config
end

-- 更新配置
function XiYuanNotifier:update_config(config)
    self._config = XiYuanNotifier.merge_config(self._config, config)
    return self._config
end

-- 启动
function XiYuanNotifier:start()
    self._running = true
    return true
end

-- 停止
function XiYuanNotifier:stop()
    self._running = false
    -- 处理剩余通知
    self:process_queue()
    return true
end

-- 是否运行中
function XiYuanNotifier:is_running()
    return self._running
end

return XiYuanNotifier
