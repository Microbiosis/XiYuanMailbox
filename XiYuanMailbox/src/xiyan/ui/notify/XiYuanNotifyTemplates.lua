--[[
    XiYuanNotifyTemplates.lua - 通知模板生成器
    -- @module XiYuanNotifyTemplates
    -- @release V3.3.0

    汐源邮箱 - 潮汐之源，连接无限

    提供各种快捷通知模板的创建方法
]]

local XiYuanNotifyTemplates = {}

-- 加载类型定义
local XiYuanNotifyTypes = require("xiyan.ui.notify.XiYuanNotifyTypes")

--- 新邮件通知模板
function XiYuanNotifyTemplates.new_mail(email)
    return {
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
end

--- 成功通知模板
function XiYuanNotifyTemplates.success(message)
    return {
        title = "成功",
        body = message,
        type = XiYuanNotifyTypes.TYPE.INFO,
        level = XiYuanNotifyTypes.PRIORITY.LOW,
        icon = XiYuanNotifyTypes.ICON.SUCCESS,
    }
end

--- 错误通知模板 @en Log error
function XiYuanNotifyTemplates.error(message)
    return {
        title = "错误",
        body = message,
        type = XiYuanNotifyTypes.TYPE.ERROR,
        level = XiYuanNotifyTypes.PRIORITY.URGENT,
        icon = XiYuanNotifyTypes.ICON.ERROR,
    }
end

--- 警告通知模板
function XiYuanNotifyTemplates.warning(message)
    return {
        title = "警告",
        body = message,
        type = XiYuanNotifyTypes.TYPE.WARNING,
        level = XiYuanNotifyTypes.PRIORITY.HIGH,
        icon = XiYuanNotifyTypes.ICON.WARNING,
    }
end

--- 信息通知模板 @en Log info
function XiYuanNotifyTemplates.info(message)
    return {
        title = "提示",
        body = message,
        type = XiYuanNotifyTypes.TYPE.INFO,
        level = XiYuanNotifyTypes.PRIORITY.NORMAL,
        icon = XiYuanNotifyTypes.ICON.INFO,
    }
end

--- 进度通知模板 @en Progress
function XiYuanNotifyTemplates.progress(task_id, progress, message)
    return {
        id = task_id,
        title = "进度",
        body = message or string.format("%d%%", progress),
        type = XiYuanNotifyTypes.TYPE.INFO,
        level = XiYuanNotifyTypes.PRIORITY.LOW,
        metadata = {
            progress = progress,
        },
    }
end

--- 同步完成通知模板
function XiYuanNotifyTemplates.sync_complete(count)
    return {
        title = "同步完成",
        body = string.format("已同步 %d 封新邮件", count),
        type = XiYuanNotifyTypes.TYPE.SYNC_COMPLETE,
        level = XiYuanNotifyTypes.PRIORITY.NORMAL,
        icon = XiYuanNotifyTypes.ICON.SYNC,
    }
end

--- 同步错误通知模板
function XiYuanNotifyTemplates.sync_error(error_msg)
    return {
        title = "同步失败",
        body = error_msg,
        type = XiYuanNotifyTypes.TYPE.SYNC_ERROR,
        level = XiYuanNotifyTypes.PRIORITY.HIGH,
        icon = XiYuanNotifyTypes.ICON.ERROR,
    }
end

--- 发送完成通知模板
function XiYuanNotifyTemplates.send_complete(recipient)
    return {
        title = "发送成功",
        body = string.format("邮件已发送给 %s", recipient),
        type = XiYuanNotifyTypes.TYPE.SEND_COMPLETE,
        level = XiYuanNotifyTypes.PRIORITY.LOW,
        icon = XiYuanNotifyTypes.ICON.SEND,
    }
end

--- 发送失败通知模板
function XiYuanNotifyTemplates.send_failed(error_msg)
    return {
        title = "发送失败",
        body = error_msg,
        type = XiYuanNotifyTypes.TYPE.SEND_FAILED,
        level = XiYuanNotifyTypes.PRIORITY.HIGH,
        icon = XiYuanNotifyTypes.ICON.ERROR,
    }
end

--- 配额警告模板
function XiYuanNotifyTemplates.quota_warning(usage, quota)
    local percent = math.floor((usage / quota) * 100)
    return {
        title = "存储空间警告",
        body = string.format("邮箱已使用 %d%%，请及时清理", percent),
        type = XiYuanNotifyTypes.TYPE.QUOTA_WARNING,
        level = percent >= 90 and XiYuanNotifyTypes.PRIORITY.URGENT or XiYuanNotifyTypes.PRIORITY.HIGH,
        icon = XiYuanNotifyTypes.ICON.WARNING,
    }
end

--- 安全警告模板
function XiYuanNotifyTemplates.security_alert(message)
    return {
        title = "安全警告",
        body = message,
        type = XiYuanNotifyTypes.TYPE.SECURITY_ALERT,
        level = XiYuanNotifyTypes.PRIORITY.URGENT,
        icon = XiYuanNotifyTypes.ICON.SECURITY,
    }
end

return XiYuanNotifyTemplates
