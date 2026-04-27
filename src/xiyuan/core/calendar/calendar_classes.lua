--[[
    Calendar Classes Module - Class Definitions
    日历类模块 - 类定义

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Contains Calendar, Event, Attendee, RecurrenceRule, and Reminder classes.
    包含 Calendar, Event, Attendee, RecurrenceRule 和 Reminder 类。
]]

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
-- Load constants module / 加载常量模块
local constants = require("xiyuan.core.calendar.calendar_constants")
local RecurrenceFreq = constants.RecurrenceFreq
local WeekDay = constants.WeekDay
local EventStatus = constants.EventStatus
local EventTransparency = constants.EventTransparency
local EventVisibility = constants.EventVisibility
local ReminderType = constants.ReminderType
local RSVPStatus = constants.RSVPStatus
local AttendeeRole = constants.AttendeeRole
local config = constants.default_config

-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
local function deep_copy(obj)
    if type(obj) ~= "table" then return obj end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return setmetatable(copy, getmetatable(obj))
end

local function generate_id(prefix)
    local uuid = string.format("%04x%04x-%04x-%04x-%04x-%04x%04x%04x",
        math.random(0, 0xffff), math.random(0, 0xffff),
        math.random(0, 0xffff), math.random(0, 0xffff),
        math.random(0, 0xffff), math.random(0, 0xffff),
        math.random(0, 0xffff), math.random(0, 0xffff))
    return string.format("%s_%s", prefix or "evt", uuid)
end

local function format_date_ical(timestamp)
    if not timestamp then return "" end
    return os.date("%Y%m%dT%H%M%S", timestamp)
end

local function parse_date_ical(date_str)
    if not date_str then return nil end
    local pattern = "(%d%d%d%d)(%d%d)(%d%d)T?(%d%d)(%d%d)(%d%d)"
    local y, m, d, H, M, S = string.match(date_str, pattern)
    if y then
        return os.time({year = tonumber(y), month = tonumber(m), day = tonumber(d),
                        hour = tonumber(H), min = tonumber(M), sec = tonumber(S)})
    end
    -- Try date only / 尝试仅日期
    pattern = "(%d%d%d%d)(%d%d)(%d%d)"
    y, m, d = string.match(date_str, pattern)
    if y then
        return os.time({year = tonumber(y), month = tonumber(m), day = tonumber(d),
                        hour = 0, min = 0, sec = 0})
    end
    return nil
end

local function days_in_month(year, month)
    return os.date("*t", os.time({year = year, month = month + 1, day = 0})).day
end

-- ============================================================================
-- Calendar Class / 日历类
-- ============================================================================
local Calendar = {}
Calendar.__index = Calendar

function Calendar.new(data)
    local self = setmetatable({}, Calendar)
    self.id = data.id or generate_id("cal")
    self.name = data.name or "My Calendar"
    self.description = data.description or ""
    self.color = data.color or "#4ECDC4"
    self.timezone = data.timezone or config.timezone
    self.is_default = data.is_default or false
    self.is_visible = data.is_visible ~= false
    self.owner = data.owner or "user"
    self.events = {}  -- Event IDs in this calendar / 此日历中的事件ID
    self.created_at = data.created_at or os.time()
    self.updated_at = data.updated_at or os.time()
    return self
end

function Calendar:set_name(name)
    self.name = name
    self.updated_at = os.time()
end

function Calendar:set_color(color)
    self.color = color
    self.updated_at = os.time()
end

function Calendar:add_event(event_id)
    if not self.events[event_id] then
        self.events[event_id] = true
        self.updated_at = os.time()
    end
end

function Calendar:remove_event(event_id)
    self.events[event_id] = nil
    self.updated_at = os.time()
end

function Calendar:get_event_ids()
    local ids = {}
    for id, _ in pairs(self.events) do
        table.insert(ids, id)
    end
    return ids
end

