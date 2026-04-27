--[[
    Mail Export Tasks - Task Management
    邮件导出任务 - 任务管理
    Provides export task creation, execution, and management.
    提供导出任务的创建、执行和管理。
]]
-- ============================================================================
-- Load dependencies / 加载依赖
-- ============================================================================
local constants = require("xiyuan.core.mail_export.mail_export_constants")
local utils = require("xiyuan.core.mail_export.mail_export_utils")
local mail_export_formats = require("xiyuan.core.mail_export.mail_export_formats")

local ExportFormat = constants.ExportFormat
local ExportStatus = constants.ExportStatus
local config = {}
for k, v in pairs(constants.default_config) do
    config[k] = v
end
local state = constants.state
local SEP = constants.SEP
local deep_copy = utils.deep_copy
local generate_task_id = utils.generate_task_id
local generate_file_id = utils.generate_file_id
local format_date = utils.format_date
local sanitize_filename = utils.sanitize_filename

-- ============================================================================
-- Task Creation / 任务创建
-- ============================================================================
local function create_export_task(user_id, mails, format, options)
    if not state.initialized then return nil end
    local task_id = generate_task_id()
    local task = {
        task_id = task_id,
        user_id = user_id,
        status = ExportStatus.PENDING,
        format = format or config.default_format,
        options = deep_copy(options or {}),
        mails = deep_copy(mails),
        total = #mails,
        processed = 0,
        failed = 0,
        created_at = os.time(),
        started_at = nil,
        completed_at = nil,
        error = nil,
        output_file = nil,
        progress = 0
    }
    state.export_tasks[task_id] = task
    table.insert(state.task_queue, task_id)
    return task_id
end

local function get_task(task_id)
    return state.export_tasks[task_id]
end

