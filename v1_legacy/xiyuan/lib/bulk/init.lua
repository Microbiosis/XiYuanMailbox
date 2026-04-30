--[[
    批量邮件模块 / Bulk Mail Module

    支持邮件群发，避免被标记为垃圾邮件
    Support mass email sending while avoiding spam classification

    @module xiyuan.lib.bulk
    @version 1.0
]]

local _M = {}

-- 模块版本 / Module version
_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 常量定义 / Constants
--------------------------------------------------------------------------------

-- 发送状态 / Send Status
_M.STATUS = {
    PENDING = "pending",       -- 等待发送 / Waiting to send
    SENDING = "sending",       -- 正在发送 / Sending
    SENT = "sent",            -- 已发送 / Sent
    FAILED = "failed",        -- 发送失败 / Failed
    CANCELLED = "cancelled"   -- 已取消 / Cancelled
}

-- 批量发送模式 / Bulk Send Mode
_M.MODE = {
    IMMEDIATE = "immediate",   -- 立即发送 / Send immediately
    SCHEDULED = "scheduled",   -- 定时发送 / Scheduled send
    THROTTLED = "throttled"    -- 限流发送 / Throttled send
}

-- 反垃圾策略 / Anti-Spam Strategy
_M.ANTI_SPAM_STRATEGY = {
    SAFE = "safe",             -- 安全模式（慢速但稳妥）/ Safe mode (slow but reliable)
    BALANCED = "balanced",     -- 平衡模式 / Balanced
    FAST = "fast"             -- 快速模式（可能触发）/ Fast (may trigger)
}

-- 默认配置 / Default Configuration
_M.DEFAULT_CONFIG = {
    mode = _M.MODE.THROTTLED,
    strategy = _M.ANTI_SPAM_STRATEGY.BALANCED,
    batch_size = 10,           -- 每批发送数量 / Number per batch
    delay_between_batches = 30, -- 批次间隔（秒）/ Delay between batches (seconds)
    delay_between_emails = 3,   -- 邮件间隔（秒）/ Delay between emails (seconds)
    max_retries = 3,           -- 最大重试次数 / Max retries
    track_opens = true,        -- 追踪打开率 / Track open rate
    track_clicks = false,      -- 追踪点击率 / Track click rate
    personalize = true,        -- 个性化内容 / Personalize content
    use_different_subjects = true  -- 使用不同主题 / Use different subjects
}

--------------------------------------------------------------------------------
-- 批量发送任务 / Bulk Send Task
--------------------------------------------------------------------------------

-- 活跃任务列表 / Active task list
local tasks = {}

-- 任务 ID 生成器 / Task ID generator
local task_id_counter = 0

--[[
    生成任务 ID / Generate task ID
    @return string 任务ID / Task ID
]]
local function generate_task_id()
    task_id_counter = task_id_counter + 1
    return string.format("bulk_%d_%d", os.time(), task_id_counter)
end

--------------------------------------------------------------------------------
-- 工具函数 / Utility Functions
--------------------------------------------------------------------------------

--[[
    深度拷贝 / Deep copy
    @param obj object 源对象 / Source object
    @return object 拷贝对象 / Copied object
]]
local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return copy
end

--[[
    生成唯一追踪ID / Generate unique tracking ID
    @return string 追踪ID / Tracking ID
]]
local function generate_tracking_id()
    return string.format("trk_%s_%d", math.random(1000000, 9999999), os.time())
end

--[[
    格式化邮件地址 / Format email address
    @param email string 邮箱 / Email
    @param name string 名称 / Name
    @return string 格式化结果 / Formatted result
]]
local function format_email(email, name)
    if not email then
        return ""
    end
    if name and name ~= "" then
        return string.format("%s <%s>", name, email)
    end
    return email
end

--[[
    替换占位符 / Replace placeholders
    @param template string 模板 / Template
    @param recipient table 收件人信息 / Recipient info
    @return string 替换后内容 / Replaced content
]]
local function replace_placeholders(template, recipient)
    if not template then
        return ""
    end

    local result = template

    -- 通用占位符 / Common placeholders
    result = string.gsub(result, "{{name}}", recipient.name or recipient.email or "User")
    result = string.gsub(result, "{{first_name}}", recipient.first_name or (recipient.name and string.match(recipient.name, "^%S+")) or "User")
    result = string.gsub(result, "{{email}}", recipient.email or "")
    result = string.gsub(result, "{{company}}", recipient.company or "")

    -- 自定义占位符 / Custom placeholders
    if recipient.custom then
        for key, value in pairs(recipient.custom) do
            result = string.gsub(result, "{{" .. key .. "}}", value or "")
        end
    end

    return result