function Calendar:to_table()
    return deep_copy({
        id = self.id,
        name = self.name,
        description = self.description,
        color = self.color,
        timezone = self.timezone,
        is_default = self.is_default,
        is_visible = self.is_visible,
        owner = self.owner,
        event_count = #(self.events),
        created_at = self.created_at,
        updated_at = self.updated_at
    })
end

-- ============================================================================
-- Attendee Class / 参与者类
-- ============================================================================
local Attendee = {}
Attendee.__index = Attendee

function Attendee.new(data)
    local self = setmetatable({}, Attendee)
    self.email = data.email or ""
    self.name = data.name or ""
    self.role = data.role or AttendeeRole.REQUIRED
    self.rsvp_status = data.rsvp_status or RSVPStatus.NEEDS_ACTION
    self.chair = data.chair or false
    self.metadata = data.metadata or {}
    return self
end

function Attendee:to_table()
    return deep_copy({
        email = self.email,
        name = self.name,
        role = self.role,
        rsvp_status = self.rsvp_status,
        chair = self.chair,
        metadata = self.metadata
    })
end

-- ============================================================================
-- RecurrenceRule Class / 重复规则类
-- ============================================================================
local RecurrenceRule = {}
RecurrenceRule.__index = RecurrenceRule

-- Helper function: format BYDAY / 辅助函数：格式化BYDAY
local function format_by_day(by_day)
    if #by_day == 0 then return nil end
    local day_map = {[1]="SU", [2]="MO", [3]="TU", [4]="WE", [5]="TH", [6]="FR", [7]="SA"}
    local days = {}
    for _, day in ipairs(by_day) do
        table.insert(days, day_map[day] or "MO")
    end
    return "BYDAY=" .. table.concat(days, ",")
end

-- Helper function: format BYMONTHDAY / 辅助函数：格式化BYMONTHDAY
local function format_by_month_day(by_month_day)
    if #by_month_day == 0 then return nil end
    return "BYMONTHDAY=" .. table.concat(by_month_day, ",")
end

-- Helper function: format BYMONTH / 辅助函数：格式化BYMONTH
local function format_by_month(by_month)
    if #by_month == 0 then return nil end
    return "BYMONTH=" .. table.concat(by_month, ",")
end

function RecurrenceRule.new(data)
    local self = setmetatable({}, RecurrenceRule)
    self.freq = data.freq or RecurrenceFreq.DAILY
    self.interval = data.interval or 1  -- Every N days/weeks/etc / 每N天/周等
    self.count = data.count or nil       -- Number of occurrences / 重复次数
    self["until"] = data["until"] or nil       -- End date / 结束日期
    self.by_day = data.by_day or {}      -- Days of week / 星期几
    self.by_month_day = data.by_month_day or {}  -- Days of month / 月份的第几天
    self.by_month = data.by_month or {}  -- Months / 月份
    self.by_set_pos = data.by_set_pos or {}  -- Position in set / 在集合中的位置
    self.week_start = data.week_start or WeekDay.MO  -- Week start day / 周起始日
    return self
end

function RecurrenceRule:to_ical()
    local parts = {"FREQ=" .. self.freq:upper()}

    if self.interval > 1 then
        table.insert(parts, "INTERVAL=" .. self.interval)
    end

    if self.count then
        table.insert(parts, "COUNT=" .. self.count)
    end

    if self["until"] then
        table.insert(parts, "UNTIL=" .. format_date_ical(self["until"]))
    end

    local by_day_str = format_by_day(self.by_day)
    if by_day_str then
        table.insert(parts, by_day_str)
    end

    local by_month_day_str = format_by_month_day(self.by_month_day)
    if by_month_day_str then
        table.insert(parts, by_month_day_str)
    end

    local by_month_str = format_by_month(self.by_month)
    if by_month_str then
        table.insert(parts, by_month_str)
    end

    return "RRULE:" .. table.concat(parts, ";")
end

function RecurrenceRule:to_table()
    return deep_copy({
        freq = self.freq,
        interval = self.interval,
        count = self.count,
        ["until"] = self["until"],
        by_day = self.by_day,
        by_month_day = self.by_month_day,
        by_month = self.by_month,
        by_set_pos = self.by_set_pos,
        week_start = self.week_start
    })
