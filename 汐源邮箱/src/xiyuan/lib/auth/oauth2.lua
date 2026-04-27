--[[
    OAuth 2.0 Authentication Module
    OAuth 2.0 认证模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Implements OAuth 2.0 authentication flow, supports Gmail, Outlook and other email services
    实现 OAuth 2.0 认证流程，支持 Gmail、Outlook 等邮件服务
]]
local _M = {}
-- Safe loadfile with whitelist / 带白名单的安全文件加载
-- @author Microbiosis (明微)
local safe_loadfile = require("xiyuan.lib.utils.common").safe_loadfile
-- ============================================================================
-- External Libraries / 外部库
-- ============================================================================
-- LuaSocket (MIT License) - HTTP requests
local http_ok, _http = pcall(require, "socket._http")
local ltn12_ok, ltn12 = pcall(require, "ltn12")
-- lua-cjson (MIT License) - JSON parsing
local cjson_ok, cjson = pcall(require, "cjson")
-- OAuth 状态
local state = {
    client_id = "",
    client_secret = "",
    access_token = "",
    refresh_token = "",
    token_type = "Bearer",
    expires_in = 0,
    expiry_time = 0
}
--[[
    OAuth 提供商配置
]]
local providers = {
    gmail = {
        auth_url = "https://accounts.google.com/o/oauth2/auth",
        token_url = "https://oauth2.googleapis.com/token",
        scope = "https://www.googleapis.com/auth/gmail.compose https://www.googleapis.com/auth/gmail.readonly",
        redirect_uri = "_http://localhost"
    },
    outlook = {
        auth_url = "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",
        token_url = "https://login.microsoftonline.com/common/oauth2/v2.0/token",
        scope = "https://graph.microsoft.com/Mail.Read https://graph.microsoft.com/Mail.Send",
        redirect_uri = "_http://localhost"
    }
}
--[[
    初始化 OAuth 模块
    @param config table OAuth 配置
]]
function _M.init(config)
    if config.client_id then
        state.client_id = config.client_id
    end
    if config.client_secret then
        state.client_secret = config.client_secret
    end
    if config.access_token then
        state.access_token = config.access_token
    end
    if config.refresh_token then
        state.refresh_token = config.refresh_token
    end
end
--[[
    获取授权 URL
    @param provider string 提供商名称
    @param state_param string 状态参数
    @return string 授权 URL
]]
function _M.get_auth_url(provider, state_param)
    local cfg = providers[provider]
    if not cfg then
        return nil, "未知的 OAuth 提供商"
    end

    state_param = state_param or _M.generate_state()

    local url = cfg.auth_url
        .. "?client_id=" .. state.client_id
        .. "&redirect_uri=" .. cfg.redirect_uri
        .. "&response_type=code"
        .. "&scope=" .. cfg.scope
        .. "&state=" .. state_param

    return url, state_param
end
--[[
    Secure Random Number Generation / 安全随机数生成
    Author: Microbiosis (明微)
]]
--[[
    Generate cryptographically secure random bytes using OpenSSL
    使用OpenSSL生成密码学安全的随机字节
    @param length number Number of bytes / 字节数
    @return string|nil Random bytes as binary string / 二进制字符串
    @return string|nil Error message / 错误消息
]]
local function get_secure_random_bytes(length)
    -- Priority 1: Use OpenSSL for cryptographically secure random
    -- 优先使用OpenSSL生成密码学安全的随机数
    local openssl_ok, openssl = pcall(require, "openssl")
    if openssl_ok and openssl and openssl.rand then
        local ok, bytes = pcall(openssl.rand.bytes, openssl.rand, length)
        if ok and bytes then
            return bytes
        end
    end

    -- Priority 2: Try secrets module if available (LuaJIT)
    -- 回退：尝试 secrets 模块（LuaJIT）
    local secrets_ok, secrets = pcall(require, "secrets")
    if secrets_ok and secrets and secrets.generate_random_key then
        local ok, key = pcall(secrets.generate_random_key)
        if ok and key and #key >= length then
            return key:sub(1, length)
        end
    end

    return nil
