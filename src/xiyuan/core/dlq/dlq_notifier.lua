--[[
    DLQ Notifier Module - Email Notification System
    死信队列通知模块 - 邮件通知系统

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Handles DLQ email notifications via SMTP.
    通过SMTP处理死信队列的邮件通知。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local constants = require("xiyuan.core.dlq.dlq_constants")
local DLQStatus = constants.DLQStatus
-- local FailureReason = constants.FailureReason
local logger = pcall(require, "xiyuan.core.logger")
if not logger then
    logger = { debug = function() end, info = function() end, warn = function() end, error = function() end }
end
-- Try to load SMTP module / 尝试加载SMTP模块
local ok_smtp, smtp = pcall(require, "xiyuan.lib.net.smtp.client")
if not ok_smtp then smtp = nil end
-- 直接引用 send 子模块
local smtp_send = smtp and smtp.send
-- ============================================================================
-- Notification State / 通知状态
-- ============================================================================
local notification_state = {
    last_sent_time = 0,
    last_notification_count = 0,
    pending_entries = {},
    sending_in_progress = false,
    consecutive_failures = 0
}
local config = {}
-- ============================================================================
-- Template Rendering / 模板渲染
-- ============================================================================
local function replace_placeholder(str, key, value)
    return string.gsub(str, "{{" .. key .. "}}", tostring(value))
end
local function render_each_item(inner, item)
    local rendered = inner
    for k, v in pairs(item) do
        if type(v) == "table" then
            v = table.concat(v, ", ")
        end
        rendered = replace_placeholder(rendered, k, v)
    end
    return rendered
end
local function process_each_helper(str, data)
    local each_pattern = "{{#each (%w+)}}([^}]+){{/each}}"
    return string.gsub(str, each_pattern, function(key, inner)
        local items = data[key]
        if type(items) ~= "table" then
            return ""
        end
        local output = {}
        for _, item in ipairs(items) do
            table.insert(output, render_each_item(inner, item))
        end
        return table.concat(output, "\n")
    end)
end
local function replace_all_placeholders(str, data)
    local result = str
    for k, v in pairs(data) do
        local value = type(v) == "table" and table.concat(v, ", ") or v
        result = replace_placeholder(result, k, value)
    end
    return result
end
local function render_template(template, data)
    if not template then
        return ""
    end
    local result = replace_all_placeholders(template, data)
    result = process_each_helper(result, data)
    return result
end
local function generate_summary(stats)
    local lines = {
        "DLQ Queue Summary:",
        "  Total Pending: " .. (stats.by_status and stats.by_status[DLQStatus.PENDING] or 0),
        "  Processing: " .. (stats.by_status and stats.by_status[DLQStatus.PROCESSING] or 0),
        "  Failed Reasons:"
    }

    if stats.by_reason then
        for reason, count in pairs(stats.by_reason) do
            table.insert(lines, "    - " .. reason .. ": " .. count)
        end
    end

    return table.concat(lines, "\n")
end
-- ============================================================================
-- SMTP Functions / SMTP功能
-- ============================================================================
local function is_smtp_available()
    if not smtp then
        logger.warn("[DLQ Notifier] SMTP module not available")
        return false
    end
    if not config.smtp or not config.smtp.enabled then
        return false
    end
    return true
end
local function build_smtp_config()
    if not config.smtp then return {} end
    return {
        host = config.smtp.host,
        port = config.smtp.port,
        use_tls = config.smtp.use_tls,
        username = config.smtp.username,
        password = config.smtp.password
    }
end
local function send_smtp_email(to, subject, body)
    if not is_smtp_available() then
        return false, "SMTP not available"
    end

    local mail_data = {
        from = config.smtp.from_address,
        to = {to},
        subject = subject,
        body = body
    }

    local ok, err = pcall(function()
        if smtp_send then
            smtp_send(mail_data, build_smtp_config())
        else
            logger.info(string.format(
                "[DLQ Notifier] [SIMULATED] Email to %s: %s",
                to, subject
            ))
        end
    end)

    if not ok then
        notification_state.consecutive_failures = notification_state.consecutive_failures + 1
        return false, tostring(err)
    end

    notification_state.consecutive_failures = 0
    return true
end
-- ============================================================================
-- Notification Logic / 通知逻辑
-- ============================================================================
local function build_entry_data(entries)
    local result = {}
    for _, entry in ipairs(entries) do
        local mail_to = entry.mail_data and entry.mail_data.to or ""
        if type(mail_to) == "table" then
            mail_to = table.concat(mail_to, ", ")
        end
        table.insert(result, {
            mail_id = entry.mail_data and entry.mail_data.mail_id or "",
            subject = entry.mail_data and entry.mail_data.subject or "",
            to = mail_to,
            reason = entry.failure_info and entry.failure_info.reason or "",
            failed_at = entry.created_at and os.date("%Y-%m-%d %H:%M:%S", entry.created_at) or "",
            error_message = entry.failure_info and entry.failure_info.error_message or ""
        })
    end
    return result
end
local function determine_action_required(count)
    if count > 100 then
        return "URGENT: There are " .. count .. " failed deliveries requiring immediate attention."
    elseif count > 10 then
        return "Please review the failed deliveries and take appropriate action."
    else
        return "Minor issue: Only " .. count .. " delivery(s) failed."
    end
end
local function prepare_notification_content(entries)
    local templates = config.templates or {}
    local entry_data = build_entry_data(entries)

    local stats = {
        by_reason = {},
        by_status = {}
    }
    for _, entry in ipairs(entries) do
        local reason = entry.failure_info and entry.failure_info.reason or "unknown"
        stats.by_reason[reason] = (stats.by_reason[reason] or 0) + 1
        local status = entry.status or DLQStatus.PENDING
        stats.by_status[status] = (stats.by_status[status] or 0) + 1
    end

    local data = {
        count = #entries,
        summary = generate_summary(stats),
        entries = entry_data,
        action_required = determine_action_required(#entries)
    }

    local subject = render_template(templates.subject or "DLQ Alert: {{count}} failures", data)
    local body = render_template(templates.body or "No content", data)

    return subject, body
end
local function resolve_notification_email()
    return config.notify_email or ""
end
local function update_notification_state_success(entry_count)
    notification_state.last_sent_time = os.time()
    notification_state.last_notification_count = entry_count
    notification_state.pending_entries = {}
end
-- ============================================================================
-- Public API / 公共接口
-- ============================================================================
local _M = {}
function _M.send_notification(entries)
    if not entries or #entries == 0 then
        return true
    end

    if not config.notify_enabled then
        logger.debug("[DLQ Notifier] Notifications disabled")
        return true
    end

    if notification_state.sending_in_progress then
        logger.debug("[DLQ Notifier] Notification already in progress")
        return false, "Notification in progress"
    end

    notification_state.sending_in_progress = true

    local notify_email = resolve_notification_email()
    if not notify_email or notify_email == "" then
        notification_state.sending_in_progress = false
        return false, "No notification email configured"
    end

    local subject, body = prepare_notification_content(entries)
    local success, err = send_smtp_email(notify_email, subject, body)

    if success then
        update_notification_state_success(#entries)
    else
        logger.error("[DLQ Notifier] Failed to send: " .. tostring(err))
    end

    notification_state.sending_in_progress = false
    return success, err
end
function _M.queue_entry(entry)
    if not config.notify_enabled then
        return
    end
    table.insert(notification_state.pending_entries, entry)
end
function _M.flush_queue()
    if #notification_state.pending_entries == 0 then
        return true
    end
    local entries = notification_state.pending_entries
    return _M.send_notification(entries)
end
function _M.set_config(c)
    config = c
end
function _M.get_notification_state()
    return {
        last_sent_time = notification_state.last_sent_time,
        last_notification_count = notification_state.last_notification_count,
        pending_count = #notification_state.pending_entries,
        sending_in_progress = notification_state.sending_in_progress,
        consecutive_failures = notification_state.consecutive_failures
    }
end
function _M.init_state()
    notification_state = {
        last_sent_time = 0,
        last_notification_count = 0,
        pending_entries = {},
        sending_in_progress = false,
        consecutive_failures = 0
    }
end
return _M