end

-- Parse rrule key-value pair / 解析 rrule 键值对
local function parse_rrule_freq(data, value)
    data.freq = string.lower(value)
end

local function parse_rrule_interval(data, value)
    data.interval = tonumber(value)
end

local function parse_rrule_count(data, value)
    data.count = tonumber(value)
end

local function parse_rrule_until(data, value)
    data["until"] = parse_date_ical(value)
end

local function parse_rrule_byday(data, value)
    local day_map = {SU=1, MO=2, TU=3, WE=4, TH=5, FR=6, SA=7}
    data.by_day = {}
    for day in string.gmatch(value, "%w+") do
        table.insert(data.by_day, day_map[day] or 2)
    end
end

local function parse_rrule_bymonthday(data, value)
    data.by_month_day = {}
    for d in string.gmatch(value, "%d+") do
        table.insert(data.by_month_day, tonumber(d))
    end
end

local function parse_rrule_bymonth(data, value)
    data.by_month = {}
    for m in string.gmatch(value, "%d+") do
        table.insert(data.by_month, tonumber(m))
    end
end

local PARSE_RRULE_HANDLERS = {
    FREQ = parse_rrule_freq,
    INTERVAL = parse_rrule_interval,
    COUNT = parse_rrule_count,
    UNTIL = parse_rrule_until,
    BYDAY = parse_rrule_byday,
    BYMONTHDAY = parse_rrule_bymonthday,
    BYMONTH = parse_rrule_bymonth
}

local function parse_rrule_pair(data, key, value)
    local handler = PARSE_RRULE_HANDLERS[key]
    if handler then
        handler(data, value)
    end
end

-- Parse iCal RRULE / 解析iCal RRULE
function RecurrenceRule.parse(rrule_str)
    local data = {}

    for key, value in string.gmatch(rrule_str, "(%w+)=([%w,;]+)") do
        parse_rrule_pair(data, key, value)
    end

    return RecurrenceRule.new(data)
end

-- ============================================================================
-- Reminder Class / 提醒类
-- ============================================================================
local Reminder = {}
Reminder.__index = Reminder

function Reminder.new(data)
    local self = setmetatable({}, Reminder)
    self.type = data.type or ReminderType.NOTIFICATION
    self.minutes = data.minutes or 15  -- Minutes before event / 事件前分钟数
    self.is_active = data.is_active ~= false
    self.sent = false
    self.sent_at = nil
    return self
end

function Reminder:to_table()
    return deep_copy({
        type = self.type,
        minutes = self.minutes,
        is_active = self.is_active,
        sent = self.sent,
        sent_at = self.sent_at
    })
end

-- ============================================================================
-- Event Class / 日历事件类
-- ============================================================================
local Event = {}
Event.__index = Event

-- =========================================================================
-- Event: Helper Functions - Extract Deep Nested Logic
-- =========================================================================
-- Helper function: Initialize organizer / 辅助函数：初始化组织者
local function init_organizer(self, data)
    if not data.organizer then return end

    local org = data.organizer
    if type(org) == "table" then
        self.organizer = Attendee.new(org)
    else
        self.organizer = org
    end
end

-- Helper function: Initialize attendees list / 辅助函数：初始化参与者列表
local function init_attendees(self, data)
    if not data.attendees then return end

    for _, att in ipairs(data.attendees) do
        self:add_attendee(att)
    end
end

-- Helper function: Initialize recurrence rule / 辅助函数：初始化重复规则
local function init_recurrence(self, data)
    if not data.recurrence then return end

    if type(data.recurrence) == "table" and data.recurrence.to_table then
        self.recurrence = data.recurrence
    elseif type(data.recurrence) == "table" then
        self.recurrence = RecurrenceRule.new(data.recurrence)
    elseif type(data.recurrence) == "string" then
        self.recurrence = RecurrenceRule.parse(data.recurrence)
    end
end

