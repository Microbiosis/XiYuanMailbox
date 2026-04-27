--[[
    Bounce Handler Module - Bounce Parsing & Invalid Address Management
    退信处理模块 - 退信解析与无效地址管理
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides bounce email parsing, invalid address marking,
    and bounce statistics collection.
    提供退信邮件解析、无效地址标记和退信统计收集。
]]

local _M = {}

-- ============================================================================
-- Dependencies
-- 依赖项
-- ============================================================================
-- Error codes module / 错误码模块
pcall(require, "xiyuan.core.error_codes")
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
local platform = pcall(require, "xiyuan.lib.utils.platform")
if not platform then
    platform = {mkdir = function() end}
end
-- Security utilities module / 安全工具模块
pcall(require, "xiyuan.lib.utils.common")
-- Load logger module / 加载日志模块
pcall(require, "xiyuan.core.logger")

-- ============================================================================
-- Constants
-- 常量
-- ============================================================================
local SEP = package.config:sub(1, 1)

-- Bounce types / 退信类型
local BounceType = {
    HARD = "hard",             -- Permanent failure (invalid address) / 永久失败（无效地址）
    SOFT = "soft",             -- Temporary failure (retry later) / 临时失败（稍后重试）
    AUTO_REPLY = "auto_reply", -- Auto-reply (vacation, out of office) / 自动回复
    CHALLENGE = "challenge",   -- Challenge-response / 挑战-响应
    UNKNOWN = "unknown"         -- Unknown type / 未知类型
}

-- Bounce reasons / 退信原因
local BounceReason = {
    USER_UNKNOWN = "user_unknown",
    DOMAIN_UNKNOWN = "domain_unknown",
    MAILBOX_FULL = "mailbox_full",
    MAILBOX_UNAVAILABLE = "mailbox_unavailable",
    POLICY_VIOLATION = "policy_violation",
    CONTENT_REJECTED = "content_rejected",
    RELAY_DENIED = "relay_denied",
    TIMEOUT = "timeout",
    CONNECTION_REFUSED = "connection_refused",
    DNS_FAILURE = "dns_failure",
    OTHER = "other"
}

-- ============================================================================
-- Module State
-- 模块状态
-- ============================================================================
local config = {
    -- Enable bounce handling / 启用退信处理
    enabled = true,
    -- Storage path / 存储路径
    storage_path = "./data/bounce/",
    -- Invalid address storage / 无效地址存储
    invalid_addresses_path = "./data/bounce/invalid_addresses.json",
    -- Maximum invalid address entries / 最大无效地址条目数
    max_invalid_addresses = 10000,
    -- Auto-mark invalid addresses / 自动标记无效地址
    auto_mark_invalid = true,
    -- Invalid threshold (number of bounces before marking) / 无效阈值（标记前的退信次数）
    invalid_threshold = 2,
    -- Enable bounce parsing / 启用退信解析
    enable_parsing = true,
    -- Bounce email patterns / 退信邮件模式
    bounce_patterns = {
        -- Subject patterns / 主题模式
        subject_patterns = {
            "delivery.*failed",
            "bounce",
            "mail.*returned",
            "undeliverable",
            "returned.*mail",
            "message.*rejected",
            "unable.*deliver"
        },
        -- Content patterns / 内容模式
        content_patterns = {
            "550.*user unknown",
            "550.*mailbox not found",
            "550.*recipient rejected",
            "554.*transaction failed",
            "553.*mailbox unavailable",
            "552.*storage full",
            "421.*try again",
            "450.*try again later"
        }
    },
    -- Callback for invalid address detection / 无效地址检测回调
    on_invalid_address = nil,
    -- Callback for bounce notification / 退信通知回调
    on_bounce = nil
}

local state = {
    -- Invalid addresses store / 无效地址存储
    invalid_addresses = {},
    -- Bounce statistics / 退信统计
    stats = {
        total_bounces = 0,
        hard_bounces = 0,
        soft_bounces = 0,
        auto_replies = 0,
        by_reason = {},
        by_domain = {}
    },
    -- Bounce records / 退信记录
    records = {}
}

-- ============================================================================
-- Utility Functions
-- 工具函数
-- ============================================================================
local function get_timestamp()
    return os.date("%Y-%m-%d %H:%M:%S")
end

local function ensure_dir(dir)
    if not dir or dir == "" then return true end

    local f = io.open(dir .. SEP .. ".test", "w")
    if f then
        f:close()
        os.remove(dir .. SEP .. ".test")
        return true
    end

    -- Use platform.mkdir for cross-platform directory creation
    -- 使用 platform.mkdir 进行跨平台目录创建
    if type(platform) == "table" and platform.mkdir then
        return platform.mkdir(dir)
    end
    return false
end

-- ============================================================================
-- Email Address Parsing
-- 邮件地址解析
-- ============================================================================
--[[
    Extract domain from email address
    从邮件地址提取域名
    @param email string Email address / 邮件地址
    @return string|nil Domain / 域名
]]
local function extract_domain(email)
    if not email then return nil end
    return email:match("@([^@]+)$")
