--[[
    登录安全模块 / Login Security Module

    支持登录防爆(多次错误锁定)、异地登录告警
    Support login protection (failed attempt lockout) and location alerts

    @module xiyuan.lib.login_security
    @version 1.0
]]

local _M = {}

_M._VERSION = "1.0"

--------------------------------------------------------------------------------
-- 常量定义
--------------------------------------------------------------------------------

-- 锁定原因
_M.REASON = {
    FAILED_ATTEMPTS = "failed_attempts",   -- 多次失败
    SUSPICIOUS = "suspicious",             -- 可疑活动
    MANUAL = "manual",                     -- 手动锁定
    EXPIRED = "expired"                    -- 已过期
}

-- 账户状态
_M.ACCOUNT_STATUS = {
    NORMAL = "normal",
    LOCKED = "locked",
    SUSPENDED = "suspended"
}

-- 登录结果
_M.LOGIN_RESULT = {
    SUCCESS = "success",
    FAILED = "failed",
    LOCKED = "locked",
    BLOCKED = "blocked"
}

-- 告警级别
_M.ALERT_LEVEL = {
    INFO = "info",
    WARNING = "warning",
    CRITICAL = "critical"
}

-- 默认配置
_M.DEFAULT_CONFIG = {
    max_attempts = 5,              -- 最大尝试次数
    lockout_duration = 900,        -- 锁定时长(秒) = 15分钟
    increasing_lockout = true,       -- 递增锁定
    max_lockouts = 3,              -- 最大锁定次数后永久锁定
    notify_on_lock = true,          -- 锁定时通知
    notify_on_unlock = true,         -- 解锁时通知
    alert_on_new_location = true,    -- 新位置告警
    alert_on_new_device = true,      -- 新设备告警
    suspicious_threshold = 3,       -- 可疑活动阈值
    session_timeout = 3600,         -- 会话超时(秒)
    require_reauth_for_sensitive = true  -- 敏感操作需重新认证
}

--------------------------------------------------------------------------------
-- 数据结构
--------------------------------------------------------------------------------

-- 账户记录
local accounts = {}

-- 登录历史
local login_history = {}

-- 锁定记录
local lockouts = {}

-- 告警记录
local alerts = {}

--------------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------------

local function generate_id(prefix)
    prefix = prefix or "ls"
    return string.format("%s_%s_%d", prefix, math.random(1000000, 9999999), os.time())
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

-- 配置 (在 deep_copy 定义之后)
local config = deep_copy(_M.DEFAULT_CONFIG)

local function format_timestamp(ts)
    return os.date("%Y-%m-%d %H:%M:%S", ts)
end

local function get_client_ip(info)
    return info and info.ip or "unknown"
end

local function get_client_location(info)
    return {
        country = info and info.country or "Unknown",
        region = info and info.region or "Unknown",
        city = info and info.city or "Unknown",
        latitude = info and info.latitude or 0,
        longitude = info and info.longitude or 0
    }
end

local function is_new_location(account_id, location)
    local account = accounts[account_id]
    if not account then
        return true
    end

    for _, known in ipairs(account.known_locations or {}) do
        if known.country == location.country and
           known.region == location.region and
           known.city == location.city then
            return false
        end
    end

    return true
end

local function is_new_device(account_id, device_info)
    local account = accounts[account_id]
    if not account then
        return true
    end

    for _, known in ipairs(account.known_devices or {}) do
        if known.fingerprint == device_info.fingerprint then
            return false
        end
    end

    return true
end

--------------------------------------------------------------------------------
-- 账户管理
--------------------------------------------------------------------------------

--[[
    初始化账户安全记录
    @param account_id string 账户ID
    @param options table 选项
    @return boolean 是否成功
]]
function _M.init_account(account_id, options)
    options = options or {}

    if not accounts[account_id] then
        accounts[account_id] = {
            id = account_id,
            status = _M.ACCOUNT_STATUS.NORMAL,
            failed_attempts = 0,
            lockout_count = 0,
            locked_until = nil,
            lock_reason = nil,
            known_locations = options.known_locations or {},
            known_devices = options.known_devices or {},
            created_at = os.time(),
            updated_at = os.time()
        }
    end

    return true