end

--[[
    生成邮件主题变体 / Generate subject variants
    @param base_subject string 基础主题 / Base subject
    @param count number 数量 / Count
    @return table 主题列表 / Subject list
]]
local function generate_subject_variants(base_subject, count)
    local variants = {}
    local prefixes = {
        "", "Hi", "Hello", "Greetings", "Good day",
        "您好", "你好", "亲爱的"
    }

    for i = 1, count do
        if i == 1 then
            table.insert(variants, base_subject)
        else
            local prefix = prefixes[math.random(1, #prefixes)]
            table.insert(variants, string.format("%s: %s", prefix, base_subject))
        end
    end

    return variants
end

--------------------------------------------------------------------------------
-- 批量任务管理 / Bulk Task Management
--------------------------------------------------------------------------------

--[[
    创建批量发送任务 / Create bulk send task
    @param options table 任务选项 / Task options
        - subject: string 主题 / Subject
        - body: string 正文 / Body
        - recipients: table 收件人列表 / Recipient list
            - {email, name, ...}
        - config: table 配置 / Configuration
    @return string 任务ID / Task ID
    @return string 错误信息 / Error message
]]
function _M.create_task(options)
    if not options then
        return nil, "Options required"
    end

    if not options.subject then
        return nil, "Subject required"
    end

    if not options.body then
        return nil, "Body required"
    end

    if not options.recipients or #options.recipients == 0 then
        return nil, "Recipients required"
    end

    -- 合并配置 / Merge configuration
    local config = deep_copy(_M.DEFAULT_CONFIG)
    if options.config then
        for k, v in pairs(options.config) do
            config[k] = v
        end
    end

    -- 生成主题变体 / Generate subject variants
    local subjects = options.subjects or
        generate_subject_variants(options.subject, #options.recipients)

    -- 构建任务 / Build task
    local task = {
        id = generate_task_id(),
        subject = options.subject,
        subjects = subjects,
        body_template = options.body,
        recipients = {},
        config = config,
        status = _M.STATUS.PENDING,
        progress = {
            total = #options.recipients,
            sent = 0,
            failed = 0,
            pending = #options.recipients
        },
        results = {
            sent = {},
            failed = {}
        },
        created_at = os.time(),
        started_at = nil,
        completed_at = nil,
        tracking = {}
    }

    -- 处理收件人 / Process recipients
    for i, recipient in ipairs(options.recipients) do
        if recipient.email then
            local processed = deep_copy(recipient)
            processed.tracking_id = generate_tracking_id()
            processed.subject = config.use_different_subjects and
                subjects[math.random(1, #subjects)] or options.subject

            -- 个性化内容 / Personalize content
            if config.personalize then
                processed.body = replace_placeholders(options.body, recipient)
            else
                processed.body = options.body
            end

            table.insert(task.recipients, processed)
        end
    end

    -- 保存任务 / Save task
    tasks[task.id] = task

    return task.id
end

--[[
    获取任务状态 / Get task status
    @param task_id string 任务ID / Task ID
    @return table, nil 任务状态或 nil / Task status or nil
]]
function _M.get_task(task_id)
    return tasks[task_id]
end

--[[
    获取所有任务 / Get all tasks
    @param options table 查询选项 / Query options
        - status: string 按状态筛选 / Filter by status
    @return table 任务列表 / Task list
]]
function _M.get_all_tasks(options)
    options = options or {}
    local result = {}

    for _, task in pairs(tasks) do
        local include = true
        if options.status and task.status ~= options.status then
            include = false
        end
        if include then
            table.insert(result, deep_copy(task))
        end
    end

    -- 按创建时间排序 / Sort by creation time
    table.sort(result, function(a, b)
        return a.created_at > b.created_at
    end)

    return result
end

--[[
    取消任务 / Cancel task
    @param task_id string 任务ID / Task ID
    @return boolean 是否成功 / Success
]]
function _M.cancel_task(task_id)
    local task = tasks[task_id]
    if not task then
        return false
    end

    if task.status == _M.STATUS.SENT or task.status == _M.STATUS.CANCELLED then
        return false
    end

    task.status = _M.STATUS.CANCELLED
    task.completed_at = os.time()

    return true
end

--[[
    删除任务 / Delete task
    @param task_id string 任务ID / Task ID
    @return boolean 是否成功 / Success
]]
function _M.delete_task(task_id)
    if tasks[task_id] then
        tasks[task_id] = nil
        return true
    end
    return false
end

--------------------------------------------------------------------------------
-- 邮件发送 / Email Sending
--------------------------------------------------------------------------------

--[[
    准备发送邮件 / Prepare email for sending
    @param task table 任务 / Task
    @param recipient table 收件人 / Recipient
    @return table 邮件数据 / Email data
]]
local function prepare_email(task, recipient)
    local email = {
        to = format_email(recipient.email, recipient.name),
        subject = recipient.subject or task.subject,
        body = recipient.body or task.body_template,
        headers = {}
    }

    -- 添加追踪像素 / Add tracking pixel
    if task.config.track_opens and recipient.tracking_id then
        local tracking_pixel = string.format(
            '<img src="https://track.example.com/open/%s" width="1" height="1" />',
            recipient.tracking_id
        )
        email.body = email.body .. tracking_pixel
    end

    -- 添加追踪链接 / Add tracking links
    if task.config.track_clicks and recipient.tracking_id then
        -- 替换链接添加追踪 / Replace links with tracking
        email.body = string.gsub(email.body,
            'href="(.-)"',
            string.format('href="https://track.example.com/click/%s/$1"', recipient.tracking_id))
    end

    -- 添加退订链接 / Add unsubscribe link
    email.body = email.body .. string.format(
        '<p><a href="https://track.example.com/unsub/%s">退订</a></p>',
        recipient.tracking_id)
    email.headers["List-Unsubscribe"] = string.format(
        "<https://track.example.com/unsub/%s>", recipient.tracking_id)

    return email
end

--[[
    发送单封邮件 / Send single email
    @param smtp_client table SMTP客户端 / SMTP client
    @param task table 任务 / Task
    @param recipient table 收件人 / Recipient
    @return boolean 是否成功 / Success
    @return string 错误信息 / Error message
]]
local function send_single_email(smtp_client, task, recipient)
    local email = prepare_email(task, recipient)

    -- 实际发送逻辑由 SMTP 模块处理 / Actual sending handled by SMTP module
    local success, err = smtp_client:send(email)

    if success then
        table.insert(task.results.sent, {
            email = recipient.email,
            tracking_id = recipient.tracking_id,
            sent_at = os.time()
        })
        task.progress.sent = task.progress.sent + 1
    else
        table.insert(task.results.failed, {
            email = recipient.email,
            error = err,
            failed_at = os.time()
        })
        task.progress.failed = task.progress.failed + 1
    end

    task.progress.pending = task.progress.total - task.progress.sent - task.progress.failed

    return success, err
end

--[[
    执行批量发送 / Execute bulk sending
    @param task_id string 任务ID / Task ID
    @param smtp_client table SMTP客户端 / SMTP client
    @param callback function 进度回调 / Progress callback
    @return boolean 是否成功 / Success
    @return string 错误信息 / Error message
]]
function _M.execute_task(task_id, smtp_client, callback)
    local task = tasks[task_id]
    if not task then
        return false, "Task not found"
    end

    if task.status ~= _M.STATUS.PENDING then
        return false, "Task cannot be executed in current state"
    end

    task.status = _M.STATUS.SENDING
    task.started_at = os.time()

    local config = task.config
    local batch_size = config.batch_size or 10
    local delay_between = config.delay_between_emails or 3

    -- 分批发送 / Send in batches
    for i = 1, #task.recipients, batch_size do
        -- 检查是否取消 / Check if cancelled
        if task.status == _M.STATUS.CANCELLED then
            break
        end

        local batch_end = math.min(i + batch_size - 1, #task.recipients)

        for j = i, batch_end do
            local recipient = task.recipients[j]
            local success, err = send_single_email(smtp_client, task, recipient)

            -- 调用进度回调 / Call progress callback
            if callback then
                callback({
                    task_id = task_id,
                    current = task.progress.sent + task.progress.failed,
                    total = task.progress.total,
                    success = success,
                    email = recipient.email,
                    error = err
                })
            end

            -- 邮件间隔 / Email delay
            if j < batch_end then
                -- sleep(delay_between)
            end
        end

        -- 批次间隔 / Batch delay
        if batch_end < #task.recipients then
            -- sleep(config.delay_between_batches)
        end
    end

    -- 更新任务状态 / Update task status
    if task.status ~= _M.STATUS.CANCELLED then
        task.status = _M.STATUS.SENT
        task.completed_at = os.time()
    end

    return true
end

--------------------------------------------------------------------------------
-- 统计与报告 / Statistics & Reporting
--------------------------------------------------------------------------------

--[[
    获取任务统计 / Get task statistics
    @param task_id string 任务ID / Task ID
    @return table 统计数据 / Statistics
]]
function _M.get_task_stats(task_id)
    local task = tasks[task_id]
    if not task then
        return nil
    end

    local stats = {
        total = task.progress.total,
        sent = task.progress.sent,
        failed = task.progress.failed,
        pending = task.progress.pending,
        success_rate = 0,
        created_at = task.created_at,
        started_at = task.started_at,
        completed_at = task.completed_at,
        duration = 0
    }

    if task.progress.total > 0 then
        stats.success_rate = math.floor(
            (task.progress.sent / task.progress.total) * 100)
    end

    if task.started_at and task.completed_at then
        stats.duration = task.completed_at - task.started_at
    end

    return stats
end

--[[
    获取追踪数据 / Get tracking data
    @param task_id string 任务ID / Task ID
    @return table 追踪数据 / Tracking data
]]
function _M.get_tracking_data(task_id)
    local task = tasks[task_id]
    if not task then
        return nil
    end

    return {
        total_sent = task.progress.sent,
        opens = 0,  -- 从追踪服务获取 / Get from tracking service
        clicks = 0,
        unsubscribes = 0,
        bounces = 0
    }
end

--------------------------------------------------------------------------------
-- 收件人管理 / Recipient Management
--------------------------------------------------------------------------------

--[[
    验证收件人列表 / Validate recipient list
    @param recipients table 收件人列表 / Recipient list
    @return table, table 有效列表, 无效列表 / Valid list, Invalid list
]]
function _M.validate_recipients(recipients)
    local valid = {}
    local invalid = {}

    for _, r in ipairs(recipients) do
        if r.email and string.match(r.email, "^%S+@%S+$") then
            table.insert(valid, r)
        else
            table.insert(invalid, r)
        end
    end

    return valid, invalid
end

--[[
    去重收件人 / Deduplicate recipients
    @param recipients table 收件人列表 / Recipient list
    @return table 去重后的列表 / Deduplicated list
]]
function _M.deduplicate_recipients(recipients)
    local seen = {}
    local result = {}

    for _, r in ipairs(recipients) do
        local email = string.lower(r.email)
        if not seen[email] then
            seen[email] = true
            table.insert(result, r)
        end
    end

    return result
end

--------------------------------------------------------------------------------
-- 模板管理 / Template Management
--------------------------------------------------------------------------------

-- 内置模板 / Built-in templates
local templates = {
    announcement = {
        subject = "重要通知 / Important Announcement",
        body = [[尊敬的 {{name}}：

您好！

这是一封来自我们的重要通知。
Please check the details below.

如有任何问题，请回复此邮件。

祝好！
]]
    },
    newsletter = {
        subject = "Newsletter / 资讯订阅",
        body = [[您好 {{name}}，

感谢您订阅我们的资讯！

{{content}}

---
退订: {{unsubscribe}}
]]
    },
    follow_up = {
        subject = "跟进 / Follow Up",
        body = [[Hi {{first_name}},

I wanted to follow up on our previous conversation.

Please let me know if you have any questions.

Best regards
]]
    }
}

--[[
    获取内置模板 / Get built-in template
    @param name string 模板名称 / Template name
    @return table, nil 模板或 nil / Template or nil
]]
function _M.get_template(name)
    return templates[name]
end

--[[
    获取所有模板 / Get all templates
    @return table 模板列表 / Template list
]]
function _M.get_all_templates()
    local result = {}
    for name, template in pairs(templates) do
        table.insert(result, {
            name = name,
            subject = template.subject
        })
    end
    return result
end

--[[
    添加自定义模板 / Add custom template
    @param name string 模板名称 / Template name
    @param template table 模板内容 / Template content
    @return boolean 是否成功 / Success
]]
function _M.add_template(name, template)
    if not name or not template then
        return false
    end
    templates[name] = template
    return true
end

--------------------------------------------------------------------------------
-- 模块导出 / Module Export
--------------------------------------------------------------------------------

return _M
