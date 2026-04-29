--[[
    日历集成模块 / Calendar Integration Module

    邮件事件一键同步至系统日历，双向提醒
    One-click sync of email events to system calendar with bidirectional reminders

    @module xiyuan.lib.calendar
    @version 1.0
]]

local _M = {}

-- 模块版本 / Module version
_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 常量定义 / Constants
--------------------------------------------------------------------------------

-- 日历提供类型 / Calendar Provider Types
_M.PROVIDER = {
    LOCAL = "local",           -- 本地日历 / Local calendar
    GOOGLE = "google",         -- Google Calendar
    OUTLOOK = "outlook",       -- Microsoft Outlook
    APPLE = "apple",           -- Apple Calendar (macOS/iOS)
    ICS = "ics"                -- iCalendar (ICS) file
}

-- 事件类型 / Event Types
_M.EVENT_TYPE = {
    MEETING = "meeting",       -- 会议 / Meeting
    DEADLINE = "deadline",      -- 截止日期 / Deadline
    REMINDER = "reminder",      -- 提醒 / Reminder
    TASK = "task",             -- 任务 / Task
    TRAVEL = "travel",         -- 出行 / Travel
    OTHER = "other"            -- 其他 / Other
}

-- 事件状态 / Event Status
_M.STATUS = {
    CONFIRMED = "confirmed",   -- 已确认 / Confirmed
    TENTATIVE = "tentative",   -- 暂定 / Tentative
    CANCELLED = "cancelled",   -- 已取消 / Cancelled
}

-- 提醒类型 / Reminder Types
_M.REMINDER = {
    POPUP = "popup",           -- 弹窗 / Popup
    EMAIL = "email",           -- 邮件 / Email
    SMS = "sms",               -- 短信 / SMS
    ALARM = "alarm"            -- 闹钟 / Alarm
}

-- 默认提醒时间（分钟）/ Default reminder times (minutes)
_M.DEFAULT_REMINDERS = {
    [5] = true,   -- 5分钟前 / 5 minutes before
    [15] = true,  -- 15分钟前 / 15 minutes before
    [30] = true,  -- 30分钟前 / 30 minutes before
    [60] = true,  -- 1小时前 / 1 hour before
    [1440] = true -- 1天前 / 1 day before
}

--------------------------------------------------------------------------------
-- 日历配置 / Calendar Configuration
--------------------------------------------------------------------------------

-- 日历列表 / Calendar list
local calendars = {}

-- 事件列表 / Event list
local events = {}

--------------------------------------------------------------------------------
-- 工具函数 / Utility Functions
--------------------------------------------------------------------------------

--[[
    深度拷贝 / Deep copy
    @param obj object 源对象 / Source object
    @return object 拷贝对象 / Copied object
]]
local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return copy
end

-- 配置 / Configuration (在 deep_copy 定义之后)
local config = {
    default_provider = _M.PROVIDER.LOCAL,
    default_reminders = deep_copy(_M.DEFAULT_REMINDERS),
    sync_interval = 300,  -- 同步间隔（秒）/ Sync interval (seconds)
    auto_detect_events = true,  -- 自动检测邮件中的事件 / Auto detect events in emails
    timezone = "UTC"
}

--[[
    生成唯一 ID / Generate unique ID
    @return string 唯一标识 / Unique identifier
]]
local function generate_id(prefix)
    prefix = prefix or "evt"
    return string.format("%s_%s_%d", prefix, math.random(1000000, 9999999), os.time())
end

--[[
    格式化日期为 iCalendar 格式 / Format date to iCalendar format
    @param timestamp number 时间戳 / Timestamp
    @return string iCalendar 格式日期 / iCalendar formatted date
]]
local function format_ical_date(timestamp)
    return os.date("!%Y%m%dT%H%M%SZ", timestamp)
end

--[[
    解析 iCalendar 格式日期 / Parse iCalendar format date
    @param date_str string iCalendar 格式日期 / iCalendar formatted date
    @return number 时间戳 / Timestamp
]]
local function parse_ical_date(date_str)
    if not date_str then
        return nil
    end
    local year, month, day, hour, min, sec = string.match(date_str,
        "(%d%d%d%d)(%d%d)(%d%d)T(%d%d)(%d%d)(%d%d)")
    if year then
        return os.time({
            year = tonumber(year), month = tonumber(month), day = tonumber(day),
            hour = tonumber(hour), min = tonumber(min), sec = tonumber(sec)
        })
    end
    return nil
