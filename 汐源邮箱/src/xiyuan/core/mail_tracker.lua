--[[
    Mail Tracker Module - Email Tracking & Read Receipts
    邮件追踪模块 - 邮件追踪与阅读回执
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides email tracking functionality including read receipt requests,
    delivery status tracking, tracking report generation, tracking privacy
    settings, and tracking data cleanup.
    提供邮件追踪功能，包括阅读回执请求、投递状态追踪、追踪报告生成、
    追踪隐私设置和追踪数据清理。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
local platform = require("xiyuan.lib.utils.platform")
local ok_ec, error_codes = pcall(require, "xiyuan.core.error_codes")
if not ok_ec or not error_codes then
    error_codes = {new = function(code, msg) return {code = code, message = msg} end}
end
local _, logger = pcall(require, "xiyuan.core.logger")
if not _ then
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
-- Tracking status / 追踪状态
local TrackingStatus = {
    SENT = "sent",                 -- Email sent / 邮件已发送
    DELIVERED = "delivered",       -- Email delivered / 邮件已投递
    OPENED = "opened",             -- Email opened / 邮件已打开
    CLICKED = "clicked",           -- Link clicked / 链接已点击
    BOUNCED = "bounced",           -- Email bounced / 邮件已退回
    FAILED = "failed",              -- Delivery failed / 投递失败
    SPAM = "spam",                 -- Marked as spam / 被标记为垃圾邮件
    UNSUBSCRIBED = "unsubscribed"  -- Unsubscribed / 已退订
}
-- Tracking event types / 追踪事件类型
local EventType = {
    SEND = "send",
    DELIVER = "deliver",
    OPEN = "open",
    CLICK = "click",
    BOUNCE = "bounce",
    SPAM = "spam",
    UNSUBSCRIBE = "unsubscribe"
}
-- Read receipt status / 阅读回执状态
local ReceiptStatus = {
    NOT_REQUESTED = "not_requested",
    PENDING = "pending",
    SENT = "sent",
    RECEIVED = "received",
    DENIED = "denied",
    ERROR = "error"
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    TrackingStatus = TrackingStatus,
    EventType = EventType,
    ReceiptStatus = ReceiptStatus
}
-- Default configuration / 默认配置
local default_config = {
    -- Enable tracking / 启用追踪
    enabled = true,
    -- Enable read receipts / 启用阅读回执
    enable_read_receipts = true,
    -- Enable link tracking / 启用链接追踪
    enable_link_tracking = true,
    -- Enable open tracking / 启用打开追踪
    enable_open_tracking = true,
    -- Track delivery status / 追踪投递状态
    track_delivery_status = true,
    -- Tracking pixel URL / 追踪像素URL
    tracking_pixel_url = "https://mail.xiyuan.io/track/pixel/",
    -- Click tracking URL / 点击追踪URL
    click_tracking_url = "https://mail.xiyuan.io/track/click/",
    -- Maximum tracking entries per email / 每封邮件最大追踪条目数
    max_entries_per_email = 1000,
    -- Maximum tracking retention in days / 最大追踪保留天数
    retention_days = 90,
    -- Enable privacy mode / 启用隐私模式
    privacy_mode = false,
    -- Mask IP addresses / 掩码IP地址
    mask_ip_addresses = true,
    -- Track location / 追踪位置
    track_location = false,
    -- Storage path / 存储路径
    storage_path = "./data/tracking"
}
-- Current configuration / 当前配置
local config = {}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
-- Tracking records storage / 追踪记录存储
local tracking_records = {}
-- Read receipt requests / 阅读回执请求
local receipt_requests = {}
-- Aggregate statistics / 聚合统计
local aggregate_stats = {}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    Generate unique tracking ID
    生成唯一追踪ID
    @return string unique ID
]]
local function generate_id()
    local timestamp = os.time()
    local random = math.random(100000, 999999)
    return string.format("trk_%d_%d", timestamp, random)
