--[[
    Calendar Enhanced Module - Advanced Calendar & Event Management
    日程管理增强模块 - 高级日历与事件管理
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides calendar event CRUD operations, recurring event rules
    (daily/weekly/monthly/yearly), event reminders (email/notification),
    calendar views (day/week/month), event invitations with RSVP,
    and iCal format synchronization.
    提供日历事件CRUD操作、重复事件规则(每日/每周/每月/每年)、
    事件提醒(邮件/通知)、日历视图(日/周/月)、
    事件邀请与RSVP响应、以及iCal格式同步。

    This is the main entry point that combines all submodules.
    这是组合所有子模块的主入口。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
-- local platform = require("xiyuan.lib.utils.platform")
-- Security utilities module / 安全工具模块
-- local common = require("xiyuan.lib.utils.common")
-- ============================================================================
-- Load Submodules / 加载子模块
-- ============================================================================
-- Load constants module / 加载常量模块
local constants = require("xiyuan.core.calendar.calendar_constants")
-- Load classes module / 加载类模块
local classes = require("xiyuan.core.calendar.calendar_classes")
-- Load storage module / 加载存储模块
local storage = require("xiyuan.core.calendar.calendar_storage")
-- Load iCal module / 加载iCal模块
local ical = require("xiyuan.core.calendar.calendar_ical")
-- Load manager module / 加载管理器模块
local manager = require("xiyuan.core.calendar.calendar_manager")
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    RecurrenceFreq = constants.RecurrenceFreq,
    WeekDay = constants.WeekDay,
    EventStatus = constants.EventStatus,
    EventTransparency = constants.EventTransparency,
    EventVisibility = constants.EventVisibility,
    ReminderType = constants.ReminderType,
    RSVPStatus = constants.RSVPStatus,
    AttendeeRole = constants.AttendeeRole,
    ViewType = constants.ViewType,
    -- Export classes / 导出类
    Calendar = classes.Calendar,
    Attendee = classes.Attendee,
    RecurrenceRule = classes.RecurrenceRule,
    Reminder = classes.Reminder,
    Event = classes.Event,
    -- Export submodules / 导出子模块
    constants = constants,
    classes = classes,
    storage = storage,
    ical = ical
}
-- ============================================================================
-- Re-export API Functions / 重导出API函数
-- ============================================================================
-- Initialization / 初始化
_M.init = manager.init
-- Calendar management / 日历管理
_M.create_calendar = manager.create_calendar
_M.get_calendar = manager.get_calendar
_M.get_all_calendars = manager.get_all_calendars
_M.update_calendar = manager.update_calendar
_M.delete_calendar = manager.delete_calendar
_M.get_default_calendar = manager.get_default_calendar
-- Event management / 事件管理
_M.create_event = manager.create_event
_M.get_event = manager.get_event
_M.update_event = manager.update_event
_M.delete_event = manager.delete_event
_M.get_events_in_range = manager.get_events_in_range
_M.get_events_for_date = manager.get_events_for_date
_M.get_events_for_week = manager.get_events_for_week
_M.get_events_for_month = manager.get_events_for_month
-- Attendee management / 参与者管理
_M.add_attendee = manager.add_attendee
_M.remove_attendee = manager.remove_attendee
_M.update_rsvp = manager.update_rsvp
_M.send_invitations = manager.send_invitations
-- Recurrence management / 重复管理
_M.set_recurrence = manager.set_recurrence
_M.add_exception = manager.add_exception
_M.get_recurring_instances = manager.get_recurring_instances
-- Reminder management / 提醒管理
_M.add_reminder = manager.add_reminder
_M.remove_reminder = manager.remove_reminder
_M.get_pending_reminders = manager.get_pending_reminders
_M.mark_reminder_sent = manager.mark_reminder_sent
-- iCal support / iCal支持
_M.export_to_ical = manager.export_to_ical
_M.export_event_to_ical = manager.export_event_to_ical
_M.parse_ical = manager.parse_ical
_M.parse_vevent = manager.parse_vevent
_M.import_from_ical = manager.import_from_ical
-- Statistics / 统计
_M.get_stats = manager.get_stats
_M.get_calendar_stats = manager.get_calendar_stats
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