end

--[[
    生成 VEVENT UID / Generate VEVENT UID
    @return string UID
]]
local function generate_uid()
    return string.format("%s@xiyuan-mail", generate_id("evt"))
end

--------------------------------------------------------------------------------
-- 日历管理 / Calendar Management
--------------------------------------------------------------------------------

--[[
    创建日历 / Create calendar
    @param calendar table 日历信息 / Calendar info
        - name: string 名称 / Name
        - color: string 颜色 / Color
        - provider: string 提供者 / Provider
    @return string, nil 日历ID或错误 / Calendar ID or error
]]
function _M.create_calendar(calendar)
    if not calendar or not calendar.name then
        return nil, "Calendar name is required"
    end

    local id = generate_id("cal")

    local new_calendar = {
        id = id,
        name = calendar.name,
        color = calendar.color or "#4285F4",
        provider = calendar.provider or config.default_provider,
        description = calendar.description or "",
        timezone = calendar.timezone or config.timezone,
        readonly = calendar.readonly or false,
        synced = false,
        last_sync = nil,
        created_at = os.time(),
        updated_at = os.time()
    }

    calendars[id] = new_calendar

    return id
end

--[[
    获取日历 / Get calendar
    @param calendar_id string 日历ID / Calendar ID
    @return table, nil 日历或 nil / Calendar or nil
]]
function _M.get_calendar(calendar_id)
    return calendars[calendar_id]
end

--[[
    获取所有日历 / Get all calendars
    @return table 日历列表 / Calendar list
]]
function _M.get_all_calendars()
    local result = {}
    for _, cal in pairs(calendars) do
        table.insert(result, deep_copy(cal))
    end
    return result
end

--[[
    更新日历 / Update calendar
    @param calendar_id string 日历ID / Calendar ID
    @param updates table 更新内容 / Update content
    @return boolean 是否成功 / Success
]]
function _M.update_calendar(calendar_id, updates)
    local cal = calendars[calendar_id]
    if not cal then
        return false
    end

    if cal.readonly then
        return false
    end

    if updates.name then
        cal.name = updates.name
    end
    if updates.color then
        cal.color = updates.color
    end
    if updates.description then
        cal.description = updates.description
    end
    if updates.timezone then
        cal.timezone = updates.timezone
    end

    cal.updated_at = os.time()

    return true
end

--[[
    删除日历 / Delete calendar
    @param calendar_id string 日历ID / Calendar ID
    @return boolean 是否成功 / Success
]]
function _M.delete_calendar(calendar_id)
    local cal = calendars[calendar_id]
    if not cal then
        return false
    end

    if cal.readonly then
        return false
    end

    calendars[calendar_id] = nil

    -- 删除关联事件 / Delete associated events
    for id, evt in pairs(events) do
        if evt.calendar_id == calendar_id then
            events[id] = nil
        end
    end

    return true
end

--------------------------------------------------------------------------------
-- 事件管理 / Event Management
--------------------------------------------------------------------------------

