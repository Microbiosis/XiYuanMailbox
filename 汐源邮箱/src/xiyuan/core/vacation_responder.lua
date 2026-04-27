--[[
    Vacation Responder Module - Automatic Out-of-Office Replies
    假期自动回复模块 - 自动外出回复
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides vacation/auto-reply functionality including vacation time settings,
    auto-reply content configuration, reply frequency control, whitelist exclusion,
    and reply statistics.
    提供假期/自动回复功能，包括假期时间设置、自动回复内容配置、
    回复频率控制、白名单排除和回复统计。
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
-- Vacation status / 假期状态
local VacationStatus = {
    INACTIVE = "inactive",         -- Not active / 未激活
    ACTIVE = "active",             -- Currently active / 当前激活
    SCHEDULED = "scheduled",        -- Scheduled to start / 计划开始
    ENDED = "ended"                 -- Automatically ended / 已自动结束
}
-- Reply type / 回复类型
local ReplyType = {
    TEXT = "text",                 -- Plain text / 纯文本
    HTML = "html",                 -- HTML format / HTML格式
    MULTIPART = "multipart"        -- Multi-part / 多部分
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    VacationStatus = VacationStatus,
    ReplyType = ReplyType
}
-- Default configuration / 默认配置
local default_config = {
    -- Enable vacation responder / 启用假期回复
    enabled = true,
    -- Maximum vacation duration in days / 最大假期时长（天）
    max_vacation_days = 365,
    -- Default reply subject / 默认回复主题
    default_subject = "Out of Office / 外出自动回复",
    -- Reply frequency: minimum interval in seconds / 回复频率：最小间隔（秒）
    min_reply_interval = 86400,  -- 24 hours / 24小时
    -- Maximum recipients per period / 每周期最大收件人数
    max_recipients_per_period = 100,
    -- Period duration in seconds / 周期时长（秒）
    period_duration = 86400,  -- 24 hours / 24小时
    -- Enable subject matching / 启用主题匹配
    enable_subject_matching = true,
    -- Subject patterns to ignore / 忽略的主题模式
    ignore_subjects = {"Out of Office", "自动回复", "Auto-Reply"},
    -- Enable whitelist / 启用白名单
    enable_whitelist = true,
    -- Whitelist path / 白名单路径
    whitelist_path = "./data/vacation/whitelist.txt",
    -- Statistics retention in days / 统计保留天数
    stats_retention_days = 90,
    -- Enable multiple accounts / 启用多账户
    enable_multiple_accounts = true,
    -- Storage path / 存储路径
    storage_path = "./data/vacation"
}
-- Current configuration / 当前配置
local config = {}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
-- Vacation rules storage / 假期规则存储
local vacation_rules = {}
-- Reply tracking / 回复追踪
local reply_tracking = {}
-- Whitelist / 白名单
local whitelist = {}
-- Statistics / 统计
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    Generate unique rule ID
    生成唯一规则ID
    @return string unique ID
]]
local function generate_id()
    local timestamp = os.time()
    local random = math.random(1000, 9999)
    return string.format("vac_%d_%d", timestamp, random)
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
    Normalize email address
    标准化邮件地址
    @param email string email address
    @return string normalized email
]]
local function normalize_email(email)
    if type(email) ~= "string" then
        return nil
    end
    return email:lower():gsub("%s+", "")
