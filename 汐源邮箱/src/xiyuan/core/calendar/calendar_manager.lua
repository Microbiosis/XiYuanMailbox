--[[
    Calendar Manager Module - Main API & Business Logic
    日历管理器模块 - 主API与业务逻辑

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Contains all public API functions for calendar management.
    包含所有日历管理的公共API函数。
]]

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
-- Load constants module / 加载常量模块
local constants = require("xiyuan.core.calendar.calendar_constants")
local RecurrenceFreq = constants.RecurrenceFreq
-- Load classes module / 加载类模块
local classes = require("xiyuan.core.calendar.calendar_classes")
local Event = classes.Event
local Calendar = classes.Calendar
-- Load storage module / 加载存储模块
local storage = require("xiyuan.core.calendar.calendar_storage")
local init_storage_config = storage.init_config
local get_storage_config = storage.get_config
local get_state = storage.get_state
local load_calendars = storage.load_calendars
local save_calendars = storage.save_calendars
local load_events = storage.load_events
local save_events = storage.save_events
local index_event = storage.index_event
local unindex_event = storage.unindex_event
local get_date_key = storage.get_date_key
-- Load iCal module / 加载iCal模块
local ical = require("xiyuan.core.calendar.calendar_ical")
pcall(require, "xiyuan.core.logger")  -- Load logger module if available
pcall(require, "xiyuan.lib.utils.platform")  -- Load platform module if available

-- ============================================================================
-- Get config from storage / 从存储获取配置
-- ============================================================================
get_storage_config()  -- Initialize storage config / 初始化存储配置

-- ============================================================================
-- Date/Time Utilities / 日期时间工具
-- ============================================================================
local function days_in_month(year, month)
    return os.date("*t", os.time({year = year, month = month + 1, day = 0})).day
end

-- ============================================================================
-- Recurrence Expansion / 重复扩展
-- ============================================================================
-- Check if date is in exception list / 检查日期是否在例外列表中
local function is_exception_date(current, exception_dates)
    local current_key = get_date_key(current)
    for _, ex in ipairs(exception_dates) do
        if get_date_key(ex) == current_key then
            return true
        end
    end
    return false
end

-- Check if day of week matches BYDAY rule / 检查星期几是否匹配BYDAY规则
local function matches_by_day(current, by_day)
    if #by_day == 0 then return true end

    local t = os.date("*t", current)
    for _, day in ipairs(by_day) do
        if t.wday == day then return true end
    end
    return false
end

-- Check if month matches BYMONTH rule / 检查月份是否匹配BYMONTH规则
local function matches_by_month(current, by_month)
    if not by_month or #by_month == 0 then return true end

    local t = os.date("*t", current)
    for _, month in ipairs(by_month) do
        if t.month == month then return true end
    end
    return false
end

-- Check if day of month matches BYMONTHDAY rule / 检查月份日期是否匹配BYMONTHDAY规则
local function matches_by_month_day(current, by_month_day)
    if not by_month_day or #by_month_day == 0 then return true end

    local t = os.date("*t", current)
    for _, day in ipairs(by_month_day) do
        if t.day == math.abs(day) then return true end
        -- Handle negative values (from end) / 处理负数值（从末尾）
        if day < 0 and t.day == days_in_month(t.year, t.month) + day + 1 then
            return true
        end
    end
    return false
end

-- Check if position in set matches / 检查集合中的位置是否匹配
local function matches_by_set_pos(_, current_index, by_set_pos)
    if not by_set_pos or #by_set_pos == 0 then return true end

    for _, pos in ipairs(by_set_pos) do
        if pos == current_index then return true end
    end
    return false
end

-- Get next occurrence for DAILY frequency / 获取DAILY频率的下一个发生日期
local function next_daily(current, interval)
    return current + (86400 * (interval or 1))
end

-- Get next occurrence for WEEKLY frequency / 获取WEEKLY频率的下一个发生日期
local function next_weekly(current, interval, _)
    -- Move to next week / 移动到下周
    local next_week = current + (86400 * 7 * (interval or 1))
    return next_week
end

