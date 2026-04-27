--[[
    Quick Actions Module - Main Aggregator
    快捷操作模块 - 主聚合器
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides batch marking, moving, deletion, quick reply templates,
    mail labels, and operation undo functionality.
    提供批量标记、移动、删除、快速回复模板、邮件标签
    和操作撤销功能。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local _platform = require("xiyuan.lib.utils.platform")
pcall(require, "xiyuan.core.error_codes")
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
-- Load Sub-Modules / 加载子模块
-- ============================================================================
local base = require("xiyuan.core.quick_actions_base")
local batch = require("xiyuan.core.quick_actions_batch")
local templates = require("xiyuan.core.quick_actions_templates")
local undo = require("xiyuan.core.quick_actions_undo")
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = base._VERSION,
    _AUTHOR = base._AUTHOR,
    ActionType = base.ActionType,
    OperationStatus = base.OperationStatus
}
-- ============================================================================
-- Re-export All Functions / 重导出所有函数
-- ============================================================================
-- Base Functions / 基础函数
_M.init = base.init
_M.register_user = base.register_user
_M.init_default_templates = base.init_default_templates
_M.init_default_labels = base.init_default_labels
_M.get_config = undo.get_config
_M.update_config = undo.update_config
_M.shutdown = undo.shutdown
-- Batch Operations / 批量操作
_M.batch_mark_read = batch.batch_mark_read
_M.batch_mark_unread = batch.batch_mark_unread
_M.batch_move = batch.batch_move
_M.batch_delete = batch.batch_delete
_M.batch_add_labels = batch.batch_add_labels
_M.batch_remove_labels = batch.batch_remove_labels
_M.record_operation = batch.record_operation
-- Template Functions / 模板函数
_M.get_templates = templates.get_templates
_M.get_template = templates.get_template
_M.create_template = templates.create_template
_M.update_template = templates.update_template
_M.delete_template = templates.delete_template
_M.render_template = templates.render_template
-- Label Functions / 标签函数
_M.get_labels = templates.get_labels
_M.get_label = templates.get_label
_M.create_label = templates.create_label
_M.update_label = templates.update_label
_M.delete_label = templates.delete_label
-- Undo Functions / 撤销函数
_M.get_operation_history = undo.get_operation_history
_M.can_undo = undo.can_undo
_M.undo = undo.undo
_M.clear_history = undo.clear_history
-- Statistics Functions / 统计函数
_M.get_stats = undo.get_stats
return _M