end
--[[
    Check if email is valid
    检查邮件地址是否有效
    @param email string email address
    @return boolean is valid
]]
-- unused function removed
--[[
local function is_valid_email(email)
    if type(email) ~= "string" then
        return false
    end
    return email:match("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+%.[a-zA-Z]{2,}$") ~= nil
end
--[[
    Check if vacation period is currently active
    检查假期时段是否当前激活
    @param rule table vacation rule
    @return boolean is active
]]
local function is_vacation_active(rule)
    local now = os.time()

    -- Check if within time range / 检查是否在时间范围内
    if rule.start_time and now < rule.start_time then
        return false, VacationStatus.SCHEDULED
    end

    if rule.end_time and now > rule.end_time then
        return false, VacationStatus.ENDED
    end

    return true, VacationStatus.ACTIVE
end
--[[
    Check if should reply to sender
    检查是否应该回复发件人
    @param rule table vacation rule
    @param sender string sender email
    @param subject string email subject
    @return boolean should reply, reason
]]
local function should_reply_to_sender(rule, sender, subject)
    sender = normalize_email(sender)

    -- Check whitelist / 检查白名单
    if config.enable_whitelist and whitelist[sender] then
        return false, "whitelisted"
    end

    -- Check ignore subjects / 检查忽略主题
    if config.enable_subject_matching and subject then
        for _, pattern in ipairs(config.ignore_subjects) do
            if subject:find(pattern, 1, true) then
                return false, "ignored_subject"
            end
        end
    end

    -- Check reply tracking / 检查回复追踪
    local tracking_key = rule.id .. ":" .. sender
    local last_reply = reply_tracking[tracking_key]

    if last_reply then
        local elapsed = os.time() - last_reply
        if elapsed < config.min_reply_interval then
            return false, "rate_limited"
        end
    end

    -- Check recipient limit / 检查收件人限制
    local period_key = rule.id .. ":" .. (os.time() // config.period_duration)
    local period_count = reply_tracking[period_key] or 0

    if period_count >= config.max_recipients_per_period then
        return false, "period_limit_reached"
    end

    return true, nil
end
-- ============================================================================
-- Vacation Rule Management / 假期规则管理
-- ============================================================================
--[[
    Initialize the vacation responder module
    初始化假期回复模块
    @param user_config table user configuration
    @return boolean success
]]
function _M.init(user_config)
    deep_copy(default_config, config)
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
    vacation_rules = {}
    reply_tracking = {}
    whitelist = {}

    logger.info("Vacation responder module initialized")
    return true
end
--[[
    Create a vacation rule
    创建假期规则
    @param rule_data table vacation rule data
    @return string, table rule ID, error
]]
function _M.create_rule(rule_data)
    -- Validate required fields / 验证必需字段
    if not rule_data.account_id then
        return nil, error_codes.new("VAC_001", "Account ID is required")
    end

    if not rule_data.start_time then
        return nil, error_codes.new("VAC_002", "Start time is required")
    end

    if not rule_data.reply_content and not rule_data.reply_body then
        return nil, error_codes.new("VAC_003", "Reply content is required")
    end

    -- Validate time range / 验证时间范围
    if rule_data.end_time then
        local duration_days = (rule_data.end_time - rule_data.start_time)
        duration_days = duration_days / (24 * 60 * 60)
        if duration_days > config.max_vacation_days then
            return nil, error_codes.new("VAC_004",
                "Vacation duration exceeds maximum",
                {max_days = config.max_vacation_days})
        end
    end

    -- Create rule / 创建规则
    local rule = deep_copy(rule_data)
    rule.id = generate_id()
    rule.status = VacationStatus.INACTIVE
    rule.reply_type = rule_data.reply_type or ReplyType.TEXT
    rule.reply_body = rule_data.reply_body or rule_data.reply_content or ""
    rule.reply_subject = rule_data.reply_subject or config.default_subject
    rule.created_at = os.time()
    rule.updated_at = os.time()
    rule.total_replies = 0

    -- Initialize status / 初始化状态
    local active, current_status = is_vacation_active(rule)
    if active then
        rule.status = VacationStatus.ACTIVE
    else
        rule.status = current_status
    end

    -- Store rule / 存储规则
    vacation_rules[rule.id] = rule

    logger.info(string.format("Vacation rule created: %s for account %s", rule.id, rule.account_id))
    return rule.id, nil
end
--[[
    Get rule by ID
    通过ID获取规则
    @param rule_id string rule ID
    @return table, nil rule data or nil
]]
function _M.get_rule(rule_id)
    return vacation_rules[rule_id]
end
--[[
    Update vacation rule
    更新假期规则
    @param rule_id string rule ID
    @param updates table fields to update
    @return boolean, table success, error
]]
function _M.update_rule(rule_id, updates)
    local rule = vacation_rules[rule_id]
    if not rule then
        return false, error_codes.new("VAC_005", "Rule not found", {rule_id = rule_id})
    end

    -- Apply updates / 应用更新
    for key, value in pairs(updates) do
        if key ~= "id" and key ~= "created_at" and key ~= "total_replies" then
            rule[key] = value
        end
    end

    -- Re-validate time if changed / 如果改变则重新验证时间
    if updates.start_time or updates.end_time then
        local active, current_status = is_vacation_active(rule)
        if active then
            rule.status = VacationStatus.ACTIVE
        else
            rule.status = current_status
        end
    end

    rule.updated_at = os.time()

    logger.info(string.format("Vacation rule updated: %s", rule_id))
    return true, nil
end
--[[
    Delete vacation rule
    删除假期规则
    @param rule_id string rule ID
    @return boolean, table success, error
]]
function _M.delete_rule(rule_id)
    local rule = vacation_rules[rule_id]
    if not rule then
        return false, error_codes.new("VAC_005", "Rule not found", {rule_id = rule_id})
    end

    vacation_rules[rule_id] = nil

    -- Clean up related tracking / 清理相关追踪
    local prefix = rule_id .. ":"
    for key in pairs(reply_tracking) do
        if key:sub(1, #prefix) == prefix then
            reply_tracking[key] = nil
        end
    end

    logger.info(string.format("Vacation rule deleted: %s", rule_id))
    return true, nil
end
--[[
    List vacation rules
    列出假期规则
    @param account_id string optional account ID
    @param filters table optional filters
    @return table list of rules
]]
function _M.list_rules(account_id, filters)
    filters = filters or {}
    local results = {}

    for _, rule in pairs(vacation_rules) do
    -- [REFACTOR: deep nesting detected, depth=5]
        local match = true

        -- Filter by account / 按账户过滤
        if account_id then
            match = match and rule.account_id == account_id
        end

        -- Filter by status / 按状态过滤
        if filters.status then
            match = match and rule.status == filters.status
        end

        -- Filter by active / 按激活状态过滤
        if filters.active ~= nil then
            local is_active, _ = is_vacation_active(rule)
            match = match and is_active == filters.active
        end

        if match then
            -- Update status before returning / 返回前更新状态
            local current_status = is_vacation_active(rule)
            if rule.status ~= current_status then
                rule.status = current_status
            end
            table.insert(results, rule)
        end
    end

    -- Sort by start_time / 按开始时间排序
    table.sort(results, function(a, b)
        return a.start_time < b.start_time
    end)

    return results
end
-- ============================================================================
-- Vacation Rule Activation / 假期规则激活
-- ============================================================================
--[[
    Activate vacation rule
    激活假期规则
    @param rule_id string rule ID
    @return boolean, table success, error
]]
function _M.activate(rule_id)
    local rule = vacation_rules[rule_id]
    if not rule then
        return false, error_codes.new("VAC_005", "Rule not found", {rule_id = rule_id})
    end

    -- Set immediate start / 设置立即开始
    rule.start_time = os.time()
    rule.status = VacationStatus.ACTIVE
    rule.updated_at = os.time()

    logger.info(string.format("Vacation rule activated: %s", rule_id))
    return true, nil
end
--[[
    Deactivate vacation rule
    停用假期规则
    @param rule_id string rule ID
    @return boolean, table success, error
]]
function _M.deactivate(rule_id)
    local rule = vacation_rules[rule_id]
    if not rule then
        return false, error_codes.new("VAC_005", "Rule not found", {rule_id = rule_id})
    end

    rule.status = VacationStatus.INACTIVE
    rule.end_time = os.time()
    rule.updated_at = os.time()

    logger.info(string.format("Vacation rule deactivated: %s", rule_id))
    return true, nil
end
-- ============================================================================
-- Auto-Reply Processing / 自动回复处理
-- ============================================================================
--[[
    Check if should send auto-reply
    检查是否应发送自动回复
    @param email table email data
    @param account_id string account ID
    @return table, nil rule to use or nil
]]
function _M.should_send_reply(email, account_id)
    if not config.enabled then
        return nil
    end

    local sender = email.from or email.sender or ""
    local subject = email.subject or ""

    -- Find active vacation rule / 查找激活的假期规则
    for _, rule in pairs(vacation_rules) do
    -- [REFACTOR: deep nesting detected, depth=4]
        if rule.account_id == account_id then
            local active = is_vacation_active(rule)
            if active and rule.status == VacationStatus.ACTIVE then
                -- Check if should reply / 检查是否应回复
                local should_reply = should_reply_to_sender(rule, sender, subject)
                if should_reply then
                    return rule
                end
            end
        end
    end

    return nil
end
--[[
    Generate auto-reply email
    生成自动回复邮件
    @param rule table vacation rule
    @param original_email table original email data
    @return table reply email data
]]
function _M.generate_reply(rule, original_email)
    -- Track reply / 追踪回复
    local sender = normalize_email(original_email.from or original_email.sender or "")
    local tracking_key = rule.id .. ":" .. sender
    reply_tracking[tracking_key] = os.time()

    -- Update period count / 更新周期计数
    local period_key = rule.id .. ":" .. (os.time() // config.period_duration)
    reply_tracking[period_key] = (reply_tracking[period_key] or 0) + 1

    -- Update rule stats / 更新规则统计
    rule.total_replies = (rule.total_replies or 0) + 1

    -- Generate reply / 生成回复
    local reply = {
        to = original_email.from or original_email.sender,
        from = original_email.to,
        subject = rule.reply_subject or config.default_subject,
        in_reply_to = original_email.message_id,
        references = original_email.message_id,
        body = rule.reply_body,
        headers = {
            ["Auto-Submitted"] = "auto-replied",
            ["X-Auto-Response-Suppress"] = "OOF"
        }
    }

    -- Add custom headers / 添加自定义头
    if rule.additional_headers then
        for k, v in pairs(rule.additional_headers) do
            reply.headers[k] = v
        end
    end

    return reply
end
--[[
    Process incoming email and send auto-reply if needed
    处理收到的邮件并在需要时发送自动回复
    @param email table email data
    @param account_id string account ID
    @param smtp_handler function SMTP handler
    @return boolean, string, table success, reason, reply data
]]
function _M.process_email(email, account_id, smtp_handler)
    local rule = _M.should_send_reply(email, account_id)

    if not rule then
        return false, "no_active_vacation", nil
    end

    local reply = _M.generate_reply(rule, email)

    -- Send reply if handler provided / 如果提供了处理器则发送回复
    if smtp_handler then
        local success, err = smtp_handler:send(reply)
        if not success then
            return false, "send_failed", err
        end
    end

    return true, "replied", reply
end
-- ============================================================================
-- Whitelist Management / 白名单管理
-- ============================================================================
--[[
    Add email to whitelist
    添加邮件到白名单
    @param email_address string email address
    @param rule_id string optional rule ID (nil for global)
    @return boolean success
]]
function _M.add_to_whitelist(email_address, rule_id)
    local normalized = normalize_email(email_address)
    if not normalized then
        return false
    end

    local key = (rule_id or "global") .. ":" .. normalized
    whitelist[key] = {
        email = normalized,
        rule_id = rule_id,
        added_at = os.time()
    }

    logger.info(string.format("Added to whitelist: %s (rule: %s)", normalized, rule_id or "global"))
    return true
end
--[[
    Remove from whitelist
    从白名单移除
    @param email_address string email address
    @param rule_id string optional rule ID
    @return boolean success
]]
function _M.remove_from_whitelist(email_address, rule_id)
    local normalized = normalize_email(email_address)
    if not normalized then
        return false
    end

    local key = (rule_id or "global") .. ":" .. normalized
    whitelist[key] = nil

    logger.info(string.format("Removed from whitelist: %s", normalized))
    return true
end
--[[
    Check if email is whitelisted
    检查邮件是否在白名单
    @param email_address string email address
    @param rule_id string optional rule ID
    @return boolean is whitelisted
]]
function _M.is_whitelisted(email_address, rule_id)
    local normalized = normalize_email(email_address)
    if not normalized then
        return false
    end

    -- Check specific rule whitelist / 检查特定规则白名单
    if rule_id then
        local specific_key = rule_id .. ":" .. normalized
        if whitelist[specific_key] then
            return true
        end
    end

    -- Check global whitelist / 检查全局白名单
    local global_key = "global:" .. normalized
    return whitelist[global_key] ~= nil
end
--[[
    Get whitelist
    获取白名单
    @param rule_id string optional rule ID
    @return table whitelist entries
]]
function _M.get_whitelist(rule_id)
    local entries = {}

    for _, entry in pairs(whitelist) do
        if not rule_id or entry.rule_id == rule_id then
            table.insert(entries, entry)
        end
    end

    return entries
end
-- ============================================================================
-- Statistics / 统计
-- ============================================================================
--[[
    Get statistics for account or rule
    获取账户或规则的统计
    @param account_id string account ID
    @param rule_id string optional rule ID
    @return table statistics
]]
function _M.get_statistics(account_id, rule_id)
    local stats = {
        total_rules = 0,
        active_rules = 0,
        total_replies_sent = 0,
        unique_recipients = 0,
        replies_by_day = {},
        top_recipients = {}
    }

    local seen_recipients = {}

    for _, rule in pairs(vacation_rules) do
    -- [REFACTOR: deep nesting detected, depth=4]
        if not account_id or rule.account_id == account_id then
            if not rule_id or rule.id == rule_id then
                stats.total_rules = stats.total_rules + 1

                local active, _ = is_vacation_active(rule)
                if active then
                    stats.active_rules = stats.active_rules + 1
                end

                stats.total_replies_sent = stats.total_replies_sent + (rule.total_replies or 0)
            end
        end
    end

    -- Count unique recipients / 统计唯一收件人
    for key, _ in pairs(reply_tracking) do
        if key:match("^[^:]+:[^:]+$") then  -- Only sender tracking keys / 仅发件人追踪键
            local sender = key:match("^[^:]+:(.+)$")
            if sender and not seen_recipients[sender] then
                seen_recipients[sender] = true
                stats.unique_recipients = stats.unique_recipients + 1
            end
        end
    end

    return stats
end
--[[
    Get reply history
    获取回复历史
    @param rule_id string rule ID
    @param pagination table pagination
    @return table history entries
]]
function _M.get_reply_history(rule_id, pagination)
    pagination = pagination or {}

    local offset = pagination.offset or 0
    local limit = pagination.limit or 50

    local results = {}

    for key, time in pairs(reply_tracking) do
        -- Filter sender tracking keys / 过滤发件人追踪键
        if key:match("^[^:]+:[^:]+:[^:]+$") then
            local parts = {}
            for part in key:gmatch("[^:]+") do
                table.insert(parts, part)
            end
            local sender = parts[2]

            table.insert(results, {
                rule_id = rule_id,
                recipient = sender,
                last_reply_time = time
            })
        end
    end

    -- Sort by last_reply_time / 按最后回复时间排序
    table.sort(results, function(a, b)
        return a.last_reply_time > b.last_reply_time
    end)

    -- Apply pagination / 应用分页
    local page = {}
    for i = offset + 1, math.min(offset + limit, #results) do
        table.insert(page, results[i])
    end

    return page
end
--[[
    Clear statistics
    清除统计
    @param before_time number clear entries before this time
    @return number entries cleared
]]
function _M.clear_statistics(before_time)
    before_time = before_time or (os.time() - config.stats_retention_days * 24 * 60 * 60)

    local cleared = 0

    for key, time in pairs(reply_tracking) do
        if type(time) == "number" and time < before_time then
            reply_tracking[key] = nil
            cleared = cleared + 1
        end
    end

    return cleared
end
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    Format time range for display
    格式化时间范围用于显示
    @param start_time number start timestamp
    @param end_time number end timestamp
    @return string formatted time range
]]
function _M.format_time_range(start_time, end_time)
    local start_str = os.date("%Y-%m-%d %H:%M", start_time)

    if end_time then
        local end_str = os.date("%Y-%m-%d %H:%M", end_time)
        return start_str .. " to " .. end_str
    end

    return start_str .. " to ongoing"
end
--[[
    Get current vacation status for account
    获取账户当前假期状态
    @param account_id string account ID
    @return table status info
]]
function _M.get_status(account_id)
    local active_rule = nil
    local upcoming_rule = nil

    for _, rule in pairs(vacation_rules) do
    -- [REFACTOR: deep nesting detected, depth=4]
        if rule.account_id == account_id then
            local active, status = is_vacation_active(rule)
            if active and rule.status == VacationStatus.ACTIVE then
                active_rule = rule
            elseif status == VacationStatus.SCHEDULED then
                if not upcoming_rule or rule.start_time < upcoming_rule.start_time then
                    upcoming_rule = rule
                end
            end
        end
    end

    return {
        has_active_vacation = active_rule ~= nil,
        active_rule = active_rule,
        has_upcoming_vacation = upcoming_rule ~= nil,
        upcoming_rule = upcoming_rule
    }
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
    local active_count = 0
    for _, rule in pairs(vacation_rules) do
        local active, _ = is_vacation_active(rule)
        if active then
            active_count = active_count + 1
        end
    end

    return {
        name = "Vacation Responder Module",
        name_zh = "假期自动回复模块",
        version = _M._VERSION,
        author = _M._AUTHOR,
        total_rules = 0,
        active_rules = active_count,
        enabled = config.enabled
    }
end
return _M