end

--[[
    获取账户安全状态
    @param account_id string 账户ID
    @return table 安全状态
]]
function _M.get_account_status(account_id)
    local account = accounts[account_id]
    if not account then
        return nil
    end

    -- 检查锁定状态
    if account.locked_until and os.time() < account.locked_until then
        account.status = _M.ACCOUNT_STATUS.LOCKED
    elseif account.locked_until and os.time() >= account.locked_until then
        -- 锁定已过期，解锁
        account.locked_until = nil
        account.lock_reason = nil
        account.failed_attempts = 0
        account.status = _M.ACCOUNT_STATUS.NORMAL
    end

    return deep_copy(account)
end

--------------------------------------------------------------------------------
-- 登录验证
--------------------------------------------------------------------------------

--[[
    记录登录尝试
    @param account_id string 账户ID
    @param success boolean 是否成功
    @param info table 登录信息
        - ip: string IP地址
        - location: table 位置信息
        - device: table 设备信息
        - user_agent: string User-Agent
    @return table 登录结果
]]
function _M.record_login_attempt(account_id, success, info)
    info = info or {}

    -- 确保账户存在
    _M.init_account(account_id)

    local account = accounts[account_id]
    local now = os.time()
    local result = {
        account_id = account_id,
        success = success,
        timestamp = now,
        ip = get_client_ip(info),
        location = get_client_location(info.location),
        device = info.device or {}
    }

    -- 记录登录历史
    table.insert(login_history, result)

    if success then
        -- 成功登录
        account.failed_attempts = 0
        account.locked_until = nil
        account.lock_reason = nil
        account.updated_at = now

        -- 记录新位置
        if config.alert_on_new_location and is_new_location(account_id, result.location) then
            _M.create_alert(account_id, {
                type = "new_location",
                level = _M.ALERT_LEVEL.WARNING,
                message = string.format("New login location: %s, %s, %s",
                    result.location.city, result.location.region, result.location.country),
                details = result.location
            })

            -- 添加到已知位置
            table.insert(account.known_locations, result.location)
        end

        -- 记录新设备
        if config.alert_on_new_device and info.device and info.device.fingerprint then
            if is_new_device(account_id, info.device) then
                _M.create_alert(account_id, {
                    type = "new_device",
                    level = _M.ALERT_LEVEL.INFO,
                    message = string.format("New device: %s", info.device.name or "Unknown"),
                    details = info.device
                })

                table.insert(account.known_devices, info.device)
            end
        end

        return {
            result = _M.LOGIN_RESULT.SUCCESS,
            message = "Login successful"
        }
    else
        -- 登录失败
        account.failed_attempts = (account.failed_attempts or 0) + 1

        -- 检查是否应该锁定
        if account.failed_attempts >= config.max_attempts then
            local lock_duration = config.lockout_duration

            -- 递增锁定
            if config.increasing_lockout and account.lockout_count > 0 then
                lock_duration = lock_duration * math.pow(2, account.lockout_count)
            end

            -- 检查是否超过最大锁定次数
            if account.lockout_count >= config.max_lockouts then
                account.status = _M.ACCOUNT_STATUS.SUSPENDED
                account.lock_reason = _M.REASON.MANUAL
                result.result = _M.LOGIN_RESULT.BLOCKED

                _M.create_alert(account_id, {
                    type = "account_suspended",
                    level = _M.ALERT_LEVEL.CRITICAL,
                    message = "Account suspended due to repeated failed login attempts"
                })
            else
                account.locked_until = now + lock_duration
                account.lockout_count = (account.lockout_count or 0) + 1
                account.lock_reason = _M.REASON.FAILED_ATTEMPTS

                _M.create_alert(account_id, {
                    type = "account_locked",
                    level = _M.ALERT_LEVEL.WARNING,
                    message = string.format("Account locked for %d seconds due to %d failed attempts",
                        lock_duration, account.failed_attempts),
                    details = {
                        failed_attempts = account.failed_attempts,
                        lockout_duration = lock_duration
                    }
                })
            end
        end

        account.updated_at = now

        result.result = _M.LOGIN_RESULT.FAILED
        result.message = string.format("Login failed. Attempts: %d/%d",
            account.failed_attempts, config.max_attempts)

        return result
    end
