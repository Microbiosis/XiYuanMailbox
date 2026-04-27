--[[
    Mail Tracker - Unified Entry Point
    邮件追踪模块 - 统一入口

    整合所有子模块，提供统一的邮件追踪功能接口

    Usage / 用法:
        local mail_tracker = require("xiyuan.core.mail_tracker")
        mail_tracker.init()

    Submodules / 子模块:
        - mail_tracker_constants: 常量、配置、枚举定义
        - mail_tracker_core: 核心功能（追踪ID、事件记录、阅读回执）
        - mail_tracker_reports: 报告生成、统计、隐私设置、数据清理
        - mail_tracker_dsn: DSN投递状态通知（RFC 3461）
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================

-- ============================================================================
-- Load submodules / 加载子模块
-- ============================================================================
local constants = require("xiyuan.core.mail_tracker_constants")
local core = require("xiyuan.core.mail_tracker_core")
local reports = require("xiyuan.core.mail_tracker_reports")
local dsn = require("xiyuan.core.mail_tracker_dsn")

-- ============================================================================
-- Create unified module / 创建统一模块
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    TrackingStatus = constants.TrackingStatus,
    EventType = constants.EventType,
    ReceiptStatus = constants.ReceiptStatus,
    -- Export DSN enums / 导出DSN枚举
    DSNNotify = dsn.DSNNotify,
    DSNStatus = dsn.DSNStatus,
    DSNMediaType = dsn.DSNMediaType
}
-- ============================================================================
-- Copy functions from submodules / 从子模块复制函数
-- ============================================================================
-- Core functions / 核心功能
_M.init = core.init
_M.create_tracking_id = core.create_tracking_id
_M.get_tracking_record = core.get_tracking_record
_M.get_status = core.get_status
_M.record_event = core.record_event
_M.record_delivery = core.record_delivery
_M.record_open = core.record_open
_M.record_click = core.record_click
_M.record_bounce = core.record_bounce
-- Read receipt functions / 阅读回执功能
_M.request_read_receipt = core.request_read_receipt
_M.process_read_receipt = core.process_read_receipt
_M.send_read_receipt = core.send_read_receipt
_M.get_receipt_status = core.get_receipt_status
-- Report functions / 报告功能
_M.generate_report = reports.generate_report
_M.generate_email_report = reports.generate_email_report
_M.get_statistics = reports.get_statistics
-- Privacy functions / 隐私功能
_M.set_privacy_mode = reports.set_privacy_mode
_M.get_privacy_settings = reports.get_privacy_settings
_M.update_privacy_settings = reports.update_privacy_settings
-- Cleanup functions / 清理功能
_M.clear_old_data = reports.clear_old_data
_M.delete_tracking_data = reports.delete_tracking_data
_M.get_info = reports.get_info
-- DSN functions / DSN功能
_M.init_dsn = dsn.init_dsn
_M.register_dsn = dsn.register_dsn
_M.generate_success_dsn = dsn.generate_success_dsn
_M.generate_failure_dsn = dsn.generate_failure_dsn
_M.generate_delay_dsn = dsn.generate_delay_dsn
_M.update_dsn_status = dsn.update_dsn_status
_M.get_dsn_info = dsn.get_dsn_info
_M.cancel_dsn = dsn.cancel_dsn
_M.get_dsn_config = dsn.get_dsn_config
-- ============================================================================
-- Module export / 模块导出
-- ============================================================================
return _M