--[[
    创建事件 / Create event
    @param event table 事件信息 / Event info
        - calendar_id: string 日历ID / Calendar ID
        - title: string 标题 / Title
        - description: string 描述 / Description
        - start_time: number 开始时间 / Start time
        - end_time: number 结束时间 / End time
        - location: string 地点 / Location
        - type: string 事件类型 / Event type
        - reminders: table 提醒设置 / Reminder settings
    @return string, nil 事件ID或错误 / Event ID or error
]]
function _M.create_event(event)
    if not event then
        return nil, "Event is required"
    end

    if not event.title then
        return nil, "Event title is required"
    end

    if not event.calendar_id then
        -- 使用第一个日历 / Use first calendar
        for id, _ in pairs(calendars) do
            event.calendar_id = id
            break
        end
        if not event.calendar_id then
            return nil, "No calendar available"
        end
    end

    local calendar = calendars[event.calendar_id]
    if not calendar then
        return nil, "Calendar not found"
    end

    if calendar.readonly then
        return nil, "Calendar is read-only"
    end

    local id = generate_id("evt")

    local new_event = {
        id = id,
        uid = generate_uid(),
        calendar_id = event.calendar_id,
        title = event.title,
        description = event.description or "",
        start_time = event.start_time,
        end_time = event.end_time or (event.start_time + 3600),  -- 默认1小时 / Default 1 hour
        location = event.location or "",
        type = event.type or _M.EVENT_TYPE.OTHER,
        status = _M.STATUS.CONFIRMED,
        reminders = event.reminders or deep_copy(config.default_reminders),
        attendees = event.attendees or {},
        organizer = event.organizer or "",
        source = event.source or "manual",  -- manual, email, sync
        linked_email_id = event.linked_email_id,  -- 关联的邮件ID / Linked email ID
        created_at = os.time(),
        updated_at = os.time()
    }

    events[id] = new_event

    return id
end

--[[
    获取事件 / Get event
    @param event_id string 事件ID / Event ID
    @return table, nil 事件或 nil / Event or nil
]]
function _M.get_event(event_id)
    return events[event_id]
end

--[[
    获取日历中的事件 / Get events in calendar
    @param calendar_id string 日历ID / Calendar ID
    @param options table 查询选项 / Query options
        - start: number 开始时间 / Start time
        - finish: number 结束时间 / End time
    @return table 事件列表 / Event list
]]
function _M.get_events(calendar_id, options)
    options = options or {}
    local result = {}

    for _, evt in pairs(events) do
        if evt.calendar_id == calendar_id then
            local include = true

            if options.start and evt.end_time < options.start then
                include = false
            end
            if options.finish and evt.start_time > options.finish then
                include = false
            end

            if include then
                table.insert(result, deep_copy(evt))
            end
        end
    end

    -- 按开始时间排序 / Sort by start time
    table.sort(result, function(a, b)
        return a.start_time < b.start_time
    end)

    return result
end

--[[
    更新事件 / Update event
    @param event_id string 事件ID / Event ID
    @param updates table 更新内容 / Update content
    @return boolean 是否成功 / Success
]]
function _M.update_event(event_id, updates)
    local evt = events[event_id]
    if not evt then
        return false
    end

    local calendar = calendars[evt.calendar_id]
    if calendar and calendar.readonly then
        return false
    end

    local fields = {
        "title", "description", "start_time", "end_time",
        "location", "type", "status", "reminders", "attendees"
    }

    for _, field in ipairs(fields) do
        if updates[field] ~= nil then
            evt[field] = updates[field]
        end
    end

    evt.updated_at = os.time()

    return true
end

--[[
    删除事件 / Delete event
    @param event_id string 事件ID / Event ID
    @return boolean 是否成功 / Success
]]
function _M.delete_event(event_id)
    local evt = events[event_id]
    if not evt then
        return false
    end

    local calendar = calendars[evt.calendar_id]
    if calendar and calendar.readonly then
        return false
    end

    events[event_id] = nil

    return true
end

--------------------------------------------------------------------------------
-- 邮件事件提取 / Email Event Extraction
--------------------------------------------------------------------------------

-- 事件提取模式 / Event extraction patterns
local event_patterns = {
    -- 时间模式 / Time patterns
    time = {
        "%d%d%d%d年%d%d月%d%d日",  -- 2024年12月25日
        "%d%d%d%d-%d%d-%d%d",       -- 2024-12-25
        "%d%d/%d%d/%d%d%d%d",       -- 12/25/2024
    },
    -- 会议模式 / Meeting patterns
    meeting = {
        "会议", "meeting", "conference", "call",
        "研讨会", "webinar"
    },
    -- 截止日期模式 / Deadline patterns
    deadline = {
        "截止", "deadline", "截止日期", "due"
    }
}

