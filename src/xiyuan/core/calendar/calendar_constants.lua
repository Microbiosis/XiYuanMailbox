--[[
    Calendar Constants Module - Constants & Enumerations
    日历常量模块 - 常量与枚举定义

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Contains all constants, enumerations, and configuration templates
    for the calendar system.
    包含日历系统的所有常量、枚举和配置模板。
]]

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
pcall(require, "xiyuan.core.error_codes")  -- Load error codes module if available
pcall(require, "xiyuan.core.logger")  -- Load logger module if available

-- ============================================================================
-- Enumerations / 枚举定义
-- ============================================================================
-- Recurrence frequency / 重复频率
local RecurrenceFreq = {
    DAILY = "daily",
    WEEKLY = "weekly",
    MONTHLY = "monthly",
    YEARLY = "yearly"
}

-- Recurrence days of week / 重复星期
local WeekDay = {
    SU = 1,  -- Sunday / 周日
    MO = 2,  -- Monday / 周一
    TU = 3,  -- Tuesday / 周二
    WE = 4,  -- Wednesday / 周三
    TH = 5,  -- Thursday / 周四
    FR = 6,  -- Friday / 周五
    SA = 7   -- Saturday / 周六
}

-- Event status / 事件状态
local EventStatus = {
    TENTATIVE = "tentative",
    CONFIRMED = "confirmed",
    CANCELLED = "cancelled"
}

-- Event transparency / 事件透明性
local EventTransparency = {
    OPAQUE = "opaque",
    TRANSPARENT = "transparent"
}

-- Event visibility / 事件可见性
local EventVisibility = {
    PUBLIC = "public",
    PRIVATE = "private",
    CONFIDENTIAL = "confidential"
}

-- Reminder type / 提醒类型
local ReminderType = {
    NOTIFICATION = "notification",
    EMAIL = "email",
    POPUP = "popup",
    SMS = "sms"
}

-- RSVP status / RSVP 状态
local RSVPStatus = {
    NEEDS_ACTION = "needs-action",
    ACCEPTED = "accepted",
    DECLINED = "declined",
    TENTATIVE = "tentative"
}

-- Attendee role / 参与者角色
local AttendeeRole = {
    CHAIR = "chair",
    REQUIRED = "required-participant",
    OPTIONAL = "optional-participant",
    NON_PARTICIPANT = "non-participant"
}

-- ============================================================================
-- Default Configuration / 默认配置
-- ============================================================================
local default_config = {
    -- Storage settings / 存储设置
    storage_path = "./data/calendar",
    timezone = "Asia/Shanghai",
    locale = "zh_CN",

    -- iCalendar settings / iCalendar 设置
    prodid = "-//Xiyuan//Calendar//CN",
    version = "2.0",

    -- Default event settings / 默认事件设置
    default_event_duration = 3600,  -- 1 hour in seconds / 1小时（秒）
    default_reminder_minutes = 15,
    max_events_per_calendar = 10000,
    max_attendees_per_event = 100,

    -- Recurrence settings / 重复设置
    max_recurrence_instances = 1000,
    max_recurrence_depth = 10,

    -- Reminder settings / 提醒设置
    max_reminders_per_event = 5,
    reminder_aggregation_window = 300,  -- 5 minutes / 5分钟（秒）

    -- Performance settings / 性能设置
    cache_enabled = true,
    cache_ttl = 3600,  -- 1 hour / 1小时（秒）
    batch_size = 100,

    -- Validation settings / 验证设置
    max_summary_length = 255,
    max_description_length = 10000,
    max_location_length = 500
}

-- ============================================================================
-- Error Codes / 错误码
-- ============================================================================
local ErrorCode = {
    -- General errors / 通用错误
    INVALID_PARAM = "CAL_001",
    NOT_FOUND = "CAL_002",
    STORAGE_ERROR = "CAL_003",

    -- Event errors / 事件错误
    EVENT_NOT_FOUND = "CAL_101",
    EVENT_CONFLICT = "CAL_102",
    INVALID_DATE_RANGE = "CAL_103",
    INVALID_RECURRENCE = "CAL_104",

    -- Calendar errors / 日历错误
    CALENDAR_NOT_FOUND = "CAL_201",
    CALENDAR_FULL = "CAL_202",
    PERMISSION_DENIED = "CAL_203",

    -- Attendee errors / 参与者错误
    ATTENDEE_NOT_FOUND = "CAL_301",
    ATTENDEE_LIMIT_EXCEEDED = "CAL_302",
    INVALID_RSVP = "CAL_303",

    -- Reminder errors / 提醒错误
    REMINDER_NOT_FOUND = "CAL_401",
    REMINDER_LIMIT_EXCEEDED = "CAL_402"
}

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    -- Enumerations / 枚举
    RecurrenceFreq = RecurrenceFreq,
    WeekDay = WeekDay,
    EventStatus = EventStatus,
    EventTransparency = EventTransparency,
    EventVisibility = EventVisibility,
    ReminderType = ReminderType,
    RSVPStatus = RSVPStatus,
    AttendeeRole = AttendeeRole,

    -- Configuration / 配置
    default_config = default_config,

    -- Error codes / 错误码
    ErrorCode = ErrorCode
}

return _M