end
--[[
    Generate unique message tracking ID
    生成唯一消息追踪ID
    @return string tracking ID
]]
local function generate_message_tracking_id()
    local timestamp = os.time()
    local random1 = math.random(100000, 999999)
    local random2 = math.random(100000, 999999)
    return string.format("%d-%s-%s", timestamp, random1, random2)
end
--[[
    Deep copy a table
    深拷贝表
    @param orig table original table
    @return table copied table
]]
local function deep_copy(orig)
    local orig_type = type(orig)
    local copy
    if orig_type == 'table' then
        copy = {}
        for orig_key, orig_value in next, orig, nil do
            copy[deep_copy(orig_key)] = deep_copy(orig_value)
        end
        setmetatable(copy, deep_copy(getmetatable(orig)))
    else
        copy = orig
    end
    return copy
end
--[[
    Mask IP address
    掩码IP地址
    @param ip string IP address
    @return string masked IP
]]
local function mask_ip(ip)
    if not ip or config.mask_ip_addresses then
        return "XXX.XXX.XXX.XXX"
    end
    return ip
end
--[[
    Get current status from events
    从事件获取当前状态
    @param events table list of events
    @return string current status
]]
local function get_status_from_events(events)
    if not events or #events == 0 then
        return TrackingStatus.SENT
    end

    -- Sort by time / 按时间排序
    local sorted = deep_copy(events)
    table.sort(sorted, function(a, b) return a.timestamp < b.timestamp end)

    -- Get latest status / 获取最新状态
    local latest_event = sorted[#sorted]

    if latest_event.event_type == EventType.BOUNCE then
        return TrackingStatus.BOUNCED
    elseif latest_event.event_type == EventType.SPAM then
        return TrackingStatus.SPAM
    elseif latest_event.event_type == EventType.UNSUBSCRIBE then
        return TrackingStatus.UNSUBSCRIBED
    elseif latest_event.event_type == EventType.CLICK then
        return TrackingStatus.CLICKED
    elseif latest_event.event_type == EventType.OPEN then
        return TrackingStatus.OPENED
    elseif latest_event.event_type == EventType.DELIVER then
        return TrackingStatus.DELIVERED
    end

    return TrackingStatus.SENT
end
-- ============================================================================
-- Tracking ID Management / 追踪ID管理
-- ============================================================================
--[[
    Initialize the mail tracker module
    初始化邮件追踪模块
    @param user_config table user configuration
    @return boolean success
]]
function _M.init(user_config)
    deep_copy(default_config, config)
    if user_config and type(user_config) == "table" then
        for k, v in pairs(user_config) do
            if type(v) == "table" then
                config[k] = deep_copy(v)
            else
                config[k] = v
            end
        end
    end

    -- Initialize storage / 初始化存储
    tracking_records = {}
    receipt_requests = {}
    aggregate_stats = {
        total_sent = 0,
        total_delivered = 0,
        total_opened = 0,
        total_clicked = 0,
        total_bounced = 0,
        by_day = {}
    }

    logger.info("Mail tracker module initialized")
    return true
end
--[[
    Create tracking ID for email
    为邮件创建追踪ID
    @param email_data table email data
    @param options table tracking options
    @return string, table tracking ID, tracking URL
]]
function _M.create_tracking_id(email_data, options)
    options = options or {}

    local tracking_id = generate_message_tracking_id()

    -- Create tracking record / 创建追踪记录
    local record = {
        tracking_id = tracking_id,
        message_id = email_data.message_id,
        sender = email_data.sender or email_data.from,
        recipients = email_data.recipients or {email_data.to},
        subject = email_data.subject,
        sent_time = os.time(),
        status = TrackingStatus.SENT,
        events = {},
        request_read_receipt = options.request_read_receipt or false,
        enable_tracking = options.enable_tracking ~= false,
        metadata = email_data.metadata or {}
    }

    -- Store record / 存储记录
    tracking_records[tracking_id] = record

    -- Create receipt request if needed / 如需要则创建回执请求
    if record.request_read_receipt and config.enable_read_receipts then
        for _, recipient in ipairs(record.recipients) do
            local receipt_id = generate_id()
            receipt_requests[receipt_id] = {
                receipt_id = receipt_id,
                tracking_id = tracking_id,
                message_id = email_data.message_id,
                recipient = recipient,
                status = ReceiptStatus.PENDING,
                requested_at = os.time(),
                sent_at = nil,
                received_at = nil
            }
        end
    end

    -- Update aggregate stats / 更新聚合统计
    aggregate_stats.total_sent = aggregate_stats.total_sent + #record.recipients

    -- Generate tracking URLs / 生成追踪URL
    local tracking_urls = {}
    if record.enable_tracking and config.enable_open_tracking then
        tracking_urls.open = config.tracking_pixel_url .. tracking_id
    end
    if config.enable_link_tracking then
        tracking_urls.click = config.click_tracking_url .. tracking_id
    end

    logger.info(string.format("Tracking ID created: %s for message %s", tracking_id, email_data.message_id))
    return tracking_id, tracking_urls
end
--[[
    Get tracking record by ID
    通过ID获取追踪记录
    @param tracking_id string tracking ID
    @return table, nil tracking record or nil
]]
function _M.get_tracking_record(tracking_id)
    return tracking_records[tracking_id]
end
--[[
    Get tracking status for message
    获取邮件的追踪状态
    @param message_id string email message ID
    @return table tracking status
]]
function _M.get_status(message_id)
    local results = {}

    for _, record in pairs(tracking_records) do
        if record.message_id == message_id then
            table.insert(results, {
                tracking_id = record.tracking_id,
                recipient = record.recipients[1],
                status = record.status,
                events = record.events,
                sent_time = record.sent_time
            })
        end
    end

    return results
end
-- ============================================================================
-- Tracking Event Recording / 追踪事件记录
-- ============================================================================
--[[
    Record tracking event
    记录追踪事件
    @param tracking_id string tracking ID
    @param event_type string event type
    @param event_data table event data
    @return boolean success
]]
function _M.record_event(tracking_id, event_type, event_data)
    event_data = event_data or {}

    local record = tracking_records[tracking_id]
    if not record then
        logger.warn(string.format("Tracking record not found: %s", tracking_id))
        return false
    end

    -- Create event / 创建事件
    local event = {
        event_type = event_type,
        timestamp = os.time(),
        recipient = event_data.recipient,
        ip_address = mask_ip(event_data.ip_address),
        user_agent = event_data.user_agent,
        location = event_data.location,
        link_url = event_data.link_url,
        duration = event_data.duration
    }

    -- Add to events / 添加到事件
    table.insert(record.events, event)

    -- Update status / 更新状态
    record.status = get_status_from_events(record.events)
    record.last_event_time = event.timestamp

    -- Update aggregate stats / 更新聚合统计
    local day_key = os.date("%Y-%m-%d", event.timestamp)
    aggregate_stats.by_day[day_key] = aggregate_stats.by_day[day_key] or {
        sent = 0,
        delivered = 0,
        opened = 0,
        clicked = 0,
        bounced = 0
    }

    if event_type == EventType.DELIVER then
        aggregate_stats.total_delivered = aggregate_stats.total_delivered + 1
        aggregate_stats.by_day[day_key].delivered = aggregate_stats.by_day[day_key].delivered + 1
    elseif event_type == EventType.OPEN then
        aggregate_stats.total_opened = aggregate_stats.total_opened + 1
        aggregate_stats.by_day[day_key].opened = aggregate_stats.by_day[day_key].opened + 1
    elseif event_type == EventType.CLICK then
        aggregate_stats.total_clicked = aggregate_stats.total_clicked + 1
        aggregate_stats.by_day[day_key].clicked = aggregate_stats.by_day[day_key].clicked + 1
    elseif event_type == EventType.BOUNCE then
        aggregate_stats.total_bounced = aggregate_stats.total_bounced + 1
        aggregate_stats.by_day[day_key].bounced = aggregate_stats.by_day[day_key].bounced + 1
    end

    -- Process read receipt if applicable / 如适用则处理阅读回执
    if event_type == EventType.OPEN and record.request_read_receipt then
        _M.process_read_receipt(tracking_id, event_data.recipient)
    end

    logger.debug(string.format("Event recorded: %s for %s", event_type, tracking_id))
    return true
end
--[[
    Record delivery
    记录投递
    @param tracking_id string tracking ID
    @param recipient string recipient email
    @param delivery_info table delivery information
    @return boolean success
]]
function _M.record_delivery(tracking_id, recipient, delivery_info)
    delivery_info = delivery_info or {}
    delivery_info.recipient = recipient

    return _M.record_event(tracking_id, EventType.DELIVER, delivery_info)
end
--[[
    Record email open
    记录邮件打开
    @param tracking_id string tracking ID
    @param recipient string recipient email
    @param open_info table open information
    @return boolean success
]]
function _M.record_open(tracking_id, recipient, open_info)
    open_info = open_info or {}
    open_info.recipient = recipient

    return _M.record_event(tracking_id, EventType.OPEN, open_info)
end
--[[
    Record link click
    记录链接点击
    @param tracking_id string tracking ID
    @param recipient string recipient email
    @param click_info table click information
    @return string, boolean redirect URL, success
]]
function _M.record_click(tracking_id, recipient, click_info)
    click_info = click_info or {}
    click_info.recipient = recipient

    local success = _M.record_event(tracking_id, EventType.CLICK, click_info)

    -- Return original URL for redirect / 返回原始URL用于重定向
    return click_info.link_url, success
end
--[[
    Record bounce
    记录退信
    @param tracking_id string tracking ID
    @param recipient string recipient email
    @param bounce_info table bounce information
    @return boolean success
]]
function _M.record_bounce(tracking_id, recipient, bounce_info)
    bounce_info = bounce_info or {}
    bounce_info.recipient = recipient

    return _M.record_event(tracking_id, EventType.BOUNCE, bounce_info)
end
-- ============================================================================
-- Read Receipt Management / 阅读回执管理
-- ============================================================================
--[[
    Request read receipt
    请求阅读回执
    @param tracking_id string tracking ID
    @param recipient string recipient email
    @return string, table receipt ID, error
]]
function _M.request_read_receipt(tracking_id, recipient)
    local record = tracking_records[tracking_id]
    if not record then
        return nil, error_codes.new("TRK_001", "Tracking record not found")
    end

    if not config.enable_read_receipts then
        return nil, error_codes.new("TRK_002", "Read receipts not enabled")
    end

    local receipt_id = generate_id()
    receipt_requests[receipt_id] = {
        receipt_id = receipt_id,
        tracking_id = tracking_id,
        message_id = record.message_id,
        recipient = recipient,
        status = ReceiptStatus.PENDING,
        requested_at = os.time(),
        sent_at = nil,
        received_at = nil
    }

    return receipt_id, nil
end
--[[
    Process read receipt response
    处理阅读回执响应
    @param tracking_id string tracking ID
    @param recipient string recipient email
    @param status string receipt status
    @return boolean success
]]
function _M.process_read_receipt(tracking_id, recipient, status)
    status = status or ReceiptStatus.RECEIVED

    for _, receipt in pairs(receipt_requests) do
        if receipt.tracking_id == tracking_id and receipt.recipient == recipient then
            receipt.status = status
            receipt.received_at = os.time()

            if status == ReceiptStatus.SENT then
                receipt.sent_at = os.time()
            end

            return true
        end
    end

    return false
end
--[[
    Send read receipt notification
    发送阅读回执通知
    @param receipt_id string receipt ID
    @param smtp_handler function SMTP handler
    @return boolean, string success, error
]]
function _M.send_read_receipt(receipt_id, smtp_handler)
    local receipt = receipt_requests[receipt_id]
    if not receipt then
        return false, "Receipt not found"
    end

    if receipt.status ~= ReceiptStatus.PENDING then
        return false, "Receipt already processed"
    end

    receipt.status = ReceiptStatus.SENT
    receipt.sent_at = os.time()

    -- Generate receipt email / 生成回执邮件
    local record = tracking_records[receipt.tracking_id]
    local receipt_email = {
        to = record.sender,
        from = receipt.recipient,
        subject = "Read receipt: " .. (record.subject or ""),
        body = string.format(
            "Your message was read by %s on %s",
            receipt.recipient,
            os.date("%Y-%m-%d %H:%M:%S", receipt.received_at)
        ),
        headers = {
            ["In-Reply-To"] = record.message_id,
            ["References"] = record.message_id
        }
    }

    -- Send receipt / 发送回执
    if smtp_handler then
        local success, err = smtp_handler:send(receipt_email)
        if not success then
            return false, err
        end
    end

    return true
end
--[[
    Get read receipt status
    获取阅读回执状态
    @param tracking_id string tracking ID
    @return table receipt statuses
]]
function _M.get_receipt_status(tracking_id)
    local statuses = {}

    for _, receipt in pairs(receipt_requests) do
        if receipt.tracking_id == tracking_id then
            table.insert(statuses, {
                receipt_id = receipt.receipt_id,
                recipient = receipt.recipient,
                status = receipt.status,
                requested_at = receipt.requested_at,
                received_at = receipt.received_at
            })
        end
    end

    return statuses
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
-- Module Registration / 模块注册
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
-- DSN (Delivery Status Notification) - RFC 3461 / 投递状态通知 (NEW)
-- ============================================================================
-- DSN Notification Types / DSN通知类型
local DSNNotify = {
    NEVER = "NEVER",             -- Never send notification / 从不发送通知
    SUCCESS = "SUCCESS",         -- Notify on success / 成功时通知
    FAILURE = "FAILURE",        -- Notify on failure / 失败时通知
    DELAY = "DELAY"             -- Notify on delay / 延迟时通知
}
-- DSN Status Codes / DSN状态码
local DSNStatus = {
    SUCCESS = "2.0.0",           -- Success / 成功
    TEMP_FAILURE = "4.0.0",     -- Temporary failure / 临时失败
    PERM_FAILURE = "5.0.0",     -- Permanent failure / 永久失败
    -- Extended status / 扩展状态
    ADDRESS_UNKNOWN = "5.1.1",
    MAILBOX_FULL = "5.2.2",
    POLICY_VIOLATION = "5.7.1",
    RELAY_DENIED = "5.7.0"
}
-- DSN Media Types / DSN媒体类型
local DSNMediaType = {
    TEXT_PLAIN = "text/plain",
    MESSAGE_DELIVERY_STATUS = "message/delivery-status"
}
-- DSN State / DSN状态
local dsn_state = {
    -- DSN configuration / DSN配置
    enabled = true,
    -- Original message tracking / 原始消息追踪
    original_messages = {},
    -- DSN storage path / DSN存储路径
    storage_path = "./data/tracking/dsn/",
    -- DSN format (per RFC 3461) / DSN格式（RFC 3461）
    dsn_format = "rfc3461"
}
--[[
    Generate Message-ID header
    生成消息ID头
    @return string Message-ID / 消息ID
]]
local function generate_message_id()
    return "<" .. os.time() .. "." .. tostring(math.random(1000000)) .. "@xiyuan-mail>"
end
--[[
    Generate DSN message body (RFC 3461 format)
    生成DSN消息体（RFC 3461格式）
    @param original_headers table Original message headers / 原始消息头
    @param recipient string Recipient / 收件人
    @param status string DSN status code / DSN状态码
    @param diagnostic string Diagnostic code / 诊断代码
    @return string DSN message body / DSN消息体
]]
local function generate_dsn_body(original_headers, recipient, status, diagnostic)
    local body = {}
    table.insert(body, "This is a Delivery Status Notification (DSN)")
    table.insert(body, "")
    table.insert(body, "Reporting-MTA: dns; xiyuan-mail-server")
    if original_headers and original_headers["Message-ID"] then
        table.insert(body, "Original-Recipient: rfc822;" .. (original_headers["To"] or recipient))
    else
        table.insert(body, "Original-Recipient: rfc822;" .. recipient)
    end
    if original_headers and original_headers["From"] then
        table.insert(body, "Final-Recipient: rfc822;" .. original_headers["From"])
    else
        table.insert(body, "Final-Recipient: rfc822;" .. recipient)
    end
    if original_headers and original_headers["Subject"] then
        table.insert(body, "Subject: " .. original_headers["Subject"])
    end
    local action = status:match("^2") and "delivered"
        or status:match("^4") and "delayed"
        or "failed"
    table.insert(body, "Action: " .. action)
    table.insert(body, "Status: " .. status)
    if diagnostic then
        table.insert(body, "Diagnostic-Code: smtp; " .. diagnostic)
    end
    table.insert(body, "Date: " .. os.date("%a, %d %b %Y %H:%M:%S +0000"))
    return table.concat(body, "\r\n")
end
--[[
    Generate DSN email
    生成DSN邮件
    @param original_email table Original email / 原始邮件
    @param recipient string Recipient / 收件人
    @param dsn_type string DSN type (success/failure/delay) / DSN类型
    @param status string DSN status code / DSN状态码
    @param diagnostic string Diagnostic / 诊断信息
    @return table DSN email / DSN邮件
]]
local function generate_dsn(original_email, recipient, dsn_type, status, diagnostic)
    local original_headers = original_email.headers or {}

    local dsn_email = {
        from = "postmaster@xiyuan-mail",
        to = original_headers["From"] or "unknown@ sender.invalid",
        subject = dsn_type == "success" and "Delivery Status Notification (Success)" or
                  dsn_type == "failure" and "Delivery Status Notification (Failure)" or
                  "Delivery Status Notification (Delayed)",
        headers = {
            ["Message-ID"] = generate_message_id(),
            ["Date"] = os.date("%a, %d %b %Y %H:%M:%S +0000"),
            ["From"] = "postmaster@xiyuan-mail",
            ["To"] = original_headers["From"] or "unknown@ sender.invalid",
            ["MIME-Version"] = "1.0",
            ["Content-Type"] = "text/plain; charset=UTF-8",
            ["X-DSN-Type"] = dsn_type,
            ["X-Original-Message-ID"] = original_headers["Message-ID"] or ""
        },
        body = generate_dsn_body(original_headers, recipient, status, diagnostic),
        dsn_info = {
            original_message_id = original_headers["Message-ID"],
            recipient = recipient,
            dsn_type = dsn_type,
            status = status,
            diagnostic = diagnostic,
            generated_at = os.date("%Y-%m-%d %H:%M:%S")
        }
    }

    return dsn_email
end
-- ============================================================================
-- DSN Public API / DSN公共API
-- ============================================================================
--[[
    Initialize DSN module / 初始化DSN模块
    @param options table Configuration options / 配置选项
]]
function _M.init_dsn(options)
    if options then
        if options.enabled ~= nil then dsn_state.enabled = options.enabled end
        if options.storage_path then dsn_state.storage_path = options.storage_path end
    end
    -- Ensure storage directory exists / 确保存储目录存在
    -- Use platform.mkdir for cross-platform directory creation
    -- 使用 platform.mkdir 进行跨平台目录创建
    platform.mkdir(dsn_state.storage_path)
    return true
end
--[[
    Register email for DSN tracking / 注册邮件用于DSN追踪
    @param email table Email data / 邮件数据
    @param options table DSN options (notify) / DSN选项
    @return string DSN tracking ID / DSN追踪ID
]]
function _M.register_dsn(email, options)
    if not dsn_state.enabled then return nil end

    local tracking_id = "dsn_" .. os.time() .. "_" .. tostring(math.random(1000000))

    dsn_state.original_messages[tracking_id] = {
        email = email,
        notify = options and options.notify or DSNNotify.SUCCESS,
        registered_at = os.time(),
        recipients = email.to and type(email.to) == "table" and email.to or {email.to},
        status = TrackingStatus.SENT
    }

    return tracking_id
end
--[[
    Generate success DSN / 生成成功DSN
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @param recipient string Recipient / 收件人
    @return table|nil DSN email / DSN邮件
]]
function _M.generate_success_dsn(tracking_id, recipient)
    if not dsn_state.enabled then return nil end

    local record = dsn_state.original_messages[tracking_id]
    if not record then return nil end

    -- Check if SUCCESS notification requested / 检查是否请求SUCCESS通知
    if not record.notify:match("SUCCESS") then return nil end

    return generate_dsn(record.email, recipient, "success", DSNStatus.SUCCESS, "Message delivered")
end
--[[
    Generate failure DSN / 生成失败DSN
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @param recipient string Recipient / 收件人
    @param error_code string Error code / 错误代码
    @param diagnostic string Diagnostic / 诊断信息
    @return table|nil DSN email / DSN邮件
]]
function _M.generate_failure_dsn(tracking_id, recipient, error_code, diagnostic)
    if not dsn_state.enabled then return nil end

    local record = dsn_state.original_messages[tracking_id]
    if not record then return nil end

    -- Check if FAILURE notification requested / 检查是否请求FAILURE通知
    if not record.notify:match("FAILURE") then return nil end

    local status = DSNStatus[error_code] or DSNStatus.PERM_FAILURE
    return generate_dsn(record.email, recipient, "failure", status, diagnostic or "Unknown error")
end
--[[
    Generate delay DSN / 生成延迟DSN
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @param recipient string Recipient / 收件人
    @param delay_reason string Delay reason / 延迟原因
    @return table|nil DSN email / DSN邮件
]]
function _M.generate_delay_dsn(tracking_id, recipient, delay_reason)
    if not dsn_state.enabled then return nil end

    local record = dsn_state.original_messages[tracking_id]
    if not record then return nil end

    -- Check if DELAY notification requested / 检查是否请求DELAY通知
    if not record.notify:match("DELAY") then return nil end

    return generate_dsn(record.email, recipient, "delay", DSNStatus.TEMP_FAILURE, delay_reason or "Delivery delayed")
end
--[[
    Update DSN tracking status / 更新DSN追踪状态
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @param status string New status / 新状态
    @param recipient string Optional specific recipient / 可选特定收件人
]]
function _M.update_dsn_status(tracking_id, status, recipient)
    if not dsn_state.enabled then return end

    local record = dsn_state.original_messages[tracking_id]
    if record then
        record.status = status
        record.last_update = os.time()
        if recipient then
            record.last_recipient = recipient
        end
    end
end
--[[
    Get DSN tracking info / 获取DSN追踪信息
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @return table|nil DSN info / DSN信息
]]
function _M.get_dsn_info(tracking_id)
    return dsn_state.original_messages[tracking_id]
end
--[[
    Cancel DSN tracking / 取消DSN追踪
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @return boolean Success / 是否成功
]]
function _M.cancel_dsn(tracking_id)
    if dsn_state.original_messages[tracking_id] then
        dsn_state.original_messages[tracking_id] = nil
        return true
    end
    return false
end
--[[
    Get DSN configuration / 获取DSN配置
    @return table DSN configuration / DSN配置
]]
function _M.get_dsn_config()
    return {
        enabled = dsn_state.enabled,
        storage_path = dsn_state.storage_path,
        dsn_format = dsn_state.dsn_format
    }
end
--[[
    Export DSN constants / 导出DSN常量
]]
_M.DSNNotify = DSNNotify
_M.DSNStatus = DSNStatus
_M.DSNMediaType = DSNMediaType
return _M
