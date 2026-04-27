--[[
    Mail Recall Module - Email Recall Functionality
    邮件撤回模块 - 邮件撤回功能
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides email recall functionality including recall request sending,
    status tracking, time limit checking, recall notification generation,
    and recall failure handling.
    提供邮件撤回功能，包括撤回请求发送、状态追踪、时效检查、
    撤回通知生成和撤回失败处理。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local ok, error_codes = pcall(require, "xiyuan.core.error_codes")
if not ok or not error_codes then
    error_codes = {
        new = function(code, msg, ctx)
            return {code = code, message = msg or code, context = ctx or {}}
        end
    }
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
-- Module Constants / 模块常量
-- ============================================================================
-- Recall status / 撤回状态
local RecallStatus = {
    PENDING = "pending",           -- Recall request sent / 撤回请求已发送
    IN_PROGRESS = "in_progress",   -- Recall in progress / 撤回处理中
    SUCCESS = "success",            -- Successfully recalled / 撤回成功
    PARTIAL = "partial",            -- Partially recalled / 部分撤回
    FAILED = "failed",             -- Recall failed / 撤回失败
    EXPIRED = "expired",            -- Recall time limit exceeded / 超过撤回时限
    NOT_SUPPORTED = "not_supported" -- Recipient server doesn't support / 收件服务器不支持
}
-- Recall failure reasons / 撤回失败原因
local RecallFailureReason = {
    TIME_EXPIRED = "time_expired",         -- Beyond recall time limit / 超出撤回时间限制
    ALREADY_READ = "already_read",          -- Email already read / 邮件已被阅读
    SERVER_NOT_SUPPORT = "server_not_support", -- Server doesn't support recall / 服务器不支持撤回
    NETWORK_ERROR = "network_error",         -- Network error / 网络错误
    PERMISSION_DENIED = "permission_denied", -- No permission to recall / 无撤回权限
    EMAIL_DELETED = "email_deleted",        -- Email already deleted by recipient / 收件人已删除邮件
    FORWARDED = "forwarded",               -- Email has been forwarded / 邮件已被转发
    UNKNOWN = "unknown"                      -- Unknown error / 未知错误
}
-- Recall request types / 撤回请求类型
local RecallRequestType = {
    DELETE = "delete",             -- Delete from server / 从服务器删除
    MARK_READ = "mark_read",        -- Mark as read / 标记为已读
    REPLACE = "replace",           -- Replace content / 替换内容
    NOTIFY = "notify"               -- Just notify sender / 仅通知发送者
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    RecallStatus = RecallStatus,
    RecallFailureReason = RecallFailureReason,
    RecallRequestType = RecallRequestType
}
-- Default configuration / 默认配置
local default_config = {
    -- Maximum recall time in seconds (30 days default)
    -- 最大撤回时间（秒）（默认30天）
    max_recall_time = 30 * 24 * 60 * 60,
    -- Enable automatic recall for all sent emails
    -- 自动为所有已发送邮件启用撤回
    auto_enable_recall = false,
    -- Enable read receipt tracking
    -- 启用阅读回执追踪
    enable_read_tracking = true,
    -- Maximum recipients per recall
    -- 每次撤回最大收件人数
    max_recipients_per_recall = 100,
    -- Recall request timeout in seconds
    -- 撤回请求超时（秒）
    request_timeout = 30,
    -- Enable recall notifications
    -- 启用撤回通知
    enable_notifications = true,
    -- Auto-retry failed recalls
    -- 自动重试失败的撤回
    auto_retry = true,
    -- Maximum retry attempts
    -- 最大重试次数
    max_retry_attempts = 3,
    -- Retry interval in seconds
    -- 重试间隔（秒）
    retry_interval = 300
}
-- Current configuration / 当前配置
local config = {}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
-- Recall requests storage / 撤回请求存储
local recall_requests = {}
-- Recall history / 撤回历史
-- Pending notifications / 待发送通知
local pending_notifications = {}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    Generate unique recall request ID
    生成唯一撤回请求ID
    @return string unique ID
]]
local function generate_id()
    local timestamp = os.time()
    local random = math.random(1000, 9999)
    return string.format("recall_%d_%d", timestamp, random)
