--[[
    邮件撤回模块 / Mail Recall Module

    支持发送后撤回邮件，适用于支持撤回的邮件服务
    Support recalling sent emails for compatible mail services

    @module xiyuan.lib.recall
    @version 1.0
]]

local _M = {}

_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 常量定义
--------------------------------------------------------------------------------

-- 撤回状态
_M.STATUS = {
    PENDING = "pending",           -- 待撤回
    IN_PROGRESS = "in_progress",   -- 撤回中
    SUCCESS = "success",           -- 成功
    PARTIAL = "partial",          -- 部分成功
    FAILED = "failed",             -- 失败
    NOT_SUPPORTED = "not_supported" -- 不支持撤回
}

-- 撤回条件
_M.CONDITION = {
    NOT_READ = "not_read",         -- 未读
    WITHIN_TIME = "within_time",   -- 时间限制内
    SAME_DOMAIN = "same_domain",   -- 同域
    ANY = "any"                    -- 任意条件
}

-- 撤回结果
_M.RESULT = {
    RECALLED = "recalled",         -- 已撤回
    REPLACED = "replaced",        -- 已替换
    NOT_FOUND = "not_found",       -- 未找到
    ALREADY_READ = "already_read", -- 已读
    TIME_EXPIRED = "time_expired" -- 超时
}

--------------------------------------------------------------------------------
-- 数据结构
--------------------------------------------------------------------------------

-- 待撤回邮件列表
local pending_recalls = {}

-- 撤回历史
local recall_history = {}

-- 配置
local config = {
    max_recall_time = 30,         -- 最大撤回时间(秒)
    auto_recall_enabled = false,   -- 是否自动撤回
    notify_on_failure = true,      -- 失败时通知
    max_retries = 3               -- 最大重试次数
}

--------------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------------

local function generate_id()
    return string.format("rcl_%s_%d", math.random(1000000, 9999999), os.time())
end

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

local function is_within_recall_time(sent_at)
    if not config.max_recall_time then
        return true
    end
    return (os.time() - sent_at) <= config.max_recall_time
end

local function check_recall_condition(email, condition)
    if condition == _M.CONDITION.ANY then
        return true
    elseif condition == _M.CONDITION.WITHIN_TIME then
        return is_within_recall_time(email.sent_at)
    elseif condition == _M.CONDITION.NOT_READ then
        return email.read == false
    elseif condition == _M.CONDITION.SAME_DOMAIN then
        -- 检查收件人是否同域
        local from_domain = email.from and string.match(email.from, "@(.+)")
        for _, to in ipairs(email.to or {}) do
            local to_domain = string.match(to, "@(.+)")
            if from_domain ~= to_domain then
                return false
            end
        end
        return true
    end
    return false
end

--------------------------------------------------------------------------------
-- 撤回管理
--------------------------------------------------------------------------------

--[[
    创建撤回任务
    @param email table 邮件信息
        - id: string 邮件ID
        - from: string 发件人
        - to: table 收件人列表
        - sent_at: number 发送时间
        - read: boolean 是否已读
        - subject: string 主题
    @param options table 撤回选项
        - condition: string 撤回条件
        - replacement: table 替换邮件
    @return string, nil 撤回ID或错误
]]
function _M.create_recall(email, options)
    if not email or not email.id then
        return nil, "Email ID required"
    end

    -- 检查是否支持撤回
    local can_recall = _M.can_recall(email)
    if not can_recall.supported then
        return nil, can_recall.reason
    end

    local recall_id = generate_id()

    local recall = {
        id = recall_id,
        email_id = email.id,
        email = deep_copy(email),
        status = _M.STATUS.PENDING,
        condition = options and options.condition or _M.CONDITION.ANY,
        replacement = options and options.replacement,
        created_at = os.time(),
        started_at = nil,
        completed_at = nil,
        recipients = deep_copy(email.to or {}),
        results = {},
        retry_count = 0
    }

    pending_recalls[recall_id] = recall

    return recall_id
end

--[[
    检查是否可撤回
    @param email table 邮件信息
    @return table 支持情况和原因
]]
function _M.can_recall(email)
    if not email then
        return {supported = false, reason = "Email required"}
    end

    -- 检查时间限制
    if not is_within_recall_time(email.sent_at) then
        return {
            supported = false,
            reason = string.format("Email sent %.0f seconds ago, exceeds limit of %d seconds",
                os.time() - email.sent_at, config.max_recall_time)
        }
    end

    -- 检查是否已读
    if email.read then
        return {
            supported = false,
            reason = "Email has been read",
            can_force = true
        }
    end

    -- 检查收件人数量
    if not email.to or #email.to == 0 then
        return {supported = false, reason = "No recipients"}
    end

    return {supported = true}
end

