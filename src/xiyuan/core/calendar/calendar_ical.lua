--[[
    Calendar iCal Module - iCal Format Import/Export
    日历iCal模块 - iCal格式导入/导出

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Handles iCal format export, import, and parsing.
    处理iCal格式的导出、导入和解析。
]]

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
-- Load classes module / 加载类模块
local classes = require("xiyuan.core.calendar.calendar_classes")
local Event = classes.Event
local RecurrenceRule = classes.RecurrenceRule
-- Load constants module / 加载常量模块
local constants = require("xiyuan.core.calendar.calendar_constants")
local config = constants.default_config
pcall(require, "xiyuan.core.logger")  -- Load logger module if available

-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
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

-- ============================================================================
-- iCal Export / iCal导出
-- ============================================================================
-- Helper function: Get ALARM action / 辅助函数：获取ALARM动作
local function get_alarm_action(reminder_type)
    local actions = {
        ["email"] = "EMAIL",
        ["notification"] = "DISPLAY",
        ["popup"] = "DISPLAY",
        ["sms"] = "SMS"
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
        ["chair"] = "CHAIR",
        ["required-participant"] = "REQ-PARTICIPANT",
        ["optional-participant"] = "OPT-PARTICIPANT",
        ["non-participant"] = "NON-PARTICIPANT"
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

-- Helper function: Format event to iCal format / 辅助函数：格式化事件为iCal格式
local function format_event_ical(event)
    local lines = {"BEGIN:VEVENT"}

    -- UID
    table.insert(lines, " UID:" .. event.uid)

    -- Time / 时间
    table.insert(lines, format_date_line("DTSTART", event.dtstart, event.all_day))
    table.insert(lines, format_date_line("DTEND", event.dtend, event.all_day))

    -- Summary / 摘要
    table.insert(lines, " SUMMARY:" .. (event.summary or ""))

    -- Description / 描述
    local desc = event.description or ""
    if desc ~= "" then
        table.insert(lines, " DESCRIPTION:" .. desc)
    end

    -- Location / 位置
    local loc = event.location or ""
    if loc ~= "" then
        table.insert(lines, " LOCATION:" .. loc)
    end

    -- Status / 状态
    local status = event.status or "confirmed"
    table.insert(lines, " STATUS:" .. status:upper())

    -- Transparency / 透明性
    table.insert(lines, " TRANSP:" .. (event.transparency or "opaque"):upper())

    -- Created / 创建时间
    table.insert(lines, " CREATED:" .. format_date_ical(event.created))

    -- Last Modified / 最后修改
    table.insert(lines, " LAST-MODIFIED:" .. format_date_ical(event.last_modified))

    -- Organizer / 组织者
    local org_line = format_organizer_line(event.organizer)
    if org_line ~= "" then
        table.insert(lines, org_line)
    end

    -- Attendees / 参与者
    for _, att in ipairs(event.attendees) do
        local att_line = format_attendee_line(att)
        if att_line ~= "" then
            table.insert(lines, att_line)
        end
    end

    -- Recurrence / 重复规则
    if event.recurrence then
        table.insert(lines, " " .. event.recurrence:to_ical())
    end

    -- Recurrence ID / 重复ID
    if event.recurrence_id then
        table.insert(lines, " RECURRENCE-ID:" .. format_date_ical(event.recurrence_id))
    end

    -- Exception dates / 例外日期
    for _, exdate in ipairs(event.exception_dates) do
        table.insert(lines, format_exdate_line(exdate))
    end

    -- Reminders / 提醒
    local alarms = collect_valarms(event.reminders)
    if alarms ~= "" then
        table.insert(lines, alarms)
    end

    table.insert(lines, "END:VEVENT")

    return table.concat(lines, "\r\n")
end

-- ============================================================================
-- iCal Import / iCal导入
-- ============================================================================
-- Helper function: Extract calendar name / 辅助函数：提取日历名称
local function extract_calendar_name(line)
    local name = line:match("X%-WR%-CALNAME:([^%s].+)")
    if name then
        return {name = name}
    end
    return nil
end

-- Helper function: Extract single event content / 辅助函数：提取单个事件内容
local function extract_event_content(cal_content, start_line)
    local event_lines = {}
    local depth = 0
    local rest = cal_content:sub(cal_content:find(start_line))

    for event_line in string.gmatch(rest, "[^\r\n]+") do
        table.insert(event_lines, event_line)
        if event_line:find("BEGIN:VEVENT") then
            depth = depth + 1
        elseif event_line:find("END:VEVENT") then
            depth = depth - 1
            if depth == 0 then break end
        end
    end

    return event_lines
end

-- =========================================================================
-- VEVENT Parsing / VEVENT解析
-- =========================================================================
-- Parse field value from line / 从行解析字段值
local function parse_field_value(line, prefix)
    local match = line:match(prefix .. "[^:]*:(.+)")
    return match
end

-- Parse handlers definition / 解析处理器定义
local PARSE_HANDLERS = {}

function PARSE_HANDLERS.uid(data, line)
    data.uid = line:match("UID:(.+)")
end

function PARSE_HANDLERS.dtstart(data, line)
    local dtmatch = parse_field_value(line, "DTSTART")
    if dtmatch then data.dtstart = parse_date_ical(dtmatch) end
end

function PARSE_HANDLERS.dtend(data, line)
    local dtmatch = parse_field_value(line, "DTEND")
    if dtmatch then data.dtend = parse_date_ical(dtmatch) end
end

function PARSE_HANDLERS.summary(data, line)
    data.summary = line:match("SUMMARY:(.+)")
end

function PARSE_HANDLERS.description(data, line)
    data.description = line:match("DESCRIPTION:(.+)")
end

function PARSE_HANDLERS.location(data, line)
    data.location = line:match("LOCATION:(.+)")
end

function PARSE_HANDLERS.status(data, line)
    local status = line:match("STATUS:(.+)")
    if status then data.status = status:lower() end
end

function PARSE_HANDLERS.rrule(data, line)
    local rrule_str = line:match("RRULE:(.+)")
    if rrule_str then data.recurrence = RecurrenceRule.parse(rrule_str) end
end

function PARSE_HANDLERS.attendee(data, line)
    local email = line:match("mailto:([^%s,;]+)")
    if email then
        data.attendees = data.attendees or {}
        table.insert(data.attendees, {email = email})
    end
end

-- Line type detection / 行类型检测
local LINE_PATTERNS = {
    {pattern = "UID:", handler = "uid"},
    {pattern = "DTSTART", handler = "dtstart"},
    {pattern = "DTEND", handler = "dtend"},
    {pattern = "SUMMARY:", handler = "summary"},
    {pattern = "DESCRIPTION:", handler = "description"},
    {pattern = "LOCATION:", handler = "location"},
    {pattern = "STATUS:", handler = "status"},
    {pattern = "RRULE:", handler = "rrule"},
    {pattern = "ATTENDEE", handler = "attendee"}
}

-- Parse vevent line (refactored to reduce nesting using guard clauses)
-- 解析 vevent 行（使用Guard Clauses重构以减少嵌套）
local function parse_vevent_line(data, line)
    for _, item in ipairs(LINE_PATTERNS) do
        if line:find(item.pattern) then
            local handler = PARSE_HANDLERS[item.handler]
            if handler then
                handler(data, line)
            end
            return
        end
    end
end

-- Parse VEVENT component / 解析VEVENT组件
local function parse_vevent(event_content)
    local data = {}

    for line in string.gmatch(event_content, "[^\r\n]+") do
        parse_vevent_line(data, line)
    end

    -- Guard: must have UID / 必须有UID
    if data.uid then
        return Event.new(data)
    end
    return nil
end

-- Helper function: Extract calendar events / 辅助函数：提取日历中的事件
local function extract_calendar_events(cal_content, _)
    local events = {}

    for line in string.gmatch(cal_content, "[^\r\n]+") do
        -- Guard: not a VEVENT line / 非VEVENT行
        if line:find("BEGIN:VEVENT") then
            -- Parse event / 解析事件
            local event_lines = extract_event_content(cal_content, line)
            if event_lines then
                local event_data = parse_vevent(table.concat(event_lines, "\r\n"))
                if event_data then
                    table.insert(events, event_data)
                end
            end
        end
    end

    return events
end

-- Parse single calendar content (refactored to reduce nesting)
-- 解析单个日历内容（重构以减少嵌套）
local function parse_calendar_content(cal_content)
    local calendar = nil

    -- Extract calendar name / 提取日历名称
    for line in string.gmatch(cal_content, "[^\r\n]+") do
        calendar = extract_calendar_name(line)
        if calendar then break end
    end

    local events = extract_calendar_events(cal_content, calendar)

    return calendar, events
end

-- Helper function: Split calendars / 辅助函数：分割日历内容
local function split_calendars(ical_content)
    local cal_matches = {}
    for cal in string.gmatch(ical_content, "BEGIN:VCALENDAR.-END:VCALENDAR") do
        table.insert(cal_matches, cal)
    end
    return cal_matches
end

-- ============================================================================
-- Exported Functions / 导出函数
-- ============================================================================
local _M = {}

-- Export single event to iCal format / 导出单个事件为iCal格式
function _M.export_event(event)
    return format_event_ical(event)
end

-- Export calendar events to iCal format / 导出日历事件为iCal格式
function _M.export_calendar(calendar, events)
    local lines = {
        "BEGIN:VCALENDAR",
        "VERSION:2.0",
        "PRODID:" .. config.prodid,
        "CALSCALE:GREGORIAN",
        "METHOD:PUBLISH",
        "X-WR-CALNAME:" .. (calendar.name or "Calendar")
    }

    for _, event in ipairs(events) do
        table.insert(lines, format_event_ical(event))
    end

    table.insert(lines, "END:VCALENDAR")

    return table.concat(lines, "\r\n")
end

-- Parse iCal content / 解析iCal内容
function _M.parse_ical(ical_content)
    local calendars = {}

    -- Split into calendars / 分割为日历
    local cal_matches = split_calendars(ical_content)

    -- Parse each calendar / 解析每个日历
    for _, cal_content in ipairs(cal_matches) do
        local calendar = parse_calendar_content(cal_content)
        if calendar then
            calendars[calendar.id or calendar.name] = calendar
        end
    end

    return calendars
end

-- Parse VEVENT component / 解析VEVENT组件
function _M.parse_vevent(event_content)
    return parse_vevent(event_content)
end

return _M