-- Helper function: Initialize reminders list / 辅助函数：初始化提醒列表
local function init_reminders(self, data)
    if not data.reminders then return end

    for _, rem in ipairs(data.reminders) do
        self:add_reminder(rem)
    end
end

-- Helper function: Create attendee / 辅助函数：创建参与者
local function create_attendee(attendee_data)
    if attendee_data and attendee_data.email then
        return Attendee.new(attendee_data)
    end
    return nil
end

-- Helper function: Create reminder / 辅助函数：创建提醒
local function create_reminder(reminder_data)
    if reminder_data and reminder_data.type then
        return Reminder.new(reminder_data)
    end
    return nil
end

-- =========================================================================
-- Event: Constructor & Core Methods / 构造函数与核心方法
-- =========================================================================
function Event.new(data)
    local self = setmetatable({}, Event)
    -- Basic info / 基本信息
    self.uid = data.uid or generate_id("evt")
    self.calendar_id = data.calendar_id or ""
    self.summary = data.summary or ""
    self.description = data.description or ""
    self.location = data.location or ""
    -- Time info / 时间信息
    self.dtstart = data.dtstart or os.time()
    self.dtend = data.dtend or (os.time() + 3600)
    self.all_day = data.all_day or false
    -- Status info / 状态信息
    self.status = data.status or EventStatus.CONFIRMED
    self.transparency = data.transparency or EventTransparency.OPAQUE
    self.visibility = data.visibility or EventVisibility.PUBLIC
    -- Metadata / 元数据
    self.created = data.created or os.time()
    self.last_modified = data.last_modified or os.time()
    -- Organizer / 组织者
    self.organizer = nil
    init_organizer(self, data)
    -- Attendees / 参与者
    self.attendees = {}
    init_attendees(self, data)
    -- Recurrence / 重复规则
    self.recurrence = nil
    init_recurrence(self, data)
    self.recurrence_id = data.recurrence_id or nil  -- For recurring instances / 重复实例
    self.exception_dates = data.exception_dates or {}  -- Exception dates / 例外日期
    -- Reminders / 提醒
    self.reminders = {}
    init_reminders(self, data)
    -- Custom metadata / 自定义元数据
    self.metadata = data.metadata or {}
    return self
end

function Event:add_attendee(attendee_data)
    local attendee = create_attendee(attendee_data)
    if attendee then
        table.insert(self.attendees, attendee)
    end
end

function Event:remove_attendee(email)
    for i, att in ipairs(self.attendees) do
        if att.email == email then
            table.remove(self.attendees, i)
            return true
        end
    end
    return false
end

function Event:get_attendee(email)
    for _, att in ipairs(self.attendees) do
        if att.email == email then
            return att
        end
    end
    return nil
end

function Event:add_reminder(reminder_data)
    local reminder = create_reminder(reminder_data)
    if reminder then
        table.insert(self.reminders, reminder)
    end
end

function Event:remove_reminder(reminder_type)
    for i, rem in ipairs(self.reminders) do
        if rem.type == reminder_type then
            table.remove(self.reminders, i)
            return true
        end
    end
    return false
end

function Event:set_recurrence(rule)
    if type(rule) == "string" then
        self.recurrence = RecurrenceRule.parse(rule)
    elseif type(rule) == "table" then
        self.recurrence = RecurrenceRule.new(rule)
    else
        self.recurrence = rule
    end
end

function Event:add_exception(date)
    table.insert(self.exception_dates, date)
end

-- =========================================================================
-- Event: iCal Export / iCal导出
-- =========================================================================
-- Helper function: Get ALARM action / 辅助函数：获取ALARM动作
local function get_alarm_action(reminder_type)
    local actions = {
        [ReminderType.EMAIL] = "EMAIL",
        [ReminderType.NOTIFICATION] = "DISPLAY",
        [ReminderType.POPUP] = "DISPLAY",
        [ReminderType.SMS] = "SMS"
    }
    return actions[reminder_type] or "DISPLAY"
end

