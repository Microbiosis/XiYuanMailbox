--[[
    DLQ Constants Module - Constants & Enumerations
    死信队列常量模块 - 常量与枚举定义

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Contains all constants, enumerations for the DLQ system.
    包含死信队列系统的所有常量和枚举。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
pcall(require, "xiyuan.core.error_codes")
pcall(require, "xiyuan.core.logger")
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
-- local platform = require("xiyuan.lib.utils.platform")
-- Security utilities module / 安全工具模块
-- local common = require("xiyuan.lib.utils.common")
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
-- local SEP = package.config:sub(1, 1)
-- ============================================================================
-- Enumerations / 枚举定义
-- ============================================================================
-- DLQ entry status / 死信队列条目状态
local DLQStatus = {
    PENDING = "pending",       -- Waiting for manual review / 等待人工审查
    PROCESSING = "processing", -- Being reprocessed / 正在重投处理
    RETRYING = "retrying",     -- Retrying delivery / 重试投递中
    COMPLETED = "completed",   -- Successfully reprocessed / 重投成功
    DISCARDED = "discarded"    -- Permanently discarded / 已永久丢弃
}
-- Failure reasons / 失败原因
local FailureReason = {
    TIMEOUT = "timeout",               -- Delivery timeout / 投递超时
    CONNECTION_FAILED = "conn_failed",  -- Connection failed / 连接失败
    AUTH_FAILED = "auth_failed",        -- Authentication failed / 认证失败
    MAILBOX_FULL = "mailbox_full",      -- Recipient mailbox full / 收件箱已满
    RECIPIENT_INVALID = "invalid_rcpt", -- Invalid recipient / 无效收件人
    SERVER_ERROR = "server_error",     -- Server error / 服务器错误
    SECURITY_BLOCK = "security_block",  -- Blocked by security policy / 被安全策略阻止
    UNKNOWN = "unknown"                 -- Unknown error / 未知错误
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "2.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    Status = DLQStatus,
    Reason = FailureReason
}
-- ============================================================================
-- Default Configuration / 默认配置
-- ============================================================================
local default_config = {
    -- Maximum retry attempts before moving to DLQ / 进入DLQ前的最大重试次数
    max_retry_count = 3,
    -- DLQ storage path / DLQ存储路径
    storage_path = "./data/dlq",
    -- Enable automatic DLQ processing / 启用自动DLQ处理
    auto_process_enabled = false,
    -- Processing interval in seconds / 处理间隔（秒）
    process_interval = 300,  -- 5 minutes / 5分钟
    -- Maximum DLQ entries / 最大DLQ条目数
    max_entries = 50000,
    -- Enable automatic cleanup of old entries / 启用旧条目自动清理
    auto_cleanup_enabled = true,
    -- Days before auto-cleanup / 自动清理前的天数
    cleanup_after_days = 90,
    -- Enable email notification on DLQ entry / DLQ条目时启用邮件通知
    notify_enabled = false,
    -- Notification email address / 通知邮箱地址
    notify_email = "",
    -- SMTP notification settings / SMTP通知设置
    smtp = {
        enabled = false,
        host = "smtp.example.com",
        port = 587,
        use_tls = true,
        username = "",
        password = "",
        from_address = "noreply@xiyuan.local",
        from_name = "Xiyuan Email System"
    },
    -- Notification templates / 通知模板
    templates = {
        -- Subject template / 主题模板
        subject = "[Xiyuan DLQ Alert] {{count}} failed mail(s) require attention",
        -- Body template / 正文模板
        body = [[
Dear Administrator,
This is an automated notification from the Xiyuan Email System.
{{summary}}
Recent Failed Deliveries:
{{#each entries}}
---
Subject: {{subject}}
Recipient: {{to}}
Reason: {{reason}}
Failed At: {{failed_at}}
Mail ID: {{mail_id}}
{{/each}}
{{action_required}}
Best regards,
Xiyuan Email System
]]
    },
    -- Notification frequency control / 通知频率控制
    notification = {
        -- Minimum interval between notifications (seconds) / 通知之间的最小间隔（秒）
        min_interval = 300,  -- 5 minutes / 5分钟
        -- Batch notifications / 批量通知
        batch_size = 10,
        -- Include detailed entry list in notification / 在通知中包含详细条目列表
        include_details = true,
        -- Only notify on critical failures / 仅在关键失败时通知
        critical_only = false,
        -- Thresholds for critical notification / 关键通知阈值
        thresholds = {
            max_pending = 100,       -- Alert if pending exceeds this / 待处理超过此值时提醒
            min_critical_ratio = 0.2  -- Alert if critical ratio exceeds this / 关键比例超过此值时提醒
        }
    }
}
_M._M = _M
_M.DLQStatus = DLQStatus
_M.FailureReason = FailureReason
_M.default_config = default_config

return _M