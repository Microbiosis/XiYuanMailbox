--[[
    XiYuanNotification - 通知定义模块
    汐源邮箱 - 潮汐之源，连接无限

    定义通知的类型、优先级、模板等数据结构。
]]

local XiYuanNotification = {}
XiYuanNotification.__index = XiYuanNotification

-- 通知类型枚举
XiYuanNotification.TYPE = {
    NEW_MAIL = "new_mail",           -- 新邮件
    REPLY = "reply",                 -- 回复
    FORWARD = "forward",             -- 转发
    MENTION = "mention",             -- @提及
    IMPORTANT = "important",         -- 重要邮件
    SCHEDULED = "scheduled",         -- 定时邮件提醒
    SYNC_COMPLETE = "sync_complete", -- 同步完成
    SYNC_ERROR = "sync_error",       -- 同步错误
    SEND_COMPLETE = "send_complete", -- 发送完成
    SEND_FAILED = "send_failed",     -- 发送失败
    QUOTA_WARNING = "quota_warning", -- 配额警告
    SECURITY_ALERT = "security_alert", -- 安全警告
    CUSTOM = "custom"                -- 自定义
}

-- 通知优先级
XiYuanNotification.PRIORITY = {
    LOW = 0,
    NORMAL = 1,
    HIGH = 2,
    URGENT = 3
}

-- 通知渠道
XiYuanNotification.CHANNEL = {
    DESKTOP = "desktop",      -- 桌面通知
    SOUND = "sound",          -- 声音提醒
    BADGE = "badge",         -- 应用角标
    EMAIL = "email",         -- 邮件通知
    SMS = "sms"              -- 短信通知
}

-- 通知状态
XiYuanNotification.STATUS = {
    PENDING = "pending",      -- 待展示
    SHOWN = "shown",         -- 已展示
    DISMISSED = "dismissed", -- 已忽略
    ACTIONED = "actioned"    -- 已操作
}

-- 免打扰时段预设
XiYuanNotification.DND_PRESET = {
    OFF = "off",             -- 关闭
    SLEEP = "sleep",         -- 睡眠模式 (22:00 - 8:00)
    MEETING = "meeting",     -- 会议模式
    FOCUS = "focus",         -- 专注模式
    CUSTOM = "custom"        -- 自定义
}

-- 通知聚合策略
XiYuanNotification.AGGREGATION = {
    NONE = "none",           -- 不聚合
    SENDER = "sender",       -- 按发件人聚合
    THREAD = "thread",       -- 按会话聚合
    TIME = "time"            -- 按时间段聚合
}

-- 默认通知模板
XiYuanNotification.TEMPLATE = {
    [XiYuanNotification.TYPE.NEW_MAIL] = {
        title = "新邮件",
        body = "来自 %{sender} 的邮件: %{subject}",
        icon = "mail"
    },
    [XiYuanNotification.TYPE.REPLY] = {
        title = "收到回复",
        body = "%{sender} 回复了你的邮件: %{subject}",
        icon = "reply"
    },
    [XiYuanNotification.TYPE.FORWARD] = {
        title = "邮件转发",
        body = "%{sender} 转发了一封邮件给你",
        icon = "forward"
    },
    [XiYuanNotification.TYPE.MENTION] = {
        title = "@提及你",
        body = "%{sender} 在邮件中提及了你: %{subject}",
        icon = "mention"
    },
    [XiYuanNotification.TYPE.IMPORTANT] = {
        title = "重要邮件",
        body = "来自 %{sender} 的重要邮件: %{subject}",
        icon = "important"
    },
    [XiYuanNotification.TYPE.SCHEDULED] = {
        title = "定时提醒",
        body = "%{subject}",
        icon = "alarm"
    },
    [XiYuanNotification.TYPE.SYNC_COMPLETE] = {
        title = "同步完成",
        body = "邮箱同步已完成，共同步 %{count} 封邮件",
        icon = "sync"
    },
    [XiYuanNotification.TYPE.SYNC_ERROR] = {
        title = "同步失败",
        body = "邮箱同步失败: %{error}",
        icon = "error"
    },
    [XiYuanNotification.TYPE.SEND_COMPLETE] = {
        title = "发送成功",
        body = "邮件已成功发送: %{subject}",
        icon = "send"
    },
    [XiYuanNotification.TYPE.SEND_FAILED] = {
        title = "发送失败",
        body = "邮件发送失败: %{error}",
        icon = "error"
    },
    [XiYuanNotification.TYPE.QUOTA_WARNING] = {
        title = "存储空间警告",
        body = "邮箱存储空间已使用 %{percent}%，建议清理",
        icon = "warning"
    },
    [XiYuanNotification.TYPE.SECURITY_ALERT] = {
        title = "安全警告",
        body = "%{message}",
        icon = "security"
    }
}

