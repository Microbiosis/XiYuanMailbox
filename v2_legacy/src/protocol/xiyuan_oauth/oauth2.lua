---
--- OAuth 认证模块
--- 汐源邮箱协议服务层 - OAuth2 实现
---

local xiyuan = require("xiyuan")
local xiyuan_utils = require("xiyuan.xiyuan_utils")
local xiyuan_string = require("xiyuan.xiyuan_utils").string
local xiyuan_event = require("xiyuan.xiyuan_event")
local xiyuan_error = require("xiyuan.xiyuan_error")

local xiyuan_oauth = {}

-- ============================================
-- OAuth 提供商配置
-- ============================================

local PROVIDERS = {
    -- Google
    google = {
        auth_url = "https://accounts.google.com/o/oauth2/v2/auth",
        token_url = "https://oauth2.googleapis.com/token",
        revoke_url = "https://oauth2.googleapis.com/revoke",
        scopes = {
            email = "https://www.googleapis.com/auth/userinfo.email",
            imap = "https://www.googleapis.com/auth/gmail.modify",
            smtp = "https://www.googleapis.com/auth/gmail.modify",
        },
        default_scopes = {
            "https://www.googleapis.com/auth/userinfo.email",
            "https://www.googleapis.com/auth/gmail.modify",
        },
    },

    -- Microsoft (Outlook)
    microsoft = {
        auth_url = "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",
        token_url = "https://login.microsoftonline.com/common/oauth2/v2.0/token",
        revoke_url = "https://login.microsoftonline.com/common/oauth2/v2.0/logout",
        scopes = {
            email = "email",
            imap = "https://outlook.office365.com/IMAP.AccessAsUser.All",
            smtp = "https://outlook.office365.com/SMTP.Send",
        },
        default_scopes = {
            "offline_access",
            "email",
            "https://outlook.office365.com/IMAP.AccessAsUser.All",
            "https://outlook.office365.com/SMTP.Send",
        },
    },

    -- Generic OAuth2
    generic = {
        auth_url = nil,
        token_url = nil,
        revoke_url = nil,
        scopes = {},
        default_scopes = {},
    },
}

-- ============================================
-- OAuth2 客户端
-- ============================================

local oauth2_client = {}
oauth2_client.__index = oauth2_client

--- 创建 OAuth2 客户端
local function new_oauth2_client(config)
    local self = setmetatable({}, oauth2_client)

    -- 配置
    self.config = xiyuan_utils.table.merge({
        provider = "generic",
        client_id = nil,
        client_secret = nil,
        redirect_uri = "http://localhost:8080/oauth/callback",
        scope = nil,
        state = nil,
        code_verifier = nil,
        code_challenge = nil,
    }, config or {})

    -- 提供商配置
    self.provider_config = PROVIDERS[self.config.provider] or PROVIDERS.generic

    -- 状态
    self.access_token = nil
    self.refresh_token = nil
    self.token_type = nil
    self.expires_at = nil
    self.scope = nil

    -- 事件
    self.event = xiyuan_event.new()

    -- 日志
    self.logger = xiyuan and xiyuan.log and xiyuan.log.get_logger and xiyuan.log.get_logger("oauth") or {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end,
    }

    return self
end

