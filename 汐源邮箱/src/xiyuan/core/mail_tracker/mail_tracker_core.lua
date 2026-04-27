--[[
    Mail Tracker Core - Core Tracking Functionality
    邮件追踪核心模块 - 核心追踪功能
    包括：追踪ID管理、事件记录、阅读回执管理
]]
-- ============================================================================
-- Load dependencies / 加载依赖
-- ============================================================================
local constants = require("xiyuan.core.mail_tracker_constants")
local TrackingStatus = constants.TrackingStatus
local EventType = constants.EventType
local ReceiptStatus = constants.ReceiptStatus
local config = constants.config
local tracking_records = constants.tracking_records
local receipt_requests = constants.receipt_requests
local aggregate_stats = constants.aggregate_stats
local deep_copy = constants.deep_copy
local mask_ip = constants.mask_ip
local get_status_from_events = constants.get_status_from_events
local default_config = constants.default_config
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

local ok_ec, error_codes = pcall(require, "xiyuan.core.error_codes")
if not ok_ec or not error_codes then
    error_codes = {new = function(code, msg) return {code = code, message = msg} end}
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
-- Module export / 模块导出
-- ============================================================================
return _M
