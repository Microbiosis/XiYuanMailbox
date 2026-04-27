--[[
    Mail Export Utilities - Utility Functions
    邮件导出工具函数 - 工具函数集合
    Contains utility functions for the mail export module.
    包含邮件导出模块的工具函数。
]]
-- ============================================================================
-- Load dependencies / 加载依赖
-- ============================================================================
-- constants module loaded but constants.SEP is accessed via mail_export

-- ============================================================================
-- Task ID Generation / 任务ID生成
-- ============================================================================
local function generate_task_id()
    local timestamp = os.date("%Y%m%d%H%M%S")
    local random = string.format("%04d", math.random(1, 9999))
    return "EXPORT_" .. timestamp .. "_" .. random
end

-- ============================================================================
-- File ID Generation / 文件ID生成
-- ============================================================================
local function generate_file_id()
    local timestamp = os.date("%Y%m%d%H%M%S")
    local random = string.format("%06d", math.random(1, 999999))
    return timestamp .. "_" .. random
end

-- ============================================================================
-- Deep Copy / 深拷贝
-- ============================================================================
local function deep_copy(orig)
    if type(orig) ~= "table" then
        return orig
    end
    local copy = {}
    for k, v in pairs(orig) do
        copy[k] = deep_copy(v)
    end
    return copy
end

-- ============================================================================
-- CSV Escape / CSV转义
-- ============================================================================
local function escape_csv(str)
    if not str then return "" end
    str = tostring(str)
    if str:match("[,%z\"]") then
        str = str:gsub("\"", "\"\"")
        return "\"" .. str .. "\""
    end
    return str
end

-- ============================================================================
-- JSON Escape / JSON转义
-- ============================================================================
local function escape_json(str)
    if not str then return "" end
    str = tostring(str)
    str = str:gsub("\\", "\\\\")
    str = str:gsub("\"", "\\\"")
    str = str:gsub("\n", "\\n")
    str = str:gsub("\r", "\\r")
    str = str:gsub("\t", "\\t")
    return str
end

-- ============================================================================
-- Date Formatting / 日期格式化
-- ============================================================================
local function format_date(timestamp, format)
    format = format or "%Y-%m-%d %H:%M:%S"
    return os.date(format, timestamp)
end

-- ============================================================================
-- Filename Sanitization / 文件名清理
-- ============================================================================
local function sanitize_filename(filename)
    if not filename then return "unnamed" end
    filename = filename:gsub("[<>:\"/\\|?*]", "_")
    filename = filename:gsub("%s+", "_")
    if #filename > 200 then
        filename = filename:sub(1, 200)
    end
    return filename
end

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    generate_task_id = generate_task_id,
    generate_file_id = generate_file_id,
    deep_copy = deep_copy,
    escape_csv = escape_csv,
    escape_json = escape_json,
    format_date = format_date,
    sanitize_filename = sanitize_filename
}

return _M