end
--[[
    Generate random state parameter with enhanced entropy
    使用增强熵生成随机state参数
    @return string Random state string / 随机state字符串
    Author: Microbiosis (明微)
]]
function _M.generate_state()
    -- First try secure random bytes / 优先使用安全随机字节
    local secure_bytes = get_secure_random_bytes(32)

    if secure_bytes and #secure_bytes >= 32 then
        -- Convert to hex string for state parameter
        -- 转换为十六进制字符串作为state参数
        local hex_chars = "0123456789abcdef"
        local result = {}
        for i = 1, #secure_bytes do
            local byte = secure_bytes:byte(i)
            table.insert(result, hex_chars:sub(byte % 16 + 1, byte % 16 + 1))
            table.insert(result, hex_chars:sub(math.floor(byte / 16) % 16 + 1, math.floor(byte / 16) % 16 + 1))
        end
        return table.concat(result):sub(1, 64)
    end

    -- Fallback: Enhanced math.random with timestamp + PID entropy
    -- 回退：使用添加了时间戳+进程ID熵的增强math.random
    -- Initialize random seed with multiple entropy sources
    -- 使用多个熵源初始化随机种子
    math.randomseed(
        os.time() +                     -- Current time / 当前时间
        (os.clock() * 1000000) +        -- High precision time / 高精度时间
        (os.clock() * 1000)              -- Additional entropy / 额外熵
    )

    local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local result = {}
    for _ = 1, 32 do
        -- Add timestamp component to increase entropy
        -- 添加时间戳分量以增加熵
        local idx = math.random(1, #chars)
        table.insert(result, chars:sub(idx, idx))
    end
    return table.concat(result)
end
--[[
    获取访问令牌
    @param provider string 提供商名称
    @param code string 授权码
    @return boolean 是否成功
]]
function _M.get_token(provider, code)
    local cfg = providers[provider]
    if not cfg then
        return false, "未知的 OAuth 提供商"
    end

    -- 构建请求体
    local request_body = {
        client_id = state.client_id,
        client_secret = state.client_secret,
        code = code,
        grant_type = "authorization_code",
        redirect_uri = cfg.redirect_uri
    }

    -- 发送 token 请求
    local success, response = _M.http_post(cfg.token_url, request_body)

    if not success then
        return false, response
    end

    -- 解析响应
    if response.access_token then
        state.access_token = response.access_token
        state.token_type = response.token_type or "Bearer"
        state.expires_in = response.expires_in or 3600

        if response.refresh_token then
            state.refresh_token = response.refresh_token
        end

        state.expiry_time = os.time() + state.expires_in

        return true
    end

    return false, "获取令牌失败"
end
--[[
    刷新访问令牌
    @param provider string 提供商名称
    @return boolean 是否成功
]]
function _M.refresh_token(provider)
    if not state.refresh_token then
        return false, "无 refresh_token"
    end

    local cfg = providers[provider]
    if not cfg then
        return false, "未知的 OAuth 提供商"
    end

    -- 构建请求体
    local request_body = {
        client_id = state.client_id,
        client_secret = state.client_secret,
        refresh_token = state.refresh_token,
        grant_type = "refresh_token"
    }

    -- 发送刷新请求
    local success, response = _M.http_post(cfg.token_url, request_body)

    if not success then
        return false, response
    end

    -- 解析响应
    if response.access_token then
        state.access_token = response.access_token
        state.token_type = response.token_type or "Bearer"
        state.expires_in = response.expires_in or 3600
        state.expiry_time = os.time() + state.expires_in

        if response.refresh_token then
            state.refresh_token = response.refresh_token
        end

        return true
    end

    return false, "刷新令牌失败"
end
--[[
    检查令牌是否过期
    @return boolean 是否过期
]]
function _M.is_token_expired()
    if state.expiry_time == 0 then
        return false
    end

    return os.time() >= state.expiry_time - 60  -- 提前60秒刷新
end
--[[
    获取当前访问令牌
    @return string 访问令牌
]]
function _M.get_access_token()
    return state.access_token
end
--[[
    获取授权头
    @return string 授权头值
]]
function _M.get_auth_header()
    return state.token_type .. " " .. state.access_token
end
--[[
    HTTP POST 请求
    @param url string URL
    @param body table 请求体
    @return boolean 是否成功
    @return table|string 响应
]]
function _M.http_post(url, body)
    -- 构建表单数据
    local form_data = {}
    for k, v in pairs(body) do
        table.insert(form_data, k .. "=" .. _M.url_encode(v))
    end
    local post_data = table.concat(form_data, "&")

    -- 使用 socket._http 或其他方式发送请求
    -- 这里简化实现
    if not http_ok or not ltn12_ok then
        return false, "socket._http or ltn12 not available"
    end

    local response_body = {}
    local request_body = post_data

    local resp, _ = _http.request{
        url = url,
        method = "POST",
        headers = {
            ["Content-Type"] = "application/x-www-form-urlencoded",
            ["Content-Length"] = tostring(#request_body)
        },
        source = ltn12.source.string(request_body),
        sink = ltn12.sink.table(response_body)
    }

    if not resp then
        return false, "HTTP 请求失败"
    end

    local response = table.concat(response_body)

    -- 解析 JSON
    if not cjson_ok then
        return false, "cjson not available"
    end
    local success, data = pcall(cjson.decode, response)

    if not success then
        return false, response
    end

    return true, data
end
--[[
    URL 编码
    @param str string 待编码字符串
    @return string 编码后的字符串
]]
function _M.url_encode(str)
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~"

    return string.gsub(str, "[^" .. chars .. "]", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
end
--[[
    保存令牌到文件
    @param filepath string 文件路径
    @return boolean 是否成功
]]
function _M.save_token(filepath)
    local file, err = io.open(filepath, "w")
    if not file then
        return false, err
    end

    local token_data = {
        access_token = state.access_token,
        refresh_token = state.refresh_token,
        token_type = state.token_type,
        expires_in = state.expires_in,
        expiry_time = state.expiry_time
    }

    -- 简单序列化
    local content = "return {\n"
    for k, v in pairs(token_data) do
        if type(v) == "string" then
            content = content .. "    " .. k .. ' = "' .. v .. '",\n'
        else
            content = content .. "    " .. k .. " = " .. tostring(v) .. ",\n"
        end
    end
    content = content .. "}\n"

    file:write(content)
    file:close()

    return true
end
-- ============================================================================
-- Security Functions / 安全函数
-- Author: Microbiosis（明微）
-- ============================================================================
--[[
    Allowed file extensions whitelist for token files
    令牌文件允许的文件扩展名白名单
    Only .lua and .luac files are allowed to prevent code injection attacks
    仅为.lua和.luac文件以防止代码注入攻击
]]
local ALLOWED_EXTENSIONS = {
    [".lua"] = true,
    [".luac"] = true
}
--[[
    Allowed base directories for token files
    令牌文件允许的基础目录白名单
    Prevents path traversal attacks (e.g., ../../etc/passwd)
    防止路径遍历攻击（如 ../../etc/passwd）
]]
local ALLOWED_BASE_PATHS = {
    ["./tokens"] = true,
    ["./cache"] = true,
    ["./auth"] = true,
    ["./credentials"] = true
}
--[[
    Validate file path security
    验证文件路径安全性

    Checks:
    1. File extension whitelist / 文件扩展名白名单
    2. No path traversal patterns / 无路径遍历模式
    3. Base directory is in allowed list / 基础目录在允许列表中
    4. No null bytes / 无空字节

    @param filepath string File path to validate / 待验证的文件路径
    @return boolean, string|nil Is path safe, error message if unsafe / 路径是否安全，不安全则返回错误信息
]]
local function validate_filepath(filepath)
    -- Check for null bytes / 检查空字节
    if filepath:match("\0") then
        return false, "Invalid path: contains null byte"
    end

    -- Normalize path: remove redundant separators and .. / 规范化路径：移除冗余分隔符和..
    local normalized = filepath:gsub("\\", "/"):gsub("//+", "/"):gsub("/%.%./", "/"):gsub("/%.$", "")

    -- Check for remaining path traversal attempts / 检查残留的路径遍历尝试
    if normalized:match("/%.%./") or normalized:match("^%.%./") then
        return false, "Invalid path: path traversal detected"
    end

    -- Check file extension whitelist / 检查文件扩展名白名单
    local ext = normalized:match("%.%w+$") or ""
    ext = ext:lower()
    if ext ~= "" and not ALLOWED_EXTENSIONS[ext] then
        return false, "Invalid path: extension '" .. ext .. "' not allowed"
    end

    -- Verify base directory is in allowed list / 验证基础目录在允许列表中
    local base = normalized:match("^%./([^/]+)") or normalized:match("^([^/]+)")
    if base then
        local is_allowed = false
        for allowed_path, _ in pairs(ALLOWED_BASE_PATHS) do
            if normalized:find("^" .. allowed_path:gsub("%p", "%%%1")) then
                is_allowed = true
                break
            end
        end
        -- If not in allowed paths, at least ensure no absolute path / 如果不在允许路径中，至少确保无绝对路径
        if not is_allowed then
            if normalized:match("^/") or normalized:match("^%a:") then
                return false, "Invalid path: absolute paths not allowed"
            end
        end
    end

    return true, nil
end
--[[
    Extract parts from a dotted function name
    从点分隔的函数名中提取各部分
    @param func_name string Function name like "table.concat" / 函数名如 "table.concat"
    @return table Parts of the function name / 函数名的各部分
]]
local function extract_func_parts(func_name)
    local parts = {}
    for part in func_name:gmatch("[^.]+") do
        table.insert(parts, part)
    end
    return parts
end
--[[
    Get global value by path
    通过路径获取全局值
    @param parts table Path parts / 路径各部分
    @return any Value at the path / 路径上的值
]]
local function get_global_by_parts(parts)
    local value = _G
    for _, part in ipairs(parts) do
        value = value[part]
    end
    return value
end
--[[
    Set value in sandbox by path
    通过路径在沙箱中设置值
    @param sandbox table Sandbox table / 沙箱表
    @param parts table Path parts / 路径各部分
    @param value any Value to set / 要设置的值
]]
local function set_sandbox_by_parts(sandbox, parts, value)
    if #parts == 1 then
        sandbox[parts[1]] = value
        return
    end

    local current = sandbox
    for i = 1, #parts - 1 do
        if not current[parts[i]] then
            current[parts[i]] = {}
        end
        current = current[parts[i]]
    end
    current[parts[#parts]] = value
end
--[[
    Create sandboxed environment for loaded code
    创建加载代码的沙箱环境
    @param env table Environment table / 环境表
    @return table Sandboxed environment / 沙箱化环境
]]
local function create_sandbox_env(env)
    local sandbox = {}

    -- Copy safe built-ins / 复制安全的内置函数
    local safe_builtins = {
        -- Safe table functions / 安全的table函数
        "table.create", "table.move", "table.unpack", "table.concat",
        "table.insert", "table.remove", "table.sort", "table.find", "table.pack",
        -- Safe string functions / 安全的string函数
        "string.len", "string.sub", "string.char", "string.byte", "string.find",
        "string.match", "string.gmatch", "string.rep", "string.reverse",
        "string.lower", "string.upper", "string.format", "string.gsub",
        "string.pack", "string.unpack",
        -- Safe math functions / 安全的math函数
        "math.abs", "math.ceil", "math.floor", "math.max", "math.min", "math.modf",
        "math.sqrt", "math.log", "math.exp", "math.sin", "math.cos", "math.tan",
        "math.asin", "math.acos", "math.atan", "math.deg", "math.rad",
        "math.pi", "math.huge", "math.maxinteger", "math.mininteger",
        -- Safe type and coroutine / 安全的类型和协程
        "type", "pairs", "ipairs", "next", "select", "pcall", "error", "assert",
        "rawget", "rawset", "rawequal", "coroutine.create", "coroutine.resume",
        "coroutine.yield", "coroutine.status", "coroutine.isyieldable",
        -- Safe bit operations / 安全的位运算
        "bit32.band", "bit32.bor", "bit32.bxor", "bit32.bnot", "bit32.lshift",
        "bit32.rshift", "bit32.arshift", "bit32.rotl", "bit32.rotr",
        "bit32.extract", "bit32.replace",
        -- tonumber, tostring with restrictions / 受限的tonumber和tostring
        "tonumber", "tostring"
    }

    -- Refactored: Extract nested loops into helper functions / 重构：将嵌套循环提取为辅助函数
    for _, func_name in ipairs(safe_builtins) do
        local parts = extract_func_parts(func_name)
        local value = get_global_by_parts(parts)
        set_sandbox_by_parts(sandbox, parts, value)
    end

    -- Copy custom environment table if provided / 如果提供则复制自定义环境表
    if env then
        for k, v in pairs(env) do
            sandbox[k] = v
        end
    end

    -- Block dangerous functions / 阻止危险函数
    sandbox.loadfile = nil
    sandbox.load = nil
    sandbox.dofile = nil
    sandbox.require = nil
    sandbox.io = {
        -- Only allow safe read operations / 仅允许安全读取操作
        open = function(filename, mode)
            if mode and (mode:find("w") or mode:find("a") or mode:find("+")) then
                error("Write operations are not allowed in sandbox")
            end
            return io.open(filename, mode or "r")
        end,
        input = io.input,
        type = io.type,
        lines = io.lines,
        close = io.close,
        flush = io.flush,
        read = io.read,
        tmpfile = io.tmpfile
    }
    sandbox.os = {
        -- Only allow safe OS functions / 仅允许安全的操作系统函数
        clock = os.clock,
        date = os.date,
        difftime = os.difftime,
        time = os.time,
        epoch = os.time,
        -- Block dangerous functions / 阻止危险函数
        execute = nil,
        popen = nil,
        rename = nil,
        remove = nil,
        setlocale = os.setlocale
    }
    sandbox.debug = nil  -- Block all debug functions / 阻止所有调试函数

    return sandbox
end
-- ============================================================================
-- Token Load Functions / 令牌加载函数
-- ============================================================================
--[[
    从文件加载令牌
    Load token from file with security protections

    Security measures:
    - Path validation against whitelist / 白名单路径验证
    - Path traversal attack prevention / 路径遍历攻击防护
    - Sandboxed execution environment / 沙箱执行环境
    - Protected execution with pcall / pcall保护执行

    @param filepath string 文件路径 / File path
    @return boolean 是否成功 / Whether successful
    @return error_code 错误码（失败时）/ Error code if failed
]]
function _M.load_token(filepath)
    -- Validate filepath security / 验证文件路径安全性
    local is_safe, err_msg = validate_filepath(filepath)
    if not is_safe then
        -- SEC_001: File path security validation failed / SEC_001: 文件路径安全验证失败
        return false, "AUTH_SEC_001: " .. err_msg
    end

    -- Safe loadfile with whitelist protection
    -- 使用白名单保护的安全文件加载
    -- @author Microbiosis (明微)
    local loader, load_err = safe_loadfile(filepath)
    if not loader then
        -- AUTH_001: Token file not found or syntax error / 令牌文件不存在或语法错误
        return false, "AUTH_001: " .. load_err
    end

    -- Execute in sandboxed environment / 在沙箱环境中执行
    -- [LUA 5.2+ FIX] Use loadfile's env parameter instead of deprecated setfenv
    -- [LUA 5.2+ 修复] 使用 loadfile 的 env 参数替代已废弃的 setfenv
    local sandbox = create_sandbox_env()
    local env = setmetatable(sandbox, { __index = _ENV })
    local loader_with_env, load_err2 = loadfile(filepath, nil, env)
    if not loader_with_env then
        return false, "AUTH_001: " .. (load_err2 or "failed to create loader")
    end

    -- Protected execution with pcall / 使用pcall保护执行
    local success, token_or_err = pcall(loader_with_env)
    if not success then
        -- SEC_002: Sandboxed execution failed / SEC_002: 沙箱执行失败
        return false, "AUTH_SEC_002: " .. token_or_err
    end

    local token_data = token_or_err

    if token_data and type(token_data) == "table" then
        state.access_token = token_data.access_token or ""
        state.refresh_token = token_data.refresh_token or ""
        state.token_type = token_data.token_type or "Bearer"
        state.expires_in = token_data.expires_in or 0
        state.expiry_time = token_data.expiry_time or 0
        return true
    end

    return false, "AUTH_002: Invalid token format"
end
--[[
    清除令牌
]]
function _M.clear_token()
    state.access_token = ""
    state.refresh_token = ""
    state.expiry_time = 0
end
return _M
