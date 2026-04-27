--[[
    Mail Tracker Constants - Email Tracking Constants & Config
    邮件追踪常量模块 - 追踪状态、事件类型、配置定义
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    This module defines constants and configuration for the mail tracking system.
    本模块定义邮件追踪系统的常量和配置。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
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
-- Tracking status / 追踪状态
-- ============================================================================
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
--[[
    Generate unique message tracking ID
    生成唯一消息追踪ID
    @return string tracking ID
]]
--[[
    Deep copy a table
    深拷贝表
    @param orig table original table
    @return table copied table
]]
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
-- Export modules / 导出模块
-- ============================================================================
return {
    _M = _M,
    TrackingStatus = TrackingStatus,
    EventType = EventType,
    ReceiptStatus = ReceiptStatus,
    default_config = default_config,
    config = config,
    tracking_records = tracking_records,
    receipt_requests = receipt_requests,
    aggregate_stats = aggregate_stats,
    deep_copy = deep_copy,
    mask_ip = mask_ip,
    get_status_from_events = get_status_from_events
}
