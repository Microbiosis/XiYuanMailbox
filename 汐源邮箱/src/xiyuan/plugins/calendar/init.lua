--[[
    Calendar Module - 日历模块
    Provides iCal format parsing, calendar event management, invitation processing
    参考: RFC 5545 (iCalendar)
]]
local _M = {}
-- ============================================================================
-- 常量定义 (Lua 5.5 const 语义)
-- ============================================================================
local ICAL_VERSION = "2.0"
local PRODID = "-//XiYuan Mail//CN"
-- 事件状态
_M.EventStatus = {
    TENTATIVE = "TENTATIVE",     -- 暂定
    CONFIRMED = "CONFIRMED",     -- 已确认
    CANCELLED = "CANCELLED",     -- 已取消
}
-- 方法类型（用于邀请）
_M.MethodType = {
    PUBLISH = "PUBLISH",         -- 发布
    REQUEST = "REQUEST",         -- 请求（邀请）
    REPLY = "REPLY",             -- 回复
    CANCEL = "CANCEL",           -- 取消
    REFRESH = "REFRESH",         -- 刷新
}
-- 参与者响应状态
_M.ParticipantStatus = {
    ACCEPTED = "ACCEPTED",       -- 接受
    DECLINED = "DECLINED",       -- 拒绝
    TENTATIVE = "TENTATIVE",     -- 暂定
    NEEDS_ACTION = "NEEDS-ACTION", -- 需要操作
}
-- ============================================================================
-- 工具函数
-- ============================================================================
--- 生成 UUID
local function generate_uid()
    local template = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
    local random = math.random
    local format = string.format
    return (template:gsub("x", function()
        return format("%02x", random(0, 255))
    end))
end
--- 将时间戳转换为 ISO 8601 格式 (UTC)
local function time_to_ical(timestamp)
    if not timestamp then
        return os.date("!%Y%m%dT%H%M%SZ", os.time())
    end
    return os.date("!%Y%m%dT%H%M%SZ", timestamp)
end
--- 将 ISO 8601 格式转换为时间戳
local function ical_to_time(ical_str)
    if not ical_str or ical_str == "" then
        return nil
    end

    local pattern
    if ical_str:match("Z$") then
        -- UTC 格式: 20260124T090000Z
        pattern = "(%d%d%d%d)(%d%d)(%d%d)T(%d%d)(%d%d)(%d%d)Z"
    elseif #ical_str == 15 then
        -- 带时区的格式: 20260124T090000+0800
        pattern = "(%d%d%d%d)(%d%d)(%d%d)T(%d%d)(%d%d)(%d%d)[%+%-]%d%d%d%d"
    else
        -- 本地时间: 20260124T090000
        pattern = "(%d%d%d%d)(%d%d)(%d%d)T(%d%d)(%d%d)(%d%d)"
    end

    local year, month, day, hour, min, sec = ical_str:match(pattern)
    if year then
        return os.time({
            year = tonumber(year),
            month = tonumber(month),
            day = tonumber(day),
            hour = tonumber(hour),
            min = tonumber(min),
            sec = tonumber(sec),
            isdst = false
        })
    end
    return nil
end
--- 展开折叠的行
local function unfold_lines(content)
    return content:gsub("\r\n%s", ""):gsub("\n%s", "")
end
--- 解析属性值（处理转义）
local function unescape_value(str)
    if not str then return "" end
    return str
        :gsub("\\n", "\n")
        :gsub("\\,", ",")
        :gsub("\\;", ";")
        :gsub("\\\\", "\\")
        :gsub("\\N", "\n")
end
--- 转义属性值
local function escape_value(str)
    if not str then return "" end
    return str
        :gsub("\\", "\\\\")
        :gsub(",", "\\,")
        :gsub(";", "\\;")
        :gsub("\n", "\\n")
        :gsub("\r", "")
end
--- 解析 MAILTO: 格式的邮箱地址
local function extract_email(address)
    if not address then return nil end
    if address:match("^mailto:") then
        return address:sub(8)
    end
    return address
end
--- 格式化邮箱地址为 MAILTO:
local function format_email_address(email)
    if not email then return nil end
    if email:match("^mailto:") then
        return email
    end
    return "mailto:" .. email
