--[[
    Mail Tracker DSN - Delivery Status Notification (RFC 3461)
    邮件追踪DSN模块 - 投递状态通知（RFC 3461标准）

    DSN (Delivery Status Notification) provides mechanisms for:
    - Success notifications (message delivered)
    - Failure notifications (permanent/temporary failures)
    - Delay notifications (message delayed)

    DSN（投递状态通知）提供以下机制：
    - 成功通知（邮件已投递）
    - 失败通知（永久/临时失败）
    - 延迟通知（邮件延迟投递）
]]
-- ============================================================================
-- Load dependencies / 加载依赖
-- ============================================================================
local constants = require("xiyuan.core.mail_tracker_constants")
local TrackingStatus = constants.TrackingStatus
local _M = constants._M

local platform = require("xiyuan.lib.utils.platform")

local logger = {
    debug = function() end,
    info = function() end,
    warn = function() end,
    error = function() end
}
local ok, logger_mod = pcall(require, "xiyuan.core.logger")
if ok and logger_mod then
    logger = logger_mod
end
-- ============================================================================
-- DSN Notification Types / DSN通知类型
-- ============================================================================
local DSNNotify = {
    NEVER = "NEVER",             -- Never send notification / 从不发送通知
    SUCCESS = "SUCCESS",         -- Notify on success / 成功时通知
    FAILURE = "FAILURE",        -- Notify on failure / 失败时通知
    DELAY = "DELAY"             -- Notify on delay / 延迟时通知
}
-- DSN Status Codes / DSN状态码
local DSNStatus = {
    SUCCESS = "2.0.0",           -- Success / 成功
    TEMP_FAILURE = "4.0.0",     -- Temporary failure / 临时失败
    PERM_FAILURE = "5.0.0",     -- Permanent failure / 永久失败
    -- Extended status / 扩展状态
    ADDRESS_UNKNOWN = "5.1.1",
    MAILBOX_FULL = "5.2.2",
    POLICY_VIOLATION = "5.7.1",
    RELAY_DENIED = "5.7.0"
}
-- DSN Media Types / DSN媒体类型
local DSNMediaType = {
    TEXT_PLAIN = "text/plain",
    MESSAGE_DELIVERY_STATUS = "message/delivery-status"
}
-- DSN State / DSN状态
local dsn_state = {
    -- DSN configuration / DSN配置
    enabled = true,
    -- Original message tracking / 原始消息追踪
    original_messages = {},
    -- DSN storage path / DSN存储路径
    storage_path = "./data/tracking/dsn/",
    -- DSN format (per RFC 3461) / DSN格式（RFC 3461）
    dsn_format = "rfc3461"
}
-- ============================================================================
-- Private Functions / 私有函数
-- ============================================================================
--[[
    Generate Message-ID header
    生成消息ID头
    @return string Message-ID / 消息ID
]]
local function generate_message_id()
    return "<" .. os.time() .. "." .. tostring(math.random(1000000)) .. "@xiyuan-mail>"
end
--[[
    Generate DSN message body (RFC 3461 format)
    生成DSN消息体（RFC 3461格式）
    @param original_headers table Original message headers / 原始消息头
    @param recipient string Recipient / 收件人
    @param status string DSN status code / DSN状态码
    @param diagnostic string Diagnostic code / 诊断代码
    @return string DSN message body / DSN消息体
]]
local function generate_dsn_body(original_headers, recipient, status, diagnostic)
    local body = {}
    table.insert(body, "This is a Delivery Status Notification (DSN)")
    table.insert(body, "")
    table.insert(body, "Reporting-MTA: dns; xiyuan-mail-server")
    if original_headers and original_headers["Message-ID"] then
        table.insert(body, "Original-Recipient: rfc822;" .. (original_headers["To"] or recipient))
    else
        table.insert(body, "Original-Recipient: rfc822;" .. recipient)
    end
    if original_headers and original_headers["From"] then
        table.insert(body, "Final-Recipient: rfc822;" .. original_headers["From"])
    else
        table.insert(body, "Final-Recipient: rfc822;" .. recipient)
    end
    if original_headers and original_headers["Subject"] then
        table.insert(body, "Subject: " .. original_headers["Subject"])
    end
    local action = status:match("^2") and "delivered"
        or status:match("^4") and "delayed"
        or "failed"
    table.insert(body, "Action: " .. action)
    table.insert(body, "Status: " .. status)
    if diagnostic then
        table.insert(body, "Diagnostic-Code: smtp; " .. diagnostic)
    end
    table.insert(body, "Date: " .. os.date("%a, %d %b %Y %H:%M:%S +0000"))
    return table.concat(body, "\r\n")
end
--[[
    Generate DSN email
    生成DSN邮件
    @param original_email table Original email / 原始邮件
    @param recipient string Recipient / 收件人
    @param dsn_type string DSN type (success/failure/delay) / DSN类型
    @param status string DSN status code / DSN状态码
    @param diagnostic string Diagnostic / 诊断信息
    @return table DSN email / DSN邮件
]]
local function generate_dsn(original_email, recipient, dsn_type, status, diagnostic)
    local original_headers = original_email.headers or {}

    local dsn_email = {
        from = "postmaster@xiyuan-mail",
        to = original_headers["From"] or "unknown@ sender.invalid",
        subject = dsn_type == "success" and "Delivery Status Notification (Success)" or
                  dsn_type == "failure" and "Delivery Status Notification (Failure)" or
                  "Delivery Status Notification (Delayed)",
        headers = {
            ["Message-ID"] = generate_message_id(),
            ["Date"] = os.date("%a, %d %b %Y %H:%M:%S +0000"),
            ["From"] = "postmaster@xiyuan-mail",
            ["To"] = original_headers["From"] or "unknown@ sender.invalid",
            ["MIME-Version"] = "1.0",
            ["Content-Type"] = "text/plain; charset=UTF-8",
            ["X-DSN-Type"] = dsn_type,
            ["X-Original-Message-ID"] = original_headers["Message-ID"] or ""
        },
        body = generate_dsn_body(original_headers, recipient, status, diagnostic),
        dsn_info = {
            original_message_id = original_headers["Message-ID"],
            recipient = recipient,
            dsn_type = dsn_type,
            status = status,
            diagnostic = diagnostic,
            generated_at = os.date("%Y-%m-%d %H:%M:%S")
        }
    }

    return dsn_email
