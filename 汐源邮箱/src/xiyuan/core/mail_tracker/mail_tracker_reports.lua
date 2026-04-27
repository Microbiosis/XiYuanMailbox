--[[
    Mail Tracker Reports - Reports, Statistics, Privacy & Cleanup
    邮件追踪报告模块 - 报告生成、统计、隐私设置、数据清理
]]
-- ============================================================================
-- Load dependencies / 加载依赖
-- ============================================================================
local constants = require("xiyuan.core.mail_tracker_constants")
local TrackingStatus = constants.TrackingStatus
local EventType = constants.EventType
local config = constants.config
local tracking_records = constants.tracking_records
local receipt_requests = constants.receipt_requests
local aggregate_stats = constants.aggregate_stats
local deep_copy = constants.deep_copy
local get_status_from_events = constants.get_status_from_events
local _M = constants._M

local logger = {
    debug = function() end,
    info = function() end,
    warn = function() end,
    error = function() end
}
local ok, logger_mod = pcall(require, "xiyuan.core.logger")
if ok and logger_mod then
    logger = logger_mod
end
-- ============================================================================
-- Tracking Reports / 追踪报告
-- ============================================================================
--[[
    Generate tracking report
    生成追踪报告
    @param filters table report filters
    @return table tracking report
]]
function _M.generate_report(filters)
    filters = filters or {}

    local report = {
        generated_at = os.time(),
        period_start = filters.start_time or (os.time() - 7 * 24 * 60 * 60),
        period_end = filters.end_time or os.time(),
        summary = {
            total_sent = 0,
            total_delivered = 0,
            total_opened = 0,
            total_clicked = 0,
            total_bounced = 0,
            delivery_rate = 0,
            open_rate = 0,
            click_rate = 0,
            bounce_rate = 0
        },
        by_recipient = {},
        by_day = {},
        top_opened = {},
        top_clicked = {}
    }

    local recipient_stats = {}

    -- Aggregate data / 聚合数据
    for _, record in pairs(tracking_records) do
    -- [REFACTOR: deep nesting detected, depth=4]
        -- Apply time filter / 应用时间过滤
        if record.sent_time < report.period_start or record.sent_time > report.period_end then
            goto continue
        end

        report.summary.total_sent = report.summary.total_sent + #record.recipients

        for _, event in ipairs(record.events) do
        -- [REFACTOR: deep nesting detected, depth=4]
            if event.event_type == EventType.DELIVER then
                report.summary.total_delivered = report.summary.total_delivered + 1
            elseif event.event_type == EventType.OPEN then
                report.summary.total_opened = report.summary.total_opened + 1
            elseif event.event_type == EventType.CLICK then
                report.summary.total_clicked = report.summary.total_clicked + 1
            elseif event.event_type == EventType.BOUNCE then
                report.summary.total_bounced = report.summary.total_bounced + 1
            end

            -- Track by recipient / 按收件人追踪
            if event.recipient then
                recipient_stats[event.recipient] = recipient_stats[event.recipient] or {
                    sent = 0,
                    delivered = 0,
                    opened = 0,
                    clicked = 0
                }
                if event.event_type == EventType.DELIVER then
                    recipient_stats[event.recipient].delivered = recipient_stats[event.recipient].delivered + 1
                elseif event.event_type == EventType.OPEN then
                    recipient_stats[event.recipient].opened = recipient_stats[event.recipient].opened + 1
                elseif event.event_type == EventType.CLICK then
                    recipient_stats[event.recipient].clicked = recipient_stats[event.recipient].clicked + 1
                end
            end

            -- Track by day / 按天追踪
            local day_key = os.date("%Y-%m-%d", event.timestamp)
            report.by_day[day_key] = report.by_day[day_key] or {delivered = 0, opened = 0, clicked = 0}
            if event.event_type == EventType.DELIVER then
                report.by_day[day_key].delivered = report.by_day[day_key].delivered + 1
            elseif event.event_type == EventType.OPEN then
                report.by_day[day_key].opened = report.by_day[day_key].opened + 1
            elseif event.event_type == EventType.CLICK then
                report.by_day[day_key].clicked = report.by_day[day_key].clicked + 1
            end
        end

        ::continue::
    end

    -- Calculate rates / 计算比率
    if report.summary.total_sent > 0 then
        report.summary.delivery_rate = (report.summary.total_delivered / report.summary.total_sent) * 100
        report.summary.bounce_rate = (report.summary.total_bounced / report.summary.total_sent) * 100
    end
    if report.summary.total_delivered > 0 then
        report.summary.open_rate = (report.summary.total_opened / report.summary.total_delivered) * 100
        report.summary.click_rate = (report.summary.total_clicked / report.summary.total_delivered) * 100
    end

    -- Add recipient stats / 添加收件人统计
    for recipient, stats in pairs(recipient_stats) do
        table.insert(report.by_recipient, {
            recipient = recipient,
            sent = stats.sent,
            delivered = stats.delivered,
            opened = stats.opened,
            clicked = stats.clicked
        })
    end

    -- Sort and limit / 排序并限制
    table.sort(report.by_recipient, function(a, b) return a.opened > b.opened end)
    while #report.by_recipient > 20 do
        table.remove(report.by_recipient)
    end

    return report