end
-- ============================================================================
-- Event 类
-- ============================================================================
local Event = {}
Event.__index = Event
--- 创建新事件
function Event.new(data)
    local self = setmetatable({}, Event)

    self.uid = data.uid or (generate_uid() .. "@xiyuan-mail")
    self.summary = data.summary or "无标题事件"
    self.dtstart = data.dtstart or os.time()
    self.dtend = data.dtend or (os.time() + 3600)  -- 默认 1 小时
    self.location = data.location or ""
    self.description = data.description or ""
    self.organizer = data.organizer or ""
    self.attendees = data.attendees or {}
    self.status = data.status or _M.EventStatus.CONFIRMED
    self.sequence = data.sequence or 0
    self.created = data.created or os.time()
    self.last_modified = data.last_modified or os.time()
    self.url = data.url or ""
    self.categories = data.categories or {}
    self.recurrence_id = data.recurrence_id or nil
    self.exdate = data.exdate or {}  -- 例外日期
    self.method = data.method or nil  -- 方法类型

    return self
end
--- 验证事件
function Event:validate()
    local errors = {}

    if not self.uid or self.uid == "" then
        table.insert(errors, "UID 不能为空")
    end

    if not self.dtstart then
        table.insert(errors, "开始时间不能为空")
    end

    if not self.dtend then
        table.insert(errors, "结束时间不能为空")
    end

    if self.dtstart and self.dtend and self.dtend <= self.dtstart then
        table.insert(errors, "结束时间必须晚于开始时间")
    end

    return #errors == 0, errors
end
--- 转换为 iCal 格式字符串
function Event:to_ical()
    local lines = {
        "BEGIN:VEVENT",
        "UID:" .. self.uid,
        "DTSTAMP:" .. time_to_ical(os.time()),
        "DTSTART:" .. time_to_ical(self.dtstart),
        "DTEND:" .. time_to_ical(self.dtend),
        "SUMMARY:" .. escape_value(self.summary),
        "SEQUENCE:" .. tostring(self.sequence),
    }

    -- 组织者
    if self.organizer and self.organizer ~= "" then
        table.insert(lines, "ORGANIZER:" .. format_email_address(self.organizer))
    end

    -- 位置
    if self.location and self.location ~= "" then
        table.insert(lines, "LOCATION:" .. escape_value(self.location))
    end

    -- 描述
    if self.description and self.description ~= "" then
        table.insert(lines, "DESCRIPTION:" .. escape_value(self.description))
    end

    -- 状态
    if self.status and self.status ~= _M.EventStatus.CONFIRMED then
        table.insert(lines, "STATUS:" .. self.status)
    end

    -- 参与者
    for _, attendee in ipairs(self.attendees) do
        local attendee_line = "ATTENDEE"
        if attendee.role then
            attendee_line = attendee_line .. ";ROLE=" .. attendee.role
        end
        if attendee.partstat then
            attendee_line = attendee_line .. ";PARTSTAT=" .. attendee.partstat
        end
        if attendee.cn then
            attendee_line = attendee_line .. ";CN=" .. escape_value(attendee.cn)
        end
        attendee_line = attendee_line .. ":" .. format_email_address(attendee.email)
        table.insert(lines, attendee_line)
    end

    -- 分类
    if self.categories and #self.categories > 0 then
        table.insert(lines, "CATEGORIES:" .. table.concat(self.categories, ","))
    end

    -- 创建时间
    if self.created then
        table.insert(lines, "CREATED:" .. time_to_ical(self.created))
    end

    -- 最后修改时间
    if self.last_modified then
        table.insert(lines, "LAST-MODIFIED:" .. time_to_ical(self.last_modified))
    end

    -- URL
    if self.url and self.url ~= "" then
        table.insert(lines, "URL:" .. self.url)
    end

    table.insert(lines, "END:VEVENT")

    return table.concat(lines, "\r\n")
end
_M.Event = Event
-- ============================================================================
-- Calendar 类
-- ============================================================================
local Calendar = {}
Calendar.__index = Calendar
--- 创建新日历
function Calendar.new(data)
    local self = setmetatable({}, Calendar)

    self.prod_id = data.prod_id or ("-//XiYuan Mail//" .. (data.name or "Calendar") .. "//CN")
    self.name = data.name or "我的日历"
    self.description = data.description or ""
    self.timezone = data.timezone or "Asia/Shanghai"
    self.events = {}
    self.method = data.method or nil

    return self
end
--- 添加事件
function Calendar:add_event(event)
    if type(event) ~= "table" then
        event = Event.new(event)
    end
    table.insert(self.events, event)
    return event
end
--- 移除事件
function Calendar:remove_event(uid)
    for i, event in ipairs(self.events) do
        if event.uid == uid then
            table.remove(self.events, i)
            return true
        end
    end
    return false
end
--- 获取事件
function Calendar:get_event(uid)
    for _, event in ipairs(self.events) do
        if event.uid == uid then
            return event
        end
    end
    return nil
end
--- 获取时间范围内的事件
function Calendar:get_events_in_range(start_time, end_time)
    local result = {}
    for _, event in ipairs(self.events) do
        if event.dtstart >= start_time and event.dtstart <= end_time then
            table.insert(result, event)
        end
    end
    return result
