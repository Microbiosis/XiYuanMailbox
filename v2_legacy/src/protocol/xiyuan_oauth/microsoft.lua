--[[
  xiyuan_oauth/microsoft.lua - Microsoft OAuth 2.0

  提供 Microsoft/Azure AD OAuth 认证支持
]]

local MicrosoftOAuth = {}
MicrosoftOAuth.__index = MicrosoftOAuth

-- Microsoft OAuth 配置
MicrosoftOAuth.CONFIG = {
    -- 授权端点（个人账户）
    AUTH_URL_PERSONAL = "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",

    -- 授权端点（工作/学校账户）
    AUTH_URL_WORK = "https://login.microsoftonline.com/{tenant}/oauth2/v2.0/authorize",

    -- Token 端点（个人账户）
    TOKEN_URL_PERSONAL = "https://login.microsoftonline.com/common/oauth2/v2.0/token",

    -- Token 端点（工作/学校账户）
    TOKEN_URL_WORK = "https://login.microsoftonline.com/{tenant}/oauth2/v2.0/token",

    -- 用户信息端点
    USERINFO_URL = "https://graph.microsoft.com/oidc/userinfo",

    -- 撤销端点
    REVOKE_URL = "https://login.microsoftonline.com/common/oauth2/v2.0/logout",

    -- 默认范围
    SCOPES = {
        EMAIL = "email",
        PROFILE = "profile",
        OFFLINE_ACCESS = "offline_access",
        OPENID = "openid",
    },

    -- Outlook 范围
    OUTLOOK_SCOPES = {
        MAIL_READ = "Mail.Read",
        MAIL_READ_WRITE = "Mail.ReadWrite",
        MAIL_SEND = "Mail.Send",
        MAILBOX_SETTINGS = "MailboxSettings.Read",
    },
}

-- 创建 Microsoft OAuth 客户端
function MicrosoftOAuth.new(client_id, client_secret, redirect_uri, tenant)
    local self = setmetatable({}, MicrosoftOAuth)

    self.client_id = client_id
    self.client_secret = client_secret
    self.redirect_uri = redirect_uri
    self.tenant = tenant or "common"

    -- 账户类型
    self.account_type = tenant and tenant ~= "common" and "work" or "personal"

    -- 状态
    self.state = nil
    self.code_verifier = nil

    return self
end

-- 获取授权 URL
function MicrosoftOAuth:get_authorization_url(scopes, state)
    local params = {
        client_id = self.client_id,
        redirect_uri = self.redirect_uri,
        response_type = "code",
        scope = table.concat(scopes or MicrosoftOAuth.CONFIG.SCOPES, " "),
        access_type = "offline",
        prompt = "select_account",
    }

    -- 生成 state
    self.state = state or MicrosoftOAuth.generate_state()
    params.state = self.state

    -- PKCE
    self.code_verifier = MicrosoftOAuth.generate_code_verifier()
    self.code_challenge = MicrosoftOAuth.generate_code_challenge(self.code_verifier)
    params.code_challenge = self.code_challenge
    params.code_challenge_method = "S256"

    local auth_url = self:_get_auth_url()

    return MicrosoftOAuth.build_url(auth_url, params)
end

function MicrosoftOAuth:_get_auth_url()
    if self.account_type == "work" then
        local url = MicrosoftOAuth.CONFIG.AUTH_URL_WORK
        return url:gsub("{tenant}", self.tenant)
    end

    return MicrosoftOAuth.CONFIG.AUTH_URL_PERSONAL
end

function MicrosoftOAuth:_get_token_url()
    if self.account_type == "work" then
        local url = MicrosoftOAuth.CONFIG.TOKEN_URL_WORK
        return url:gsub("{tenant}", self.tenant)
    end

    return MicrosoftOAuth.CONFIG.TOKEN_URL_PERSONAL
end

-- 获取 Token
function MicrosoftOAuth:get_token(code)
    local params = {
        client_id = self.client_id,
        redirect_uri = self.redirect_uri,
        grant_type = "authorization_code",
        code = code,
    }

    if self.client_secret then
        params.client_secret = self.client_secret
    end

    if self.code_verifier then
        params.code_verifier = self.code_verifier
    end

    return MicrosoftOAuth.request_token(self:_get_token_url(), params)
end

-- 刷新 Token
function MicrosoftOAuth:refresh_token(refresh_token)
    local params = {
        client_id = self.client_id,
        grant_type = "refresh_token",
        refresh_token = refresh_token,
    }

    if self.client_secret then
        params.client_secret = self.client_secret
    end

    return MicrosoftOAuth.request_token(self:_get_token_url(), params)
end