-- 通知分类规则
XiYuanNotification.CATEGORY_RULES = {
    {
        name = "紧急",
        priority = XiYuanNotification.PRIORITY.URGENT,
        conditions = {
            flags = {"urgent", "flagged"},
            from_domains = nil
        }
    },
    {
        name = "重要",
        priority = XiYuanNotification.PRIORITY.HIGH,
        conditions = {
            flags = {"important"},
            from_domains = nil
        }
    },
    {
        name = "社交",
        priority = XiYuanNotification.PRIORITY.NORMAL,
        conditions = {
            flags = nil,
            from_domains = {"social.com", "linkedin.com", "twitter.com"}
        }
    },
    {
        name = "促销",
        priority = XiYuanNotification.PRIORITY.LOW,
        conditions = {
            flags = nil,
            from_domains = {"promo.com", "newsletter.com"}
        }
    }
}

-- 创建一个通知对象
function XiYuanNotification.new(options)
    local self = setmetatable({}, XiYuanNotification)

    self.id = options.id or XiYuanNotification.generate_id()
    self.type = options.type or XiYuanNotification.TYPE.NEW_MAIL
    self.priority = options.priority or XiYuanNotification.PRIORITY.NORMAL

    -- 邮件相关
    self.mail_id = options.mail_id
    self.thread_id = options.thread_id
    self.sender = options.sender
    self.subject = options.subject
    self.preview = options.preview
    self.date = options.date

    -- 分类
    self.category = options.category
    self.tags = options.tags or {}

    -- 显示内容
    self.title = options.title
    self.body = options.body
    self.icon = options.icon
    self.image = options.image
    self.actions = options.actions or {}

    -- 渠道和状态
    self.channels = options.channels or {XiYuanNotification.CHANNEL.DESKTOP}
    self.status = XiYuanNotification.STATUS.PENDING

    -- 聚合
    self.aggregation_key = options.aggregation_key
    self.group_count = options.group_count or 1

    -- 时间戳
    self.created_at = options.created_at or os.time()
    self.shown_at = nil
    self.actioned_at = nil

    -- 元数据
    self.metadata = options.metadata or {}

    return self
end

-- 生成唯一通知ID
function XiYuanNotification.generate_id()
    local time = os.time()
    local random = math.random(1000, 9999)
    return string.format("notif_%d_%d", time, random)
end

-- 从模板创建通知
function XiYuanNotification.from_template(notify_type, data)
    local template = XiYuanNotification.TEMPLATE[notify_type]
    if not template then
        return nil, "Unknown notification type"
    end

    -- 替换模板变量
    local body = template.body
    for key, value in pairs(data or {}) do
        body = body:gsub("%%{" .. key .. "}", tostring(value))
    end

    return XiYuanNotification.new({
        type = notify_type,
        title = data.title or template.title,
        body = body,
        icon = data.icon or template.icon,
        mail_id = data.mail_id,
        thread_id = data.thread_id,
        sender = data.sender,
        subject = data.subject,
        preview = data.preview,
        priority = data.priority or XiYuanNotification.PRIORITY.NORMAL
    })
end

-- 创建新邮件通知
function XiYuanNotification.new_mail(mail)
    local notify = XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        mail_id = mail.id,
        thread_id = mail.thread_id,
        sender = mail.from or mail.sender,
        subject = mail.subject,
        preview = mail.preview or mail.snippet,
        date = mail.date or mail.received_at,
        priority = XiYuanNotification.PRIORITY.NORMAL
    })

    -- 根据邮件标志调整优先级
    if mail.flags and mail.flags.urgent then
        notify.priority = XiYuanNotification.PRIORITY.URGENT
        notify.type = XiYuanNotification.TYPE.IMPORTANT
    elseif mail.flags and mail.flags.flagged then
        notify.priority = XiYuanNotification.PRIORITY.HIGH
    end

    return notify
end