-- Helper function: Format date line / 辅助函数：格式化日期行
local function format_date_line(key, value, all_day)
    if all_day then
        return string.format(" %s;VALUE=DATE:%s", key, os.date("%Y%m%d", value))
    end
    return string.format(" %s:%s", key, format_date_ical(value))
end

-- Helper function: Format organizer line / 辅助函数：格式化组织者行
local function format_organizer_line(organizer)
    if not organizer then return "" end
    if type(organizer) == "table" then
        return string.format(" ORGANIZER;CN=%s:mailto:%s", organizer.name or "", organizer.email)
    end
    return ""
end

-- Helper function: Get attendee role string / 辅助函数：获取参与者角色字符串
local function get_attendee_role_string(role)
    local roles = {
        [AttendeeRole.CHAIR] = "CHAIR",
        [AttendeeRole.REQUIRED] = "REQ-PARTICIPANT",
        [AttendeeRole.OPTIONAL] = "OPT-PARTICIPANT",
        [AttendeeRole.NON_PARTICIPANT] = "NON-PARTICIPANT"
    }
    return roles[role] or "REQ-PARTICIPANT"
end

-- Helper function: Format attendee line / 辅助函数：格式化参与者行
local function format_attendee_line(attendee)
    if not attendee or not attendee.email then return "" end
    local role = get_attendee_role_string(attendee.role)
    return string.format(" ATTENDEE;ROLE=%s;RSVP=TRUE:mailto:%s", role, attendee.email)
end

-- Helper function: Format exdate line / 辅助函数：格式化例外日期行
local function format_exdate_line(exdate)
    return " EXDATE" .. format_date_line("", exdate, false)
end

-- Helper function: Get reminder duration / 辅助函数：获取提醒持续时间
local function get_reminder_duration(reminder)
    return "-" .. (reminder.minutes * 60)
end

-- Helper function: Format VALARM component / 辅助函数：格式化VALARM组件
local function format_valarm(reminder)
    local action = get_alarm_action(reminder.type)
    local trigger = get_reminder_duration(reminder)
    return string.format([[
 BEGIN:VALARM
 ACTION:%s
 TRIGGER:%s
 DESCRIPTION:%s
 END:VALARM]], action, trigger, reminder.type)
end

-- Helper function: Collect all VALARMs / 辅助函数：收集所有VALARM
local function collect_valarms(reminders)
    local alarms = {}
    for _, rem in ipairs(reminders) do
        if rem.is_active then
            table.insert(alarms, format_valarm(rem))
        end
    end
    return table.concat(alarms, "\n")
end

-- Module-level alarm action getter / 模块级获取提醒动作函数
local function get_alarm_action_by_reminder(reminder_type)
    return get_alarm_action(reminder_type)
end

function Event:to_ical()
    local lines = {"BEGIN:VEVENT"}

    -- UID
    table.insert(lines, " UID:" .. self.uid)

    -- Time / 时间
    table.insert(lines, format_date_line("DTSTART", self.dtstart, self.all_day))
    table.insert(lines, format_date_line("DTEND", self.dtend, self.all_day))

    -- Summary / 摘要
    table.insert(lines, " SUMMARY:" .. (self.summary or ""))

    -- Description / 描述
    local desc = self.description or ""
    if desc ~= "" then
        table.insert(lines, " DESCRIPTION:" .. desc)
    end

    -- Location / 位置
    local loc = self.location or ""
    if loc ~= "" then
        table.insert(lines, " LOCATION:" .. loc)
    end

    -- Status / 状态
    local status = self.status or EventStatus.CONFIRMED
    table.insert(lines, " STATUS:" .. status:upper())

    -- Transparency / 透明性
    table.insert(lines, " TRANSP:" .. (self.transparency or EventTransparency.OPAQUE):upper())

    -- Created / 创建时间
    table.insert(lines, " CREATED:" .. format_date_ical(self.created))

    -- Last Modified / 最后修改
    table.insert(lines, " LAST-MODIFIED:" .. format_date_ical(self.last_modified))

    -- Organizer / 组织者
    local org_line = format_organizer_line(self.organizer)
    if org_line ~= "" then
        table.insert(lines, org_line)
    end

    -- Attendees / 参与者
    for _, att in ipairs(self.attendees) do
        local att_line = format_attendee_line(att)
        if att_line ~= "" then
            table.insert(lines, att_line)
        end
    end

    -- Recurrence / 重复规则
    if self.recurrence then
        table.insert(lines, " " .. self.recurrence:to_ical())
    end

    -- Recurrence ID / 重复ID
    if self.recurrence_id then
        table.insert(lines, " RECURRENCE-ID:" .. format_date_ical(self.recurrence_id))
    end

    -- Exception dates / 例外日期
    for _, exdate in ipairs(self.exception_dates) do
        table.insert(lines, format_exdate_line(exdate))
    end

    -- Reminders / 提醒
    local alarms = collect_valarms(self.reminders)
    if alarms ~= "" then
        table.insert(lines, alarms)
    end

    table.insert(lines, "END:VEVENT")

    return table.concat(lines, "\r\n")
