--[[
    Mail Export Module - Core Entry Point
    邮件导出模块 - 核心入口
    Main entry point for the mail export system.
    邮件导出系统的主要入口点。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local platform = require("xiyuan.lib.utils.platform")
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
local constants = require("xiyuan.core.mail_export.mail_export_constants")
local utils = require("xiyuan.core.mail_export.mail_export_utils")
local mail_export_formats = require("xiyuan.core.mail_export.mail_export_formats")
local mail_export_tasks = require("xiyuan.core.mail_export.mail_export_tasks")
local mail_export_filters = require("xiyuan.core.mail_export.mail_export_filters")

-- ============================================================================
-- Local Configuration / 本地配置
-- ============================================================================
local config = {}
for k, v in pairs(constants.default_config) do
    config[k] = v
end

-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = constants._VERSION,
    _AUTHOR = constants._AUTHOR
}

-- ============================================================================
-- Initialization / 初始化
-- ============================================================================
function _M.init(cfg)
    for k, v in pairs(constants.default_config) do
        config[k] = v
    end
    if cfg then
        for k, v in pairs(cfg) do
            config[k] = v
        end
    end
    local paths = {config.storage_path, config.temp_path}
    for _, path in ipairs(paths) do
        if path and path ~= "" then
            platform.mkdir(path)
        end
    end
    constants.state.initialized = true
    logger.info("Mail export initialized", {
        storage_path = config.storage_path,
        default_format = config.default_format
    })
    return true
end

-- ============================================================================
-- Constants Export / 常量导出
-- ============================================================================
_M.ExportFormat = constants.ExportFormat
_M.ExportStatus = constants.ExportStatus
_M.FilterOperator = constants.FilterOperator
_M.config = config
_M.state = constants.state
_M.SEP = constants.SEP
_M.default_config = constants.default_config

-- ============================================================================
-- Utils Export / 工具函数导出
-- ============================================================================
_M.deep_copy = utils.deep_copy
_M.escape_csv = utils.escape_csv
_M.escape_json = utils.escape_json
_M.format_date = utils.format_date
_M.sanitize_filename = utils.sanitize_filename
_M.generate_task_id = utils.generate_task_id
_M.generate_file_id = utils.generate_file_id

-- ============================================================================
-- API Proxy - Format Converters / API代理 - 格式转换
-- ============================================================================
_M.to_eml = mail_export_formats.to_eml
_M.to_json = mail_export_formats.to_json
_M.to_html = mail_export_formats.to_html
_M.to_txt = mail_export_formats.to_txt
_M.to_csv_row = mail_export_formats.to_csv_row

-- ============================================================================
-- API Proxy - Task Management / API代理 - 任务管理
-- ============================================================================
_M.create_export_task = mail_export_tasks.create_export_task
_M.get_task = mail_export_tasks.get_task
_M.get_task_progress = mail_export_tasks.get_task_progress
_M.cancel_task = mail_export_tasks.cancel_task
_M.list_tasks = mail_export_tasks.list_tasks
_M.delete_task = mail_export_tasks.delete_task
_M.clear_old_tasks = mail_export_tasks.clear_old_tasks
_M.execute_task = mail_export_tasks.execute_task
_M.export_single = mail_export_tasks.export_single

-- ============================================================================
-- API Proxy - Filters / API代理 - 过滤器
-- ============================================================================
_M.match_filter = mail_export_filters.match_filter
_M.apply_filters = mail_export_filters.apply_filters
_M.date_range_filter = mail_export_filters.date_range_filter
_M.sender_filter = mail_export_filters.sender_filter
_M.subject_filter = mail_export_filters.subject_filter
_M.export_with_filters = mail_export_filters.export_with_filters
_M.export_by_date_range = mail_export_filters.export_by_date_range
_M.export_by_sender = mail_export_filters.export_by_sender
_M.export_by_subject = mail_export_filters.export_by_subject
_M.convert_format = mail_export_filters.convert_format

-- ============================================================================
-- Additional API / 额外API
-- ============================================================================
function _M.get_supported_formats()
    return {
        {
            format = constants.ExportFormat.EML,
            name = "EML",
            description = "Standard email format (RFC 5322)",
            supports_batch = false
        },
        {
            format = constants.ExportFormat.JSON,
            name = "JSON",
            description = "JavaScript Object Notation",
            supports_batch = true
        },
        {
            format = constants.ExportFormat.HTML,
            name = "HTML",
            description = "HyperText Markup Language",
            supports_batch = false
        },
        {
            format = constants.ExportFormat.TXT,
            name = "Text",
            description = "Plain text format",
            supports_batch = false
        },
        {
            format = constants.ExportFormat.CSV,
            name = "CSV",
            description = "Comma-separated values",
            supports_batch = true
        },
        {
            format = constants.ExportFormat.MBOX,
            name = "MBOX",
            description = "MBOX mailbox format",
            supports_batch = true
        }
    }
end

function _M.get_config()
    return utils.deep_copy(config)
end

function _M.update_config(cfg)
    if not cfg then return false end
    for k, v in pairs(cfg) do
        if constants.default_config[k] ~= nil then
            config[k] = v
        end
    end
    return true
end

function _M.shutdown()
    for _, task in pairs(constants.state.export_tasks) do
        if task.status == constants.ExportStatus.RUNNING then
            task.status = constants.ExportStatus.CANCELLED
            task.completed_at = os.time()
        end
    end
    constants.state.initialized = false
    return true
end

return _M