--- 生成随机字符串
local function random_string(length)
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    local result = {}
    for i = 1, length do
        local rand = math.random(1, #chars)
        result[i] = chars:sub(rand, rand)
    end
    return table.concat(result)
end

--- 生成 PKCE 代码验证器
function oauth2_client:generate_code_verifier(length)
    length = length or 128
    self.config.code_verifier = random_string(length)
    return self.config.code_verifier
end

--- 计算 PKCE 代码挑战 (S256 方法)
function oauth2_client:generate_code_challenge()
    if not self.config.code_verifier then
        self:generate_code_verifier()
    end
    -- Base64URL 编码的 SHA256
    local hash = xiyuan_string.sha256(self.config.code_verifier)
    -- 转换为 Base64URL
    local challenge = xiyuan_string.base64_encode(hash):gsub("%+", "-"):gsub("/", "_"):gsub("=", "")
    self.config.code_challenge = challenge
    return challenge
end

--- 生成状态参数
function oauth2_client:generate_state()
    self.config.state = random_string(32)
    return self.config.state
end

--- 构建授权 URL
function oauth2_client:get_authorization_url(options)
    options = options or {}
    local auth_url = self.provider_config.auth_url
    if not auth_url then
        return nil, xiyuan_error.new("CFG", 6001, "Auth URL not configured for provider")
    end

    -- 确定 scope
    local scope
    if options.scope then
        scope = options.scope
    elseif self.config.scope then
        scope = self.config.scope
    else
        scope = table.concat(self.provider_config.default_scopes, " ")
    end

    -- PKCE
    if options.pkce ~= false then
        if not self.config.code_challenge then
            self:generate_code_challenge()
        end
    end

    -- State
    if not self.config.state and options.generate_state ~= false then
        self:generate_state()
    end

    -- 构建参数
    local params = {
        client_id = self.config.client_id,
        response_type = "code",
        redirect_uri = self.config.redirect_uri,
        scope = scope,
        state = self.config.state,
    }

    -- 添加 PKCE
    if self.config.code_challenge then
        params.code_challenge = self.config.code_challenge
        params.code_challenge_method = "S256"
    end

    -- 添加额外参数
    if options.login_hint then
        params.login_hint = options.login_hint
    end
    if options.prompt then
        params.prompt = options.prompt
    end

    -- 构建 URL
    local url = auth_url .. "?"
    local parts = {}
    for k, v in pairs(params) do
        table.insert(parts, xiyuan_string.url_encode(k) .. "=" .. xiyuan_string.url_encode(v))
    end
    url = url .. table.concat(parts, "&")

    self.logger.info("Generated authorization URL")
    return url
end

--- 从授权码获取令牌
function oauth2_client:exchange_code(code)
    local token_url = self.provider_config.token_url
    if not token_url then
        return false, xiyuan_error.new("CFG", 6002, "Token URL not configured")
    end

    -- 构建请求参数
    local params = {
        grant_type = "authorization_code",
        client_id = self.config.client_id,
        code = code,
        redirect_uri = self.config.redirect_uri,
    }

    -- 添加客户端密钥
    if self.config.client_secret then
        params.client_secret = self.config.client_secret
    end

    -- 添加 PKCE
    if self.config.code_verifier then
        params.code_verifier = self.config.code_verifier
    end

    -- 发送请求
    local ok, response = self:_post_form(token_url, params)
    if not ok then
        return false, response
    end

    return self:_handle_token_response(response)
end

--- 刷新令牌
function oauth2_client:refresh(refresh_token)
    refresh_token = refresh_token or self.refresh_token
    if not refresh_token then
        return false, xiyuan_error.new("AUTH", 5301, "No refresh token available")
    end

    local token_url = self.provider_config.token_url
    if not token_url then
        return false, xiyuan_error.new("CFG", 6002, "Token URL not configured")
    end

    -- 构建请求参数
    local params = {
        grant_type = "refresh_token",
        client_id = self.config.client_id,
        refresh_token = refresh_token,
    }

    -- 添加客户端密钥
    if self.config.client_secret then
        params.client_secret = self.config.client_secret
    end

    -- 发送请求
    local ok, response = self:_post_form(token_url, params)
    if not ok then
        return false, response
    end

    return self:_handle_token_response(response)
end

--- 撤销令牌
function oauth2_client:revoke(token)
    token = token or self.access_token
    if not token then
        return true
    end

    local revoke_url = self.provider_config.revoke_url
    if not revoke_url then
        self.logger.warn("Revoke URL not configured")
        return true
    end

    local params = {
        token = token,
        client_id = self.config.client_id,
    }

    if self.config.client_secret then
        params.client_secret = self.config.client_secret
    end

    self:_post_form(revoke_url, params)
    return true
end

--- 获取访问令牌
function oauth2_client:get_access_token()
    -- 检查是否需要刷新
    if self.expires_at and os.time() >= self.expires_at - 300 then
        self:refresh()
    end

    return self.access_token
end

--- 检查是否已认证
function oauth2_client:is_authenticated()
    return self.access_token ~= nil and (not self.expires_at or os.time() < self.expires_at)
end

--- 处理令牌响应
function oauth2_client:_handle_token_response(response)
    if not response then
        return false, xiyuan_error.new("NET", 2301, "No response from token endpoint")
    end

    if response.error then
        local error_description = response.error_description or response.error
        return false, xiyuan_error.new("AUTH", 5302, error_description)
    end

    -- 保存令牌
    self.access_token = response.access_token
    self.token_type = response.token_type or "Bearer"
    self.scope = response.scope

    if response.refresh_token then
        self.refresh_token = response.refresh_token
    end

    if response.expires_in then
        self.expires_at = os.time() + response.expires_in
    end

    -- 触发事件
    self.event:emit("token", {
        access_token = self.access_token,
        refresh_token = self.refresh_token,
        expires_at = self.expires_at,
    })

    self.logger.info("Token received, expires in " .. (response.expires_in or "unknown") .. "s")
    return true
end

--- 发送 POST 表单请求
function oauth2_client:_post_form(url, params)
    -- 加载 HTTP 库
    local socket_ok, socket = pcall(require, "socket")
    local http_ok, http = pcall(require, "socket.http")
    if not http_ok then
        -- 尝试 C 扩展
        socket_ok, socket = pcall(require, "xiyuan_socket")
    end

    -- 构建请求体
    local body_parts = {}
    for k, v in pairs(params) do
        table.insert(body_parts, xiyuan_string.url_encode(k) .. "=" .. xiyuan_string.url_encode(v))
    end
    local body = table.concat(body_parts, "&")

    -- 发送请求
    local response, status, headers = http.request(url, body)

    if status ~= 200 then
        return false, xiyuan_error.new("NET", 2302, "HTTP " .. tostring(status))
    end

    -- 解析 JSON
    local cjson = xiyuan and xiyuan.cjson
    if not cjson then
        local ok, cjson_mod = pcall(require, "cjson")
        if ok then
            cjson = cjson_mod
        else
            local ok2, cjson_mod2 = pcall(require, "xiyuan_json")
            if ok2 then
                cjson = cjson_mod2
            end
        end
    end

    if cjson then
        local ok, parsed = pcall(cjson.decode, response)
        if ok then
            return true, parsed
        end
    end

    return false, xiyuan_error.new("INT", 9001, "Failed to parse token response")
end

-- ============================================
-- OAuth2 事件
-- ============================================

--- 绑定事件
function oauth2_client:on(event, callback)
    self.event:on(event, callback)
    return self
end

--- 解绑事件
function oauth2_client:off(event, callback)
    self.event:off(event, callback)
    return self
end

-- ============================================
-- 导出
-- ============================================

xiyuan_oauth.Client = oauth2_client
xiyuan_oauth.new = new_oauth2_client
xiyuan_oauth.PROVIDERS = PROVIDERS

--- 创建 OAuth 客户端
function xiyuan_oauth.create_client(config)
    return new_oauth2_client(config)
end

--- 创建 Google OAuth 客户端
function xiyuan_oauth.google(config)
    config = xiyuan_utils.table.merge({
        provider = "google",
    }, config)
    return new_oauth2_client(config)
end

--- 创建 Microsoft OAuth 客户端
function xiyuan_oauth.microsoft(config)
    config = xiyuan_utils.table.merge({
        provider = "microsoft",
    }, config)
    return new_oauth2_client(config)
end

--- 获取 XOAUTH2 字符串
function xiyuan_oauth.get_xoauth2_string(username, access_token)
    return "user=" .. username .. "\1auth=Bearer " .. access_token .. "\1"
end

--- 获取 OAuth2 bearer token 字符串
function xiyuan_oauth.get_bearer_token(access_token)
    return access_token
end

return xiyuan_oauth