end

function Event:to_table()
    -- Deep copy attendees / 深拷贝参与者
    local attendees = {}
    for _, att in ipairs(self.attendees) do
        table.insert(attendees, att:to_table())
    end

    -- Deep copy recurrence / 深拷贝重复规则
    local recurrence = nil
    if self.recurrence and self.recurrence.to_table then
        recurrence = self.recurrence:to_table()
    end

    -- Deep copy reminders / 深拷贝提醒
    local reminders = {}
    for _, rem in ipairs(self.reminders) do
        table.insert(reminders, rem:to_table())
    end

    -- Deep copy organizer / 深拷贝组织者
    local organizer = nil
    if self.organizer and self.organizer.to_table then
        organizer = self.organizer:to_table()
    end

    return deep_copy({
        uid = self.uid,
        calendar_id = self.calendar_id,
        summary = self.summary,
        description = self.description,
        location = self.location,
        dtstart = self.dtstart,
        dtend = self.dtend,
        all_day = self.all_day,
        status = self.status,
        transparency = self.transparency,
        visibility = self.visibility,
        created = self.created,
        last_modified = self.last_modified,
        organizer = organizer,
        attendees = attendees,
        recurrence = recurrence,
        recurrence_id = self.recurrence_id,
        exception_dates = self.exception_dates,
        reminders = reminders,
        metadata = self.metadata
    })
end

-- =========================================================================
-- Event: Validation - Split into Multiple Validation Rules
-- =========================================================================
-- Validation rule: Summary required / 验证规则：标题必须
local function validate_summary(errors, event)
    if not event.summary or event.summary == "" then
        table.insert(errors, "Summary is required")
    end
end

-- Validation rule: Start time required / 验证规则：开始时间必须
local function validate_dtstart(errors, event)
    if not event.dtstart then
        table.insert(errors, "Start time is required")
    end
end

-- Validation rule: End time must be after start time / 验证规则：结束时间必须晚于开始时间
local function validate_dtend(errors, event)
    if event.dtstart and event.dtend and event.dtend <= event.dtstart then
        table.insert(errors, "End time must be after start time")
    end
end

-- All validation rules list / 所有验证规则列表
local VALIDATION_RULES = {
    validate_summary,
    validate_dtstart,
    validate_dtend
}

function Event:validate()
    local errors = {}

    for _, rule in ipairs(VALIDATION_RULES) do
        rule(errors, self)
    end

    return #errors == 0, errors
end

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    Calendar = Calendar,
    Attendee = Attendee,
    RecurrenceRule = RecurrenceRule,
    Reminder = Reminder,
    Event = Event,
    -- Utility functions / 工具函数
    deep_copy = deep_copy,
    generate_id = generate_id,
    format_date_ical = format_date_ical,
    parse_date_ical = parse_date_ical,
    days_in_month = days_in_month,
    get_alarm_action = get_alarm_action_by_reminder
}

return _M