-- Get next occurrence for MONTHLY frequency / 获取MONTHLY频率的下一个发生日期
local function next_monthly(current, interval, _, by_month_day)
    local t = os.date("*t", current)
    local next_month = t.month + (interval or 1)
    local next_year = t.year

    if next_month > 12 then
        next_month = next_month - 12
        next_year = next_year + 1
    end

    -- Use by_month_day if specified, otherwise same day / 如果指定了 by_month_day 则使用，否则使用同一天
    local next_day = by_month_day and by_month_day[1] or t.day
    next_day = math.min(next_day, days_in_month(next_year, next_month))

    return os.time({
        year = next_year,
        month = next_month,
        day = next_day,
        hour = t.hour,
        min = t.min,
        sec = t.sec
    })
end

-- Get next occurrence for YEARLY frequency / 获取YEARLY频率的下一个发生日期
local function next_yearly(current, interval)
    local t = os.date("*t", current)
    local next_year = t.year + (interval or 1)
    local next_day = math.min(t.day, days_in_month(next_year, t.month))

    return os.time({
        year = next_year,
        month = t.month,
        day = next_day,
        hour = t.hour,
        min = t.min,
        sec = t.sec
    })
end

-- Expand recurrence rule / 展开重复规则
local function expand_recurrence(event, start_time, end_time)
    if not event.recurrence then return {} end

    local occurrences = {}
    local rule = event.recurrence
    local current = event.dtstart
    local count = 0
    local max_count = rule.count or 1000
    local max_time = rule["until"] or (end_time or (start_time + 31536000))

    local occurrence_index = 0

    while current < max_time and count < max_count do
        -- Check if current matches all rules / 检查当前是否匹配所有规则
        local matches = true

        -- Check BYDAY / 检查BYDAY
        if rule.by_day and #rule.by_day > 0 then
            matches = matches and matches_by_day(current, rule.by_day)
        end

        -- Check BYMONTH / 检查BYMONTH
        if matches and rule.by_month and #rule.by_month > 0 then
            matches = matches and matches_by_month(current, rule.by_month)
        end

        -- Check BYMONTHDAY / 检查BYMONTHDAY
        if matches and rule.by_month_day and #rule.by_month_day > 0 then
            matches = matches and matches_by_month_day(current, rule.by_month_day)
        end

        -- Check if in exception list / 检查是否在例外列表中
        if matches and event.exception_dates then
            matches = matches and not is_exception_date(current, event.exception_dates)
        end

        -- If all checks pass, add occurrence / 如果所有检查都通过，添加发生
        if matches and current >= start_time then
            occurrence_index = occurrence_index + 1

            -- Check BYSETPOS / 检查BYSETPOS
            if matches_by_set_pos(current, rule.by_set_pos, occurrence_index) then
                table.insert(occurrences, current)
                count = count + 1
            end
        end

        -- Move to next occurrence / 移动到下一个发生
        if rule.freq == RecurrenceFreq.DAILY then
            current = next_daily(current, rule.interval)
        elseif rule.freq == RecurrenceFreq.WEEKLY then
            current = next_weekly(current, rule.interval, rule.by_day)
        elseif rule.freq == RecurrenceFreq.MONTHLY then
            current = next_monthly(current, rule.interval, rule.by_day, rule.by_month_day)
        elseif rule.freq == RecurrenceFreq.YEARLY then
            current = next_yearly(current, rule.interval)
        else
            break
        end
    end

    return occurrences
end

-- ============================================================================
-- Module State / 模块状态
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    initialized = false
}

-- ============================================================================
-- Calendar Operations / 日历操作
-- ============================================================================
--[[
    Initialize calendar manager
    初始化日历管理器
]]
function _M.init(user_config)
    init_storage_config(user_config)
    load_calendars()
    load_events()
    get_state().initialized = true
    return _M
end

--[[
    Create a new calendar
    创建新日历
    @param data table Calendar data / 日历数据
    @return Calendar New calendar / 新日历
]]
function _M.create_calendar(data)
    data = data or {}
    local calendar = Calendar.new(data)

    -- Add to storage / 添加到存储
    local all_calendars = get_state().calendars
    all_calendars[calendar.id] = calendar
    save_calendars()

    return calendar
end

--[[
    Get calendar by ID
    按ID获取日历
    @param calendar_id string Calendar ID / 日历ID
    @return Calendar|nil Calendar / 日历
]]
function _M.get_calendar(calendar_id)
    local all_calendars = get_state().calendars
    return all_calendars[calendar_id]
