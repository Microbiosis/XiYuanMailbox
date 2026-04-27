--[[
    Dead Letter Queue (DLQ) Module (Enhanced with Email Notifications)
    死信队列模块（增强邮件通知功能）
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Handles failed mail deliveries, providing persistence,
    manual reprocessing, batch discard, and monitoring statistics.
    Enhanced with SMTP email notification support.
    处理失败的邮件投递，提供持久化、人工重投、批量丢弃和监控统计功能。
    增强支持SMTP邮件通知。

    This is the main entry point that combines all submodules.
    这是组合所有子模块的主入口。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
-- local platform = require("xiyuan.lib.utils.platform")
-- Security utilities module / 安全工具模块
-- local common = require("xiyuan.lib.utils.common")
pcall(require, "xiyuan.core.error_codes")
pcall(require, "xiyuan.core.logger")
-- ============================================================================
-- Load Submodules / 加载子模块
-- ============================================================================
-- Load constants module / 加载常量模块
local constants = require("xiyuan.core.dlq.dlq_constants")
-- Load storage module / 加载存储模块
local storage = require("xiyuan.core.dlq.dlq_storage")
-- Load notifier module / 加载通知模块
local notifier = require("xiyuan.core.dlq.dlq_notifier")
-- Load manager module / 加载管理器模块
local manager = require("xiyuan.core.dlq.dlq_manager")
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "2.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    Status = constants.DLQStatus,
    Reason = constants.FailureReason,
    -- Export submodules / 导出子模块
    constants = constants,
    storage = storage,
    notifier = notifier,
    manager = manager
}
-- ============================================================================
-- Re-export API Functions / 重导出API函数
-- ============================================================================
-- Initialization / 初始化
_M.init = manager.init
-- Core operations / 核心操作
_M.add = manager.add
_M.get = manager.get
_M.list = manager.list
_M.reprocess = manager.reprocess
_M.mark_completed = manager.mark_completed
_M.mark_failed = manager.mark_failed
_M.discard = manager.discard
_M.discard_all = manager.discard_all
-- Persistence / 持久化
_M.save = manager.save
_M.load = manager.load
-- Statistics / 统计
_M.get_stats = manager.get_stats
_M.get_monitor_summary = manager.get_monitor_summary
-- Notification / 通知
_M.send_notification = manager.send_notification
_M.queue_notification = manager.queue_notification
_M.flush_notification_queue = manager.flush_notification_queue
_M.get_notification_status = manager.get_notification_status
-- Maintenance / 维护
_M.cleanup_old_entries = manager.cleanup_old_entries
-- Configuration / 配置
_M.set_config = manager.set_config
_M.get_config = manager.get_config
-- Lifecycle / 生命周期
_M.shutdown = manager.shutdown
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
return _M