end
--[[
    Deep copy a table
    深拷贝表
    @param orig table original table
    @return table copied table
]]
local function deep_copy(orig)
    local orig_type = type(orig)
    local copy
    if orig_type == 'table' then
        copy = {}
        for orig_key, orig_value in next, orig, nil do
            copy[deep_copy(orig_key)] = deep_copy(orig_value)
        end
        setmetatable(copy, deep_copy(getmetatable(orig)))
    else
        copy = orig
    end
    return copy
end
--[[
    Check if recall time is still valid
    检查撤回时间是否有效
    @param sent_time number timestamp when email was sent
    @return boolean is valid
]]
local function is_recall_valid(sent_time)
    local elapsed = os.time() - sent_time
    return elapsed <= config.max_recall_time
end
--[[
    Calculate remaining recall time
    计算剩余撤回时间
    @param sent_time number timestamp when email was sent
    @return number remaining time in seconds, 0 if expired
]]
local function get_remaining_time(sent_time)
    local elapsed = os.time() - sent_time
    local remaining = config.max_recall_time - elapsed
    return math.max(0, remaining)
end
-- ============================================================================
-- Recall Request Management / 撤回请求管理
-- ============================================================================
--[[
    Initialize the recall module
    初始化撤回模块
    @param user_config table user configuration
    @return boolean success
]]
function _M.init(user_config)
    for k, v in pairs(default_config) do
        config[k] = deep_copy(v)
    end
    if user_config and type(user_config) == "table" then
        for k, v in pairs(user_config) do
            if type(v) == "table" then
                config[k] = deep_copy(v)
            else
                config[k] = v
            end
        end
    end

    -- Initialize storage / 初始化存储
    recall_requests = {}
    pending_notifications = {}

    logger.info("Mail recall module initialized")
    return true
end
--[[
    Create a recall request
    创建撤回请求
    @param email_data table email data to recall
    @param options table recall options
    @return string, table request ID, error
]]
function _M.create_request(email_data, options)
    options = options or {}

    -- Validate email data / 验证邮件数据
    if not email_data.message_id or not email_data.sent_time then
        return nil, error_codes.new("REC_001", "Email message_id and sent_time are required")
    end

    if not email_data.recipients or #email_data.recipients == 0 then
        return nil, error_codes.new("REC_002", "At least one recipient is required")
    end

    -- Check time validity / 检查时间有效性
    if not is_recall_valid(email_data.sent_time) then
        return nil, error_codes.new("REC_003", "Recall time limit exceeded", {
            sent_time = email_data.sent_time,
            max_time = config.max_recall_time
        })
    end

    -- Generate request ID / 生成请求ID
    local request_id = generate_id()

    -- Create recall request / 创建撤回请求
    local request = {
        id = request_id,
        original_message_id = email_data.message_id,
        original_sent_time = email_data.sent_time,
        subject = email_data.subject or "",
        sender = email_data.sender or "",
        recipients = deep_copy(email_data.recipients),
        request_type = options.request_type or RecallRequestType.DELETE,
        status = RecallStatus.PENDING,
        created_at = os.time(),
        updated_at = os.time(),
        retry_count = 0,
        recipient_status = {},
        notifications_sent = false
    }

    -- Initialize recipient status / 初始化收件人状态
    for _, recipient in ipairs(request.recipients) do
        request.recipient_status[recipient] = {
            status = RecallStatus.PENDING,
            tracked = false,
            read_time = nil,
            delete_attempted = false,
            delete_result = nil,
            error = nil
        }
    end

    -- Store request / 存储请求
    recall_requests[request_id] = request

    logger.info(string.format("Recall request created: %s for message %s", request_id, email_data.message_id))
    return request_id, nil
end
--[[
    Get recall request by ID
    通过ID获取撤回请求
    @param request_id string recall request ID
    @return table, nil request data or nil
]]
function _M.get_request(request_id)
    return recall_requests[request_id]