end
--[[
    Generate individual email tracking report
    生成单个邮件追踪报告
    @param tracking_id string tracking ID
    @return table tracking report
]]
function _M.generate_email_report(tracking_id)
    local record = tracking_records[tracking_id]
    if not record then
        return nil
    end

    local report = {
        tracking_id = tracking_id,
        message_id = record.message_id,
        subject = record.subject,
        sender = record.sender,
        recipients = record.recipients,
        sent_time = record.sent_time,
        status = record.status,
        events = record.events,
        summary = {
            total_events = #record.events,
            delivery_time = nil,
            first_open_time = nil,
            last_open_time = nil,
            open_count = 0,
            click_count = 0
        },
        recipient_details = {}
    }

    -- Analyze events / 分析事件
    for _, event in ipairs(record.events) do
        if event.event_type == EventType.DELIVER and not report.summary.delivery_time then
            report.summary.delivery_time = event.timestamp
        elseif event.event_type == EventType.OPEN then
            report.summary.open_count = report.summary.open_count + 1
            if not report.summary.first_open_time then
                report.summary.first_open_time = event.timestamp
            end
            report.summary.last_open_time = event.timestamp
        elseif event.event_type == EventType.CLICK then
            report.summary.click_count = report.summary.click_count + 1
        end
    end

    -- Aggregate by recipient / 按收件人聚合
    local recipient_events = {}
    for _, event in ipairs(record.events) do
        local recipient = event.recipient or "unknown"
        recipient_events[recipient] = recipient_events[recipient] or {events = {}, status = TrackingStatus.SENT}
        table.insert(recipient_events[recipient].events, event)
        recipient_events[recipient].status = get_status_from_events(recipient_events[recipient].events)
    end

    for recipient, details in pairs(recipient_events) do
        table.insert(report.recipient_details, {
            recipient = recipient,
            status = details.status,
            events = details.events
        })
    end

    return report
end
-- ============================================================================
-- Privacy Settings / 隐私设置
-- ============================================================================
--[[
    Enable privacy mode
    启用隐私模式
    @param enabled boolean enable/disable
]]
function _M.set_privacy_mode(enabled)
    config.privacy_mode = enabled
    config.mask_ip_addresses = enabled
end
--[[
    Get privacy settings
    获取隐私设置
    @return table privacy settings
]]
function _M.get_privacy_settings()
    return {
        privacy_mode = config.privacy_mode,
        mask_ip_addresses = config.mask_ip_addresses,
        track_location = config.track_location
    }
end
--[[
    Update privacy settings
    更新隐私设置
    @param settings table privacy settings
]]
function _M.update_privacy_settings(settings)
    if settings.privacy_mode ~= nil then
        config.privacy_mode = settings.privacy_mode
    end
    if settings.mask_ip_addresses ~= nil then
        config.mask_ip_addresses = settings.mask_ip_addresses
    end
    if settings.track_location ~= nil then
        config.track_location = settings.track_location
    end