end

--[[
    检查账户是否可以登录
    @param account_id string 账户ID
    @return boolean, string 是否可登录, 原因
]]
function _M.can_login(account_id)
    local account = accounts[account_id]
    if not account then
        return true, nil
    end

    local status = _M.get_account_status(account_id)

    if status.status == _M.ACCOUNT_STATUS.LOCKED then
        local remaining = (status.locked_until or 0) - os.time()
        return false, string.format("Account locked. Try again in %d seconds", remaining)
    end

    if status.status == _M.ACCOUNT_STATUS.SUSPENDED then
        return false, "Account suspended. Please contact support."
    end

    return true, nil
end

--------------------------------------------------------------------------------
-- 锁定管理
--------------------------------------------------------------------------------

--[[
    锁定账户
    @param account_id string 账户ID
    @param reason string 锁定原因
    @param duration number 锁定时长(秒)
    @return boolean 是否成功
]]
function _M.lock_account(account_id, reason, duration)
    local account = accounts[account_id]
    if not account then
        _M.init_account(account_id)
        account = accounts[account_id]
    end

    local lockout = {
        id = generate_id("lockout"),
        account_id = account_id,
        reason = reason or _M.REASON.MANUAL,
        locked_at = os.time(),
        duration = duration,
        expires_at = duration and os.time() + duration or nil
    }

    account.status = _M.ACCOUNT_STATUS.LOCKED
    account.locked_until = lockout.expires_at
    account.lock_reason = reason
    account.updated_at = os.time()

    lockouts[lockout.id] = lockout

    -- 发送告警
    if config.notify_on_lock then
        _M.create_alert(account_id, {
            type = "account_locked",
            level = _M.ALERT_LEVEL.CRITICAL,
            message = string.format("Account locked manually. Reason: %s", reason),
            details = lockout
        })
    end

    return true
end

--[[
    解锁账户
    @param account_id string 账户ID
    @param permanent boolean 是否永久解锁
    @return boolean 是否成功
]]
function _M.unlock_account(account_id, permanent)
    local account = accounts[account_id]
    if not account then
        return false
    end

    account.status = _M.ACCOUNT_STATUS.NORMAL
    account.locked_until = nil
    account.lock_reason = nil
    account.failed_attempts = 0

    if permanent then
        account.lockout_count = 0
    end

    account.updated_at = os.time()

    -- 发送通知
    if config.notify_on_unlock then
        _M.create_alert(account_id, {
            type = "account_unlocked",
            level = _M.ALERT_LEVEL.INFO,
            message = "Account has been unlocked"
        })
    end

    return true
end

--------------------------------------------------------------------------------
-- 异地登录告警
--------------------------------------------------------------------------------

--[[
    创建安全告警
    @param account_id string 账户ID
    @param alert table 告警信息
    @return string 告警ID
]]
function _M.create_alert(account_id, alert)
    local alert_id = generate_id("alert")

    local new_alert = {
        id = alert_id,
        account_id = account_id,
        type = alert.type,
        level = alert.level,
        message = alert.message,
        details = alert.details or {},
        read = false,
        created_at = os.time()
    }

    table.insert(alerts, new_alert)

    return alert_id
end

--[[
    获取账户告警
    @param account_id string 账户ID
    @param options table 查询选项
    @return table 告警列表
]]
function _M.get_alerts(account_id, options)
    options = options or {}
    local result = {}

    for _, alert in ipairs(alerts) do
        if alert.account_id == account_id then
            local include = true

            if options.unread_only and alert.read then
                include = false
            end

            if options.level and alert.level ~= options.level then
                include = false
            end

            if options.type and alert.type ~= options.type then
                include = false
            end

            if include then
                table.insert(result, deep_copy(alert))
            end
        end
    end

    -- 按时间倒序
    table.sort(result, function(a, b)
        return a.created_at > b.created_at
    end)

    -- 限制数量
    if options.limit and #result > options.limit then
        for i = #result, options.limit + 1, -1 do
            result[i] = nil
        end
    end

    return result
