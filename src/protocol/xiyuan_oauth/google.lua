--[[
  xiyuan_oauth/google.lua - Google OAuth 2.0

  提供 Google OAuth 认证支持
]]

local GoogleOAuth = {}
GoogleOAuth.__index = GoogleOAuth

-- Google OAuth 配置
GoogleOAuth.CONFIG = {
    -- 授权端点
    AUTH_URL = "https://accounts.google.com/o/oauth2/v2/auth",

    -- Token 端点
    TOKEN_URL = "https://oauth2.googleapis.com/token",

    -- 用户信息端点
    USERINFO_URL = "https://www.googleapis.com/oauth2/v2/userinfo",

    -- 撤销端点
    REVOKE_URL = "https://oauth2.googleapis.com/revoke",

    -- 范围
    SCOPES = {
        EMAIL = "email",
        PROFILE = "https://www.googleapis.com/auth/userinfo.profile",
        GMAIL_READONLY = "https://www.googleapis.com/auth/gmail.readonly",
        GMAIL_MODIFY = "https://www.googleapis.com/auth/gmail.modify",
        GMAIL_SEND = "https://www.googleapis.com/auth/gmail.send",
        GMAIL_COMPOSE = "https://www.googleapis.com/auth/gmail.compose",
        GMAIL_LABELS = "https://www.googleapis.com/auth/gmail.labels",
    },
}

-- 创建 Google OAuth 客户端
function GoogleOAuth.new(client_id, client_secret, redirect_uri)
    local self = setmetatable({}, GoogleOAuth)

    self.client_id = client_id
    self.client_secret = client_secret
    self.redirect_uri = redirect_uri

    -- 状态
    self.state = nil
    self.code_verifier = nil
    self.nonce = nil

    return self
end

-- 生成授权 URL
function GoogleOAuth:get_authorization_url(scopes, state)
    local params = {
        client_id = self.client_id,
        redirect_uri = self.redirect_uri,
        response_type = "code",
        scope = table.concat(scopes or { GoogleOAuth.CONFIG.SCOPES.EMAIL, GoogleOAuth.CONFIG.SCOPES.PROFILE }, " "),
        access_type = "offline",
        prompt = "consent",
    }

    -- 生成 state
    self.state = state or GoogleOAuth.generate_state()
    params.state = self.state

    -- PKCE 支持
    self.code_verifier = GoogleOAuth.generate_code_verifier()
    self.code_challenge = GoogleOAuth.generate_code_challenge(self.code_verifier)
    params.code_challenge = self.code_challenge
    params.code_challenge_method = "S256"

    -- Nonce
    self.nonce = GoogleOAuth.generate_nonce()
    params.nonce = self.nonce

    return GoogleOAuth.build_url(GoogleOAuth.CONFIG.AUTH_URL, params)
end

-- 获取 Token
function GoogleOAuth:get_token(code)
    local params = {
        client_id = self.client_id,
        client_secret = self.client_secret,
        redirect_uri = self.redirect_uri,
        grant_type = "authorization_code",
        code = code,
    }

    -- PKCE
    if self.code_verifier then
        params.code_verifier = self.code_verifier
    end

    return GoogleOAuth.request_token(GoogleOAuth.CONFIG.TOKEN_URL, params)
end

-- 刷新 Token
function GoogleOAuth:refresh_token(refresh_token)
    local params = {
        client_id = self.client_id,
        client_secret = self.client_secret,
        grant_type = "refresh_token",
        refresh_token = refresh_token,
    }

    return GoogleOAuth.request_token(GoogleOAuth.CONFIG.TOKEN_URL, params)
end

-- 撤销 Token
function GoogleOAuth:revoke_token(token)
    local params = {
        token = token,
    }

    -- Google 使用 POST 方式
    local http = require("socket.http")
    local ltn12 = require("ltn12")

    local response_body = {}

    local ok, err = http.request{
        url = GoogleOAuth.CONFIG.REVOKE_URL,
        method = "POST",
        headers = {
            ["Content-Type"] = "application/x-www-form-urlencoded",
        },
        source = ltn12.source.string(GoogleOAuth.build_url("", params):sub(2)),
        sink = ltn12.sink.table(response_body),
    }

    if ok then
        return true
    end

    return false, err
end

-- 获取用户信息
function GoogleOAuth:get_userinfo(access_token)
    local http = require("socket.http")
    local ltn12 = require("ltn12")

    local response_body = {}

    local ok, err = http.request{
        url = GoogleOAuth.CONFIG.USERINFO_URL,
        headers = {
            ["Authorization"] = "Bearer " .. access_token,
        },
        sink = ltn12.sink.table(response_body),
    }

    if ok then
        local Token = require("src.protocol.xiyuan_oauth.token")
        local json = require("cjson")

        local ok2, userinfo = pcall(json.decode, table.concat(response_body))

        if ok2 then
            return {
                id = userinfo.id,
                email = userinfo.email,
                verified_email = userinfo.verified_email,
                name = userinfo.name,
                given_name = userinfo.given_name,
                family_name = userinfo.family_name,
                picture = userinfo.picture,
                locale = userinfo.locale,
            }
        end
    end

    return nil, err
end

-- 请求 Token（通用方法）
function GoogleOAuth.request_token(url, params)
    local http = require("socket.http")
    local ltn12 = require("ltn12")

    local body = GoogleOAuth.build_url("", params):sub(2)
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

    return nil, "Invalid token response"
end

-- 构建 URL
function GoogleOAuth.build_url(base, params)
    if not params or next(params) == nil then
        return base
    end

    local query_parts = {}

    for key, value in pairs(params) do
        table.insert(query_parts, key .. "=" .. GoogleOAuth.url_encode(value))
    end

    if #query_parts > 0 then
        return base .. "?" .. table.concat(query_parts, "&")
    end

    return base
end

-- URL 编码
function GoogleOAuth.url_encode(str)
    return (str:gsub("[^%w%-_.~]", function(c)
        return string.format("%%%02X", c:byte())
    end))
end

-- 生成随机 state
function GoogleOAuth.generate_state()
    return GoogleOAuth.generate_random(32)
end

-- 生成 code verifier
function GoogleOAuth.generate_code_verifier()
    return GoogleOAuth.generate_random(64)
end

-- 生成 code challenge
function GoogleOAuth.generate_code_challenge(verifier)
    local Crypto = require("src.xiyuan.xiyuan_crypto")
    local hash = Crypto.Hash.sha256(verifier)
    -- Base64URL 编码
    return hash:gsub("\\+", "-"):gsub("/", "_"):gsub("=", "")
end

-- 生成 nonce
function GoogleOAuth.generate_nonce()
    return GoogleOAuth.generate_random(16)
end

-- 生成随机字符串
function GoogleOAuth.generate_random(length)
    math.randomseed(os.time() + math.random(1, 1000000))

    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    local result = {}

    for i = 1, length do
        table.insert(result, chars:sub(math.random(1, #chars), math.random(1, #chars)))
    end

    return table.concat(result)
end

return GoogleOAuth