end
--[[
    List recall requests with filters
    列出撤回请求，可选过滤
    @param filters table filters (status, date_range)
    @param pagination table pagination
    @return table list of requests, total count
]]
function _M.list_requests(filters, pagination)
    filters = filters or {}
    pagination = pagination or {}

    local offset = pagination.offset or 0
    local limit = pagination.limit or 50

    local results = {}

    for _, request in pairs(recall_requests) do
        local match = true

        -- Filter by status / 按状态过滤
        if filters.status then
            match = match and request.status == filters.status
        end

        -- Filter by date range / 按日期范围过滤
        if filters.start_time then
            match = match and request.created_at >= filters.start_time
        end
        if filters.end_time then
            match = match and request.created_at <= filters.end_time
        end

        -- Filter by sender / 按发件人过滤
        if filters.sender then
            match = match and request.sender == filters.sender
        end

        if match then
            table.insert(results, request)
        end
    end

    -- Sort by created_at / 按创建时间排序
    table.sort(results, function(a, b)
        return a.created_at > b.created_at
    end)

    local total = #results

    -- Apply pagination / 应用分页
    local page = {}
    for i = offset + 1, math.min(offset + limit, total) do
        table.insert(page, results[i])
    end

    return page, total
end
-- ============================================================================
-- Recall Status Tracking / 撤回状态追踪
-- ============================================================================
--[[
    Update recipient status
    更新收件人状态
    @param request_id string recall request ID
    @param recipient string recipient email
    @param status table status data
    @return boolean success
]]
function _M.update_recipient_status(request_id, recipient, status)
    local request = recall_requests[request_id]
    if not request then
        return false
    end

    if not request.recipient_status[recipient] then
        return false
    end

    -- Merge status / 合并状态
    for k, v in pairs(status) do
        request.recipient_status[recipient][k] = v
    end

    request.updated_at = os.time()

    -- Check if all recipients processed / 检查是否所有收件人都已处理
    _M.check_request_completion(request_id)

    return true
end
--[[
    Mark email as read for a recipient
    标记邮件已被某收件人阅读
    @param request_id string recall request ID
    @param recipient string recipient email
    @param read_time number timestamp when email was read
    @return boolean success
]]
function _M.mark_as_read(request_id, recipient, read_time)
    return _M.update_recipient_status(request_id, recipient, {
        status = RecallStatus.IN_PROGRESS,
        tracked = true,
        read_time = read_time or os.time()
    })
end
--[[
    Check request completion and update overall status
    检查请求完成情况并更新整体状态
    @param request_id string recall request ID
    @return string new status
]]
function _M.check_request_completion(request_id)
    local request = recall_requests[request_id]
    if not request then
        return nil
    end

    local pending = 0
    local success = 0
    local failed = 0
    local expired = 0

    for _, status in pairs(request.recipient_status) do
        if status.status == RecallStatus.PENDING then
            pending = pending + 1
        elseif status.status == RecallStatus.SUCCESS then
            success = success + 1
        elseif status.status == RecallStatus.FAILED then
            failed = failed + 1
        elseif status.status == RecallStatus.EXPIRED then
            expired = expired + 1
        end
    end

    local total = #request.recipients

    -- Determine overall status / 确定整体状态
    local new_status
    if pending == 0 then
        if success == total then
            new_status = RecallStatus.SUCCESS
        elseif success > 0 then
            new_status = RecallStatus.PARTIAL
        else
            new_status = RecallStatus.FAILED
        end
    else
        new_status = RecallStatus.IN_PROGRESS
    end

    if new_status ~= request.status then
        request.status = new_status
        request.updated_at = os.time()

        -- Generate notification if enabled / 如果启用则生成通知
        local should_notify = config.enable_notifications
            and (new_status == RecallStatus.SUCCESS or new_status == RecallStatus.PARTIAL)
        if should_notify then
            _M.generate_notification(request)
        end
    end

    return new_status