--[[
    从邮件中提取事件 / Extract events from email
    @param email table 邮件信息 / Email info
        - subject: string 主题 / Subject
        - body: string 正文 / Body
        - from: string 发件人 / Sender
        - date: string 日期 / Date
    @return table 提取的事件列表 / Extracted event list
]]
function _M.extract_events_from_email(email)
    if not config.auto_detect_events then
        return {}
    end

    local extracted = {}

    local text = (email.subject or "") .. " " .. (email.body or "")
    text = string.lower(text)

    -- 检测会议 / Detect meeting
    for _, keyword in ipairs(event_patterns.meeting) do
        if string.find(text, keyword) then
            local evt = {
                title = email.subject or "会议 / Meeting",
                description = string.sub(email.body or "", 1, 500),
                type = _M.EVENT_TYPE.MEETING,
                source = "email",
                linked_email_id = email.id,
                organizer = email.from,
                attendees = email.to and {email.to} or {}
            }

            -- 尝试提取时间 / Try to extract time
            for _, pattern in ipairs(event_patterns.time) do
                local match = string.match(text, pattern)
                if match then
                    -- 简化：使用匹配时间作为开始 / Simplified: use matched time as start
                    evt.start_time = os.time()
                    evt.end_time = evt.start_time + 3600
                    break
                end
            end

            if evt.start_time then
                table.insert(extracted, evt)
            end

            break
        end
    end

    -- 检测截止日期 / Detect deadline
    for _, keyword in ipairs(event_patterns.deadline) do
        if string.find(text, keyword) then
            local evt = {
                title = "截止: " .. (email.subject or ""),
                description = string.sub(email.body or "", 1, 500),
                type = _M.EVENT_TYPE.DEADLINE,
                source = "email",
                linked_email_id = email.id,
                reminders = {[1440] = true}  -- 1天前提醒 / 1 day before reminder
            }

            -- 尝试提取时间 / Try to extract time
            for _, pattern in ipairs(event_patterns.time) do
                local match = string.match(text, pattern)
                if match then
                    evt.start_time = os.time()
                    evt.end_time = evt.start_time
                    break
                end
            end

            if evt.start_time then
                table.insert(extracted, evt)
            end

            break
        end
    end

    return extracted
end

--[[
    从邮件创建事件 / Create event from email
    @param email table 邮件信息 / Email info
    @param calendar_id string 日历ID / Calendar ID
    @return string, nil 事件ID或错误 / Event ID or error
]]
function _M.create_event_from_email(email, calendar_id)
    local extracted = _M.extract_events_from_email(email)
    if #extracted == 0 then
        return nil, "No events found in email"
    end

    local event = extracted[1]
    event.calendar_id = calendar_id

    return _M.create_event(event)
end

--------------------------------------------------------------------------------
-- ICS 导入导出 / ICS Import/Export
--------------------------------------------------------------------------------

--[[
    生成 ICS 格式 / Generate ICS format
    @param event table 事件 / Event
    @return string ICS 格式字符串 / ICS format string
]]
function _M.generate_ics(event)
    local lines = {
        "BEGIN:VCALENDAR",
        "VERSION:2.0",
        "PRODID:-//XiYuan Mail//EN",
        "CALSCALE:GREGORIAN",
        "METHOD:PUBLISH",
        "BEGIN:VEVENT",
        "UID:" .. (event.uid or generate_uid()),
        "DTSTAMP:" .. format_ical_date(os.time()),
        "DTSTART:" .. format_ical_date(event.start_time),
        "DTEND:" .. format_ical_date(event.end_time),
        "SUMMARY:" .. (event.title or ""),
        "DESCRIPTION:" .. (event.description or ""),
        "LOCATION:" .. (event.location or ""),
        "STATUS:" .. string.upper(event.status or "CONFIRMED"),
        "END:VEVENT",
        "END:VCALENDAR"
    }

    return table.concat(lines, "\r\n")
end