end
--- 转换为 iCal 格式
function Calendar:to_ical()
    local lines = {
        "BEGIN:VCALENDAR",
        "VERSION:" .. ICAL_VERSION,
        "PRODID:" .. self.prod_id,
        "CALSCALE:GREGORIAN",
        "METHOD:" .. (self.method or "PUBLISH"),
    }

    -- 日历名称
    if self.name and self.name ~= "" then
        table.insert(lines, "X-WR-CALNAME:" .. escape_value(self.name))
    end

    -- 日历描述
    if self.description and self.description ~= "" then
        table.insert(lines, "X-WR-CALDESC:" .. escape_value(self.description))
    end

    -- 添加所有事件
    for _, event in ipairs(self.events) do
        table.insert(lines, event:to_ical())
    end

    table.insert(lines, "END:VCALENDAR")

    return table.concat(lines, "\r\n")
end
_M.Calendar = Calendar
-- ============================================================================
-- iCal 解析器
-- ============================================================================
local ICalParser = {}
--- 解析 iCal 格式字符串
function ICalParser.parse(content)
    if not content or content == "" then
        return nil, "iCal 内容为空"
    end

    -- 展开折叠的行
    content = unfold_lines(content)

    -- 统一行结束符
    content = content:gsub("\r\n", "\n"):gsub("\r", "\n")

    -- 检查基本结构
    if not content:upper():find("BEGIN:VCALENDAR") then
        return nil, "缺少 BEGIN:VCALENDAR"
    end
    if not content:upper():find("END:VCALENDAR") then
        return nil, "缺少 END:VCALENDAR"
    end

    -- 提取日历属性
    local calendar = Calendar.new({})
    local current_event = nil
    local current_section = nil

    for line in content:gmatch("[^\n]+") do
        local trimmed = line:gsub("%s+$", "")

        if trimmed:upper() == "BEGIN:VCALENDAR" then
            current_section = "calendar"
        elseif trimmed:upper() == "END:VCALENDAR" then
            current_section = nil
        elseif trimmed:upper() == "BEGIN:VEVENT" then
            current_event = Event.new({})
            current_section = "event"
        elseif trimmed:upper() == "END:VEVENT" then
            if current_event then
                calendar:add_event(current_event)
                current_event = nil
            end
            current_section = "calendar"
        else
            -- 解析属性
            local prop = ICalParser.parse_property(trimmed)
            if prop then
                if current_section == "calendar" then
                    ICalParser.set_calendar_property(calendar, prop)
                elseif current_section == "event" and current_event then
                    ICalParser.set_event_property(current_event, prop)
                end
            end
        end
    end

    return calendar
end
--- 解析属性行
function ICalParser.parse_property(line)
    local pos = line:find(":")
    if not pos then return nil end

    local prop_part = line:sub(1, pos - 1)
    local value = line:sub(pos + 1)

    -- 解析属性名和参数
    local parts = {}
    for part in prop_part:gmatch("[^;]+") do
        table.insert(parts, part)
    end

    local prop_name = parts[1]:upper()
    local params = {}

    for i = 2, #parts do
        local param = parts[i]
        local eq_pos = param:find("=")
        if eq_pos then
            local param_name = param:sub(1, eq_pos - 1):upper()
            local param_value = param:sub(eq_pos + 1)
            params[param_name] = param_value
        end
    end

    return {
        name = prop_name,
        params = params,
        value = unescape_value(value)
    }
end
--- 设置日历属性
function ICalParser.set_calendar_property(calendar, prop)
    if prop.name == "PRODID" then
        calendar.prod_id = prop.value
    elseif prop.name == "X-WR-CALNAME" then
        calendar.name = prop.value
    elseif prop.name == "X-WR-CALDESC" then
        calendar.description = prop.value
    elseif prop.name == "METHOD" then
        calendar.method = prop.value
    end
