--[[
    IP Reputation Module - RBL/DNSBL Checking & Reputation Scoring
    IP信誉模块 - RBL/DNSBL检查与信誉评分
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides IP reputation checking via RBL/DNSBL queries,
    dynamic blacklist management, and reputation scoring.
    提供通过RBL/DNSBL查询的IP信誉检查、动态黑名单管理和信誉评分。
]]
local _M = {}
-- ============================================================================
-- Dependencies
-- 依赖项
-- ============================================================================
-- Error codes module / 错误码模块
local error_codes = require("xiyuan.core.error_codes")
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
local platform = require("xiyuan.lib.utils.platform")
-- Security utilities module / 安全工具模块
local common = require("xiyuan.lib.utils.common")
local ok, logger_module = pcall(require, "xiyuan.core.logger")
if not ok or not logger_module then
    logger_module = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end
-- ============================================================================
-- Constants
-- 常量
-- ============================================================================
local SEP = package.config:sub(1, 1)
-- Reputation levels / 信誉级别
local ReputationLevel = {
    TRUSTED = "trusted",           -- Whitelisted / 白名单
    LOW_RISK = "low_risk",         -- Normal traffic / 正常流量
    MEDIUM_RISK = "medium_risk",   -- Suspicious / 可疑
    HIGH_RISK = "high_risk",        -- Likely spam source / 可能是垃圾邮件来源
    BLOCKED = "blocked"            -- Blocked / 已阻止
}
-- Check result / 检查结果
local CheckResult = {
    CLEAN = "clean",               -- Not listed / 未列入黑名单
    LISTED = "listed",             -- Listed in blacklist / 列入黑名单
    ERROR = "error"                -- Check error / 检查错误
}
-- ============================================================================
-- Module State
-- 模块状态
-- ============================================================================
local config = {
    -- Enable IP reputation checking / 启用IP信誉检查
    enabled = true,
    -- Cache TTL in seconds / 缓存TTL（秒）
    cache_ttl = 3600,  -- 1 hour
    -- Default timeout for DNS queries (ms) / DNS查询默认超时（毫秒）
    dns_timeout = 5000,
    -- RBL/DNSBL servers to check / 要检查的RBL/DNSBL服务器
    rbl_servers = {
        "zen.spamhaus.org",
        "bl.spamcop.net",
        "dnsbl.sorbs.net",
        "b.barracudacentral.org",
        "bl.emailbasura.org"
    },
    -- Whitelist (always allow) / 白名单（始终允许）
    whitelist = {
        "127.0.0.1",
        "localhost"
    },
    -- Dynamic blacklist / 动态黑名单
    dynamic_blacklist = {},
    -- Reputation thresholds / 信誉阈值
    thresholds = {
        trusted = 90,      -- >= 90: trusted
        low_risk = 60,     -- >= 60: low risk
        medium_risk = 30,  -- >= 30: medium risk
        high_risk = 10,    -- >= 10: high risk
        -- < 10: blocked
    },
    -- Auto-learn from bounces / 从退信自动学习
    auto_learn = true,
    -- Maximum blacklist size / 最大黑名单大小
    max_blacklist_size = 10000,
    -- Enable IPv6 support / 启用IPv6支持
    enable_ipv6 = true
}
local state = {
    -- Cache for reputation results / 信誉结果缓存
    cache = {},
    -- Dynamic blacklist entries / 动态黑名单条目
    blacklist = {},
    -- Whitelist entries / 白名单条目
    whitelist_set = {},
    -- Check statistics / 检查统计
    stats = {
        total_checks = 0,
        clean_checks = 0,
        listed_checks = 0,
        errors = 0,
        by_server = {}
    }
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
    return platform.mkdir(dir)
end
--[[
    Reverse IP address for DNSBL query
    反转IP地址用于DNSBL查询
    @param ip string IP address / IP地址
    @return string Reversed IP / 反转的IP
]]
local function reverse_ip(ip)
    -- Handle IPv4 / 处理IPv4
    local parts = {}
    for part in ip:gmatch("[^%.]+") do
        table.insert(parts, part)
    end

    if #parts == 4 then
        return table.concat({parts[4], parts[3], parts[2], parts[1]}, ".")
    end

    -- Handle IPv6 (simplified) / 处理IPv6（简化）
    -- Remove colons and expand / 移除冒号并扩展
    return ip:gsub(":", "")
end
--[[
    Validate IP address / 验证IP地址
    @param ip string IP address / IP地址
    @return boolean Is valid / 是否有效
    @return string|nil IP type (ipv4/ipv6) / IP类型
]]
local function validate_ip(ip)
    if not ip then return false, nil end

    -- Check IPv4 / 检查IPv4
    if ip:match("^%d+%.%d+%.%d+%.%d+$") then
    -- [REFACTOR: deep nesting detected, depth=4]
        local valid = true
        for part in ip:gmatch("%d+") do
            local num = tonumber(part)
            if not num or num < 0 or num > 255 then
                valid = false
                break
            end
        end
        if valid then return true, "ipv4" end
    end

    -- Check IPv6 / 检查IPv6
    if ip:match("^[%x:]+$") and (ip:match(":") or config.enable_ipv6) then
        return true, "ipv6"
    end

    return false, nil
end
--[[
    Simple DNS lookup using system tools (Security Enhancement)
    使用系统工具进行简单DNS查询（安全增强）

    @param hostname string Hostname to lookup / 要查询的主机名
    @return boolean Found / 是否找到
    @return string|nil IP or error / IP或错误

    Author: Microbiosis (明微)
]]
local function dns_lookup(hostname)
    -- Sanitize hostname input / 清理主机名输入
    local safe_hostname = hostname and tostring(hostname) or ""
    safe_hostname = safe_hostname:gsub('["`;$|&<>]', ''):gsub('%z', '')

    if not safe_hostname or safe_hostname == "" then
        -- IREP_001: Invalid hostname / 无效的主机名
        return false, error_codes.new("IREP_001", "Invalid hostname")
    end

    -- Security Enhancement: Use pcall to protect command execution
    -- 安全增强：使用pcall保护命令执行
    -- Cross-platform: Use nslookup which is available on both Windows and Unix
    -- 跨平台：使用 nslookup 命令（Windows和Unix都支持）
    local cmd = 'nslookup ' .. safe_hostname

    local _, handle = pcall(io.popen, cmd)
    if not handle then
        -- IREP_002: Failed to execute DNS lookup / DNS查询执行失败
        return false, error_codes.new("IREP_002", "Failed to execute DNS lookup")
    end

    local result = handle:read("*a")
    handle:close()

    -- Clean up result / 清理结果
    result = result:gsub("%s+", "")

    if result and result ~= "" and not result:match("no servers") then
        -- Extract IP / 提取IP
        local ip = result:match("(%d+%.%d+%.%d+%.%d+)")
        if ip then
            return true, ip
        end
    end

    return false, nil
end
-- ============================================================================
-- RBL/DNSBL Checking
-- RBL/DNSBL检查
-- ============================================================================
--[[
    Check if IP is listed in a specific RBL
    检查IP是否在特定RBL中
    @param ip string IP address / IP地址
    @param rbl_server string RBL server hostname / RBL服务器主机名
    @return boolean Listed / 是否列入
    @return string|nil Listing reason / 列入原因
    @return string|nil Return code / 返回码
]]
local function check_rbl(ip, rbl_server)
    local reversed = reverse_ip(ip)
    local query_host = reversed .. "." .. rbl_server

    logger_module.debug("Querying RBL: " .. query_host, "ip_reputation")

    local found, result = dns_lookup(query_host)

    if found and result then
        -- Parse return code / 解析返回码
        local return_code = result:match("(%d+%.%d+%.%d+%.%d+)$") or result
        local reason

        -- Common return codes / 常见返回码
        if return_code:match("127%.0%.0%.2") then
            reason = "Direct spam source"
        elseif return_code:match("127%.0%.0%.3") then
            reason = "Spam source (URIBL)"
        elseif return_code:match("127%.0%.0%.4") or return_code:match("127%.0%.0%.5") then
            reason = "Spamhaus SBL/XBL listed"
        elseif return_code:match("127%.0%.0%.6") then
            reason = "Spamhaus PBL listed"
        elseif return_code:match("127%.0%.0%.7") then
            reason = "Spamhaus DROP/EDROP"
        elseif return_code:match("127%.0%.0%.10") or return_code:match("127%.0%.0%.11") then
            reason = "Spamhaus DBL listed"
        else
            reason = "Listed (" .. return_code .. ")"
        end

        return true, reason, return_code
    end

    return false, nil, nil
end
--[[
    Check IP against all configured RBLs
    检查IP是否在所有配置的RBL中
    @param ip string IP address / IP地址
    @return table Check results / 检查结果
]]
local function check_all_rbls(ip)
    local results = {
        ip = ip,
        timestamp = get_timestamp(),
        checks = {},
        any_listed = false,
        servers_listed = 0
    }

    for _, server in ipairs(config.rbl_servers) do
        local listed, reason, code = check_rbl(ip, server)

        results.checks[server] = {
            listed = listed,
            reason = reason,
            code = code
        }

        if listed then
            results.any_listed = true
            results.servers_listed = results.servers_listed + 1
        end

        -- Update stats / 更新统计
        state.stats.by_server[server] = state.stats.by_server[server] or {queries = 0, listed = 0}
        state.stats.by_server[server].queries = state.stats.by_server[server].queries + 1
        if listed then
            state.stats.by_server[server].listed = state.stats.by_server[server].listed + 1
        end
    end

    return results
end
-- ============================================================================
-- Cache Management
-- 缓存管理
-- ============================================================================
--[[
    Get cached result / 获取缓存结果
    @param ip string IP address / IP地址
    @return table|nil Cached result / 缓存结果
]]
local function get_cached(ip)
    local cached = state.cache[ip]
    if not cached then
        return nil
    end

    -- Check if expired / 检查是否过期
    if os.time() - cached.timestamp > config.cache_ttl then
        state.cache[ip] = nil
        return nil
    end

    return cached.data
end
--[[
    Cache result / 缓存结果
    @param ip string IP address / IP地址
    @param data table Result data / 结果数据
]]
local function cache_result(ip, data)
    state.cache[ip] = {
        timestamp = os.time(),
        data = data
    }
end
-- ============================================================================
-- Reputation Scoring
-- 信誉评分
-- ============================================================================
--[[
    Calculate reputation score / 计算信誉评分
    @param ip string IP address / IP地址
    @param check_results table RBL check results / RBL检查结果
    @return number Score (0-100) / 评分(0-100)
    @return string Reputation level / 信誉级别
]]
local function calculate_reputation(ip, check_results)
    local score = 100  -- Start with perfect score / 从满分开始

    -- Deduct for RBL listings / RBL列入扣分
    if check_results.any_listed then
        local listed_count = check_results.servers_listed
        local total_servers = #config.rbl_servers

        -- Deduct based on proportion listed / 根据列入比例扣分
        local deduction = ((listed_count // total_servers) * 60)
        score = score - deduction
    end

    -- Check dynamic blacklist / 检查动态黑名单
    if state.blacklist[ip] then
        local bl_entry = state.blacklist[ip]
        local age_hours = (os.time() - bl_entry.added_at) / 3600

        -- Reduce penalty based on age / 根据年龄减少惩罚
        local base_penalty = 50
        local age_penalty = math.min(age_hours / 24 * 10, 40)  -- Max 40 points over 4 days
        score = score - base_penalty + age_penalty
    end

    -- Ensure within bounds / 确保在范围内
    score = math.max(0, math.min(100, score))

    -- Determine level / 确定级别
    local level
    if score >= config.thresholds.trusted then
        level = ReputationLevel.TRUSTED
    elseif score >= config.thresholds.low_risk then
        level = ReputationLevel.LOW_RISK
    elseif score >= config.thresholds.medium_risk then
        level = ReputationLevel.MEDIUM_RISK
    elseif score >= config.thresholds.high_risk then
        level = ReputationLevel.HIGH_RISK
    else
        level = ReputationLevel.BLOCKED
    end

    return score, level
end
-- ============================================================================
-- Public API
-- 公共API
-- ============================================================================
--[[
    Initialize IP reputation module / 初始化IP信誉模块
    @param options table Configuration options / 配置选项
]]
function _M.init(options)
    if options then
    -- [REFACTOR: deep nesting detected, depth=11]
        if options.enabled ~= nil then config.enabled = options.enabled end
        if options.cache_ttl then config.cache_ttl = options.cache_ttl end
        if options.dns_timeout then config.dns_timeout = options.dns_timeout end
        if options.rbl_servers then config.rbl_servers = options.rbl_servers end
        if options.whitelist then
            for _, ip in ipairs(options.whitelist) do
                config.whitelist[ip] = true
            end
        end
        if options.thresholds then
            for k, v in pairs(options.thresholds) do
                config.thresholds[k] = v
            end
        end
        if options.auto_learn ~= nil then config.auto_learn = options.auto_learn end
        if options.enable_ipv6 ~= nil then config.enable_ipv6 = options.enable_ipv6 end
    end

    -- Build whitelist set / 构建白名单集合
    for _, ip in ipairs(config.whitelist) do
        state.whitelist_set[ip] = true
    end

    -- Load dynamic blacklist from disk / 从磁盘加载动态黑名单
    _M.load_blacklist()

    logger_module.info("IP reputation module initialized", "ip_reputation")
    return true
end
--[[
    Check IP reputation / 检查IP信誉
    @param ip string IP address / IP地址
    @param force_refresh boolean Force refresh (skip cache) / 强制刷新（跳过缓存）
    @return table Reputation result / 信誉结果
]]
function _M.check(ip, force_refresh)
    if not config.enabled then
        return {
            ip = ip,
            allowed = true,
            score = 100,
            level = ReputationLevel.TRUSTED,
            reason = "Module disabled"
        }
    end

    -- Validate IP / 验证IP
    local valid, ip_type = validate_ip(ip)
    if not valid then
        return {
            ip = ip,
            allowed = false,
            score = 0,
            level = ReputationLevel.BLOCKED,
            reason = "Invalid IP address"
        }
    end

    -- Check whitelist / 检查白名单
    if state.whitelist_set[ip] then
        return {
            ip = ip,
            allowed = true,
            score = 100,
            level = ReputationLevel.TRUSTED,
            reason = "Whitelisted"
        }
    end

    -- Check cache / 检查缓存
    if not force_refresh then
        local cached = get_cached(ip)
        if cached then
            logger_module.debug("Cache hit for IP: " .. ip, "ip_reputation")
            return cached
        end
    end

    -- Update stats / 更新统计
    state.stats.total_checks = state.stats.total_checks + 1

    -- Check RBLs / 检查RBL
    local check_results = check_all_rbls(ip)

    -- Calculate reputation / 计算信誉
    local score, level = calculate_reputation(ip, check_results)

    -- Determine if allowed / 决定是否允许
    local allowed = (level ~= ReputationLevel.BLOCKED and level ~= ReputationLevel.HIGH_RISK)

    local result = {
        ip = ip,
        ip_type = ip_type,
        allowed = allowed,
        score = score,
        level = level,
        check_results = check_results,
        timestamp = get_timestamp()
    }

    -- Determine reason / 确定原因
    if level == ReputationLevel.TRUSTED then
        result.reason = "Trusted IP"
    elseif level == ReputationLevel.LOW_RISK then
        result.reason = "Low risk IP"
    elseif level == ReputationLevel.MEDIUM_RISK then
        result.reason = "Medium risk - manual review recommended"
    elseif level == ReputationLevel.HIGH_RISK then
        result.reason = "High risk - " .. (check_results.any_listed and "RBL listed" or "Dynamic blacklist")
    else
        result.reason = check_results.any_listed and "RBL listed" or "Blocked"
    end

    -- Update stats / 更新统计
    if check_results.any_listed then
        state.stats.listed_checks = state.stats.listed_checks + 1
    else
        state.stats.clean_checks = state.stats.clean_checks + 1
    end

    -- Cache result / 缓存结果
    cache_result(ip, result)

    return result
end
--[[
    Quick reputation check (cached) / 快速信誉检查（缓存）
    @param ip string IP address / IP地址
    @return boolean Allowed / 是否允许
    @return number Score / 评分
]]
function _M.quick_check(ip)
    local result = _M.check(ip)
    return result.allowed, result.score
end
--[[
    Add IP to dynamic blacklist / 将IP添加到动态黑名单
    @param ip string IP address / IP地址
    @param reason string Reason for blacklisting / 加入黑名单的原因
    @param duration number Duration in seconds (0 = permanent) / 持续时间（秒，0=永久）
    @return boolean Success / 是否成功
]]
function _M.blacklist(ip, reason, duration)
    if not validate_ip(ip) then
        return false, "Invalid IP"
    end

    -- Check max size / 检查最大大小
    local count = 0
    for _ in pairs(state.blacklist) do
        count = count + 1
    end

    if count >= config.max_blacklist_size and not state.blacklist[ip] then
        return false, "Blacklist full"
    end

    state.blacklist[ip] = {
        reason = reason or "Manual blacklist",
        added_at = os.time(),
        expires_at = duration and duration > 0 and (os.time() + duration) or nil,
        source = "manual"
    }

    -- Clear cache for this IP / 清除此IP的缓存
    state.cache[ip] = nil

    logger_module.info("IP blacklisted: " .. ip .. " - " .. reason, "ip_reputation")
    return true
end
--[[
    Remove IP from dynamic blacklist / 从动态黑名单移除IP
    @param ip string IP address / IP地址
    @return boolean Success / 是否成功
]]
function _M.whitelist_ip(ip)
    if not validate_ip(ip) then
        return false, "Invalid IP"
    end

    if state.blacklist[ip] then
        state.blacklist[ip] = nil
        state.cache[ip] = nil
        logger_module.info("IP removed from blacklist: " .. ip, "ip_reputation")
    end

    return true
end
--[[
    Learn from bounce (auto-blacklist) / 从退信学习（自动加入黑名单）
    @param ip string IP address / IP地址
    @param bounce_info table Bounce information / 退信信息
    @return boolean Learned / 是否学习
]]
function _M.learn_from_bounce(ip, bounce_info)
    if not config.auto_learn then
        return false
    end

    if not validate_ip(ip) then
        return false
    end

    -- Don't blacklist whitelisted IPs / 不对白名单IP加入黑名单
    if state.whitelist_set[ip] then
        return false
    end

    -- Add to blacklist with 24-hour duration initially
    -- 初始加入黑名单，持续24小时
    _M.blacklist(ip, "Bounce: " .. (bounce_info.reason or "Unknown"), 86400)

    return true
end
--[[
    Check if IP is blacklisted / 检查IP是否在黑名单中
    @param ip string IP address / IP地址
    @return boolean Is blacklisted / 是否在黑名单
    @return string|nil Reason / 原因
]]
function _M.is_blacklisted(ip)
    local entry = state.blacklist[ip]
    if not entry then
        return false, nil
    end

    -- Check expiration / 检查过期
    if entry.expires_at and os.time() > entry.expires_at then
        state.blacklist[ip] = nil
        return false, nil
    end

    return true, entry.reason
end
--[[
    Get dynamic blacklist / 获取动态黑名单
    @param limit number Maximum entries / 最大条目数
    @return table Blacklist entries / 黑名单条目
]]
function _M.get_blacklist(limit)
    limit = limit or 100
    local entries = {}
    local count = 0

    for ip, entry in pairs(state.blacklist) do
        -- Check expiration / 检查过期
        if entry.expires_at and os.time() > entry.expires_at then
            state.blacklist[ip] = nil
        else
            table.insert(entries, {
                ip = ip,
                reason = entry.reason,
                added_at = entry.added_at,
                expires_at = entry.expires_at,
                age_hours = ((os.time() - entry.added_at) // 3600)
            })
            count = count + 1

            if count >= limit then break end
        end
    end

    return entries
end
--[[
    Save blacklist to disk / 保存黑名单到磁盘
    @param filepath string File path / 文件路径
    @return boolean Success / 是否成功
]]
function _M.save_blacklist(filepath)
    filepath = filepath or "./config/ip_blacklist.json"
    ensure_dir(filepath:match("^(.+)[/\\][^/\\]+$") or ".")

    local f = io.open(filepath, "w")
    if not f then
        return false
    end

    local data = _M.dump_data_json(state.blacklist)
    f:write(data)
    f:close()

    logger_module.info("Blacklist saved to: " .. filepath, "ip_reputation")
    return true
end
--[[
    Load blacklist from disk / 从磁盘加载黑名单
    @param filepath string File path / 文件路径
    @return number Entries loaded / 加载的条目数
]]
function _M.load_blacklist(filepath)
    filepath = filepath or "./config/ip_blacklist.json"

    local f = io.open(filepath, "r")
    if not f then
        return 0
    end

    local content = f:read("*a")
    f:close()

    local success, data = pcall(function()
        -- Use safe JSON decoding instead of loadstring
        -- 使用安全的 JSON 解码替代 loadstring
        return common.safe_json_decode(content)
    end)

    if success and data then
        for ip, entry in pairs(data) do
            -- Don't load expired entries / 不加载过期条目
            if not entry.expires_at or os.time() < entry.expires_at then
                state.blacklist[ip] = entry
            end
        end
    end

    local count = 0
    for _ in pairs(state.blacklist) do
        count = count + 1
    end

    logger_module.info("Blacklist loaded: " .. count .. " entries", "ip_reputation")
    return count
end
--[[
    Clear cache / 清除缓存
    @param ip string Optional specific IP / 可选特定IP
]]
function _M.clear_cache(ip)
    if ip then
        state.cache[ip] = nil
    else
        state.cache = {}
    end
end
--[[
    Get statistics / 获取统计
    @return table Statistics / 统计
]]
function _M.get_stats()
    return {
        total_checks = state.stats.total_checks,
        clean_checks = state.stats.clean_checks,
        listed_checks = state.stats.listed_checks,
        errors = state.stats.errors,
        by_server = state.stats.by_server,
        cache_size = #state.cache,
        blacklist_size = #state.blacklist,
        whitelist_size = #state.whitelist_set
    }
end
--[[
    Add RBL server / 添加RBL服务器
    @param server string Server hostname / 服务器主机名
]]
function _M.add_rbl_server(server)
    for _, s in ipairs(config.rbl_servers) do
        if s == server then
            return false  -- Already exists / 已存在
        end
    end
    table.insert(config.rbl_servers, server)
    return true
end
--[[
    Remove RBL server / 移除RBL服务器
    @param server string Server hostname / 服务器主机名
]]
function _M.remove_rbl_server(server)
    for i, s in ipairs(config.rbl_servers) do
        if s == server then
            table.remove(config.rbl_servers, i)
            return true
        end
    end
    return false
end
--[[
    Get configuration / 获取配置
    @return table Configuration / 配置
]]
function _M.get_config()
    return {
        enabled = config.enabled,
        cache_ttl = config.cache_ttl,
        rbl_servers = config.rbl_servers,
        thresholds = config.thresholds,
        auto_learn = config.auto_learn,
        enable_ipv6 = config.enable_ipv6
    }
end
-- ============================================================================
-- Utility Functions
-- 工具函数
-- ============================================================================
function _M.dump_data_json(data)
    local function escape_str(s)
        s = tostring(s)
        s = s:gsub('\\', '\\\\')
        s = s:gsub('"', '\\"')
        s = s:gsub('\n', '\\n')
        s = s:gsub('\r', '\\r')
        s = s:gsub('\t', '\\t')
        return '"' .. s .. '"'
    end

    local function format_value(v)
        if type(v) == "string" then
            return escape_str(v)
        elseif type(v) == "number" then
            return tostring(v)
        elseif type(v) == "boolean" then
            return tostring(v)
        elseif type(v) == "nil" then
            return "null"
        elseif type(v) == "table" then
            local items = {}
            local is_array = #v > 0
            for k, val in pairs(v) do
                local key_str = is_array and "" or escape_str(tostring(k)) .. ":"
                table.insert(items, key_str .. format_value(val))
            end
            return "{" .. table.concat(items, ",") .. "}"
        else
            return escape_str(tostring(v))
        end
    end

    return format_value(data)
end
-- ============================================================================
-- Exported Constants
-- 导出的常量
-- ============================================================================
_M.ReputationLevel = ReputationLevel
_M.CheckResult = CheckResult
return _M