--[[
    生成日程 ICS 文件 / Generate calendar ICS file
    @param calendar_id string 日历ID / Calendar ID
    @param options table 选项 / Options
    @return string ICS 格式字符串 / ICS format string
]]
function _M.generate_calendar_ics(calendar_id, options)
    options = options or {}
    local calendar = calendars[calendar_id]
    if not calendar then
        return ""
    end

    local events_list = _M.get_events(calendar_id, options)

    local lines = {
        "BEGIN:VCALENDAR",
        "VERSION:2.0",
        "PRODID:-//XiYuan Mail//EN",
        "CALSCALE:GREGORIAN",
        "METHOD:PUBLISH",
        "X-WR-CALNAME:" .. calendar.name
    }

    for _, evt in ipairs(events_list) do
        table.insert(lines, "BEGIN:VEVENT")
        table.insert(lines, "UID:" .. evt.uid)
        table.insert(lines, "DTSTAMP:" .. format_ical_date(os.time()))
        table.insert(lines, "DTSTART:" .. format_ical_date(evt.start_time))
        table.insert(lines, "DTEND:" .. format_ical_date(evt.end_time))
        table.insert(lines, "SUMMARY:" .. (evt.title or ""))
        if evt.description and evt.description ~= "" then
            table.insert(lines, "DESCRIPTION:" .. evt.description)
        end
        if evt.location and evt.location ~= "" then
            table.insert(lines, "LOCATION:" .. evt.location)
        end
        table.insert(lines, "STATUS:" .. string.upper(evt.status or "CONFIRMED"))
        table.insert(lines, "END:VEVENT")
    end

    table.insert(lines, "END:VCALENDAR")

    return table.concat(lines, "\r\n")
end

--[[
    解析 ICS 内容 / Parse ICS content
    @param ics_content string ICS 内容 / ICS content
    @return table 事件列表 / Event list
]]
function _M.parse_ics(ics_content)
    if not ics_content then
        return {}
    end

    local parsed_events = {}
    local current_event = nil

    for line in string.gmatch(ics_content, "[^\r\n]+") do
        if line == "BEGIN:VEVENT" then
            current_event = {}
        elseif line == "END:VEVENT" then
            if current_event then
                table.insert(parsed_events, current_event)
                current_event = nil
            end
        elseif current_event then
            local key, value = string.match(line, "([^:]+):(.+)")
            if key and value then
                key = string.upper(key)
                if key == "SUMMARY" then
                    current_event.title = value
                elseif key == "DESCRIPTION" then
                    current_event.description = value
                elseif key == "DTSTART" then
                    current_event.start_time = parse_ical_date(value)
                elseif key == "DTEND" then
                    current_event.end_time = parse_ical_date(value)
                elseif key == "LOCATION" then
                    current_event.location = value
                elseif key == "UID" then
                    current_event.uid = value
                elseif key == "STATUS" then
                    current_event.status = string.lower(value)
                end
            end
        end
    end

    return parsed_events
end

--[[
    导入 ICS 事件 / Import ICS events
    @param ics_content string ICS 内容 / ICS content
    @param calendar_id string 目标日历ID / Target calendar ID
    @return number 导入数量 / Import count
]]
function _M.import_ics(ics_content, calendar_id)
    local parsed = _M.parse_ics(ics_content)
    local imported = 0

    for _, evt in ipairs(parsed) do
        evt.calendar_id = calendar_id
        evt.source = "ics"

        if _M.create_event(evt) then
            imported = imported + 1
        end
    end

    return imported
end

--------------------------------------------------------------------------------
-- 同步功能 / Synchronization
--------------------------------------------------------------------------------

--[[
    同步日历 / Sync calendar
    @param calendar_id string 日历ID / Calendar ID
    @param provider string 提供者类型 / Provider type
    @param credentials table 凭证 / Credentials
    @return boolean 是否成功 / Success
]]
function _M.sync_calendar(calendar_id, provider, credentials)
    local calendar = calendars[calendar_id]
    if not calendar then
        return false
    end

    -- 根据提供者执行同步 / Execute sync based on provider
    -- 简化实现 / Simplified implementation
    if provider == _M.PROVIDER.GOOGLE then
        -- Google Calendar API 集成 / Google Calendar API integration
        calendar.synced = true
        calendar.last_sync = os.time()
        return true
    elseif provider == _M.PROVIDER.OUTLOOK then
        -- Microsoft Graph API 集成 / Microsoft Graph API integration
        calendar.synced = true
        calendar.last_sync = os.time()
        return true
    elseif provider == _M.PROVIDER.LOCAL then
        calendar.synced = true
        calendar.last_sync = os.time()
        return true
    end

    return false
end

--------------------------------------------------------------------------------
-- 模块导出 / Module Export
--------------------------------------------------------------------------------

return _M