local function get_task_progress(task_id)
    local task = state.export_tasks[task_id]
    if not task then return 0, 0, 0 end
    local progress = 0
    if task.total > 0 then
        progress = ((task.processed // task.total) * 100)
    end
    return progress, task.processed, task.total
end

local function cancel_task(task_id)
    local task = state.export_tasks[task_id]
    if not task then return false end
    if task.status == ExportStatus.COMPLETED or
       task.status == ExportStatus.FAILED or
       task.status == ExportStatus.CANCELLED then
        return false
    end
    task.status = ExportStatus.CANCELLED
    task.completed_at = os.time()
    for i, tid in ipairs(state.task_queue) do
        if tid == task_id then
            table.remove(state.task_queue, i)
            break
        end
    end
    return true
end

local function list_tasks(user_id, status)
    local tasks = {}
    for task_id, task in pairs(state.export_tasks) do
        if task.user_id == user_id then
            if not status or task.status == status then
                table.insert(tasks, {
                    task_id = task_id,
                    status = task.status,
                    format = task.format,
                    total = task.total,
                    processed = task.processed,
                    failed = task.failed,
                    progress = task.progress,
                    created_at = task.created_at,
                    completed_at = task.completed_at,
                    output_file = task.output_file
                })
            end
        end
    end
    table.sort(tasks, function(a, b) return a.created_at > b.created_at end)
    return tasks
end

local function delete_task(task_id)
    local task = state.export_tasks[task_id]
    if not task then return false end
    if task.status == ExportStatus.RUNNING then return false end
    state.export_tasks[task_id] = nil
    return true
end

local function clear_old_tasks(older_than)
    local cutoff = os.time() - (older_than or 86400 * 7)
    local cleared = 0
    for task_id, task in pairs(state.export_tasks) do
        if task.completed_at and task.completed_at < cutoff then
            state.export_tasks[task_id] = nil
            cleared = cleared + 1
        end
    end
    return cleared
end

-- ============================================================================
-- Task Execution / 任务执行
-- ============================================================================
local function prepare_export(task)
    if not task then return nil, "Task not found" end
    if task.status ~= ExportStatus.PENDING then return nil, "Task is not pending" end
    task.status = ExportStatus.RUNNING
    task.started_at = os.time()
    return {
        format = task.format,
        mails = task.mails,
        options = task.options,
        task = task
    }
end

local function get_batch_config(format)
    local initial_content = ""
    local separator = ""
    local file_extension = format
    if format == ExportFormat.JSON then
        initial_content = "["
        separator = ",\n"
        file_extension = "json"
    elseif format == ExportFormat.CSV then
        initial_content = "message_id,from,to,cc,subject,date,body,has_html,attachment_count"
        separator = "\n"
        file_extension = "csv"
    elseif format == ExportFormat.MBOX then
        initial_content = "From nobody " .. format_date(os.time(), "%a %b %d %H:%M:%S %Y")
        separator = "\n"
        file_extension = "mbox"
    end
    return initial_content, separator, file_extension
end

local function convert_mail_to_format(mail, format)
    if format == ExportFormat.EML then
        return mail_export_formats.to_eml(mail)
    elseif format == ExportFormat.JSON then
        return mail_export_formats.to_json(mail)
    elseif format == ExportFormat.HTML then
        return mail_export_formats.to_html(mail)
    elseif format == ExportFormat.TXT then
        return mail_export_formats.to_txt(mail)
    elseif format == ExportFormat.CSV then
        return mail_export_formats.to_csv_row(mail)
    elseif format == ExportFormat.MBOX then
        return "From " .. (mail.from or "unknown") .. " " ..
            format_date(mail.timestamp or os.time(), "%a %b %d %H:%M:%S %Y") .. "\n" ..
            mail_export_formats.to_eml(mail)
    else
        return mail_export_formats.to_txt(mail)
    end
end

local function fetch_and_process_emails(task_id, prepared)
    local format = prepared.format
    local mails = prepared.mails
    local task = prepared.task
    local initial_content, separator, _ = get_batch_config(format)
    local temp_content = {initial_content}
    for i, mail in ipairs(mails) do
        local current_task = state.export_tasks[task_id]
        if current_task and current_task.status == ExportStatus.CANCELLED then
            return nil, false, "Task cancelled"
        end
        local content = convert_mail_to_format(mail, format)
        if content then
            if separator ~= "" and i > 1 then
                table.insert(temp_content, separator)
            end
            table.insert(temp_content, content)
            task.processed = task.processed + 1
        else
            task.failed = task.failed + 1
        end
        task.progress = ((task.processed // task.total) * 100)
    end
    if format == ExportFormat.JSON then
        table.insert(temp_content, "]")
    end
    return temp_content, true, nil
end

local function write_export_output(content_parts, format, options, task)
    local _, _, file_extension = get_batch_config(format)
    local filename
    if format == ExportFormat.JSON or format == ExportFormat.CSV or format == ExportFormat.MBOX then
        filename = "batch_export_" .. generate_file_id() .. "." .. file_extension
    else
        filename = "export_" .. generate_file_id() .. "." .. file_extension
    end
    local filepath
    if options and options.output_path then
        filepath = options.output_path .. SEP .. filename
    else
        filepath = config.storage_path .. SEP .. filename
    end
    local file, err = io.open(filepath, "w")
    if not file then
        task.status = ExportStatus.FAILED
        task.error = "Cannot create output file: " .. (err or "unknown")
        task.completed_at = os.time()
        return nil, task.error
    end
    file:write(table.concat(content_parts, ""))
    file:close()
    return filepath, nil
end

local function finalize_export(task, output_path)
    task.status = ExportStatus.COMPLETED
    task.completed_at = os.time()
    task.output_file = output_path
    task.progress = 100
    return true, output_path
end

local function execute_task(task_id)
    local prepared, prep_err = prepare_export(state.export_tasks[task_id])
    if not prepared then return false, prep_err end
    local content_parts, success, process_err = fetch_and_process_emails(task_id, prepared)
    if not success then return false, process_err end
    local output_path, write_err = write_export_output(
        content_parts, prepared.format, prepared.options, prepared.task)
    if not output_path then return false, write_err end
    return finalize_export(prepared.task, output_path)
end

-- ============================================================================
-- Single Export / 单封导出
-- ============================================================================
local function export_single(mail, format, options)
    if not state.initialized then return nil, "Export module not initialized" end
    if not mail then return nil, "Mail data is required" end
    format = format or config.default_format
    options = options or {}
    local content, extension
    if format == ExportFormat.EML then
        content = mail_export_formats.to_eml(mail)
        extension = "eml"
    elseif format == ExportFormat.JSON then
        content = mail_export_formats.to_json(mail)
        extension = "json"
    elseif format == ExportFormat.HTML then
        content = mail_export_formats.to_html(mail)
        extension = "html"
    elseif format == ExportFormat.TXT then
        content = mail_export_formats.to_txt(mail)
        extension = "txt"
    else
        return nil, "Unsupported format: " .. format
    end
    local subject = mail.subject or "untitled"
    subject = sanitize_filename(subject)
    local filename = subject .. "_" .. generate_file_id() .. "." .. extension
    local filepath
    if options.output_path then
        filepath = options.output_path .. SEP .. filename
    else
        filepath = config.storage_path .. SEP .. filename
    end
    local file, err = io.open(filepath, "w")
    if not file then return nil, "Cannot create file: " .. (err or "unknown error") end
    file:write(content)
    file:close()
    return filepath
end

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    create_export_task = create_export_task,
    get_task = get_task,
    get_task_progress = get_task_progress,
    cancel_task = cancel_task,
    list_tasks = list_tasks,
    delete_task = delete_task,
    clear_old_tasks = clear_old_tasks,
    execute_task = execute_task,
    export_single = export_single
}

return _M
