--[[
    XiYuanNotify - XiYuan Mailbox 通知系统

    汐源邮箱 - 潮汐之源，连接无限

    提供系统通知、桌面通知、邮件提醒等功能。
    支持多种桌面后端（Linux/macOS/Windows）和智能过滤功能。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanNotify = {}
XiYuanNotify.__index = XiYuanNotify

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 通知类型（兼容旧版 + 新增邮件相关类型）
XiYuanNotify.TYPE = {
    -- 通用类型
    INFO = "info",
    SUCCESS = "success",
    WARNING = "warning",
    ERROR = "error",
    SYSTEM = "system",

    -- UI 渠道类型
    EMAIL = "email",
    CALENDAR = "calendar",

    -- 邮件相关类型（新增）
    NEW_MAIL = "new_mail",
    REPLY = "reply",
    FORWARD = "forward",
    MENTION = "mention",
    IMPORTANT = "important",
    SCHEDULED = "scheduled",
    SYNC_COMPLETE = "sync_complete",
    SYNC_ERROR = "sync_error",
    SEND_COMPLETE = "send_complete",
    SEND_FAILED = "send_failed",
    QUOTA_WARNING = "quota_warning",
    SECURITY_ALERT = "security_alert",
}

--- 通知级别
XiYuanNotify.PRIORITY = {
    LOW = 0,
    NORMAL = 1,
    HIGH = 2,
    URGENT = 3
}

--- 通知渠道
XiYuanNotify.CHANNEL = {
    TOAST = "toast",
    BANNER = "banner",
    BADGE = "badge",
    DOCK = "dock",
    SOUND = "sound",
    EMAIL_NOTIFY = "email",
    DESKTOP = "desktop",
}

--- 免打扰预设
XiYuanNotify.DND_PRESET = {
    OFF = "off",
    SLEEP = "sleep",
    MEETING = "meeting",
    FOCUS = "focus",
    CUSTOM = "custom",
}

--- 聚合策略
XiYuanNotify.AGGREGATION = {
    NONE = "none",
    SENDER = "sender",
    THREAD = "thread",
    TIME = "time",
}

--- 桌面通知后端
XiYuanNotify.BACKEND = {
    LIBNOTIFY = "libnotify",
    DUNST = "dunst",
    KDE_NOTIFY = "kde_notify",
    GNOME_NOTIFY = "gnome_notify",
    MACOS = "macos",
    WINDOWS = "windows",
    TERMINAL = "terminal",
}

--- 通知图标
XiYuanNotify.ICON = {
    MAIL = "mail-unread",
    IMPORTANT = "mail-important",
    SEND = "mail-sent",
    ERROR = "dialog-error",
    WARNING = "dialog-warning",
    INFO = "dialog-information",
    SYNC = "sync",
    ALARM = "alarm",
    SUCCESS = "dialog-information",
}

--- 默认通知模板
XiYuanNotify.TEMPLATE = {
    [XiYuanNotify.TYPE.NEW_MAIL] = {
        title = "新邮件",
        body = "来自 %{sender} 的邮件: %{subject}",
        icon = XiYuanNotify.ICON.MAIL,
    },
    [XiYuanNotify.TYPE.REPLY] = {
        title = "收到回复",
        body = "%{sender} 回复了你的邮件: %{subject}",
        icon = XiYuanNotify.ICON.MAIL,
    },
    [XiYuanNotify.TYPE.FORWARD] = {
        title = "邮件转发",
        body = "%{sender} 转发了一封邮件给你",
        icon = XiYuanNotify.ICON.SEND,
    },
    [XiYuanNotify.TYPE.MENTION] = {
        title = "@提及你",
        body = "%{sender} 在邮件中提及了你: %{subject}",
        icon = XiYuanNotify.ICON.MAIL,
    },
    [XiYuanNotify.TYPE.IMPORTANT] = {
        title = "重要邮件",
        body = "来自 %{sender} 的重要邮件: %{subject}",
        icon = XiYuanNotify.ICON.IMPORTANT,
    },
    [XiYuanNotify.TYPE.SCHEDULED] = {
        title = "定时提醒",
        body = "%{subject}",
        icon = XiYuanNotify.ICON.ALARM,
    },
    [XiYuanNotify.TYPE.SYNC_COMPLETE] = {
        title = "同步完成",
        body = "邮箱同步已完成，共同步 %{count} 封邮件",
        icon = XiYuanNotify.ICON.SYNC,
    },
    [XiYuanNotify.TYPE.SYNC_ERROR] = {
        title = "同步失败",
        body = "邮箱同步失败: %{error}",
        icon = XiYuanNotify.ICON.ERROR,
    },
    [XiYuanNotify.TYPE.SEND_COMPLETE] = {
        title = "发送成功",
        body = "邮件已成功发送: %{subject}",
        icon = XiYuanNotify.ICON.SEND,
    },
    [XiYuanNotify.TYPE.SEND_FAILED] = {
        title = "发送失败",
        body = "邮件发送失败: %{error}",
        icon = XiYuanNotify.ICON.ERROR,
    },
    [XiYuanNotify.TYPE.QUOTA_WARNING] = {
        title = "存储空间警告",
        body = "邮箱存储空间已使用 %{percent}%，建议清理",
        icon = XiYuanNotify.ICON.WARNING,
    },
    [XiYuanNotify.TYPE.SECURITY_ALERT] = {
        title = "安全警告",
        body = "%{message}",
        icon = XiYuanNotify.ICON.WARNING,
    },
}

--- 通知分类规则
XiYuanNotify.CATEGORY_RULES = {
    {
        name = "紧急",
        priority = XiYuanNotify.PRIORITY.URGENT,
        conditions = {
            flags = {"urgent", "flagged"},
            from_domains = nil,
        },
    },
    {
        name = "重要",
        priority = XiYuanNotify.PRIORITY.HIGH,
        conditions = {
            flags = {"important"},
            from_domains = nil,
        },
    },
    {
        name = "社交",
        priority = XiYuanNotify.PRIORITY.NORMAL,
        conditions = {
            flags = nil,
            from_domains = {"social.com", "linkedin.com", "twitter.com"},
        },
    },
    {
        name = "促销",
        priority = XiYuanNotify.PRIORITY.LOW,
        conditions = {
            flags = nil,
            from_domains = {"promo.com", "newsletter.com"},
        },
    },
}

--- 默认配置
XiYuanNotify.DEFAULT_CONFIG = {
    enabled = true,
    sound_enabled = true,
    badge_enabled = true,
    desktop_enabled = true,
    email_notify_enabled = true,
    quiet_hours_enabled = false,
    quiet_hours_start = 22,
    quiet_hours_end = 8,
    allow_urgent_in_quiet = true,
    max_notifications = 50,
    auto_dismiss_delay = 5,
    group_similar = true,
    group_window = 300,
    desktop_timeout = 5000,
}

--- 默认过滤配置
XiYuanNotify.DEFAULT_FILTERS = {
    notify_starred = true,
    notify_from_contacts = true,
    notify_from_strangers = true,
    notify_from_newsletter = false,
    notify_from_promo = false,
    notify_threads = true,
    max_subject_length = 100,
}

--- 默认聚合配置
XiYuanNotify.DEFAULT_AGGREGATION = {
    enabled = true,
    strategy = XiYuanNotify.AGGREGATION.SENDER,
    time_window = 300,
}

------------------------------------------------------------------------------
-- 通知对象类型定义
------------------------------------------------------------------------------

---@class Notification
---@field id string 通知 ID
---@field type string 通知类型
---@field level string 通知级别
---@field priority number 优先级 (0-3)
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
---@field sender string 发件人邮箱
---@field subject string 邮件主题
---@field timestamp number 时间戳
---@field expires_at number 过期时间
---@field is_read boolean 是否已读
---@field is_dismissed boolean 是否已忽略
---@field is_pinned boolean 是否固定
---@field group_id string 组 ID
---@field group_count number 聚合数量
---@field category string 分类
---@field tags table 标签
---@field metadata table 元数据

---@class NotificationChannel
---@field name string 渠道名
---@field enabled boolean 是否启用
---@field config table 渠道配置

------------------------------------------------------------------------------
-- XiYuanNotify 实现
------------------------------------------------------------------------------

--- 创建通知管理器
---@param options table|nil 配置选项
---@return XiYuanNotify
function XiYuanNotify.new(options)
    local self = setmetatable({}, XiYuanNotify)

    -- 合并配置
    self._config = self:_merge_config(XiYuanNotify.DEFAULT_CONFIG, options or {})

    -- 过滤配置
    self._filters = self:_merge_config(XiYuanNotify.DEFAULT_FILTERS, options and options.filters or {})

    -- 聚合配置
    self._aggregation = self:_merge_config(XiYuanNotify.DEFAULT_AGGREGATION, options and options.aggregation or {})

    -- 通知存储
    self._notifications = {}
    self._recent = {}
    self._unread_count = 0

    -- 聚合缓冲
    self._aggregation_buffer = {}

    -- 联系人缓存
    self._contacts = {}

    -- 冷却追踪
    self._cooldowns = {}

    -- 渠道
    self._channels = {
        [XiYuanNotify.CHANNEL.TOAST] = { name = "Toast", enabled = true, config = {} },
        [XiYuanNotify.CHANNEL.BANNER] = { name = "Banner", enabled = true, config = {} },
        [XiYuanNotify.CHANNEL.BADGE] = { name = "Badge", enabled = true, config = {} },
        [XiYuanNotify.CHANNEL.DOCK] = { name = "Dock", enabled = true, config = {} },
        [XiYuanNotify.CHANNEL.SOUND] = { name = "Sound", enabled = true, config = {} },
        [XiYuanNotify.CHANNEL.EMAIL_NOTIFY] = { name = "Email", enabled = true, config = {} },
        [XiYuanNotify.CHANNEL.DESKTOP] = { name = "Desktop", enabled = true, config = {} },
    }

    -- 桌面通知后端
    self._desktop_backend = self:_detect_desktop_backend()

    -- 事件回调
    self._callbacks = {}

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

    -- 运行状态
    self._running = false

    return self
end

------------------------------------------------------------------------------
-- 配置合并
------------------------------------------------------------------------------

function XiYuanNotify:_merge_config(default, custom)
    local result = {}

    for k, v in pairs(default) do
        if type(v) == "table" then
            result[k] = self:_merge_config(v, custom[k] or {})
        else
            result[k] = v
        end
    end

    for k, v in pairs(custom) do
        if type(v) == "table" and type(result[k]) == "table" then
            result[k] = self:_merge_config(result[k], v)
        else
            result[k] = v
        end
    end

    return result
end

------------------------------------------------------------------------------
-- 桌面通知后端检测
------------------------------------------------------------------------------

function XiYuanNotify:_detect_desktop_backend()
    local handle = io.popen("uname -s 2>/dev/null")
    local os_name = handle and handle:read("*a") or ""
    if handle then handle:close() end

    os_name = os_name:gsub("%s+", "")

    if os_name == "Darwin" then
        return XiYuanNotify.BACKEND.MACOS
    elseif os_name == "Linux" then
        return self:_detect_linux_backend()
    elseif os_name == "Windows" or os_name == "MINGW" then
        return XiYuanNotify.BACKEND.WINDOWS
    else
        return XiYuanNotify.BACKEND.TERMINAL
    end
end

function XiYuanNotify:_detect_linux_backend()
    local desktop = os.getenv("XDG_CURRENT_DESKTOP") or ""
    local session = os.getenv("GDMSESSION") or ""

    if desktop:find("KDE") or session:find("kde") then
        if os.execute("which kdialog > /dev/null 2>&1") == 0 then
            return XiYuanNotify.BACKEND.KDE_NOTIFY
        end
    end

    if desktop:find("GNOME") or session:find("gnome") then
        if os.execute("which notify-send > /dev/null 2>&1") == 0 then
            return XiYuanNotify.BACKEND.GNOME_NOTIFY
        end
    end

    if os.execute("which dunstify > /dev/null 2>&1") == 0 then
        return XiYuanNotify.BACKEND.DUNST
    elseif os.execute("which notify-send > /dev/null 2>&1") == 0 then
        return XiYuanNotify.BACKEND.LIBNOTIFY
    end

    return XiYuanNotify.BACKEND.TERMINAL
end

function XiYuanNotify:_escape_shell(str)
    if not str then return "" end
    return str:gsub('"', '\\"'):gsub("'", "'\\''")
end

function XiYuanNotify:_escape_apple(str)
    if not str then return "" end
    return str:gsub('"', '\\"'):gsub("\\", "\\\\")
end

------------------------------------------------------------------------------
-- 通知发送
------------------------------------------------------------------------------

--- 发送通知
---@param notification table 通知数据
---@return string|nil 通知 ID
function XiYuanNotify:notify(notification)
    if not self._config.enabled then
        return nil
    end

    self._stats.total_received = self._stats.total_received + 1

    -- 应用分类规则
    notification = self:_apply_category_rules(notification)

    -- 过滤检查
    local filtered, reason = self:_filter_notification(notification)
    if filtered then
        self._stats.total_filtered = self._stats.total_filtered + 1
        self:_emit("notification_filtered", notification, reason)
        return nil
    end

    -- 免打扰检查
    if self:_is_quiet_hours(notification) then
        return nil
    end

    -- 冷却检查
    if self:_is_in_cooldown(notification) then
        return nil
    end

    -- 聚合检查
    if self._aggregation.enabled then
        local aggregated = self:_try_aggregate(notification)
        if aggregated then
            self._stats.total_aggregated = self._stats.total_aggregated + 1
            return true
        end
    end

    -- 生成 ID
    local id = "notif_" .. os.time() .. "_" .. math.random(10000, 99999)

    -- 创建通知对象
    local notif = self:_create_notification(id, notification)

    -- 检查是否合并
    if self._config.group_similar then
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
    self:_update_stats("received", notif)

    -- 发送
    self:_send_to_channels(notif)

    -- 触发事件
    self:_emit("notification", notif)

    return id
end

function XiYuanNotify:_create_notification(id, notification)
    return {
        id = id,
        type = notification.type or XiYuanNotify.TYPE.INFO,
        level = notification.level or "normal",
        priority = notification.priority or self:_level_to_priority(notification.level),
        title = notification.title or "",
        body = notification.body or "",
        icon = notification.icon or self:_get_default_icon(notification.type),
        icon_path = notification.icon_path or nil,
        action = notification.action or nil,
        action_data = notification.action_data or {},
        url = notification.url or nil,
        thread_id = notification.thread_id or nil,
        message_id = notification.message_id or nil,
        sender_id = notification.sender_id or notification.sender or nil,
        sender = notification.sender or nil,
        subject = notification.subject or nil,
        timestamp = os.time(),
        expires_at = notification.expires_at or (os.time() + 86400),
        is_read = false,
        is_dismissed = false,
        is_pinned = notification.is_pinned or false,
        group_id = notification.group_id or nil,
        group_count = notification.group_count or 1,
        category = notification.category or nil,
        tags = notification.tags or {},
        metadata = notification.metadata or {},
    }
end

function XiYuanNotify:_level_to_priority(level)
    local mapping = {
        ["low"] = XiYuanNotify.PRIORITY.LOW,
        ["info"] = XiYuanNotify.PRIORITY.NORMAL,
        ["normal"] = XiYuanNotify.PRIORITY.NORMAL,
        ["success"] = XiYuanNotify.PRIORITY.NORMAL,
        ["warning"] = XiYuanNotify.PRIORITY.HIGH,
        ["high"] = XiYuanNotify.PRIORITY.HIGH,
        ["error"] = XiYuanNotify.PRIORITY.URGENT,
        ["urgent"] = XiYuanNotify.PRIORITY.URGENT,
    }
    return mapping[level] or XiYuanNotify.PRIORITY.NORMAL
end

function XiYuanNotify:_get_default_icon(notif_type)
    local icons = {
        [XiYuanNotify.TYPE.NEW_MAIL] = XiYuanNotify.ICON.MAIL,
        [XiYuanNotify.TYPE.IMPORTANT] = XiYuanNotify.ICON.IMPORTANT,
        [XiYuanNotify.TYPE.SEND_COMPLETE] = XiYuanNotify.ICON.SEND,
        [XiYuanNotify.TYPE.SEND_FAILED] = XiYuanNotify.ICON.ERROR,
        [XiYuanNotify.TYPE.ERROR] = XiYuanNotify.ICON.ERROR,
        [XiYuanNotify.TYPE.WARNING] = XiYuanNotify.ICON.WARNING,
        [XiYuanNotify.TYPE.SUCCESS] = XiYuanNotify.ICON.SUCCESS,
        [XiYuanNotify.TYPE.SYNC_COMPLETE] = XiYuanNotify.ICON.SYNC,
        [XiYuanNotify.TYPE.SYNC_ERROR] = XiYuanNotify.ICON.ERROR,
        [XiYuanNotify.TYPE.SCHEDULED] = XiYuanNotify.ICON.ALARM,
    }
    return icons[notif_type] or XiYuanNotify.ICON.INFO
end

------------------------------------------------------------------------------
-- 过滤
------------------------------------------------------------------------------

function XiYuanNotify:_filter_notification(notification)
    local filters = self._filters

    if notification.type == XiYuanNotify.TYPE.NEW_MAIL or
       notification.type == XiYuanNotify.TYPE.EMAIL then
        -- 检查促销/订阅
        if notification.category == "促销" and not filters.notify_from_promo then
            return true, "Promotional mail filtered"
        end
        if notification.category == "社交" and not filters.notify_from_newsletter then
            return true, "Newsletter filtered"
        end

        -- 检查联系人
        local sender = notification.sender or notification.sender_id
        if sender then
            if self._contacts[sender] then
                if not filters.notify_from_contacts then
                    return true, "Contact mail filtered"
                end
            else
                if not filters.notify_from_strangers then
                    return true, "Unknown sender filtered"
                end
            end
        end

        -- 检查星标
        if notification.tags and notification.tags.starred then
            if not filters.notify_starred then
                return true, "Starred mail filtered"
            end
        end
    end

    return false
end

function XiYuanNotify:_is_quiet_hours(notification)
    if not self._config.quiet_hours_enabled then
        return false
    end

    -- 紧急通知在免打扰时是否允许
    if notification.priority == XiYuanNotify.PRIORITY.URGENT then
        if self._config.allow_urgent_in_quiet then
            return false
        end
    end

    return self:_check_quiet_hours()
end

function XiYuanNotify:_check_quiet_hours()
    local now = os.date("*t")
    local hour = now.hour

    local start = self._config.quiet_hours_start
    local end_hour = self._config.quiet_hours_end

    if start > end_hour then
        return hour >= start or hour < end_hour
    else
        return hour >= start and hour < end_hour
    end
end

function XiYuanNotify:_is_in_cooldown(notification)
    local sender = notification.sender or notification.sender_id
    if not sender then
        return false
    end

    local now = os.time() * 1000
    local cooldown = self._config.cooldown or 5000

    if self._cooldowns[sender] then
        if now - self._cooldowns[sender] < cooldown then
            return true
        end
    end

    self._cooldowns[sender] = now
    return false
end

------------------------------------------------------------------------------
-- 聚合
------------------------------------------------------------------------------

function XiYuanNotify:_try_aggregate(notification)
    local strategy = self._aggregation.strategy
    local key = self:_get_aggregation_key(notification, strategy)

    if not key then
        return false
    end

    local now = os.time()

    if self._aggregation_buffer[key] then
        local group = self._aggregation_buffer[key]
        if now - group.created_at <= self._aggregation.time_window then
            group.count = group.count + 1
            group.notifications[#group.notifications + 1] = notification
            group.notification.group_count = group.count
            group.notification.body = self:_format_aggregated_body(group)
            return true
        else
            self:_flush_aggregation_group(key)
        end
    end

    local aggregated = self:_create_notification(
        "aggregated_" .. os.time(),
        notification
    )
    aggregated.group_count = 1
    aggregated.group_id = key

    self._aggregation_buffer[key] = {
        created_at = now,
        count = 1,
        notifications = {notification},
        notification = aggregated,
    }

    return false
end

function XiYuanNotify:_get_aggregation_key(notification, strategy)
    if strategy == XiYuanNotify.AGGREGATION.SENDER then
        -- 只有有 sender 的通知才能按发件人聚合
        local sender = notification.sender or notification.sender_id
        if sender then
            return "sender:" .. sender
        end
        return nil
    elseif strategy == XiYuanNotify.AGGREGATION.THREAD then
        local thread_id = notification.thread_id or notification.message_id
        if thread_id then
            return "thread:" .. thread_id
        end
        return nil
    elseif strategy == XiYuanNotify.AGGREGATION.TIME then
        local minute = math.floor(os.time() / 60)
        return "time:" .. minute
    end
    return nil
end

function XiYuanNotify:_format_aggregated_body(group)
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

function XiYuanNotify:_flush_aggregation_group(key)
    local group = self._aggregation_buffer[key]
    if group then
        self:_add_notification(group.notification)
        self:_update_stats("received", group.notification)
        self:_send_to_channels(group.notification)
        self._aggregation_buffer[key] = nil
    end
end

function XiYuanNotify:flush_aggregations()
    for key, _ in pairs(self._aggregation_buffer) do
        self:_flush_aggregation_group(key)
    end
end

------------------------------------------------------------------------------
-- 分类规则
------------------------------------------------------------------------------

function XiYuanNotify:_apply_category_rules(notification)
    for _, rule in ipairs(XiYuanNotify.CATEGORY_RULES) do
        local match = true

        if rule.conditions.flags then
            local flag_match = false
            for _, flag in ipairs(rule.conditions.flags) do
                if notification.tags and notification.tags[flag] then
                    flag_match = true
                    break
                end
            end
            if not flag_match and #rule.conditions.flags > 0 then
                match = false
            end
        end

        if match and rule.conditions.from_domains then
            local domain_match = false
            if notification.sender then
                local domain = notification.sender:match("@(.+)")
                for _, d in ipairs(rule.conditions.from_domains) do
                    if domain == d then
                        domain_match = true
                        break
                    end
                end
            end
            if not domain_match and #rule.conditions.from_domains > 0 then
                match = false
            end
        end

        if match then
            notification.category = rule.name
            notification.priority = rule.priority
            return notification
        end
    end

    return notification
end

------------------------------------------------------------------------------
-- 邮件通知快捷方法
------------------------------------------------------------------------------

--- 发送新邮件通知
---@param mail table 邮件数据
---@return string|nil
function XiYuanNotify:notify_new_mail(mail)
    local priority = XiYuanNotify.PRIORITY.NORMAL
    local notify_type = XiYuanNotify.TYPE.NEW_MAIL

    if mail.flags and mail.flags.urgent then
        priority = XiYuanNotify.PRIORITY.URGENT
        notify_type = XiYuanNotify.TYPE.IMPORTANT
    elseif mail.flags and mail.flags.flagged then
        priority = XiYuanNotify.PRIORITY.HIGH
    end

    return self:notify({
        type = notify_type,
        title = mail.from_name or mail.from or "新邮件",
        body = mail.subject or "您有一封新邮件",
        sender = mail.from,
        sender_id = mail.from,
        subject = mail.subject,
        thread_id = mail.thread_id,
        message_id = mail.uid,
        icon = mail.flags and mail.flags.urgent and XiYuanNotify.ICON.IMPORTANT or XiYuanNotify.ICON.MAIL,
        priority = priority,
        metadata = {
            from = mail.from,
            subject = mail.subject,
            snippet = mail.snippet or "",
            has_attachment = mail.has_attachment or false,
        },
    })
end

--- 从模板创建通知
---@param notify_type string 通知类型
---@param data table 模板数据
---@return table|nil
function XiYuanNotify.from_template(notify_type, data)
    local template = XiYuanNotify.TEMPLATE[notify_type]
    if not template then
        return nil
    end

    local body = template.body
    for key, value in pairs(data or {}) do
        body = body:gsub("%%{" .. key .. "}", tostring(value))
    end

    return {
        type = notify_type,
        title = data.title or template.title,
        body = body,
        icon = data.icon or template.icon,
        sender = data.sender,
        subject = data.subject,
        priority = data.priority or XiYuanNotify.PRIORITY.NORMAL,
    }
end

--- 发送邮件通知（兼容旧版）
---@param email table
---@param options table|nil
---@return string|nil
function XiYuanNotify:notify_email(email, options)
    options = options or {}
    return self:notify({
        type = XiYuanNotify.TYPE.EMAIL,
        level = options.level or "normal",
        title = email.from_name or email.from or "新邮件",
        body = email.subject or "您有一封新邮件",
        icon = "mail",
        action = "open_email",
        action_data = { uid = email.uid, thread_id = email.thread_id },
        thread_id = email.thread_id,
        message_id = email.uid,
        sender_id = email.from,
        sender = email.from,
        subject = email.subject,
        metadata = {
            from = email.from,
            subject = email.subject,
            snippet = email.snippet or "",
            has_attachment = email.has_attachment or false,
        },
    })
end

--- 批量发送邮件通知
---@param emails table[]
---@param options table|nil
---@return string|nil
function XiYuanNotify:notify_emails(emails, options)
    options = options or {}

    if #emails == 0 then
        return nil
    end

    if #emails == 1 then
        return self:notify_email(emails[1], options)
    end

    local count = #emails
    local from = emails[1].from_name or emails[1].from

    return self:notify({
        type = XiYuanNotify.TYPE.EMAIL,
        level = options.level or "normal",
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
---@param title string
---@param body string|nil
function XiYuanNotify:notify_success(title, body)
    return self:notify({
        type = XiYuanNotify.TYPE.SUCCESS,
        title = title,
        body = body or "",
        level = "low",
    })
end

--- 发送错误通知
---@param title string
---@param body string|nil
function XiYuanNotify:notify_error(title, body)
    return self:notify({
        type = XiYuanNotify.TYPE.ERROR,
        title = title,
        body = body or "",
        level = "high",
    })
end

--- 发送警告通知
---@param title string
---@param body string|nil
function XiYuanNotify:notify_warning(title, body)
    return self:notify({
        type = XiYuanNotify.TYPE.WARNING,
        title = title,
        body = body or "",
        level = "normal",
    })
end

--- 发送信息通知
---@param title string
---@param body string|nil
function XiYuanNotify:notify_info(title, body)
    return self:notify({
        type = XiYuanNotify.TYPE.INFO,
        title = title,
        body = body or "",
        level = XiYuanNotify.TYPE.LOW,
    })
end

--- 发送同步完成通知
---@param count number
function XiYuanNotify:notify_sync_complete(count)
    return self:notify({
        type = XiYuanNotify.TYPE.SYNC_COMPLETE,
        title = "同步完成",
        body = string.format("邮箱同步已完成，共同步 %d 封邮件", count),
        icon = XiYuanNotify.ICON.SYNC,
        metadata = { count = count },
    })
end

--- 发送同步失败通知
---@param error string
function XiYuanNotify:notify_sync_error(error)
    return self:notify({
        type = XiYuanNotify.TYPE.SYNC_ERROR,
        title = "同步失败",
        body = "邮箱同步失败: " .. tostring(error),
        level = "high",
        icon = XiYuanNotify.ICON.ERROR,
    })
end

--- 发送邮件发送完成通知
---@param subject string
function XiYuanNotify:notify_send_complete(subject)
    return self:notify({
        type = XiYuanNotify.TYPE.SEND_COMPLETE,
        title = "发送成功",
        body = "邮件已成功发送: " .. (subject or ""),
        icon = XiYuanNotify.ICON.SEND,
    })
end

--- 发送邮件发送失败通知
---@param error string
function XiYuanNotify:notify_send_failed(error)
    return self:notify({
        type = XiYuanNotify.TYPE.SEND_FAILED,
        title = "发送失败",
        body = "邮件发送失败: " .. tostring(error),
        level = "high",
        icon = XiYuanNotify.ICON.ERROR,
    })
end

--- 发送配额警告通知
---@param percent number
function XiYuanNotify:notify_quota_warning(percent)
    return self:notify({
        type = XiYuanNotify.TYPE.QUOTA_WARNING,
        title = "存储空间警告",
        body = string.format("邮箱存储空间已使用 %d%%，建议清理", percent),
        level = "normal",
        icon = XiYuanNotify.ICON.WARNING,
        metadata = { percent = percent },
    })
end

------------------------------------------------------------------------------
-- 通知管理
------------------------------------------------------------------------------

--- 获取通知
---@param id string
---@return table|nil
function XiYuanNotify:get(id)
    return self._notifications[id]
end

--- 列出通知
---@param options table|nil
---@return table[]
function XiYuanNotify:list(options)
    options = options or {}

    local notifications = {}

    for _, notif in pairs(self._notifications) do
        if self:_notification_matches_filter(notif, options) then
            table.insert(notifications, notif)
        end
    end

    table.sort(notifications, function(a, b)
        if a.is_pinned ~= b.is_pinned then
            return a.is_pinned
        end
        if a.is_read ~= b.is_read then
            return not a.is_read
        end
        return a.timestamp > b.timestamp
    end)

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
---@param id string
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
---@param id string
function XiYuanNotify:mark_unread(id)
    local notif = self._notifications[id]
    if notif and notif.is_read then
        notif.is_read = false
        self._unread_count = self._unread_count + 1
        self:_emit("notification_unread", notif)
    end
end

--- 忽略通知
---@param id string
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
---@param id string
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
function XiYuanNotify:clear()
    self._notifications = {}
    self._unread_count = 0
    self:_send_clear_all()
    self:_emit("notifications_cleared")
end

--- 标记全部已读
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
---@param type string|nil
---@return number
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
---@param count number|nil
function XiYuanNotify:update_badge(count)
    if self._channels[XiYuanNotify.CHANNEL.BADGE].enabled then
        self:_send_badge_update(count or self._unread_count)
    end
end

------------------------------------------------------------------------------
-- 联系人管理
------------------------------------------------------------------------------

--- 设置联系人列表
---@param contacts table[]
function XiYuanNotify:set_contacts(contacts)
    self._contacts = {}
    for _, contact in ipairs(contacts or {}) do
        if contact.email then
            self._contacts[contact.email] = contact
        end
    end
end

--- 添加联系人
---@param contact table
function XiYuanNotify:add_contact(contact)
    if contact and contact.email then
        self._contacts[contact.email] = contact
    end
end

--- 检查是否为联系人
---@param email string
---@return boolean
function XiYuanNotify:is_contact(email)
    return self._contacts[email] ~= nil
end

------------------------------------------------------------------------------
-- 渠道管理
------------------------------------------------------------------------------

--- 启用渠道
---@param channel string
---@param config table|nil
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
---@param channel string
function XiYuanNotify:disable_channel(channel)
    if self._channels[channel] then
        self._channels[channel].enabled = false
        self:_emit("channel_disabled", channel)
    end
end

--- 获取渠道状态
---@param channel string
---@return table|nil
function XiYuanNotify:get_channel_status(channel)
    return self._channels[channel] or nil
end

--- 列出渠道
---@return table[]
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

--- 设置免打扰时段
---@param preset string 预设模式
---@param start number|nil 开始小时
---@param end_hour number|nil 结束小时
function XiYuanNotify:set_dnd(preset, start, end_hour)
    if preset == XiYuanNotify.DND_PRESET.OFF then
        self._config.quiet_hours_enabled = false
    elseif preset == XiYuanNotify.DND_PRESET.SLEEP then
        self._config.quiet_hours_enabled = true
        self._config.quiet_hours_start = 22
        self._config.quiet_hours_end = 8
        self._config.allow_urgent_in_quiet = true
    elseif preset == XiYuanNotify.DND_PRESET.MEETING then
        self._config.quiet_hours_enabled = true
        self._config.quiet_hours_start = start or 9
        self._config.quiet_hours_end = end_hour or 10
        self._config.allow_urgent_in_quiet = true
    elseif preset == XiYuanNotify.DND_PRESET.FOCUS then
        self._config.quiet_hours_enabled = true
        self._config.quiet_hours_start = start or 14
        self._config.quiet_hours_end = end_hour or 18
        self._config.allow_urgent_in_quiet = false
    elseif preset == XiYuanNotify.DND_PRESET.CUSTOM then
        self._config.quiet_hours_enabled = true
        self._config.quiet_hours_start = start
        self._config.quiet_hours_end = end_hour
        self._config.allow_urgent_in_quiet = false
    end
end

--- 设置安静时段（兼容旧版）
---@param start number
---@param end_hour number
---@param enabled boolean|nil
function XiYuanNotify:set_quiet_hours(start, end_hour, enabled)
    self._config.quiet_hours_enabled = enabled ~= nil and enabled or true
    self._config.quiet_hours_start = start
    self._config.quiet_hours_end = end_hour
end

--- 是否安静时段
---@return boolean
function XiYuanNotify:is_quiet_hours()
    return self._config.quiet_hours_enabled and self:_check_quiet_hours()
end

------------------------------------------------------------------------------
-- 事件系统
------------------------------------------------------------------------------

--- 注册事件
---@param event string
---@param callback function
function XiYuanNotify:on(event, callback)
    if not self._callbacks[event] then
        self._callbacks[event] = {}
    end
    table.insert(self._callbacks[event], callback)
end

--- 触发事件
---@param event string
---@param ... any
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
    if channel == XiYuanNotify.CHANNEL.DESKTOP then
        self:_send_desktop_notification(notif)
    elseif channel == XiYuanNotify.CHANNEL.SOUND then
        self:_play_notification_sound(notif)
    elseif channel == XiYuanNotify.CHANNEL.BADGE then
        self:_send_badge_update(self._unread_count)
    end
    -- 其他渠道为占位实现
end

function XiYuanNotify:_send_desktop_notification(notif)
    if self._desktop_backend == XiYuanNotify.BACKEND.TERMINAL then
        print(string.format("\027[1;33m%s\027[0m: %s", notif.title, notif.body))
        return
    end

    local title = self:_escape_shell(notif.title or "")
    local body = self:_escape_shell(notif.body or "")

    local cmd
    if self._desktop_backend == XiYuanNotify.BACKEND.LIBNOTIFY then
        cmd = string.format(
            'notify-send -u normal -i %s -t %d "%s" "%s"',
            notif.icon or "dialog-information",
            self._config.desktop_timeout or 5000,
            title, body
        )
    elseif self._desktop_backend == XiYuanNotify.BACKEND.GNOME_NOTIFY then
        cmd = string.format(
            'notify-send -u normal -i %s -t %d "%s" "%s"',
            notif.icon or "dialog-information",
            self._config.desktop_timeout or 5000,
            title, body
        )
    elseif self._desktop_backend == XiYuanNotify.BACKEND.DUNST then
        cmd = string.format(
            'dunstify -u normal -i %s -t %d -a "xiyuan" "%s" "%s"',
            notif.icon or "dialog-information",
            self._config.desktop_timeout or 5000,
            title, body
        )
    elseif self._desktop_backend == XiYuanNotify.BACKEND.MACOS then
        title = self:_escape_apple(notif.title or "")
        body = self:_escape_apple(notif.body or "")
        cmd = string.format(
            'osascript -e \'display notification "%s" with title "%s" sound name "default"\'',
            body, title
        )
    else
        print(string.format("[%s] %s", notif.title, notif.body))
        return
    end

    os.execute(cmd .. " &")
end

function XiYuanNotify:_play_notification_sound(notif)
    if not self._config.sound_enabled then
        return
    end

    local sound_name
    if notif.priority == XiYuanNotify.PRIORITY.URGENT then
        sound_name = "Bell"
    elseif notif.type == XiYuanNotify.TYPE.ERROR then
        sound_name = "Basso"
    else
        sound_name = "Pop"
    end

    if self._desktop_backend == XiYuanNotify.BACKEND.MACOS then
        os.execute(string.format('afplay /System/Library/Sounds/%s.aiff &', sound_name))
    end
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
    self:_cleanup_expired()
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

function XiYuanNotify:_generate_group_id(notif)
    return string.format("%s_%s_%s", notif.type, notif.action or "", notif.sender_id or "")
end

function XiYuanNotify:_find_similar_notification(group_id)
    local now = os.time()
    local window = self._config.group_window

    for _, notif in pairs(self._notifications) do
        if notif.group_id == group_id and (now - notif.timestamp) < window then
            return notif
        end
    end

    return nil
end

function XiYuanNotify:_update_grouped_notification(existing, new_notif)
    existing.metadata.count = (existing.metadata.count or 1) + 1
    existing.group_count = existing.metadata.count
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

    if options.priority and notif.priority ~= options.priority then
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
    -- 占位实现
end

function XiYuanNotify:_update_stats(action, notif)
    local type_key = notif.type
    local priority_key = tostring(notif.priority)

    if not self._stats.by_type[type_key] then
        self._stats.by_type[type_key] = { received = 0, shown = 0 }
    end
    if not self._stats.by_priority[priority_key] then
        self._stats.by_priority[priority_key] = { received = 0, shown = 0 }
    end

    if action == "received" then
        self._stats.by_type[type_key].received = self._stats.by_type[type_key].received + 1
        self._stats.by_priority[priority_key].received = self._stats.by_priority[priority_key].received + 1
    elseif action == "shown" then
        self._stats.by_type[type_key].shown = self._stats.by_type[type_key].shown + 1
        self._stats.by_priority[priority_key].shown = self._stats.by_priority[priority_key].shown + 1
    end
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 获取统计
---@return table
function XiYuanNotify:get_stats()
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
-- 配置管理
------------------------------------------------------------------------------

--- 获取配置
---@return table
function XiYuanNotify:get_config()
    return {
        config = self._config,
        filters = self._filters,
        aggregation = self._aggregation,
    }
end

--- 更新配置
---@param new_config table
function XiYuanNotify:update_config(new_config)
    if new_config.config then
        self._config = self:_merge_config(self._config, new_config.config)
    end
    if new_config.filters then
        self._filters = self:_merge_config(self._filters, new_config.filters)
    end
    if new_config.aggregation then
        self._aggregation = self:_merge_config(self._aggregation, new_config.aggregation)
    end
end

--- 启用/禁用通知
---@param enabled boolean
function XiYuanNotify:set_enabled(enabled)
    self._config.enabled = enabled
end

--- 获取桌面后端信息
---@return table
function XiYuanNotify:get_desktop_backend()
    return {
        backend = self._desktop_backend,
        available = self:_is_desktop_available(),
    }
end

function XiYuanNotify:_is_desktop_available()
    if self._desktop_backend == XiYuanNotify.BACKEND.TERMINAL then
        return true
    end

    local cmd
    if self._desktop_backend == XiYuanNotify.BACKEND.MACOS then
        cmd = "which osascript > /dev/null 2>&1"
    elseif self._desktop_backend == XiYuanNotify.BACKEND.WINDOWS then
        cmd = "powershell -c 'echo 1' > /dev/null 2>&1"
    else
        cmd = "which notify-send > /dev/null 2>&1"
    end

    return os.execute(cmd) == 0
end

------------------------------------------------------------------------------
-- 运行状态
------------------------------------------------------------------------------

--- 启动
function XiYuanNotify:start()
    self._running = true
    self:_emit("started")
end

--- 停止
function XiYuanNotify:stop()
    self._running = false
    self:flush_aggregations()
    self:_emit("stopped")
end

--- 是否运行中
---@return boolean
function XiYuanNotify:is_running()
    return self._running
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanNotify.new,
    from_template = XiYuanNotify.from_template,

    -- 常量
    TYPE = XiYuanNotify.TYPE,
    PRIORITY = XiYuanNotify.PRIORITY,
    LEVEL = XiYuanNotify.PRIORITY,
    CHANNEL = XiYuanNotify.CHANNEL,
    DND_PRESET = XiYuanNotify.DND_PRESET,
    AGGREGATION = XiYuanNotify.AGGREGATION,
    BACKEND = XiYuanNotify.BACKEND,
    ICON = XiYuanNotify.ICON,
    TEMPLATE = XiYuanNotify.TEMPLATE,
    CATEGORY_RULES = XiYuanNotify.CATEGORY_RULES,
}
