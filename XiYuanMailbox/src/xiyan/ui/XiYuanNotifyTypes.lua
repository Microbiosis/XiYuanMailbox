--[[
    XiYuanNotifyTypes - 通知类型常量定义

    汐源邮箱 - 潮汐之源，连接无限

    定义通知系统使用的所有类型常量、模板和配置。
]]

local XiYuanNotifyTypes = {}

------------------------------------------------------------------------------
-- 通知类型
------------------------------------------------------------------------------

--- 通知类型（兼容旧版 + 新增邮件相关类型）
XiYuanNotifyTypes.TYPE = {
    -- 通用类型
    INFO = "info",
    SUCCESS = "success",
    WARNING = "warning",
    ERROR = "error",
    SYSTEM = "system",

    -- UI 渠道类型
    EMAIL = "email",
    CALENDAR = "calendar",

    -- 邮件相关类型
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

------------------------------------------------------------------------------
-- 通知级别
------------------------------------------------------------------------------

--- 通知级别
XiYuanNotifyTypes.PRIORITY = {
    LOW = 0,
    NORMAL = 1,
    HIGH = 2,
    URGENT = 3
}

------------------------------------------------------------------------------
-- 通知渠道
------------------------------------------------------------------------------

--- 通知渠道
XiYuanNotifyTypes.CHANNEL = {
    TOAST = "toast",
    BANNER = "banner",
    BADGE = "badge",
    DOCK = "dock",
    SOUND = "sound",
    EMAIL_NOTIFY = "email",
    DESKTOP = "desktop",
}

------------------------------------------------------------------------------
-- 免打扰预设
------------------------------------------------------------------------------

--- 免打扰预设
XiYuanNotifyTypes.DND_PRESET = {
    OFF = "off",
    SLEEP = "sleep",
    MEETING = "meeting",
    FOCUS = "focus",
    CUSTOM = "custom",
}

------------------------------------------------------------------------------
-- 聚合策略
------------------------------------------------------------------------------

--- 聚合策略
XiYuanNotifyTypes.AGGREGATION = {
    NONE = "none",
    SENDER = "sender",
    THREAD = "thread",
    TIME = "time",
}

------------------------------------------------------------------------------
-- 桌面通知后端
------------------------------------------------------------------------------

--- 桌面通知后端
XiYuanNotifyTypes.BACKEND = {
    LIBNOTIFY = "libnotify",
    DUNST = "dunst",
    KDE_NOTIFY = "kde_notify",
    GNOME_NOTIFY = "gnome_notify",
    MACOS = "macos",
    WINDOWS = "windows",
    TERMINAL = "terminal",
}

------------------------------------------------------------------------------
-- 通知图标
------------------------------------------------------------------------------

--- 通知图标
XiYuanNotifyTypes.ICON = {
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

------------------------------------------------------------------------------
-- 默认通知模板
------------------------------------------------------------------------------

--- 默认通知模板
XiYuanNotifyTypes.TEMPLATE = {
    [XiYuanNotifyTypes.TYPE.NEW_MAIL] = {
        title = "新邮件",
        body = "来自 %{sender} 的邮件: %{subject}",
        icon = XiYuanNotifyTypes.ICON.MAIL,
    },
    [XiYuanNotifyTypes.TYPE.REPLY] = {
        title = "收到回复",
        body = "%{sender} 回复了你的邮件: %{subject}",
        icon = XiYuanNotifyTypes.ICON.MAIL,
    },
    [XiYuanNotifyTypes.TYPE.FORWARD] = {
        title = "邮件转发",
        body = "%{sender} 转发了一封邮件给你",
        icon = XiYuanNotifyTypes.ICON.SEND,
    },
    [XiYuanNotifyTypes.TYPE.MENTION] = {
        title = "@提及你",
        body = "%{sender} 在邮件中提及了你: %{subject}",
        icon = XiYuanNotifyTypes.ICON.MAIL,
    },
    [XiYuanNotifyTypes.TYPE.IMPORTANT] = {
        title = "重要邮件",
        body = "来自 %{sender} 的重要邮件: %{subject}",
        icon = XiYuanNotifyTypes.ICON.IMPORTANT,
    },
    [XiYuanNotifyTypes.TYPE.SCHEDULED] = {
        title = "定时提醒",
        body = "%{subject}",
        icon = XiYuanNotifyTypes.ICON.ALARM,
    },
    [XiYuanNotifyTypes.TYPE.SYNC_COMPLETE] = {
        title = "同步完成",
        body = "邮箱同步已完成，共同步 %{count} 封邮件",
        icon = XiYuanNotifyTypes.ICON.SYNC,
    },
    [XiYuanNotifyTypes.TYPE.SYNC_ERROR] = {
        title = "同步失败",
        body = "邮箱同步失败: %{error}",
        icon = XiYuanNotifyTypes.ICON.ERROR,
    },
    [XiYuanNotifyTypes.TYPE.SEND_COMPLETE] = {
        title = "发送成功",
        body = "邮件已成功发送: %{subject}",
        icon = XiYuanNotifyTypes.ICON.SEND,
    },
    [XiYuanNotifyTypes.TYPE.SEND_FAILED] = {
        title = "发送失败",
        body = "邮件发送失败: %{error}",
        icon = XiYuanNotifyTypes.ICON.ERROR,
    },
    [XiYuanNotifyTypes.TYPE.QUOTA_WARNING] = {
        title = "存储空间警告",
        body = "邮箱存储空间已使用 %{percent}%，建议清理",
        icon = XiYuanNotifyTypes.ICON.WARNING,
    },
    [XiYuanNotifyTypes.TYPE.SECURITY_ALERT] = {
        title = "安全警告",
        body = "%{message}",
        icon = XiYuanNotifyTypes.ICON.WARNING,
    },
}

------------------------------------------------------------------------------
-- 通知分类规则
------------------------------------------------------------------------------

--- 通知分类规则
XiYuanNotifyTypes.CATEGORY_RULES = {
    {
        name = "紧急",
        priority = XiYuanNotifyTypes.PRIORITY.URGENT,
        conditions = {
            flags = {"urgent", "flagged"},
            from_domains = nil,
        },
    },
    {
        name = "重要",
        priority = XiYuanNotifyTypes.PRIORITY.HIGH,
        conditions = {
            flags = {"important"},
            from_domains = nil,
        },
    },
    {
        name = "社交",
        priority = XiYuanNotifyTypes.PRIORITY.NORMAL,
        conditions = {
            flags = nil,
            from_domains = {"social.com", "linkedin.com", "twitter.com"},
        },
    },
    {
        name = "促销",
        priority = XiYuanNotifyTypes.PRIORITY.LOW,
        conditions = {
            flags = nil,
            from_domains = {"promo.com", "newsletter.com"},
        },
    },
}

------------------------------------------------------------------------------
-- 默认配置
------------------------------------------------------------------------------

--- 默认配置
XiYuanNotifyTypes.DEFAULT_CONFIG = {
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
XiYuanNotifyTypes.DEFAULT_FILTERS = {
    notify_starred = true,
    notify_from_contacts = true,
    notify_from_strangers = true,
    notify_from_newsletter = false,
    notify_from_promo = false,
    notify_threads = true,
    max_subject_length = 100,
    min_priority = 0,
    by_type = {},
    silent_senders = {},
}

--- 默认聚合配置
XiYuanNotifyTypes.DEFAULT_AGGREGATION = {
    enabled = true,
    strategy = XiYuanNotifyTypes.AGGREGATION.SENDER,
    window = 300,
}

return XiYuanNotifyTypes