-- 撤销 Token
function MicrosoftOAuth:revoke_token(token)
    local http = require("socket.http")
    local ltn12 = require("ltn12")

    local revoke_url = MicrosoftOAuth.CONFIG.REVOKE_URL

    if self.tenant and self.tenant ~= "common" then
        revoke_url = revoke_url:gsub("common", self.tenant)
    end

    local params = {
        client_id = self.client_id,
        token = token,
    }

    local body = MicrosoftOAuth.build_url("", params):sub(2)
    local response_body = {}

    local ok, err = http.request{
        url = revoke_url,
        method = "POST",
        headers = {
            ["Content-Type"] = "application/x-www-form-urlencoded",
            ["Content-Length"] = tostring(#body),
        },
        source = ltn12.source.string(body),
        sink = ltn12.sink.table(response_body),
    }

    return ok, err
end

-- 获取用户信息
function MicrosoftOAuth:get_userinfo(access_token)
    local http = require("socket.http")
    local ltn12 = require("ltn12")

    local response_body = {}

    local ok, err = http.request{
        url = MicrosoftOAuth.CONFIG.USERINFO_URL,
        headers = {
            ["Authorization"] = "Bearer " .. access_token,
        },
        sink = ltn12.sink.table(response_body),
    }

    if not ok then
        return nil, err
    end

    local json = require("cjson")

    local ok2, userinfo = pcall(json.decode, table.concat(response_body))

    if ok2 then
        return {
            id = userinfo.sub,
            email = userinfo.email,
            name = userinfo.name,
            given_name = userinfo.given_name,
            family_name = userinfo.family_name,
            picture = userinfo.picture,
        }
    end

    return nil, "Invalid userinfo response"
end

-- 请求 Token
function MicrosoftOAuth.request_token(url, params)
    local http = require("socket.http")
    local ltn12 = require("ltn12")

    local body = MicrosoftOAuth.build_url("", params):sub(2)
    local response_body = {}

    local ok, err = http.request{
        url = url,
        method = "POST",
        headers = {
            ["Content-Type"] = "application/x-www-form-urlencoded",
            ["Content-Length"] = tostring(#body),
        },
        source = ltn12.source.string(body),
        sink = ltn12.sink.table(response_body),
    }

    if not ok then
        return nil, err
    end

    local Token = require("src.protocol.xiyuan_oauth.token")
    local json = require("cjson")

    local ok2, token_data = pcall(json.decode, table.concat(response_body))

    if ok2 and token_data.access_token then
        return Token.new(token_data)
    end

    if ok2 and token_data.error then
        return nil, token_data.error_description or token_data.error
    end

    return nil, "Invalid token response"
end

-- 构建 URL
function MicrosoftOAuth.build_url(base, params)
    if not params or next(params) == nil then
        return base
    end

    local query_parts = {}

    for key, value in pairs(params) do
        table.insert(query_parts, key .. "=" .. MicrosoftOAuth.url_encode(value))
    end

    if #query_parts > 0 then
        return base .. "?" .. table.concat(query_parts, "&")
    end

    return base
end

-- URL 编码
function MicrosoftOAuth.url_encode(str)
    return (str:gsub("[^%w%-_.~]", function(c)
        return string.format("%%%02X", c:byte())
    end))
end

-- 生成随机 state
function MicrosoftOAuth.generate_state()
    return MicrosoftOAuth.generate_random(32)
end

-- 生成 code verifier
function MicrosoftOAuth.generate_code_verifier()
    return MicrosoftOAuth.generate_random(64)
end

-- 生成 code challenge
function MicrosoftOAuth.generate_code_challenge(verifier)
    local Crypto = require("src.xiyuan.xiyuan_crypto")
    local hash = Crypto.Hash.sha256(verifier)
    return hash:gsub("\\+", "-"):gsub("/", "_"):gsub("=", "")
end

-- 生成随机字符串
function MicrosoftOAuth.generate_random(length)
    math.randomseed(os.time() + math.random(1, 1000000))

    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    local result = {}

    for i = 1, length do
        table.insert(result, chars:sub(math.random(1, #chars), math.random(1, #chars)))
    end

    return table.concat(result)
end

-- 构建 Outlook 范围
function MicrosoftOAuth.build_outlook_scopes(scopes)
    local result = {}

    -- 添加基础范围
    table.insert(result, MicrosoftOAuth.CONFIG.SCOPES.OPENID)
    table.insert(result, MicrosoftOAuth.CONFIG.SCOPES.OFFLINE_ACCESS)
    table.insert(result, MicrosoftOAuth.CONFIG.SCOPES.PROFILE)
    table.insert(result, MicrosoftOAuth.CONFIG.SCOPES.EMAIL)

    -- 添加 Outlook 范围
    if scopes then
        for _, scope in ipairs(scopes) do
            table.insert(result, "https://graph.microsoft.com/" .. scope)
        end
    end

    return result
end

return MicrosoftOAuth