end

-- ============================================================================
-- Bounce Type Detection
-- 退信类型检测
-- ============================================================================
--[[
    Detect bounce type from email content
    从邮件内容检测退信类型
    @param content string Email content / 邮件内容
    @param subject string Email subject / 邮件主题
    @return string Bounce type / 退信类型
]]
local function detect_bounce_type(content, subject)
    content = (content or ""):lower()
    subject = (subject or ""):lower()

    -- Check for auto-reply / 检查自动回复
    local auto_reply_indicators = {
        "out of office",
        "out of the office",
        "away from office",
        "vacation",
        "auto-reply",
        "auto reply",
        "automatic reply"
    }

    for _, indicator in ipairs(auto_reply_indicators) do
        if content:find(indicator) or subject:find(indicator) then
            return BounceType.AUTO_REPLY
        end
    end

    -- Check for challenge-response / 检查挑战-响应
    if content:find("challenge") or content:find("verify you") then
        return BounceType.CHALLENGE
    end

    -- Check for permanent failure / 检查永久失败
    local hard_indicators = {
        "550", "user unknown", "mailbox not found",
        "recipient rejected", "invalid destination"
    }

    for _, indicator in ipairs(hard_indicators) do
        if content:find(indicator) then
            return BounceType.HARD
        end
    end

    -- Check for temporary failure / 检查临时失败
    local soft_indicators = {
        "421", "450", "451", "452",
        "try again", "temporary", "deferred",
        "mailbox full", "unavailable"
    }

    for _, indicator in ipairs(soft_indicators) do
        if content:find(indicator) then
            return BounceType.SOFT
        end
    end

    return BounceType.UNKNOWN
end

--[[
    Detect bounce reason from email content
    从邮件内容检测退信原因
    @param content string Email content / 邮件内容
    @return string Bounce reason / 退信原因
]]
local function detect_bounce_reason(content)
    content = (content or ""):lower()

    -- User unknown / 用户未知
    if content:find("user unknown") or content:find("mailbox not found") then
        return BounceReason.USER_UNKNOWN
    end

    -- Domain unknown / 域名未知
    if content:find("domain unknown") or content:find("host not found") then
        return BounceReason.DOMAIN_UNKNOWN
    end

    -- Mailbox full / 邮箱满
    if content:find("mailbox full") or content:find("storage full") then
        return BounceReason.MAILBOX_FULL
    end

    -- Mailbox unavailable / 邮箱不可用
    if content:find("mailbox unavailable") or content:find(" mailbox ") then
        return BounceReason.MAILBOX_UNAVAILABLE
    end

    -- Policy violation / 策略违规
    if content:find("policy") or content:find("spam") then
        return BounceReason.POLICY_VIOLATION
    end

    -- Content rejected / 内容被拒绝
    if content:find("content rejected") or content:find("message rejected") then
        return BounceReason.CONTENT_REJECTED
    end

    -- Relay denied / 中继被拒绝
    if content:find("relay") or content:find("denied") then
        return BounceReason.RELAY_DENIED
    end

    -- Timeout / 超时
    if content:find("timeout") or content:find("timed out") then
        return BounceReason.TIMEOUT
    end

    -- Connection refused / 连接被拒绝
    if content:find("connection refused") or content:find("connect") then
        return BounceReason.CONNECTION_REFUSED
    end

    -- DNS failure / DNS失败
    if content:find("dns") or content:find("resolve") then
        return BounceReason.DNS_FAILURE
    end

    return BounceReason.OTHER
end

-- ============================================================================
-- Bounce Processing
-- 退信处理
-- ============================================================================
--[[
    Parse bounce email
    解析退信邮件
    @param email table Email object / 邮件对象
    @return table|nil Bounce info / 退信信息
]]
function _M.parse_bounce(email)
    if not config.enable_parsing then
        return nil
    end

    local content = email.body or ""
    local subject = email.subject or ""

    -- Detect bounce type / 检测退信类型
    local bounce_type = detect_bounce_type(content, subject)
    local bounce_reason = detect_bounce_reason(content)

    -- Try to extract original recipient / 尝试提取原始收件人
    local original_recipient = nil

    -- Look for original headers / 查找原始头
    for _, header in ipairs(email.headers or {}) do
        if header.name and header.name:lower():find("original%-recipient") then
            original_recipient = header.value
            break
        end
    end

    -- Fallback to from address / 回退到发件地址
    if not original_recipient then
        original_recipient = email.from
    end

    local bounce_info = {
        type = bounce_type,
        reason = bounce_reason,
        original_recipient = original_recipient,
        domain = extract_domain(original_recipient),
        bounce_time = get_timestamp(),
        original_subject = subject,
        email_id = email.id or email.uid
    }

    return bounce_info
end