end

--[[
    标记告警为已读
    @param alert_id string 告警ID
    @return boolean 是否成功
]]
function _M.mark_alert_read(alert_id)
    for _, alert in ipairs(alerts) do
        if alert.id == alert_id then
            alert.read = true
            return true
        end
    end
    return false
end

--[[
    获取未读告警数量
    @param account_id string 账户ID
    @return number 未读数量
]]
function _M.get_unread_count(account_id)
    local count = 0
    for _, alert in ipairs(alerts) do
        if alert.account_id == account_id and not alert.read then
            count = count + 1
        end
    end
    return count
end

--------------------------------------------------------------------------------
-- 登录历史
--------------------------------------------------------------------------------

--[[
    获取登录历史
    @param account_id string 账户ID
    @param options table 查询选项
    @return table 历史记录
]]
function _M.get_login_history(account_id, options)
    options = options or {}
    local result = {}

    for _, login in ipairs(login_history) do
        if login.account_id == account_id then
            table.insert(result, deep_copy(login))
        end
    end

    -- 按时间倒序
    table.sort(result, function(a, b)
        return a.timestamp > b.timestamp
    end)

    -- 限制
    if options.limit and #result > options.limit then
        for i = #result, options.limit + 1, -1 do
            result[i] = nil
        end
    end

    return result
end

--------------------------------------------------------------------------------
-- 敏感操作验证
--------------------------------------------------------------------------------

--[[
    验证敏感操作权限
    @param account_id string 账户ID
    @param token string 认证令牌
    @return boolean 是否通过
]]
function _M.verify_sensitive_operation(account_id, token)
    if not config.require_reauth_for_sensitive then
        return true
    end

    -- 简化实现：检查会话是否有效
    local account = accounts[account_id]
    if not account then
        return false
    end

    local now = os.time()
    local session_age = now - (account.last_activity or account.updated_at)

    if session_age > config.session_timeout then
        return false
    end

    account.last_activity = now
    return true
end

--------------------------------------------------------------------------------
-- 配置管理
--------------------------------------------------------------------------------

--[[
    设置配置
    @param cfg table 配置
]]
function _M.set_config(cfg)
    if cfg.max_attempts then
        config.max_attempts = cfg.max_attempts
    end
    if cfg.lockout_duration then
        config.lockout_duration = cfg.lockout_duration
    end
    if cfg.alert_on_new_location ~= nil then
        config.alert_on_new_location = cfg.alert_on_new_location
    end
    if cfg.alert_on_new_device ~= nil then
        config.alert_on_new_device = cfg.alert_on_new_device
    end
end

--[[
    获取配置
    @return table 配置
]]
function _M.get_config()
    return deep_copy(config)
end

--------------------------------------------------------------------------------
-- 统计信息
--------------------------------------------------------------------------------

--[[
    获取安全统计
    @param account_id string 账户ID
    @return table 统计
]]
function _M.get_stats(account_id)
    local stats = {
        total_logins = 0,
        successful_logins = 0,
        failed_logins = 0,
        current_status = "unknown",
        lockouts = 0,
        alerts = 0,
        unread_alerts = 0
    }

    for _, login in ipairs(login_history) do
        if login.account_id == account_id then
            stats.total_logins = stats.total_logins + 1
            if login.success then
                stats.successful_logins = stats.successful_logins + 1
            else
                stats.failed_logins = stats.failed_logins + 1
            end
        end
    end

    local status = _M.get_account_status(account_id)
    if status then
        stats.current_status = status.status
        stats.lockouts = status.lockout_count or 0
    end

    stats.alerts = #_M.get_alerts(account_id, {})
    stats.unread_alerts = _M.get_unread_count(account_id)

    return stats
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