end
-- ============================================================================
-- DSN Public API / DSN公共API
-- ============================================================================
--[[
    Initialize DSN module / 初始化DSN模块
    @param options table Configuration options / 配置选项
]]
function _M.init_dsn(options)
    if options then
        if options.enabled ~= nil then dsn_state.enabled = options.enabled end
        if options.storage_path then dsn_state.storage_path = options.storage_path end
    end
    -- Ensure storage directory exists / 确保存储目录存在
    -- Use platform.mkdir for cross-platform directory creation
    -- 使用 platform.mkdir 进行跨平台目录创建
    platform.mkdir(dsn_state.storage_path)
    return true
end
--[[
    Register email for DSN tracking / 注册邮件用于DSN追踪
    @param email table Email data / 邮件数据
    @param options table DSN options (notify) / DSN选项
    @return string DSN tracking ID / DSN追踪ID
]]
function _M.register_dsn(email, options)
    if not dsn_state.enabled then return nil end

    local tracking_id = "dsn_" .. os.time() .. "_" .. tostring(math.random(1000000))

    dsn_state.original_messages[tracking_id] = {
        email = email,
        notify = options and options.notify or DSNNotify.SUCCESS,
        registered_at = os.time(),
        recipients = email.to and type(email.to) == "table" and email.to or {email.to},
        status = TrackingStatus.SENT
    }

    return tracking_id
end
--[[
    Generate success DSN / 生成成功DSN
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @param recipient string Recipient / 收件人
    @return table|nil DSN email / DSN邮件
]]
function _M.generate_success_dsn(tracking_id, recipient)
    if not dsn_state.enabled then return nil end

    local record = dsn_state.original_messages[tracking_id]
    if not record then return nil end

    -- Check if SUCCESS notification requested / 检查是否请求SUCCESS通知
    if not record.notify:match("SUCCESS") then return nil end

    return generate_dsn(record.email, recipient, "success", DSNStatus.SUCCESS, "Message delivered")
end
--[[
    Generate failure DSN / 生成失败DSN
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @param recipient string Recipient / 收件人
    @param error_code string Error code / 错误代码
    @param diagnostic string Diagnostic / 诊断信息
    @return table|nil DSN email / DSN邮件
]]
function _M.generate_failure_dsn(tracking_id, recipient, error_code, diagnostic)
    if not dsn_state.enabled then return nil end

    local record = dsn_state.original_messages[tracking_id]
    if not record then return nil end

    -- Check if FAILURE notification requested / 检查是否请求FAILURE通知
    if not record.notify:match("FAILURE") then return nil end

    local status = DSNStatus[error_code] or DSNStatus.PERM_FAILURE
    return generate_dsn(record.email, recipient, "failure", status, diagnostic or "Unknown error")
end
--[[
    Generate delay DSN / 生成延迟DSN
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @param recipient string Recipient / 收件人
    @param delay_reason string Delay reason / 延迟原因
    @return table|nil DSN email / DSN邮件
]]
function _M.generate_delay_dsn(tracking_id, recipient, delay_reason)
    if not dsn_state.enabled then return nil end

    local record = dsn_state.original_messages[tracking_id]
    if not record then return nil end

    -- Check if DELAY notification requested / 检查是否请求DELAY通知
    if not record.notify:match("DELAY") then return nil end

    return generate_dsn(record.email, recipient, "delay", DSNStatus.TEMP_FAILURE, delay_reason or "Delivery delayed")
end
--[[
    Update DSN tracking status / 更新DSN追踪状态
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @param status string New status / 新状态
    @param recipient string Optional specific recipient / 可选特定收件人
]]
function _M.update_dsn_status(tracking_id, status, recipient)
    if not dsn_state.enabled then return end

    local record = dsn_state.original_messages[tracking_id]
    if record then
        record.status = status
        record.last_update = os.time()
        if recipient then
            record.last_recipient = recipient
        end
    end
end
--[[
    Get DSN tracking info / 获取DSN追踪信息
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @return table|nil DSN info / DSN信息
]]
function _M.get_dsn_info(tracking_id)
    return dsn_state.original_messages[tracking_id]
end
--[[
    Cancel DSN tracking / 取消DSN追踪
    @param tracking_id string DSN tracking ID / DSN追踪ID
    @return boolean Success / 是否成功
]]
function _M.cancel_dsn(tracking_id)
    if dsn_state.original_messages[tracking_id] then
        dsn_state.original_messages[tracking_id] = nil
        return true
    end
    return false
end
--[[
    Get DSN configuration / 获取DSN配置
    @return table DSN configuration / DSN配置
]]
function _M.get_dsn_config()
    return {
        enabled = dsn_state.enabled,
        storage_path = dsn_state.storage_path,
        dsn_format = dsn_state.dsn_format
    }
end
-- ============================================================================
-- Export DSN constants / 导出DSN常量
-- ============================================================================
_M.DSNNotify = DSNNotify
_M.DSNStatus = DSNStatus
_M.DSNMediaType = DSNMediaType
-- ============================================================================
-- Module export / 模块导出
-- ============================================================================
return _M