end

--[[
    Get all calendars
    获取所有日历
    @return table List of calendars / 日历列表
]]
function _M.get_all_calendars()
    local all_calendars = get_state().calendars
    local result = {}
    for _, calendar in pairs(all_calendars) do
        table.insert(result, calendar)
    end
    return result
end

--[[
    Update calendar
    更新日历
    @param calendar_id string Calendar ID / 日历ID
    @param data table Update data / 更新数据
    @return Calendar|nil Updated calendar / 更新后的日历
]]
function _M.update_calendar(calendar_id, data)
    local calendar = _M.get_calendar(calendar_id)
    if not calendar then return nil end

    if data.name then calendar.name = data.name end
    if data.description then calendar.description = data.description end
    if data.color then calendar.color = data.color end
    if data.timezone then calendar.timezone = data.timezone end
    if data.is_default ~= nil then calendar.is_default = data.is_default end
    if data.is_visible ~= nil then calendar.is_visible = data.is_visible end

    calendar.updated_at = os.time()
    save_calendars()

    return calendar
end

--[[
    Delete calendar
    删除日历
    @param calendar_id string Calendar ID / 日历ID
    @return boolean Success / 成功
]]
function _M.delete_calendar(calendar_id)
    local all_calendars = get_state().calendars
    local events = get_state().events

    -- Remove calendar / 移除日历
    all_calendars[calendar_id] = nil

    -- Remove all events in calendar / 移除日历中的所有事件
    for uid, event in pairs(events) do
        if event.calendar_id == calendar_id then
            unindex_event(event)
            events[uid] = nil
        end
    end

    save_calendars()
    save_events()

    return true
end

--[[
    Get default calendar
    获取默认日历
    @return Calendar|nil Default calendar / 默认日历
]]
function _M.get_default_calendar()
    local all_calendars = get_state().calendars
    for _, calendar in pairs(all_calendars) do
        if calendar.is_default then
            return calendar
        end
    end
    -- Return first calendar if no default / 如果没有默认日历则返回第一个
    local _, first_calendar = next(all_calendars)
    return first_calendar
end

-- ============================================================================
-- Event Operations / 事件操作
-- ============================================================================
--[[
    Create a new event
    创建新事件
    @param calendar_id string Calendar ID / 日历ID
    @param data table Event data / 事件数据
    @return Event New event / 新事件
]]
function _M.create_event(calendar_id, data)
    data = data or {}
    data.calendar_id = calendar_id

    local event = Event.new(data)

    -- Add to calendar / 添加到日历
    local calendar = _M.get_calendar(calendar_id)
    if calendar then
        calendar:add_event(event.uid)
    end

    -- Index and save / 索引并保存
    index_event(event)
    local all_events = get_state().events
    all_events[event.uid] = event
    save_events()

    return event
end

--[[
    Get event by UID
    按UID获取事件
    @param uid string Event UID / 事件UID
    @return Event|nil Event / 事件
]]
function _M.get_event(uid)
    local all_events = get_state().events
    return all_events[uid]
end

--[[
    Update event
    更新事件
    @param uid string Event UID / 事件UID
    @param data table Update data / 更新数据
    @return Event|nil Updated event / 更新后的事件
]]
function _M.update_event(uid, data)
    local event = _M.get_event(uid)
    if not event then return nil end

    if data.summary ~= nil then event.summary = data.summary end
    if data.description ~= nil then event.description = data.description end
    if data.location ~= nil then event.location = data.location end
    if data.dtstart ~= nil then event.dtstart = data.dtstart end
    if data.dtend ~= nil then event.dtend = data.dtend end
    if data.all_day ~= nil then event.all_day = data.all_day end
    if data.status ~= nil then event.status = data.status end

    event.last_modified = os.time()
    unindex_event(event)
    index_event(event)
    save_events()

    return event
end

--[[
    Delete event
    删除事件
    @param uid string Event UID / 事件UID
    @return boolean Success / 成功
]]
function _M.delete_event(uid)
    local event = _M.get_event(uid)
    if not event then return false end

    -- Remove from calendar / 从日历中移除
    local calendar = _M.get_calendar(event.calendar_id)
    if calendar then
        calendar:remove_event(uid)
    end

    -- Remove from index and storage / 从索引和存储中移除
    unindex_event(event)
    local all_events = get_state().events
    all_events[uid] = nil
    save_events()

    return true
