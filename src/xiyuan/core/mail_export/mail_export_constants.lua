--[[
    Mail Export Constants - Module Constants Definition
    邮件导出常量 - 模块常量定义
    Contains all constants for the mail export module.
    包含邮件导出模块的所有常量定义。
]]
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis"
}

-- ============================================================================
-- Export Format Types / 导出格式类型
-- ============================================================================
_M.ExportFormat = {
    EML = "eml",
    JSON = "json",
    PDF = "pdf",
    HTML = "html",
    TXT = "txt",
    MBOX = "mbox",
    CSV = "csv"
}

-- ============================================================================
-- Export Status Types / 导出状态类型
-- ============================================================================
_M.ExportStatus = {
    PENDING = "pending",
    RUNNING = "running",
    COMPLETED = "completed",
    FAILED = "failed",
    CANCELLED = "cancelled"
}

-- ============================================================================
-- Filter Operator Types / 过滤器操作符类型
-- ============================================================================
_M.FilterOperator = {
    EQUALS = "eq",
    NOT_EQUALS = "ne",
    CONTAINS = "contains",
    NOT_CONTAINS = "not_contains",
    STARTS_WITH = "starts_with",
    ENDS_WITH = "ends_with",
    GREATER_THAN = "gt",
    LESS_THAN = "lt",
    BETWEEN = "between",
    IN = "in",
    NOT_IN = "not_in"
}

-- ============================================================================
-- Default Configuration / 默认配置
-- ============================================================================
_M.default_config = {
    default_format = _M.ExportFormat.JSON,
    storage_path = "./data/exports",
    max_batch_size = 500,
    progress_update_interval = 2,
    enable_compression = true,
    compression_level = 6,
    enable_progress_tracking = true,
    export_timeout = 3600,
    temp_path = "./data/temp",
    include_attachments = true,
    max_inline_attachment_size = 10,
    pdf_page_size = "A4",
    pdf_orientation = "portrait"
}

-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
_M.state = {
    export_tasks = {},
    task_queue = {},
    initialized = false
}

-- ============================================================================
-- Platform Separator / 平台路径分隔符
-- ============================================================================
_M.SEP = package.config:sub(1, 1)

return _M
