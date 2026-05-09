--[[
XiYuanOAuth2.lua - XiYuan Mailbox OAuth 2.0 认证模块

汐源邮箱 - 潮汐之源，连接无限

OAuth 2.0 认证实现，支持 Google、Microsoft、Yahoo 等主要邮件提供商。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanOAuth2 OAuth 2.0 认证类
-- @type XiYuanOAuth2
local setmetatable = setmetatable
local XiYuanOAuth2 = {}
XiYuanOAuth2.__index = XiYuanOAuth2

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- OAuth 2.0 提供商配置
XiYuanOAuth2.PROVIDER = {
    GOOGLE = "google",
    MICROSOFT = "microsoft",
    OUTLOOK = "outlook",
    YAHOO = "yahoo",
    CUSTOM = "custom",
}

--- OAuth 提供商默认配置
XiYuanOAuth2.PROVIDER_CONFIG = {
    [XiYuanOAuth2.PROVIDER.GOOGLE] = {
        name = "Google",
        auth_url = "https://accounts.google.com/o/oauth2/v2/auth",
        token_url = "https://oauth2.googleapis.com/token",
        revoke_url = "https://oauth2.googleapis.com/revoke",
        scopes = {
            email = "email",
            profile = "profile",
            gmail_readonly = "https://www.googleapis.com/auth/gmail.readonly",
            gmail_send = "https://www.googleapis.com/auth/gmail.send",
            gmail_modify = "https://www.googleapis.com/auth/gmail.modify",
            gmail_labels = "https://www.googleapis.com/auth/gmail.labels",
        },
    },
    [XiYuanOAuth2.PROVIDER.MICROSOFT] = {
        name = "Microsoft",
        auth_url = "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",
        token_url = "https://login.microsoftonline.com/common/oauth2/v2.0/token",
        revoke_url = "https://login.microsoftonline.com/common/oauth2/v2.0/logout",
        scopes = {
            email = "email",
            profile = "openid profile",
            mail_read = "Mail.Read",
            mail_send = "Mail.Send",
            mail_readwrite = "Mail.ReadWrite",
            offline_access = "offline_access",
        },
    },
    [XiYuanOAuth2.PROVIDER.OUTLOOK] = {
        name = "Outlook",
        auth_url = "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",
        token_url = "https://login.microsoftonline.com/common/oauth2/v2.0/token",
        revoke_url = "https://login.microsoftonline.com/common/oauth2/v2.0/logout",
        scopes = {
            email = "email",
            profile = "openid profile",
            mail_read = "Mail.Read",
            mail_send = "Mail.Send",
            mail_readwrite = "Mail.ReadWrite",
            offline_access = "offline_access",
        },
    },
    [XiYuanOAuth2.PROVIDER.YAHOO] = {
        name = "Yahoo",
        auth_url = "https://api.login.yahoo.com/oauth2/request_auth",
        token_url = "https://api.login.yahoo.com/oauth2/get_token",
        revoke_url = "https://api.login.yahoo.com/oauth2/revoke",
        scopes = {
            email = "email",
            profile = "sdct-w",
            mail_ro = "mail-r",
            mail_rw = "mail-w",
        },
    },
}

--- 令牌类型
XiYuanOAuth2.TOKEN_TYPE = {
    BEARER = "Bearer",
}

--- OAuth 错误类型
XiYuanOAuth2.ERROR = {
    INVALID_REQUEST = "invalid_request",
    INVALID_CLIENT = "invalid_client",
    INVALID_GRANT = "invalid_grant",
    UNAUTHORIZED_CLIENT = "unauthorized_client",
    UNSUPPORTED_GRANT_TYPE = "unsupported_grant_type",
    INVALID_SCOPE = "invalid_scope",
    ACCESS_DENIED = "access_denied",
    SERVER_ERROR = "server_error",
    TEMPORARILY_UNAVAILABLE = "temporarily_unavailable",
    NETWORK_ERROR = "network_error",
    TOKEN_EXPIRED = "token_expired",
    TOKEN_REVOKED = "token_revoked",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建 OAuth2 客户端 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table config 配置 @en Create new instance
-- @treturn XiYuanOAuth2 OAuth2 客户端 @en Create new instance
--- 初始化 OAuth2 @en Initialize OAuth2
--- 创建 OAuth2 实例 @en Create OAuth2 instance
-- @tparam table config 配置 @en Configuration
-- @treturn XiYuanOAuth2 OAuth2 实例 @en OAuth2 instance
function XiYuanOAuth2.new(config)
    local self = setmetatable({}, XiYuanOAuth2)

    self._config = config or {}
    self._provider = self._config.provider or XiYuanOAuth2.PROVIDER.GOOGLE
    self._provider_config = XiYuanOAuth2.PROVIDER_CONFIG[self._provider] or {}

    -- 客户端凭证
    self._client_id = self._config.client_id
    self._client_secret = self._config.client_secret
    self._redirect_uri = self._config.redirect_uri or "http://localhost:8080/callback"

    -- 状态
    self._state = nil
    self._code_verifier = nil
    self._token = nil

    -- HTTP 客户端 (简化实现)
    self._http = self:_create_http_client()

    return self
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

--- 配置 OAuth2 客户端
-- @function configure @en Configure
-- @tparam table config 配置
-- @treturn XiYuanOAuth2 self
--- 配置 OAuth2 @en Configure OAuth2
--- 配置 OAuth2 @en Configure OAuth2
-- @tparam table config 配置信息 @en Configuration
function XiYuanOAuth2:configure(config)
    for key, value in pairs(config) do
        self._config[key] = value
    end

    if config.provider then
        self._provider = config.provider
        self._provider_config = XiYuanOAuth2.PROVIDER_CONFIG[self._provider] or {}
    end

    if config.client_id then
        self._client_id = config.client_id
    end

    if config.client_secret then
        self._client_secret = config.client_secret
    end

    if config.redirect_uri then
        self._redirect_uri = config.redirect_uri
    end

    return self
end

--- 获取配置
-- @function get_config
-- @treturn table 配置
--- 获取配置 @en Get configuration
function XiYuanOAuth2:get_config()
    return {
        provider = self._provider,
        client_id = self._client_id,
        redirect_uri = self._redirect_uri,
    }
end

--- 获取提供商配置
-- @function get_provider_config
-- @treturn table 提供商配置
--- 获取提供者配置 @en Get provider config
function XiYuanOAuth2:get_provider_config()
    return self._provider_config
end

------------------------------------------------------------------------------
-- PKCE 支持
------------------------------------------------------------------------------

--- 生成代码挑战
-- @function _generate_code_challenge
-- @tparam string verifier 验证码
-- @treturn string 代码挑战
-- @local
--- 生成代码挑战 @en Generate code challenge
function XiYuanOAuth2:_generate_code_challenge(verifier)
    -- SHA256 hash + Base64URL encoding
    -- 简化实现
    return verifier
end

--- 生成代码验证器
-- @function _generate_code_verifier
-- @tparam number length 长度
-- @treturn string 代码验证器
-- @local
--- 生成代码验证器 @en Generate code verifier
function XiYuanOAuth2:_generate_code_verifier(length)
    length = length or 64
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    local result = {}

    math.randomseed(os.time() + #chars)

    for i = 1, length do
        local pos = math.random(1, #chars)
        table.insert(result, chars:sub(pos, pos))
    end

    return table.concat(result)
end

--- 生成状态参数
-- @function _generate_state
-- @treturn string 状态
-- @local
--- 生成状态值 @en Generate state
function XiYuanOAuth2:_generate_state()
    math.randomseed(os.time())
    local bytes = table.create(16, 0)
    for i = 1, 16 do
        bytes[i] = string.format("%02x", math.random(0, 255))
    end
    return table.concat(bytes)
end

------------------------------------------------------------------------------
-- 授权流程
------------------------------------------------------------------------------

--- 获取授权 URL
-- @function get_authorization_url
-- @tparam table options 选项
-- @tparam[opt] function callback 回调
-- @treturn string 授权 URL
--- 获取授权 URL @en Get authorization URL
--- 获取授权 URL @en Get authorization URL
-- @tparam[opt] table options 选项 @en Options
-- @treturn string 授权 URL @en Authorization URL
function XiYuanOAuth2:get_authorization_url(options)
    options = options or {}

    local scopes = options.scopes or { self._provider_config.scopes.email, self._provider_config.scopes.gmail_readonly }
    local scope_str = type(scopes) == "table" and table.concat(scopes, " ") or scopes

    -- 生成 PKCE 参数
    self._code_verifier = self:_generate_code_verifier()
    local code_challenge = self:_generate_code_challenge(self._code_verifier)

    -- 生成状态
    self._state = self:_generate_state()

    -- 构建 URL 参数
    local params = {
        client_id = self._client_id,
        redirect_uri = self._redirect_uri,
        response_type = "code",
        scope = scope_str,
        state = self._state,
        code_challenge = code_challenge,
        code_challenge_method = "S256",
        access_type = options.offline_access and "offline" or "online",
        prompt = options.prompt or "consent",
    }

    return self._provider_config.auth_url .. "?" .. self:_encode_params(params)
end

--- 交换授权码获取令牌
-- @function exchange_code
-- @tparam string code 授权码
-- @tparam[opt] function callback 回调
-- @treturn table|nil 令牌信息
--- 交换授权码 @en Exchange authorization code
--- 交换授权码 @en Exchange code for tokens
-- @tparam string code 授权码 @en Authorization code
-- @tparam[opt] function callback 回调 @en Callback
-- @treturn table 令牌信息 @en Token info
function XiYuanOAuth2:exchange_code(code, callback)
    if not code then
        return self:_error("missing_code", "Authorization code is required")
    end

    local data = {
        client_id = self._client_id,
        client_secret = self._client_secret,
        code = code,
        grant_type = "authorization_code",
        redirect_uri = self._redirect_uri,
        code_verifier = self._code_verifier,
    }

    return self:_request_token(data)
end

--- 刷新令牌
-- @function refresh_token
-- @tparam string refresh_token 刷新令牌
-- @tparam[opt] function callback 回调
-- @treturn table|nil 新的令牌信息
--- 刷新令牌 @en Refresh token
--- 刷新令牌 @en Refresh access token
-- @tparam string refresh_token 刷新令牌 @en Refresh token
-- @tparam[opt] function callback 回调 @en Callback
-- @treturn table 新令牌信息 @en New token info
function XiYuanOAuth2:refresh_token(refresh_token, callback)
    if not refresh_token then
        return self:_error("missing_refresh_token", "Refresh token is required")
    end

    local data = {
        client_id = self._client_id,
        client_secret = self._client_secret,
        refresh_token = refresh_token,
        grant_type = "refresh_token",
    }

    return self:_request_token(data)
end

--- 撤销令牌
-- @function revoke_token
-- @tparam string token 令牌
-- @tparam[opt] function callback 回调
-- @treturn boolean 是否成功
--- 撤销令牌 @en Revoke token
--- 撤销令牌 @en Revoke token
-- @tparam string token 令牌 @en Token
-- @tparam[opt] function callback 回调 @en Callback
function XiYuanOAuth2:revoke_token(token, callback)
    if not token then
        return false
    end

    local params = {
        token = token,
        client_id = self._client_id,
        client_secret = self._client_secret,
    }

    local http = self._http
    local ok, err = http:post(http, self._provider_config.revoke_url, params)
    return ok
end

------------------------------------------------------------------------------
-- 令牌管理
------------------------------------------------------------------------------

--- 设置令牌
-- @function set_token
-- @tparam table token 令牌
--- 设置令牌 @en Set token
--- 设置令牌 @en Set access token
-- @tparam table token 令牌信息 @en Token info
function XiYuanOAuth2:set_token(token)
    self._token = token
    self._token.received_at = os.time()
end

--- 获取令牌
-- @function get_token
-- @treturn table|nil 令牌
--- 获取令牌 @en Get token
--- 获取令牌 @en Get access token
-- @treturn table 令牌信息 @en Token info
function XiYuanOAuth2:get_token()
    return self._token
end

--- 清除令牌
-- @function clear_token
--- 清除令牌 @en Clear token
--- 清除令牌 @en Clear token
function XiYuanOAuth2:clear_token()
    self._token = nil
end

--- 检查令牌是否过期
-- @function is_token_expired
-- @treturn boolean 是否过期
--- 检查令牌是否过期 @en Check if token expired
--- 检查令牌是否过期 @en Check if token is expired
-- @treturn boolean 是否过期 @en Is expired
function XiYuanOAuth2:is_token_expired()
    if not self._token then
        return true
    end

    local expires_at = self._token.expires_at or (self._token.received_at + self._token.expires_in)
    local buffer = 300 -- 5分钟缓冲

    return os.time() >= (expires_at - buffer)
end

--- 获取访问令牌
-- @function get_access_token
-- @tparam[opt] function callback 回调
-- @treturn string|nil 访问令牌
--- 获取访问令牌 @en Get access token (auto-refresh if needed)
-- @tparam[opt] function callback 回调 @en Callback
-- @treturn string 访问令牌 @en Access token
function XiYuanOAuth2:get_access_token(callback)
    if self:is_token_expired() and self._token and self._token.refresh_token then
        -- 尝试刷新
        local new_token = self:refresh_token(self._token.refresh_token)
        if new_token then
            self:set_token(new_token)
        end
    end

    if self._token then
        return self._token.access_token
    end

    return nil
end

--- 生成认证头
-- @function get_auth_header
-- @tparam[opt] string token 令牌
-- @treturn string|nil 认证头
--- 获取认证头 @en Get authorization header
-- @tparam string token 令牌 @en Token
-- @treturn string 认证头值 @en Authorization header value
function XiYuanOAuth2:get_auth_header(token)
    token = token or self:get_access_token()
    if token then
        return "Bearer " .. token
    end
    return nil
end

------------------------------------------------------------------------------
-- HTTP 请求
------------------------------------------------------------------------------

--- 发送令牌请求
-- @function _request_token
-- @tparam table data 请求数据
-- @treturn table|nil 令牌信息
-- @local
function XiYuanOAuth2:_request_token(data)
    local http = self._http
    local ok, response = http:post(self._provider_config.token_url, data)

    if not ok then
        return self:_error("network_error", response or "Failed to request token")
    end

    local result = self:_parse_json(response)

    if result.error then
        return self:_error(result.error, result.error_description or result.error)
    end

    -- 标准化令牌响应
    local token = {
        access_token = result.access_token,
        token_type = result.token_type or XiYuanOAuth2.TOKEN_TYPE.BEARER,
        expires_in = result.expires_in,
        expires_at = result.expires_in and (os.time() + result.expires_in) or nil,
        refresh_token = result.refresh_token,
        id_token = result.id_token,
        scope = result.scope,
        received_at = os.time(),
    }

    self._token = token
    self._code_verifier = nil

    return token
end

--- 创建 HTTP 客户端 (简化实现)
-- @function _create_http_client
-- @treturn table HTTP 客户端
-- @local
function XiYuanOAuth2:_create_http_client()
    local http = {}
    -- 检测 socket 是否可用
    local socket_ok, socket_mod = pcall(require, "socket")

    function http:post(url, data)
        if not socket_ok then
            return false, "network unavailable: socket module not found"
        end
        local socket = socket_mod
        local https = require("ssl")

        -- 解析 URL
        local host, port, path = url:match("https?://([^:]+):?(%d*)(/?.*)")
        port = port and tonumber(port) or 80
        path = path or "/"

        -- 创建 TCP 连接
        local tcp = socket.tcp()
        if not tcp then
            return false, "Failed to create socket"
        end

        tcp:settimeout(30)

        -- 连接
        local ok, err = tcp:connect(host, port)
        if not ok then
            return false, "Connection failed: " .. tostring(err)
        end

        -- HTTPS
        if port == 443 then
            local params = {
                mode = "client",
                protocol = "TLSv1_2",
                verify = "peer",
            }
            tcp = https.wrap(tcp, params)
            tcp:dohandshake()
        end

        -- 构建请求
        local boundary = string.format("%08x", math.random(0, 0xFFFFFFFF))
        local body_parts = {}

        for key, value in pairs(data) do
            if value then
                table.insert(body_parts, string.format(
                    "--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n",
                    boundary, key, tostring(value)
                ))
            end
        end

        local body = table.concat(body_parts, "") .. "--" .. boundary .. "--"

        local request = string.format(
            "POST %s HTTP/1.1\r\n" ..
            "Host: %s\r\n" ..
            "Content-Type: multipart/form-data; boundary=%s\r\n" ..
            "Content-Length: %d\r\n" ..
            "Accept: application/json\r\n" ..
            "\r\n",
            path, host, boundary, #body
        )

        -- 发送请求
        local sent, err = tcp:send(request .. body)
        if not sent then
            return false, "Send failed: " .. tostring(err)
        end

        -- 接收响应
        local response = {}
        while true do
            local chunk, err = tcp:receive("*l")
            if not chunk then
                if err == "closed" then
                    break
                end
                return false, "Receive failed: " .. tostring(err)
            end
            table.insert(response, chunk)

            -- 检测响应结束
            if chunk == "" then
                break
            end
        end

        tcp:close()

        -- 解析响应
        local status_line = response[1]
        local status = status_line and status_line:match("HTTP/%d%.%d%s+(%d+)")

        if status and tonumber(status) == 200 then
            -- 跳过头部
            local body_start = 1
            for i, line in ipairs(response) do
                if line == "" then
                    body_start = i + 1
                    break
                end
            end

            local body = table.concat(response, "\n", body_start)
            return true, body
        else
            return false, "HTTP " .. tostring(status)
        end
    end

    return http
end

--- 编码参数
-- @function _encode_params
-- @tparam table params 参数表
-- @treturn string 编码后的参数字符串
-- @local
function XiYuanOAuth2:_encode_params(params)
    local parts = {}
    for key, value in pairs(params) do
        if value then
            table.insert(parts, string.format("%s=%s",
                self:_url_encode(key),
                self:_url_encode(tostring(value))
            ))
        end
    end
    return table.concat(parts, "&")
end

--- URL 编码
-- @function _url_encode
-- @tparam string str 字符串
-- @treturn string 编码后的字符串
-- @local
function XiYuanOAuth2:_url_encode(str)
    return (string.gsub(str, "([^%w%-_.~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end))
end

--- 解析 JSON (简化实现)
-- @function _parse_json
-- @tparam string json JSON 字符串
-- @treturn table 解析后的对象
-- @local
function XiYuanOAuth2:_parse_json(json)
    -- 简化实现，实际应使用 cjson 或 dkjson
    local result = {}

    -- 基本解析
    json = json:gsub('"', '\\"')
    json = json:gsub("'", "\\'")

    -- 解析键值对
    for raw_key, raw_value in json:gmatch('"([^"]+)"%s*:%s*"?([^",}]*)"?') do
        local key = raw_key
        local value = raw_value
        -- 尝试解析数字
        local num = tonumber(value)
        if num then
            result[key] = num
        elseif value == "true" then
            result[key] = true
        elseif value == "false" then
            result[key] = false
        else
            result[key] = value
        end
    end

    return result
end

--- 创建错误对象
-- @function _error
-- @tparam string error_type 错误类型
-- @tparam string message 错误消息
-- @treturn nil
-- @local
function XiYuanOAuth2:_error(error_type, message)
    return false, {
        error = error_type,
        message = message,
    }
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 生成用户凭证 (用于测试)
-- @function generate_test_token
-- @tparam string email 邮箱
-- @tparam[opt] string name 用户名
-- @treturn table 测试令牌
function XiYuanOAuth2.generate_test_token(email, name)
    return {
        access_token = "test_access_token_" .. tostring(os.time()),
        token_type = XiYuanOAuth2.TOKEN_TYPE.BEARER,
        expires_in = 3600,
        expires_at = os.time() + 3600,
        refresh_token = "test_refresh_token_" .. tostring(os.time()),
        scope = "email profile",
        email = email,
        name = name or "Test User",
    }
end

--- 获取提供商名称
-- @function get_provider_name
-- @treturn string 提供商名称
function XiYuanOAuth2:get_provider_name()
    return self._provider_config.name or self._provider
end

--- 检查是否支持刷新
-- @function supports_refresh
-- @treturn boolean 是否支持刷新
function XiYuanOAuth2:supports_refresh()
    return self._token and self._token.refresh_token ~= nil
end

------------------------------------------------------------------------------
-- 元方法
------------------------------------------------------------------------------
-- 令牌持久化
------------------------------------------------------------------------------

--- 保存令牌到文件
function XiYuanOAuth2:save_token(path)
    if not self._token then
        return false, "No token to save"
    end
    local file, err = io.open(path, "w")
    if not file then return false, err or "Failed to open file" end
    file:write(self:_stringify_json(self._token))
    file:close()
    return true, nil
end

--- 从文件加载令牌
function XiYuanOAuth2:load_token(path)
    local file, err = io.open(path, "r")
    if not file then return nil, err or "Failed to open file" end
    local content = file:read("*a")
    file:close()
    local token_data = self:_parse_json(content)
    if not token_data then return nil, "Invalid token file" end
    self._token = token_data
    return token_data
end

--- 序列化为 JSON 字符串
function XiYuanOAuth2:_stringify_json(obj)
    return require("cjson").encode(obj)
end

------------------------------------------------------------------------------
-- IMAP/SMTP XOAUTH2 辅助
------------------------------------------------------------------------------

--- 生成 Gmail XOAUTH2 认证字符串
function XiYuanOAuth2:get_gmail_xoauth2_string(email)
    local access_token = self:get_access_token()
    if not access_token then return nil, "No access token" end
    return string.format("user=%s\1auth=Bearer %s\1", email, access_token)
end

--- 生成 Outlook XOAUTH2 认证字符串
function XiYuanOAuth2:get_outlook_xoauth2_string(email)
    local access_token = self:get_access_token()
    if not access_token then return nil, "No access token" end
    return string.format("user=%s\1auth=Bearer %s\1", email, access_token)
end

------------------------------------------------------------------------------

function XiYuanOAuth2:__tostring()
    return string.format("XiYuanOAuth2<%s, provider=%s>",
        tostring(self):sub(8),
        self:get_provider_name()
    )
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanOAuth2
