--[[
    Mail Export Filters - Filter Functions
    邮件导出过滤器 - 过滤功能
    Provides email filtering for export operations.
    为导出操作提供邮件过滤功能。
]]
-- ============================================================================
-- Load dependencies / 加载依赖
-- ============================================================================
local constants = require("xiyuan.core.mail_export.mail_export_constants")
local mail_export_tasks = require("xiyuan.core.mail_export.mail_export_tasks")

-- Unused utils kept for potential future use
-- local utils = require("xiyuan.core.mail_export.mail_export_utils")

local FilterOperator = constants.FilterOperator
local ExportFormat = constants.ExportFormat
local config = {}
for k, v in pairs(constants.default_config) do
    config[k] = v
end
local state = constants.state
local SEP = constants.SEP

-- ============================================================================
-- Filter Functions / 过滤函数
-- ============================================================================
local function match_filter(value, operator, filter_value)
    value = tostring(value)
    if operator == FilterOperator.EQUALS then
        return value == filter_value
    elseif operator == FilterOperator.NOT_EQUALS then
        return value ~= filter_value
    elseif operator == FilterOperator.CONTAINS then
        return value:find(filter_value, 1, true) ~= nil
    elseif operator == FilterOperator.NOT_CONTAINS then
        return value:find(filter_value, 1, true) == nil
    elseif operator == FilterOperator.STARTS_WITH then
        return value:sub(1, #filter_value) == filter_value
    elseif operator == FilterOperator.ENDS_WITH then
        return value:sub(-#filter_value) == filter_value
    elseif operator == FilterOperator.GREATER_THAN then
        return value > filter_value
    elseif operator == FilterOperator.LESS_THAN then
        return value < filter_value
    elseif operator == FilterOperator.IN then
        if type(filter_value) == "table" then
            for _, v in ipairs(filter_value) do
                if value == v then return true end
            end
        end
        return false
    elseif operator == FilterOperator.NOT_IN then
        if type(filter_value) == "table" then
            for _, v in ipairs(filter_value) do
                if value == v then return false end
            end
        end
        return true
    end
    return false
end

local function apply_filters(mails, filters)
    if not filters or #filters == 0 then return mails end
    local result = {}
    for _, mail in ipairs(mails) do
        local matches = true
        for _, filter in ipairs(filters) do
            local field_value = mail[filter.field]
            if field_value == nil then
                matches = false
                break
            end
            local match_ok = match_filter(field_value, filter.operator, filter.value)
            if filter.negate then match_ok = not match_ok end
            if not match_ok then
                matches = false
                break
            end
        end
        if matches then table.insert(result, mail) end
    end
    return result
end

-- ============================================================================
-- Filter Factories / 过滤器工厂
-- ============================================================================
local function date_range_filter(start_date, end_date)
    return {
        field = "timestamp",
        operator = FilterOperator.BETWEEN,
        value = {start_date, end_date}
    }
end

local function sender_filter(sender, negate)
    return {
        field = "from",
        operator = FilterOperator.CONTAINS,
        value = sender,
        negate = negate or false
    }
end

local function subject_filter(keyword, negate)
    return {
        field = "subject",
        operator = FilterOperator.CONTAINS,
        value = keyword,
        negate = negate or false
    }
end

-- ============================================================================
-- Export with Filters / 带过滤的导出
-- ============================================================================
local function export_with_filters(user_id, mails, filters, format, options)
    if not state.initialized then return nil, "Export module not initialized" end
    local filtered_mails = apply_filters(mails, filters)
    if #filtered_mails == 0 then
        return nil, "No mails match the filters"
    end
    if #filtered_mails > config.max_batch_size then
        return nil, "Filtered result exceeds maximum batch size (" .. config.max_batch_size .. ")"
    end
    local task_id = mail_export_tasks.create_export_task(user_id, filtered_mails, format, options)
    if not task_id then return nil, "Failed to create export task" end
    local exec_ok, result = mail_export_tasks.execute_task(task_id)
    if not exec_ok then return nil, result end
    return task_id, result
end

local function export_by_date_range(user_id, mails, start_date, end_date, format, options)
    local filter = date_range_filter(start_date, end_date)
    return export_with_filters(user_id, mails, {filter}, format, options)
end

local function export_by_sender(user_id, mails, sender, format, options)
    local filter = sender_filter(sender)
    return export_with_filters(user_id, mails, {filter}, format, options)
end

local function export_by_subject(user_id, mails, keyword, format, options)
    local filter = subject_filter(keyword)
    return export_with_filters(user_id, mails, {filter}, format, options)
end

-- ============================================================================
-- Format Conversion / 格式转换
-- ============================================================================
local function convert_format(source_path, target_format)
    local source_file = io.open(source_path, "r")
    if not source_file then return nil, "Cannot open source file" end
    local content = source_file:read("*all")
    source_file:close()
    local source_format
    if source_path:match("%.json$") then
        source_format = ExportFormat.JSON
    elseif source_path:match("%.eml$") then
        source_format = ExportFormat.EML
    elseif source_path:match("%.html?$") then
        source_format = ExportFormat.HTML
    elseif source_path:match("%.txt$") then
        source_format = ExportFormat.TXT
    else
        source_format = ExportFormat.JSON
    end
    local converted_content = content
    if source_format == ExportFormat.JSON then
        converted_content = content
    end
    local basename = source_path:match("([^/\\]+)%.[^.]+$") or "converted"
    local target_filename = basename .. "." .. target_format
    local target_path = config.storage_path .. SEP .. target_filename
    local target_file = io.open(target_path, "w")
    if not target_file then return nil, "Cannot create target file" end
    target_file:write(converted_content)
    target_file:close()
    return target_path
end

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    match_filter = match_filter,
    apply_filters = apply_filters,
    date_range_filter = date_range_filter,
    sender_filter = sender_filter,
    subject_filter = subject_filter,
    export_with_filters = export_with_filters,
    export_by_date_range = export_by_date_range,
    export_by_sender = export_by_sender,
    export_by_subject = export_by_subject,
    convert_format = convert_format
}

return _M