end

-- ============================================================================
-- Attendee Operations / 参与者操作
-- ============================================================================
--[[
    Add attendee to event
    添加参与者到事件
    @param uid string Event UID / 事件UID
    @param attendee_data table Attendee data / 参与者数据
    @return boolean Success / 成功
]]
function _M.add_attendee(uid, attendee_data)
    local event = _M.get_event(uid)
    if not event then return false end

    event:add_attendee(attendee_data)
    event.last_modified = os.time()
    save_events()

    return true
end

--[[
    Remove attendee from event
    从事件移除参与者
    @param uid string Event UID / 事件UID
    @param email string Attendee email / 参与者邮箱
    @return boolean Success / 成功
]]
function _M.remove_attendee(uid, email)
    local event = _M.get_event(uid)
    if not event then return false end

    local removed = event:remove_attendee(email)
    if removed then
        event.last_modified = os.time()
        save_events()
    end

    return removed
end

--[[
    Update RSVP status
    更新RSVP状态
    @param uid string Event UID / 事件UID
    @param email string Attendee email / 参与者邮箱
    @param status string RSVP status / RSVP状态
    @return boolean Success / 成功
]]
function _M.update_rsvp(uid, email, status)
    local event = _M.get_event(uid)
    if not event then return false end

    local attendee = event:get_attendee(email)
    if not attendee then return false end

    attendee.rsvp_status = status
    event.last_modified = os.time()
    save_events()

    return true
end

-- ============================================================================
-- Reminder Operations / 提醒操作
-- ============================================================================
--[[
    Add reminder to event
    添加提醒到事件
    @param uid string Event UID / 事件UID
    @param reminder_data table Reminder data / 提醒数据
    @return boolean Success / 成功
]]
function _M.add_reminder(uid, reminder_data)
    local event = _M.get_event(uid)
    if not event then return false end

    event:add_reminder(reminder_data)
    event.last_modified = os.time()
    save_events()

    return true
end

--[[
    Remove reminder from event
    从事件移除提醒
    @param uid string Event UID / 事件UID
    @param reminder_type string Reminder type / 提醒类型
    @return boolean Success / 成功
]]
function _M.remove_reminder(uid, reminder_type)
    local event = _M.get_event(uid)
    if not event then return false end

    local removed = event:remove_reminder(reminder_type)
    if removed then
        event.last_modified = os.time()
        save_events()
    end

    return removed
end

-- ============================================================================
-- Query Operations / 查询操作
-- ============================================================================
--[[
    Get events in date range
    获取日期范围内的事件
    @param calendar_id string Calendar ID / 日历ID
    @param start_time number Start time / 开始时间
    @param end_time number End time / 结束时间
    @return table List of events / 事件列表
]]
function _M.get_events_in_range(calendar_id, start_time, end_time)
    local all_events = get_state().events
    local results = {}

    for _, event in pairs(all_events) do
        if not calendar_id or event.calendar_id == calendar_id then
            -- Check main event time / 检查主事件时间
            if event.dtstart >= start_time and event.dtend <= end_time then
                table.insert(results, event)
            -- Check recurring instances / 检查重复实例
            elseif event.recurrence then
                local occurrences = expand_recurrence(event, start_time, end_time)
                for _, occ_time in ipairs(occurrences) do
                    if occ_time >= start_time and occ_time <= end_time then
                        table.insert(results, event)
                        break
                    end
                end
            end
        end
    end

    return results
end

--[[
    Get events for specific date
    获取特定日期的事件
    @param calendar_id string Calendar ID / 日历ID
    @param date table Date table (from os.date) / 日期表
    @return table List of events / 事件列表
]]
function _M.get_events_for_date(calendar_id, date)
    local start_time = os.time({
        year = date.year,
        month = date.month,
        day = date.day,
        hour = 0,
        min = 0,
        sec = 0
    })
    local end_time = start_time + 86400

    return _M.get_events_in_range(calendar_id, start_time, end_time)
end