--[[
    Process bounce email
    处理退信邮件
    @param email table Email object / 邮件对象
    @return boolean Success / 成功
]]
function _M.process_bounce(email)
    if not config.enabled then
        return false
    end

    local bounce_info = _M.parse_bounce(email)
    if not bounce_info then
        return false
    end

    -- Update statistics / 更新统计
    state.stats.total_bounces = state.stats.total_bounces + 1

    if bounce_info.type == BounceType.HARD then
        state.stats.hard_bounces = state.stats.hard_bounces + 1
    elseif bounce_info.type == BounceType.SOFT then
        state.stats.soft_bounces = state.stats.soft_bounces + 1
    elseif bounce_info.type == BounceType.AUTO_REPLY then
        state.stats.auto_replies = state.stats.auto_replies + 1
    end

    -- Update by-reason stats / 更新按原因统计
    state.stats.by_reason[bounce_info.reason] =
        (state.stats.by_reason[bounce_info.reason] or 0) + 1

    -- Update by-domain stats / 更新按域名统计
    if bounce_info.domain then
        state.stats.by_domain[bounce_info.domain] =
            (state.stats.by_domain[bounce_info.domain] or 0) + 1
    end

    -- Store bounce record / 存储退信记录
    table.insert(state.records, bounce_info)

    -- Mark invalid address if needed / 必要时标记无效地址
    if config.auto_mark_invalid and bounce_info.type == BounceType.HARD then
        _M.mark_invalid(bounce_info.original_recipient)
    end

    -- Callback / 回调
    if config.on_bounce then
        config.on_bounce(bounce_info)
    end

    return true
end

-- ============================================================================
-- Invalid Address Management
-- 无效地址管理
-- ============================================================================
--[[
    Mark email address as invalid
    标记邮件地址为无效
    @param email string Email address / 邮件地址
    @param reason string|nil Reason / 原因
    @return boolean Success / 成功
]]
function _M.mark_invalid(email, reason)
    if not email then return false end

    -- Normalize email / 标准化邮件地址
    email = email:lower():match("^%s*(.-)%s*$")

    -- Check threshold / 检查阈值
    local current_count = state.invalid_addresses[email] or 0
    state.invalid_addresses[email] = current_count + 1

    -- Mark as invalid if threshold reached / 达到阈值时标记为无效
    if state.invalid_addresses[email] >= config.invalid_threshold then
        state.invalid_addresses[email] = -1  -- Mark as permanently invalid / 标记为永久无效
    end

    -- Callback / 回调
    if config.on_invalid_address then
        config.on_invalid_address(email, reason)
    end

    return true
end

--[[
    Check if email address is invalid
    检查邮件地址是否无效
    @param email string Email address / 邮件地址
    @return boolean Is invalid / 是否无效
]]
function _M.is_invalid(email)
    if not email then return false end

    email = email:lower():match("^%s*(.-)%s*$")
    local status = state.invalid_addresses[email]

    -- Negative means permanently invalid / 负数表示永久无效
    return status and status < 0
end

--[[
    Clear invalid mark for email address
    清除邮件地址的无效标记
    @param email string Email address / 邮件地址
    @return boolean Success / 成功
]]
function _M.clear_invalid(email)
    if not email then return false end

    email = email:lower():match("^%s*(.-)%s*$")
    state.invalid_addresses[email] = nil

    return true
end

--[[
    Get all invalid addresses
    获取所有无效地址
    @return table List of invalid addresses / 无效地址列表
]]
function _M.get_invalid_addresses()
    local result = {}
    for email, status in pairs(state.invalid_addresses) do
        if status < 0 then
            table.insert(result, email)
        end
    end
    return result
end

-- ============================================================================
-- Statistics
-- 统计
-- ============================================================================
--[[
    Get bounce statistics
    获取退信统计
    @return table Statistics / 统计
]]
function _M.get_stats()
    return {
        total_bounces = state.stats.total_bounces,
        hard_bounces = state.stats.hard_bounces,
        soft_bounces = state.stats.soft_bounces,
        auto_replies = state.stats.auto_replies,
        by_reason = state.stats.by_reason,
        by_domain = state.stats.by_domain
    }
end

--[[
    Get bounce records
    获取退信记录
    @param limit number|nil Maximum records to return / 返回的最大记录数
    @return table Bounce records / 退信记录
]]
function _M.get_records(limit)
    limit = limit or 100
    local start_idx = math.max(1, #state.records - limit + 1)
    local result = {}
    for i = start_idx, #state.records do
        table.insert(result, state.records[i])
    end
    return result
end

-- ============================================================================
-- Configuration
-- 配置
-- ============================================================================
--[[
    Initialize module
    初始化模块
    @param user_config table Configuration / 配置
    @return self / 自身
]]
function _M.init(user_config)
    -- Merge config / 合并配置
    if user_config then
        for k, v in pairs(user_config) do
            config[k] = v
        end
    end

    -- Ensure storage directory exists / 确保存储目录存在
    ensure_dir(config.storage_path)

    state.initialized = true
    return _M
end

--[[
    Get current configuration
    获取当前配置
    @return table Configuration / 配置
]]
function _M.get_config()
    return config
end

--[[
    Shutdown module
    关闭模块
    @return boolean Success / 成功
]]
function _M.shutdown()
    state.initialized = false
    return true
end

-- ============================================================================
-- Module Export
-- 模块导出
-- ============================================================================
return _M