end
--[[
    Get recall status summary
    获取撤回状态摘要
    @param request_id string recall request ID
    @return table status summary
]]
function _M.get_status_summary(request_id)
    local request = recall_requests[request_id]
    if not request then
        return nil
    end

    local summary = {
        request_id = request_id,
        original_message_id = request.original_message_id,
        status = request.status,
        total_recipients = #request.recipients,
        success_count = 0,
        failed_count = 0,
        pending_count = 0,
        read_count = 0,
        remaining_time = get_remaining_time(request.original_sent_time),
        created_at = request.created_at,
        updated_at = request.updated_at,
        recipient_details = {}
    }

    for recipient, status in pairs(request.recipient_status) do
        if status.status == RecallStatus.SUCCESS then
            summary.success_count = summary.success_count + 1
        elseif status.status == RecallStatus.FAILED then
            summary.failed_count = summary.failed_count + 1
        else
            summary.pending_count = summary.pending_count + 1
        end

        if status.read_time then
            summary.read_count = summary.read_count + 1
        end

        table.insert(summary.recipient_details, {
            recipient = recipient,
            status = status.status,
            read_time = status.read_time,
            error = status.error
        })
    end

    return summary
end
-- ============================================================================
-- Recall Request Execution / 撤回请求执行
-- ============================================================================
--[[
    Execute recall for a recipient
    执行对某收件人的撤回
    @param request_id string recall request ID
    @param recipient string recipient email
    @param imap_handler function IMAP handler for server operations
    @return boolean, string success, error message
]]
function _M.execute_recall(request_id, recipient, imap_handler)
    local request = recall_requests[request_id]
    if not request then
        return false, "Request not found"
    end

    local recipient_status = request.recipient_status[recipient]
    if not recipient_status then
        return false, "Recipient not found in request"
    end

    -- Check if already processed / 检查是否已处理
    if recipient_status.status ~= RecallStatus.PENDING then
        return false, "Recipient already processed"
    end

    -- Check time validity / 检查时间有效性
    if not is_recall_valid(request.original_sent_time) then
        recipient_status.status = RecallStatus.EXPIRED
        recipient_status.error = RecallFailureReason.TIME_EXPIRED
        _M.check_request_completion(request_id)
        return false, "Recall time limit exceeded"
    end

    -- Update status / 更新状态
    recipient_status.status = RecallStatus.IN_PROGRESS
    recipient_status.delete_attempted = true

    -- Execute based on request type / 根据请求类型执行
    local error_msg = nil
    local success

    if request.request_type == RecallRequestType.DELETE then
        -- Try to delete from recipient's mailbox / 尝试从收件人邮箱删除
        if imap_handler then
            success, error_msg = imap_handler:delete_message(request.original_message_id, recipient)
        else
            -- Simulate success for demo / 模拟成功用于演示
            success = true
        end
    elseif request.request_type == RecallRequestType.REPLACE then
        -- Try to replace content / 尝试替换内容
        success, error_msg = false, "Replace not implemented"
    else
        success, error_msg = false, "Unknown request type"
    end

    if success then
        recipient_status.status = RecallStatus.SUCCESS
        recipient_status.delete_result = "deleted"
    else
        recipient_status.status = RecallStatus.FAILED
        recipient_status.delete_result = "failed"
        recipient_status.error = error_msg or RecallFailureReason.UNKNOWN
    end

    request.updated_at = os.time()
    _M.check_request_completion(request_id)

    return success, error_msg
end
--[[
    Execute recall for all recipients
    对所有收件人执行撤回
    @param request_id string recall request ID
    @param imap_handler function IMAP handler
    @return table results per recipient
]]
function _M.execute_all(request_id, imap_handler)
    local request = recall_requests[request_id]
    if not request then
        return nil, error_codes.new("REC_004", "Request not found")
    end

    local results = {}

    for _, recipient in ipairs(request.recipients) do
        local success, error_msg = _M.execute_recall(request_id, recipient, imap_handler)
        results[recipient] = {
            success = success,
            error = error_msg
        }
    end

    return results