-- 设置免打扰时段
function XiYuanNotification.set_dnd_preset(preset, start_hour, end_hour)
    if preset == XiYuanNotification.DND_PRESET.SLEEP then
        return {
            preset = preset,
            start_hour = 22,
            end_hour = 8,
            allow_urgent = true
        }
    elseif preset == XiYuanNotification.DND_PRESET.MEETING then
        return {
            preset = preset,
            start_hour = start_hour or 9,
            end_hour = end_hour or 10,
            allow_urgent = true
        }
    elseif preset == XiYuanNotification.DND_PRESET.FOCUS then
        return {
            preset = preset,
            start_hour = start_hour or 14,
            end_hour = end_hour or 18,
            allow_urgent = false
        }
    elseif preset == XiYuanNotification.DND_PRESET.CUSTOM then
        return {
            preset = preset,
            start_hour = start_hour,
            end_hour = end_hour,
            allow_urgent = false
        }
    else
        return {
            preset = preset,
            start_hour = nil,
            end_hour = nil,
            allow_urgent = false
        }
    end
end

-- 检查免打扰时段
function XiYuanNotification.is_in_dnd(dnd_config)
    if not dnd_config or dnd_config.preset == XiYuanNotification.DND_PRESET.OFF then
        return false
    end

    if not dnd_config.start_hour or not dnd_config.end_hour then
        return false
    end

    local current_hour = tonumber(os.date("%H"))

    if dnd_config.start_hour > dnd_config.end_hour then
        -- 跨天时段 (如 22:00 - 8:00)
        return current_hour >= dnd_config.start_hour or current_hour < dnd_config.end_hour
    else
        -- 同一天时段 (如 9:00 - 10:00)
        return current_hour >= dnd_config.start_hour and current_hour < dnd_config.end_hour
    end
end

-- 应用分类规则
function XiYuanNotification.apply_category_rules(notify)
    for _, rule in ipairs(XiYuanNotification.CATEGORY_RULES) do
        local match = true

        -- 检查标志匹配
        if rule.conditions.flags then
            local flag_match = false
            for _, flag in ipairs(rule.conditions.flags) do
                if notify.tags and notify.tags[flag] then
                    flag_match = true
                    break
                end
            end
            if not flag_match and #rule.conditions.flags > 0 then
                match = false
            end
        end

        -- 检查发件人域名
        if match and rule.conditions.from_domains then
            local domain_match = false
            if notify.sender then
                local domain = notify.sender:match("@(.+)")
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
            notify.category = rule.name
            notify.priority = rule.priority
            return notify
        end
    end

    return notify
end

-- 获取通知的摘要信息
function XiYuanNotification:get_summary()
    return {
        id = self.id,
        type = self.type,
        priority = self.priority,
        title = self.title,
        body = self.body,
        mail_id = self.mail_id,
        sender = self.sender,
        group_count = self.group_count,
        created_at = self.created_at
    }
end

-- 标记通知为已展示
function XiYuanNotification:mark_shown()
    self.status = XiYuanNotification.STATUS.SHOWN
    self.shown_at = os.time()
end

-- 标记通知为已操作
function XiYuanNotification:mark_actioned()
    self.status = XiYuanNotification.STATUS.ACTIONED
    self.actioned_at = os.time()
end

-- 标记通知为已忽略
function XiYuanNotification:mark_dismissed()
    self.status = XiYuanNotification.STATUS.DISMISSED
end

-- 序列化通知
function XiYuanNotification:serialize()
    return {
        id = self.id,
        type = self.type,
        priority = self.priority,
        mail_id = self.mail_id,
        thread_id = self.thread_id,
        sender = self.sender,
        subject = self.subject,
        preview = self.preview,
        date = self.date,
        category = self.category,
        tags = self.tags,
        title = self.title,
        body = self.body,
        icon = self.icon,
        image = self.image,
        actions = self.actions,
        channels = self.channels,
        status = self.status,
        aggregation_key = self.aggregation_key,
        group_count = self.group_count,
        created_at = self.created_at,
        shown_at = self.shown_at,
        actioned_at = self.actioned_at,
        metadata = self.metadata
    }
end

-- 反序列化通知
function XiYuanNotification.deserialize(data)
    local self = setmetatable({}, XiYuanNotification)

    self.id = data.id
    self.type = data.type
    self.priority = data.priority
    self.mail_id = data.mail_id
    self.thread_id = data.thread_id
    self.sender = data.sender
    self.subject = data.subject
    self.preview = data.preview
    self.date = data.date
    self.category = data.category
    self.tags = data.tags
    self.title = data.title
    self.body = data.body
    self.icon = data.icon
    self.image = data.image
    self.actions = data.actions
    self.channels = data.channels
    self.status = data.status
    self.aggregation_key = data.aggregation_key
    self.group_count = data.group_count
    self.created_at = data.created_at
    self.shown_at = data.shown_at
    self.actioned_at = data.actioned_at
    self.metadata = data.metadata

    return self
end

return XiYuanNotification
