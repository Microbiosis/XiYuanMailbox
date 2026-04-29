--[[
    XiYuan Mail - Notification System
    汐源邮箱 - 通知系统

    Provides system notifications for new emails, reminders, etc.
    提供系统通知功能（新邮件提醒、提醒等）。
]]
local _M = {}
local _VERSION = "v1.0.0"

-- ============================================================================
-- Notification Types
-- ============================================================================

_M.type = {
    INFO = "info",
    SUCCESS = "success",
    WARNING = "warning",
    ERROR = "error",
    NEW_MAIL = "new_mail",
    REMINDER = "reminder",
    SYSTEM = "system",
}

-- ============================================================================
-- Notification Queue
-- ============================================================================

local _queue = {}
local _history = {}
local _max_history = 100
local _enabled = true

-- ============================================================================
-- Create Notification
-- ============================================================================

--- Create a notification
--- @param opts table Notification options
--- @return table Notification
function _M.create(opts)
    return {
        id = os.time() .. "_" .. math.random(1000, 9999),
        type = opts.type or _M.type.INFO,
        title = opts.title or "",
        message = opts.message or "",
        icon = opts.icon or _M.get_icon(opts.type),
        priority = opts.priority or 0,
        timestamp = os.time(),
        read = false,
        actions = opts.actions or {},
        data = opts.data or {},
    }
end

--- Get icon for notification type
--- @param type string Notification type
--- @return string Icon
function _M.get_icon(type)
    local icons = {
        [_M.type.INFO] = "[i]",
        [_M.type.SUCCESS] = "[OK]",
        [_M.type.WARNING] = "[!]",
        [_M.type.ERROR] = "[X]",
        [_M.type.NEW_MAIL] = "[*]",
        [_M.type.REMINDER] = "[R]",
        [_M.type.SYSTEM] = "[S]",
    }
    return icons[type] or "[*]"
end

-- ============================================================================
-- Show & Queue
-- ============================================================================

--- Show notification immediately
--- @param opts table Notification options
function _M.show(opts)
    if not _enabled then return end

    local notif = _M.create(opts)

    -- Print to console
    local cli = require("xiyuan.cli")
    local color = cli.c

    if opts.type == _M.type.ERROR then
        print(color.red .. notif.icon .. " " .. notif.title .. cli.c.reset)
    elseif opts.type == _M.type.WARNING then
        print(color.yellow .. notif.icon .. " " .. notif.title .. cli.c.reset)
    elseif opts.type == _M.type.SUCCESS then
        print(color.green .. notif.icon .. " " .. notif.title .. cli.c.reset)
    elseif opts.type == _M.type.NEW_MAIL then
        print(color.cyan .. notif.icon .. " " .. notif.title .. cli.c.reset)
    else
        print(color.blue .. notif.icon .. " " .. notif.title .. cli.c.reset)
    end

    if opts.message and opts.message ~= "" then
        print("  " .. opts.message)
    end

    -- Add to queue
    table.insert(_queue, notif)
    table.insert(_history, notif)

    -- Trim history
    while #_history > _max_history do
        table.remove(_history, 1)
    end

    return notif
end

--- Queue notification (don't print)
--- @param opts table Notification options
function _M.queue(opts)
    if not _enabled then return end
    local notif = _M.create(opts)
    table.insert(_queue, notif)
    return notif
end

--- Process queued notifications
function _M.process()
    local cli = require("xiyuan.cli")

    while #_queue > 0 do
        local notif = table.remove(_queue, 1)

        -- Show based on type
        if notif.type == _M.type.NEW_MAIL then
            cli.info(notif.title)
            if notif.message then
                print("  " .. notif.message)
            end
        elseif notif.type == _M.type.ERROR then
            cli.error(notif.title)
        elseif notif.type == _M.type.WARNING then
            cli.warning(notif.title)
        elseif notif.type == _M.type.SUCCESS then
            cli.success(notif.title)
        else
            cli.step(notif.title)
        end
    end
end

-- ============================================================================
-- Convenience Methods
-- ============================================================================

--- New email notification
--- @param from string Sender
--- @param subject string Subject
--- @param count number Count of new emails
function _M.new_mail(from, subject, count)
    count = count or 1
    local msg = count > 1
        and (from .. " 等 (" .. count .. " 封新邮件)")
        or (from .. ": " .. subject)
    return _M.show({
        type = _M.type.NEW_MAIL,
        title = "新邮件 / New Mail",
        message = msg,
    })
end

--- Success notification
--- @param message string Message
function _M.success(message)
    return _M.show({type = _M.type.SUCCESS, title = message})
end

--- Error notification
--- @param message string Message
function _M.error(message)
    return _M.show({type = _M.type.ERROR, title = message})
end

--- Warning notification
--- @param message string Message
function _M.warning(message)
    return _M.show({type = _M.type.WARNING, title = message})
end

--- Info notification
--- @param message string Message
function _M.info(message)
    return _M.show({type = _M.type.INFO, title = message})
end

--- Reminder notification
--- @param title string Title
--- @param message string Message
function _M.reminder(title, message)
    return _M.show({
        type = _M.type.REMINDER,
        title = title,
        message = message,
    })
end

-- ============================================================================
-- Query
-- ============================================================================

--- Get unread count
--- @return number Unread count
function _M.unread_count()
    local count = 0
    for _, n in ipairs(_history) do
        if not n.read then count = count + 1 end
    end
    return count
end

--- Get notifications
--- @param opts table Query options
--- @return table Notifications
function _M.get(opts)
    opts = opts or {}
    local result = {}

    for _, n in ipairs(_history) do
        local match = true

        if opts.type and n.type ~= opts.type then
            match = false
        end
        if opts.unread and n.read then
            match = false
        end
        if opts.limit and #result >= opts.limit then
            break
        end

        if match then
            table.insert(result, n)
        end
    end

    return result
end

--- Mark as read
--- @param id string Notification ID
function _M.mark_read(id)
    for _, n in ipairs(_history) do
        if n.id == id then
            n.read = true
            return true
        end
    end
    return false
end

--- Mark all as read
function _M.mark_all_read()
    for _, n in ipairs(_history) do
        n.read = true
    end
end

--- Clear history
function _M.clear()
    _history = {}
    _queue = {}
end

-- ============================================================================
-- Settings
-- ============================================================================

--- Enable notifications
function _M.enable()
    _enabled = true
end

--- Disable notifications
function _M.disable()
    _enabled = false
end

--- Check if enabled
--- @return boolean Enabled
function _M.is_enabled()
    return _enabled
end

return _M