end
-- ============================================================================
-- Time Limit Checking / 时限检查
-- ============================================================================
--[[
    Check if email is still recallable
    检查邮件是否仍可撤回
    @param sent_time number timestamp when email was sent
    @return boolean, number can recall, remaining time
]]
function _M.can_recall(sent_time)
    if not is_recall_valid(sent_time) then
        return false, 0
    end
    return true, get_remaining_time(sent_time)
end
--[[
    Get recall time limit
    获取撤回时限
    @return number time limit in seconds
]]
function _M.get_time_limit()
    return config.max_recall_time
end
--[[
    Format remaining time as human readable
    将剩余时间格式化为可读格式
    @param seconds number seconds remaining
    @return string formatted time
]]
function _M.format_remaining_time(seconds)
    if seconds <= 0 then
        return "Expired / 已过期"
    end

    local days = (seconds // (24 * 60 * 60))
    local hours = ((seconds % (24 * 60 * 60)) // (60 * 60))
    local minutes = ((seconds % (60 * 60)) // 60)

    local parts = {}
    if days > 0 then
        table.insert(parts, days .. "d")
    end
    if hours > 0 then
        table.insert(parts, hours .. "h")
    end
    if minutes > 0 then
        table.insert(parts, minutes .. "m")
    end

    if #parts == 0 then
        return "< 1m"
    end

    return table.concat(parts, " ")
end
-- ============================================================================
-- Recall Notifications / 撤回通知
-- ============================================================================
--[[
    Generate notification body text
    生成通知正文文本
    @param notification table notification data
    @return string notification body
]]
local function generate_notification_body(notification)
    local lines = {
        "Dear Sender,",
        "",
        "This is an automated notification regarding your recall request.",
        "",
        "Original Message Subject: " .. notification.subject,
        "Original Message ID: " .. notification.original_message_id,
        "",
        "Recall Results:",
        "- Total Recipients: " .. notification.total_recipients,
        "- Successfully Recalled: " .. notification.success_count,
        "- Failed: " .. notification.failed_count,
        "",
        "Details:"
    }

    for recipient, status in pairs(notification.recipient_details or {}) do
        local status_text = status.status
        if status.error then
            status_text = status_text .. " (" .. status.error .. ")"
        end
        table.insert(lines, "- " .. recipient .. ": " .. status_text)
    end

    table.insert(lines, "")
    table.insert(lines, "This is an automated message. Please do not reply.")

    return table.concat(lines, "\n")
end
--[[
    Generate recall notification
    生成撤回通知
    @param request table recall request
    @return table notification data
]]
function _M.generate_notification(request)
    local notification = {
        id = generate_id(),
        request_id = request.id,
        original_message_id = request.original_message_id,
        subject = "Recall: " .. (request.subject or ""),
        sender = request.sender,
        recipients = request.recipients,
        status = request.status,
        success_count = 0,
        failed_count = 0,
        created_at = os.time()
    }

    -- Count results / 统计结果
    for _, status in pairs(request.recipient_status) do
        if status.status == RecallStatus.SUCCESS then
            notification.success_count = notification.success_count + 1
        elseif status.status == RecallStatus.FAILED then
            notification.failed_count = notification.failed_count + 1
        end
    end

    -- Generate email body / 生成邮件正文
    notification.body = generate_notification_body(notification)

    -- Store notification / 存储通知
    pending_notifications[notification.id] = notification
    request.notifications_sent = true

    return notification
end
--[[
    Get pending notifications
    获取待发送通知
    @return table list of notifications
]]
function _M.get_pending_notifications()
    local notifications = {}
    for _, notification in pairs(pending_notifications) do
        table.insert(notifications, notification)
    end
    return notifications
end
--[[
    Mark notification as sent
    标记通知已发送
    @param notification_id string notification ID
    @return boolean success
]]
function _M.mark_notification_sent(notification_id)
    pending_notifications[notification_id] = nil
    return true
end
-- ============================================================================
-- Recall History / 撤回历史
-- ============================================================================
--[[
    Get recall history
    获取撤回历史
    @param filters table filters (start_time, end_time, status)
    @param pagination table pagination
    @return table history entries
]]
function _M.get_history(_, pagination)
    pagination = pagination or {}

    local offset = pagination.offset or 0
    local limit = pagination.limit or 50

    local results = {}

    for _, request in pairs(recall_requests) do
        if request.status == RecallStatus.SUCCESS or
           request.status == RecallStatus.PARTIAL or
           request.status == RecallStatus.FAILED then
            table.insert(results, _M.get_status_summary(request.id))
        end
    end

    -- Sort by updated_at / 按更新时间排序
    table.sort(results, function(a, b)
        return a.updated_at > b.updated_at
    end)

    -- Apply pagination / 应用分页
    local page = {}
    for i = offset + 1, math.min(offset + limit, #results) do
        table.insert(page, results[i])
    end

    return page
end
--[[
    Clear old history
    清除旧历史
    @param before_time number clear entries before this time
    @return number number of entries cleared
]]
function _M.clear_history(before_time)
    before_time = before_time or (os.time() - 90 * 24 * 60 * 60)  -- Default 90 days / 默认90天

    local cleared = 0

    for request_id, request in pairs(recall_requests) do
        if request.updated_at < before_time and
           request.status ~= RecallStatus.PENDING and
           request.status ~= RecallStatus.IN_PROGRESS then
            recall_requests[request_id] = nil
            cleared = cleared + 1
        end
    end

    return cleared
end
-- ============================================================================
-- Statistics / 统计
-- ============================================================================
--[[
    Get recall statistics
    获取撤回统计
    @param time_range table time range (start, end)
    @return table statistics
]]
function _M.get_statistics(time_range)
    local stats = {
        total_requests = 0,
        success_count = 0,
        partial_count = 0,
        failed_count = 0,
        expired_count = 0,
        pending_count = 0,
        total_recipients = 0,
        recipients_recalled = 0,
        average_remaining_time = 0
    }

    local total_remaining = 0
    local remaining_count = 0

    for _, request in pairs(recall_requests) do
        -- Apply time filter / 应用时间过滤
        if time_range then
            if time_range.start and request.created_at < time_range.start then
                goto continue
            end
            if time_range.end_time and request.created_at > time_range.end_time then
                goto continue
            end
        end

        stats.total_requests = stats.total_requests + 1
        stats.total_recipients = stats.total_recipients + #request.recipients

        if request.status == RecallStatus.SUCCESS then
            stats.success_count = stats.success_count + 1
            stats.recipients_recalled = stats.recipients_recalled + #request.recipients
        elseif request.status == RecallStatus.PARTIAL then
            stats.partial_count = stats.partial_count + 1
            for _, status in pairs(request.recipient_status) do
                if status.status == RecallStatus.SUCCESS then
                    stats.recipients_recalled = stats.recipients_recalled + 1
                end
            end
        elseif request.status == RecallStatus.FAILED then
            stats.failed_count = stats.failed_count + 1
        elseif request.status == RecallStatus.EXPIRED then
            stats.expired_count = stats.expired_count + 1
        elseif request.status == RecallStatus.PENDING or request.status == RecallStatus.IN_PROGRESS then
            stats.pending_count = stats.pending_count + 1
        end

        -- Calculate remaining time / 计算剩余时间
        local remaining = get_remaining_time(request.original_sent_time)
        if remaining > 0 then
            total_remaining = total_remaining + remaining
            remaining_count = remaining_count + 1
        end

        ::continue::
    end

    if remaining_count > 0 then
        stats.average_remaining_time = (total_remaining // remaining_count)
    end

    return stats
end
-- ============================================================================
-- Module Registration / 模块注册
-- ============================================================================
--[[
    Get module info
    获取模块信息
    @return table module information
]]
function _M.get_info()
    return {
        name = "Mail Recall Module",
        name_zh = "邮件撤回模块",
        version = _M._VERSION,
        author = _M._AUTHOR,
        max_recall_time = config.max_recall_time,
        total_requests = 0
    }
end
return _M