end
--- 设置事件属性
function ICalParser.set_event_property(event, prop)
    if prop.name == "UID" then
        event.uid = prop.value
    elseif prop.name == "SUMMARY" then
        event.summary = prop.value
    elseif prop.name == "DTSTART" then
        event.dtstart = ical_to_time(prop.value)
    elseif prop.name == "DTEND" then
        event.dtend = ical_to_time(prop.value)
    elseif prop.name == "DTSTAMP" then
        event.dtstamp = ical_to_time(prop.value)
    elseif prop.name == "LOCATION" then
        event.location = prop.value
    elseif prop.name == "DESCRIPTION" then
        event.description = prop.value
    elseif prop.name == "ORGANIZER" then
        event.organizer = extract_email(prop.value)
    elseif prop.name == "ATTENDEE" then
        local attendee = {
            email = extract_email(prop.value),
            role = prop.params["ROLE"],
            partstat = prop.params["PARTSTAT"],
            cn = prop.params["CN"]
        }
        table.insert(event.attendees, attendee)
    elseif prop.name == "STATUS" then
        event.status = prop.value
    elseif prop.name == "SEQUENCE" then
        event.sequence = tonumber(prop.value) or 0
    elseif prop.name == "CREATED" then
        event.created = ical_to_time(prop.value)
    elseif prop.name == "LAST-MODIFIED" then
        event.last_modified = ical_to_time(prop.value)
    elseif prop.name == "URL" then
        event.url = prop.value
    elseif prop.name == "CATEGORIES" then
        event.categories = {}
        for cat in prop.value:gmatch("[^,]+") do
            table.insert(event.categories, cat:gsub("^%s+", ""):gsub("%s+$", ""))
        end
    end
end
_M.Parser = ICalParser
-- ============================================================================
-- CalendarManager - 日历管理器
-- ============================================================================
local CalendarManager = {}
CalendarManager.__index = CalendarManager
--- 创建日历管理器
function _M.new(data)
    local instance = setmetatable({}, CalendarManager)
    instance.calendars = {}
    instance.storage_path = (data and data.storage_path) or "./data/calendars"
    -- 支持 name 和 description 字段
    instance.name = data and data.name or "默认日历管理器"
    instance.description = data and data.description or ""
    instance.method = data and data.method or nil
    instance.events = {}  -- 直接管理的事件
    return instance
end
-- CalendarManager 也支持 Calendar 的方法（委托给第一个日历或直接管理）
--- 添加事件
function CalendarManager:add_event(event)
    if type(event) ~= "table" then
        event = Event.new(event)
    end
    -- 如果有日历，添加到第一个日历；否则直接管理
    if #self.calendars > 0 then
        self.calendars[1]:add_event(event)
    else
        table.insert(self.events, event)
    end
    return event
end
--- 获取事件
function CalendarManager:get_event(uid)
    -- 先在直接管理的事件中查找
    for _, event in ipairs(self.events) do
        if event.uid == uid then
            return event
        end
    end
    -- 再在各日历中查找
    for _, cal in ipairs(self.calendars) do
        local event = cal:get_event(uid)
        if event then
            return event
        end
    end
    return nil
end
--- 添加日历
function CalendarManager:add_calendar(calendar)
    table.insert(self.calendars, calendar)
    return calendar
end
--- 添加日历 (别名)
function CalendarManager:add(calendar)
    return self:add_calendar(calendar)
end
--- 移除事件
function CalendarManager:remove_event(uid)
    -- 先在直接管理的事件中查找
    for i, event in ipairs(self.events) do
        if event.uid == uid then
            table.remove(self.events, i)
            return true
        end
    end
    -- 再在各日历中查找
    for _, cal in ipairs(self.calendars) do
        if cal:remove_event(uid) then
            return true
        end
    end
    return false
end
function CalendarManager:remove_calendar(index)
    if index and self.calendars[index] then
        table.remove(self.calendars, index)
        return true
    end
    return false
end
--- 获取所有日历
function CalendarManager:get_calendars()
    return self.calendars
end
--- 获取所有事件
function CalendarManager:get_all_events()
    local all_events = {}
    for _, cal in ipairs(self.calendars) do
        for _, event in ipairs(cal.events) do
            table.insert(all_events, event)
        end
    end
    return all_events
end
--- 获取日期范围内的事件
function CalendarManager:get_events_in_range(start_time, end_time)
    local all_events = self:get_all_events()
    local result = {}

    for _, event in ipairs(all_events) do
        if event.dtstart >= start_time and event.dtstart <= end_time then
            table.insert(result, event)
        end
    end

    -- 按开始时间排序
    table.sort(result, function(a, b)
        return a.dtstart < b.dtend
    end)

    return result
end
--- 导出为 iCal 格式
function CalendarManager:to_ical()
    local lines = {
        "BEGIN:VCALENDAR",
        "VERSION:2.0",
        "PRODID:" .. PRODID,
        "CALSCALE:GREGORIAN"
    }

    -- 添加直接管理的事件
    for _, event in ipairs(self.events) do
        table.insert(lines, event:to_ical())
    end

    -- 添加各日历的事件
    for _, cal in ipairs(self.calendars) do
        for _, event in ipairs(cal.events) do
            table.insert(lines, event:to_ical())
        end
    end

    table.insert(lines, "END:VCALENDAR")

    return table.concat(lines, "\r\n")
end
return _M