end
-- ============================================================================
-- Data Cleanup / 数据清理
-- ============================================================================
--[[
    Clear old tracking data
    清除旧追踪数据
    @param before_time number clear data before this time
    @return number records cleared
]]
function _M.clear_old_data(before_time)
    before_time = before_time or (os.time() - config.retention_days * 24 * 60 * 60)

    local cleared = 0

    for tracking_id, record in pairs(tracking_records) do
        if record.sent_time < before_time then
            tracking_records[tracking_id] = nil
            cleared = cleared + 1
        end
    end

    -- Clear old receipt requests / 清除旧回执请求
    for receipt_id, receipt in pairs(receipt_requests) do
        if receipt.requested_at < before_time then
            receipt_requests[receipt_id] = nil
        end
    end

    logger.info(string.format("Cleared %d old tracking records", cleared))
    return cleared
end
--[[
    Delete tracking data for specific message
    删除特定邮件的追踪数据
    @param message_id string email message ID
    @return boolean success
]]
function _M.delete_tracking_data(message_id)
    local deleted = 0

    for tracking_id, record in pairs(tracking_records) do
        if record.message_id == message_id then
            tracking_records[tracking_id] = nil
            deleted = deleted + 1
        end
    end

    return deleted > 0
end
-- ============================================================================
-- Statistics / 统计
-- ============================================================================
--[[
    Get aggregate statistics
    获取聚合统计
    @param time_range table optional time range
    @return table statistics
]]
function _M.get_statistics(time_range)
    local stats = deep_copy(aggregate_stats)

    -- Apply time filter / 应用时间过滤
    if time_range then
    -- [REFACTOR: deep nesting detected, depth=5]
        local filtered_stats = {
            total_sent = 0,
            total_delivered = 0,
            total_opened = 0,
            total_clicked = 0,
            total_bounced = 0,
            by_day = {}
        }

        for _, record in pairs(tracking_records) do
        -- [REFACTOR: deep nesting detected, depth=4]
            if record.sent_time >= time_range.start and record.sent_time <= time_range.end_time then
                filtered_stats.total_sent = filtered_stats.total_sent + #record.recipients

                for _, event in ipairs(record.events) do
                    if event.event_type == EventType.DELIVER then
                        filtered_stats.total_delivered = filtered_stats.total_delivered + 1
                    elseif event.event_type == EventType.OPEN then
                        filtered_stats.total_opened = filtered_stats.total_opened + 1
                    elseif event.event_type == EventType.CLICK then
                        filtered_stats.total_clicked = filtered_stats.total_clicked + 1
                    elseif event.event_type == EventType.BOUNCE then
                        filtered_stats.total_bounced = filtered_stats.total_bounced + 1
                    end
                end
            end
        end

        stats = filtered_stats
    end

    -- Calculate rates / 计算比率
    if stats.total_sent > 0 then
        stats.delivery_rate = (stats.total_delivered / stats.total_sent) * 100
        stats.bounce_rate = (stats.total_bounced / stats.total_sent) * 100
    end
    if stats.total_delivered > 0 then
        stats.open_rate = (stats.total_opened / stats.total_delivered) * 100
        stats.click_rate = (stats.total_clicked / stats.total_delivered) * 100
    end

    return stats
end
-- ============================================================================
-- Module Info / 模块信息
-- ============================================================================
--[[
    Get module info
    获取模块信息
    @return table module information
]]
function _M.get_info()
    return {
        name = "Mail Tracker Module",
        name_zh = "邮件追踪模块",
        version = _M._VERSION,
        author = _M._AUTHOR,
        total_tracked = 0,
        enabled = config.enabled,
        privacy_mode = config.privacy_mode
    }
end
-- ============================================================================
-- Module export / 模块导出
-- ============================================================================
return _M