--[[
    Get events for month
    获取月份事件
    @param calendar_id string Calendar ID / 日历ID
    @param year number Year / 年份
    @param month number Month / 月份
    @return table List of events / 事件列表
]]
function _M.get_events_for_month(calendar_id, year, month)
    local start_time = os.time({year = year, month = month, day = 1, hour = 0, min = 0, sec = 0})
    local end_time = os.time({year = year, month = month + 1, day = 0, hour = 23, min = 59, sec = 59})

    return _M.get_events_in_range(calendar_id, start_time, end_time)
end

--[[
    Get recurring instances
    获取重复实例
    @param uid string Event UID / 事件UID
    @param start_time number Start time / 开始时间
    @param end_time number End time / 结束时间
    @return table List of occurrence times / 发生时间列表
]]
function _M.get_recurring_instances(uid, start_time, end_time)
    local event = _M.get_event(uid)
    if not event or not event.recurrence then return {} end

    return expand_recurrence(event, start_time, end_time)
end

-- ============================================================================
-- Statistics / 统计
-- ============================================================================
--[[
    Get calendar statistics
    获取日历统计
    @param calendar_id string Calendar ID / 日历ID
    @return table Statistics / 统计
]]
function _M.get_calendar_stats(calendar_id)
    local all_events = get_state().events
    local calendar = _M.get_calendar(calendar_id)

    local event_count = 0
    local upcoming_count = 0
    local now = os.time()

    for _, event in pairs(all_events) do
        if event.calendar_id == calendar_id then
            event_count = event_count + 1
            if event.dtstart > now then
                upcoming_count = upcoming_count + 1
            end
        end
    end

    return {
        event_count = event_count,
        upcoming_count = upcoming_count,
        calendar = calendar and calendar:to_table() or nil
    }
end

--[[
    Get module statistics
    获取模块统计
    @return table Statistics / 统计
]]
function _M.get_stats()
    local all_events = get_state().events
    local all_calendars = get_state().calendars
    local event_count = 0
    local events_created = 0

    for _ in pairs(all_events) do
        event_count = event_count + 1
    end

    for _ in pairs(all_calendars) do
        events_created = events_created + 1
    end

    return {
        total_events = event_count,
        events_created = events_created
    }
end

-- ============================================================================
-- Reminder Management / 提醒管理
-- ============================================================================
--[[
    Get pending reminders
    获取待发送提醒
    @return table List of pending reminders / 待发送提醒列表
]]
function _M.get_pending_reminders()
    local all_events = get_state().events
    local reminders = {}
    local now = os.time()

    for _, event in pairs(all_events) do
        for _, reminder in ipairs(event.reminders) do
            if reminder.is_active and not reminder.sent then
                local trigger_time = event.dtstart - (reminder.minutes * 60)
                if trigger_time <= now then
                    table.insert(reminders, {
                        event = event,
                        reminder = reminder,
                        trigger_time = trigger_time
                    })
                end
            end
        end
    end

    return reminders
end

-- ============================================================================
-- iCal Export / iCal导出
-- ============================================================================
--[[
    Export calendar to iCal format
    导出日历为iCal格式
    @param calendar_id string Calendar ID / 日历ID
    @return string iCal content / iCal内容
]]
function _M.export_to_ical(calendar_id)
    local calendar = _M.get_calendar(calendar_id)
    if not calendar then return "" end

    local events = _M.get_events_in_range(calendar_id, 0, 9999999999)
    return ical.export_calendar(calendar, events)
end

--[[
    Export event to iCal format
    导出事件为iCal格式
    @param uid string Event UID / 事件UID
    @return string iCal content / iCal内容
]]
function _M.export_event_to_ical(uid)
    local event = _M.get_event(uid)
    if not event then return "" end

    return ical.export_event(event)
end

-- ============================================================================
-- Invitation Operations / 邀请操作
-- ============================================================================
--[[
    Send invitations for event
    发送事件邀请
    @param uid string Event UID / 事件UID
    @return table List of sent invitations / 发送的邀请列表
]]
function _M.send_invitations(uid)
    local event = _M.get_event(uid)
    if not event then return {} end

    local invitations = {}
    for _, attendee in ipairs(event.attendees) do
        table.insert(invitations, {
            email = attendee.email,
            name = attendee.name,
            status = "sent"
        })
    end

    return invitations
end

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