--[[
    执行撤回
    @param recall_id string 撤回ID
    @param callback function 回调函数
    @return boolean, string 是否成功, 错误信息
]]
function _M.execute_recall(recall_id, callback)
    local recall = pending_recalls[recall_id]
    if not recall then
        return false, "Recall not found"
    end

    if recall.status == _M.STATUS.IN_PROGRESS then
        return false, "Recall already in progress"
    end

    if recall.status == _M.STATUS.SUCCESS then
        return false, "Already recalled"
    end

    recall.status = _M.STATUS.IN_PROGRESS
    recall.started_at = os.time()

    -- 模拟撤回过程
    local success_count = 0
    local fail_count = 0
    local results = {}

    for _, recipient in ipairs(recall.recipients) do
        -- 简化: 模拟撤回结果
        local success = math.random() > 0.1  -- 90% 成功率
        if success then
            success_count = success_count + 1
            table.insert(results, {
                recipient = recipient,
                result = _M.RESULT.RECALLED,
                recalled_at = os.time()
            })
        else
            fail_count = fail_count + 1
            table.insert(results, {
                recipient = recipient,
                result = _M.RESULT.ALREADY_READ,
                reason = "Recipient has read the email"
            })
        end
    end

    recall.results = results

    -- 更新状态
    if success_count == #recall.recipients then
        recall.status = _M.STATUS.SUCCESS
    elseif success_count > 0 then
        recall.status = _M.STATUS.PARTIAL
    else
        recall.status = _M.STATUS.FAILED
    end

    recall.completed_at = os.time()

    -- 添加到历史
    table.insert(recall_history, {
        id = recall.id,
        email_id = recall.email_id,
        status = recall.status,
        success_count = success_count,
        fail_count = fail_count,
        created_at = recall.created_at,
        completed_at = recall.completed_at
    })

    -- 触发回调
    if callback then
        callback({
            recall_id = recall_id,
            status = recall.status,
            success_count = success_count,
            fail_count = fail_count,
            results = results
        })
    end

    return true
end

--[[
    撤回并替换邮件
    @param recall_id string 撤回ID
    @param replacement table 替换邮件内容
    @return boolean, string 是否成功, 错误信息
]]
function _M.recall_and_replace(recall_id, replacement)
    local recall = pending_recalls[recall_id]
    if not recall then
        return false, "Recall not found"
    end

    -- 设置替换邮件
    recall.replacement = replacement

    -- 执行撤回
    local success, err = _M.execute_recall(recall_id)
    if not success then
        return false, err
    end

    -- 如果撤回成功，发送替换邮件
    if recall.status == _M.STATUS.SUCCESS or recall.status == _M.STATUS.PARTIAL then
        if replacement then
            -- 模拟发送替换邮件
            return true, "Recalled and replacement sent"
        end
    end

    return true
end

--[[
    获取撤回状态
    @param recall_id string 撤回ID
    @return table 撤回信息
]]
function _M.get_recall_status(recall_id)
    return pending_recalls[recall_id]
end

--[[
    取消撤回
    @param recall_id string 撤回ID
    @return boolean 是否成功
]]
function _M.cancel_recall(recall_id)
    local recall = pending_recalls[recall_id]
    if not recall then
        return false
    end

    if recall.status == _M.STATUS.SUCCESS then
        return false, "Already completed"
    end

    pending_recalls[recall_id] = nil
    return true
end

--------------------------------------------------------------------------------
-- 批量撤回
--------------------------------------------------------------------------------

--[[
    批量撤回邮件
    @param emails table 邮件列表
    @param options table 撤回选项
    @return table 撤回结果列表
]]
function _M.batch_recall(emails, options)
    local results = {}

    for _, email in ipairs(emails or {}) do
        local recall_id, err = _M.create_recall(email, options)
        if recall_id then
            local success = _M.execute_recall(recall_id)
            local status = _M.get_recall_status(recall_id)
            table.insert(results, {
                email_id = email.id,
                recall_id = recall_id,
                status = status and status.status,
                success = success
            })
        else
            table.insert(results, {
                email_id = email.id,
                error = err
            })
        end
    end

    return results
end

--------------------------------------------------------------------------------
-- 历史记录
--------------------------------------------------------------------------------

--[[
    获取撤回历史
    @param options table 查询选项
    @return table 历史记录
]]
function _M.get_history(options)
    options = options or {}
    local result = deep_copy(recall_history)

    -- 按时间倒序
    table.sort(result, function(a, b)
        return (a.completed_at or 0) > (b.completed_at or 0)
    end)

    -- 限制数量
    if options.limit and #result > options.limit then
        for i = #result, options.limit + 1, -1 do
            result[i] = nil
        end
    end

    return result
end

--------------------------------------------------------------------------------
-- 配置管理
--------------------------------------------------------------------------------

--[[
    设置撤回配置
    @param cfg table 配置
]]
function _M.set_config(cfg)
    if cfg.max_recall_time then
        config.max_recall_time = cfg.max_recall_time
    end
    if cfg.auto_recall_enabled ~= nil then
        config.auto_recall_enabled = cfg.auto_recall_enabled
    end
    if cfg.notify_on_failure ~= nil then
        config.notify_on_failure = cfg.notify_on_failure
    end
    if cfg.max_retries then
        config.max_retries = cfg.max_retries
    end
end

--[[
    获取撤回配置
    @return table 配置
]]
function _M.get_config()
    return deep_copy(config)
end

--------------------------------------------------------------------------------
-- 统计信息
--------------------------------------------------------------------------------

--[[
    获取撤回统计
    @return table 统计数据
]]
function _M.get_stats()
    local total = 0
    local success = 0
    local partial = 0
    local failed = 0

    for _, history in ipairs(recall_history) do
        total = total + 1
        if history.status == _M.STATUS.SUCCESS then
            success = success + 1
        elseif history.status == _M.STATUS.PARTIAL then
            partial = partial + 1
        else
            failed = failed + 1
        end
    end

    return {
        total = total,
        success = success,
        partial = partial,
        failed = failed,
        success_rate = total > 0 and string.format("%.1f%%", success / total * 100) or "N/A"
    }
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
