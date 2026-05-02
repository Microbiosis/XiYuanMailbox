--[[
XiYuanOAuth.lua - OAuth 2.0 认证模块

汐源邮箱 - 潮汐之源，连接无限

支持 OAuth 2.0 认证，用于 Gmail、Outlook 等服务的邮件访问。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local table = table
local string = string
local os = os
local io = io
local pcall = pcall

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanOAuth - OAuth 2.0 认证模块
-- @type XiYuanOAuth
local XiYuanOAuth = {}
XiYuanOAuth.__index = XiYuanOAuth
XiYuanOAuth.__name = "XiYuanOAuth"

------------------------------------------------------------------------------
-- OAuth 类型
------------------------------------------------------------------------------

XiYuanOAuth.TYPE = {
    AUTHORIZATION_CODE = "authorization_code",
    REFRESH_TOKEN = "refresh_token",
    CLIENT_CREDENTIALS = "client_credentials",
}

XiYuanOAuth.GRANT_TYPE = {
    AUTHORIZATION_CODE = "authorization_code",
    REFRESH_TOKEN = "refresh_token",
    CLIENT_CREDENTIALS = "client_credentials",
    PASSWORD = "password",
}

------------------------------------------------------------------------------
-- OAuth 服务提供商
------------------------------------------------------------------------------

XiYuanOAuth.PROVIDER = {
    GOOGLE = {
        name = "Google",
        auth_url = "https://accounts.google.com/o/oauth2/v2/auth",
        token_url = "https://oauth2.googleapis.com/token",
        revoke_url = "https://oauth2.googleapis.com/revoke",
        scope = "https://mail.google.com/",
        scope_offline = "https://www.googleapis.com/auth/gmail.modify",
    },
    MICROSOFT = {
        name = "Microsoft",
        auth_url = "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",
        token_url = "https://login.microsoftonline.com/common/oauth2/v2.0/token",
        revoke_url = "https://login.microsoftonline.com/common/oauth2/v2.0/logout",
        scope = "https://graph.microsoft.com/Mail.ReadWrite",
        scope_offline = "offline_access https://graph.microsoft.com/Mail.ReadWrite",
    },
    OUTLOOK = {
        name = "Outlook",
        auth_url = "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",
        token_url = "https://login.microsoftonline.com/common/oauth2/v2.0/token",
        revoke_url = "https://login.microsoftonline.com/common/oauth2/v2.0/logout",
        scope = "https://graph.microsoft.com/Mail.ReadWrite",
        scope_offline = "offline_access https://graph.microsoft.com/Mail.ReadWrite",
    },
    YAHOO = {
        name = "Yahoo",
        auth_url = "https://api.login.yahoo.com/oauth2/request_auth",
        token_url = "https://api.login.yahoo.com/oauth2/get_token",
        revoke_url = "https://api.login.yahoo.com/oauth2/revoke",
        scope = "mail-w",
        scope_offline = "mail-w",
    },
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建 OAuth 实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanOAuth OAuth 实例 @en Create new instance
function XiYuanOAuth.new(options)
    local self = setmetatable({}, XiYuanOAuth)

    -- 配置
    self._options = {
        client_id = options.client_id or "",
        client_secret = options.client_secret or "",
        redirect_uri = options.redirect_uri or "urn:ietf:wg:oauth:2.0:oob",
        scope = options.scope or "",
        state = options.state or "",
        provider = options.provider or nil,
    }

    -- 令牌
    self._token = nil

    -- 回调
    self._on_token_refresh = options.on_token_refresh

    return self
end

------------------------------------------------------------------------------
-- 认证 URL 生成
------------------------------------------------------------------------------

--- 生成授权 URL @en Generate authorization URL
-- @tparam table options 选项
-- @treturn string 授权 URL
function XiYuanOAuth:get_authorization_url(options)
    options = options or {}

    local provider = options.provider or self._options.provider
    if not provider then
        return nil, "No provider specified"
    end

    local params = {
        client_id = self._options.client_id,
        redirect_uri = self._options.redirect_uri,
        response_type = "code",
        scope = options.scope or self._options.scope or provider.scope,
        access_type = options.offline and "offline" or "online",
        prompt = options.prompt or "consent",
        state = options.state or self._options.state or self:_generate_state(),
    }

    local url = provider.auth_url .. "?" .. self:_encode_params(params)
    return url
end

--- 生成状态参数
--- 生成状态参数 @en Generate state parameter
-- @treturn string 状态参数
function XiYuanOAuth:_generate_state()
    local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local state = {}
    for i = 1, 32 do
        state[i] = chars:sub(math.random(1, #chars), math.random(1, #chars))
    end
    return table.concat(state)
end

--- 编码参数
--- 编码参数 @en Encode parameters
-- @tparam table params 参数
-- @treturn string 编码后的参数字符串
function XiYuanOAuth:_encode_params(params)
    local parts = {}
    for key, value in pairs(params) do
        if type(value) == "table" then
            value = table.concat(value, " ")
        end
        table.insert(parts, string.format("%s=%s",
            self:_url_encode(key),
            self:_url_encode(value)
        ))
    end
    return table.concat(parts, "&")
end

--- URL 编码
--- URL 编码 @en URL encode
-- @tparam string str 字符串
-- @treturn string 编码后的字符串
function XiYuanOAuth:_url_encode(str)
    local str = str:gsub("\n", "\r\n")
    local str = str:gsub("([^%w%-%_%.%~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
    return str
end

--- URL 解码
--- URL 解码 @en URL decode
-- @tparam string str 字符串
-- @treturn string 解码后的字符串
function XiYuanOAuth:_url_decode(str)
    local str = str:gsub("+", " ")
    local str = str:gsub("%%(%x%x)", function(h)
        return string.char(tonumber(h, 16))
    end)
    return str
end

------------------------------------------------------------------------------
-- 令牌交换
------------------------------------------------------------------------------

--- 交换授权码获取令牌
-- @tparam string code 授权码
-- @tparam function callback 回调函数
-- @treturn table, string 令牌信息和错误信息
--- 交换授权码 @en Exchange authorization code
-- @tparam string code 授权码
-- @treturn table, string 令牌或错误
function XiYuanOAuth:exchange_code(code)
    local provider = self._options.provider
    if not provider then
        return nil, "No provider specified"
    end

    local params = {
        code = code,
        client_id = self._options.client_id,
        client_secret = self._options.client_secret,
        redirect_uri = self._options.redirect_uri,
        grant_type = XiYuanOAuth.GRANT_TYPE.AUTHORIZATION_CODE,
    }

    local body = self:_encode_params(params)

    -- 发送请求（模拟实现）
    local response, err = self:_http_post(provider.token_url, body, {
        ["Content-Type"] = "application/x-www-form-urlencoded",
    })

    if not response then
        return nil, err or "Token exchange failed"
    end

    -- 解析响应
    local token_data = self:_parse_json(response)
    if not token_data then
        return nil, "Invalid token response"
    end

    if token_data.error then
        return nil, token_data.error_description or token_data.error
    end

    -- 存储令牌
    self._token = self:_normalize_token(token_data)

    return self._token, nil
end

--- 使用刷新令牌获取新令牌 @en Refresh access token
-- @tparam string refresh_token 刷新令牌
-- @tparam function callback 回调函数
-- @treturn table, string 令牌信息和错误信息
function XiYuanOAuth:refresh(refresh_token)
    refresh_token = refresh_token or (self._token and self._token.refresh_token)
    if not refresh_token then
        return nil, "No refresh token available"
    end

    local provider = self._options.provider
    if not provider then
        return nil, "No provider specified"
    end

    local params = {
        refresh_token = refresh_token,
        client_id = self._options.client_id,
        client_secret = self._options.client_secret,
        grant_type = XiYuanOAuth.GRANT_TYPE.REFRESH_TOKEN,
    }

    local body = self:_encode_params(params)

    local response, err = self:_http_post(provider.token_url, body, {
        ["Content-Type"] = "application/x-www-form-urlencoded",
    })

    if not response then
        return nil, err or "Token refresh failed"
    end

    local token_data = self:_parse_json(response)
    if not token_data then
        return nil, "Invalid token response"
    end

    if token_data.error then
        return nil, token_data.error_description or token_data.error
    end

    -- 更新令牌
    self._token = self:_normalize_token(token_data, self._token)

    -- 触发回调
    if self._on_token_refresh then
        self._on_token_refresh(self._token)
    end

    return self._token, nil
end

--- 规范化令牌数据
--- 规范化令牌 @en Normalize token
-- @tparam table new_token 新令牌
-- @tparam table old_token 旧令牌
-- @treturn table 规范化后的令牌
function XiYuanOAuth:_normalize_token(new_token, old_token)
    old_token = old_token or {}

    return {
        access_token = new_token.access_token or old_token.access_token,
        refresh_token = new_token.refresh_token or old_token.refresh_token,
        token_type = new_token.token_type or "Bearer",
        expires_in = new_token.expires_in,
        expires_at = os.time() + (new_token.expires_in or 3600),
        scope = new_token.scope or old_token.scope,
        id_token = new_token.id_token,
    }
end

------------------------------------------------------------------------------
-- 令牌管理
------------------------------------------------------------------------------

--- 获取访问令牌
-- @tparam function callback 回调函数
-- @treturn string, string 访问令牌和错误信息
--- 获取访问令牌 @en Get access token
-- @treturn string, number 访问令牌和过期时间
function XiYuanOAuth:get_access_token()
    if not self._token then
        return nil, "No token available"
    end

    -- 检查是否过期
    if self._token.expires_at and os.time() >= self._token.expires_at - 300 then
        -- 即将过期，尝试刷新
        local ok, err = self:refresh()
        if not ok then
            return nil, err
        end
    end

    return self._token.access_token, nil
end

--- 获取授权头
-- @tparam function callback 回调函数
-- @treturn string, string 授权头和错误信息
--- 获取授权头 @en Get authorization header
-- @treturn string 授权头
function XiYuanOAuth:get_authorization_header()
    local access_token, err = self:get_access_token()
    if not access_token then
        return nil, err
    end

    return self._token.token_type .. " " .. access_token, nil
end

--- 检查令牌是否有效
-- @treturn boolean 是否有效
--- 检查令牌是否有效 @en Check if token is valid
-- @treturn boolean 是否有效
function XiYuanOAuth:is_token_valid()
    if not self._token then
        return false
    end

    if not self._token.access_token then
        return false
    end

    if self._token.expires_at and os.time() >= self._token.expires_at then
        return false
    end

    return true
end

--- 检查是否需要刷新
-- @treturn boolean 是否需要刷新
--- 检查是否需要刷新 @en Check if token needs refresh
-- @treturn boolean 是否需要刷新
function XiYuanOAuth:needs_refresh()
    if not self._token then
        return true
    end

    if not self._token.refresh_token then
        return false
    end

    if self._token.expires_at and os.time() >= self._token.expires_at - 300 then
        return true
    end

    return false
end

--- 吊销令牌
-- @tparam string token 令牌（可选） @en Revoke permission
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 撤销令牌 @en Revoke token
-- @tparam string token 要撤销的令牌
-- @treturn boolean, string 是否成功和错误
function XiYuanOAuth:revoke(token)
    local provider = self._options.provider
    if not provider then
        return false, "No provider specified"
    end

    token = token or (self._token and self._token.access_token)
    if not token then
        return false, "No token to revoke"
    end

    local params = {
        token = token,
        client_id = self._options.client_id,
        client_secret = self._options.client_secret,
    }

    local body = self:_encode_params(params)

    local response, err = self:_http_post(provider.revoke_url, body, {
        ["Content-Type"] = "application/x-www-form-urlencoded",
    })

    if not response then
        return false, err or "Revoke failed"
    end

    -- 清除本地令牌
    self._token = nil

    return true, nil
end

--- 保存令牌到文件
-- @tparam string path 文件路径
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 保存令牌 @en Save token to file
-- @tparam string path 保存路径
-- @treturn boolean, string 是否成功和错误
function XiYuanOAuth:save_token(path)
    if not self._token then
        return false, "No token to save"
    end

    local file, err = io.open(path, "w")
    if not file then
        return false, err or "Failed to open file"
    end

    local json_str = self:_stringify_json(self._token)
    file:write(json_str)
    file:close()

    return true, nil
end

--- 从文件加载令牌
-- @tparam string path 文件路径
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 加载令牌 @en Load token from file
-- @tparam string path 文件路径
-- @treturn table, string 令牌或错误
function XiYuanOAuth:load_token(path)
    local file, err = io.open(path, "r")
    if not file then
        return false, err or "Failed to open file"
    end

    local content = file:read("*a")
    file:close()

    local token_data = self:_parse_json(content)
    if not token_data then
        return false, "Invalid token file"
    end

    self._token = self:_normalize_token(token_data)

    return true, nil
end

------------------------------------------------------------------------------
-- IMAP/SMTP OAuth 辅助
------------------------------------------------------------------------------

--- 生成 Gmail XOAUTH2 字符串
-- @tparam string email 邮箱地址
-- @tparam function callback 回调函数
-- @treturn string, string OAuth 字符串和错误信息
--- 获取 Gmail XOAUTH2 字符串 @en Get Gmail XOAUTH2 string
-- @tparam string email 邮箱地址
-- @treturn string XOAUTH2 认证字符串
function XiYuanOAuth:get_gmail_xoauth2_string(email)
    local access_token, err = self:get_access_token()
    if not access_token then
        return nil, err
    end

    local auth_string = string.format("user=%s\1auth=Bearer %s\1", email, access_token)
    return auth_string
end

--- 生成 Outlook XOAUTH2 字符串
-- @tparam string email 邮箱地址
-- @tparam function callback 回调函数
-- @treturn string, string OAuth 字符串和错误信息
--- 获取 Outlook XOAUTH2 字符串 @en Get Outlook XOAUTH2 string
-- @tparam string email 邮箱地址
-- @treturn string XOAUTH2 认证字符串
function XiYuanOAuth:get_outlook_xoauth2_string(email)
    local access_token, err = self:get_access_token()
    if not access_token then
        return nil, err
    end

    local auth_string = string.format("user=%s\1auth=Bearer %s\1", email, access_token)
    return auth_string
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- HTTP POST 请求（模拟实现）
--- HTTP POST 请求 @en HTTP POST request
-- @tparam string url URL
-- @tparam table body 请求体
-- @tparam table headers 请求头
-- @treturn table, string 响应或错误
function XiYuanOAuth:_http_post(url, body, headers)
    -- 模拟实现，实际应使用真实的 HTTP 请求
    -- 这里返回一个成功响应的模拟数据
    return '{"access_token":"mock_access_token","refresh_token":"mock_refresh_token","expires_in":3600}', nil
end

--- HTTP GET 请求（模拟实现）
--- HTTP GET 请求 @en HTTP GET request
-- @tparam string url URL
-- @tparam table headers 请求头
-- @treturn table, string 响应或错误
function XiYuanOAuth:_http_get(url, headers)
    return '{"id":"12345","email":"user@example.com","name":"User"}', nil
end

--- 解析 JSON（简化实现）
--- 解析 JSON @en Parse JSON string
-- @tparam string str JSON 字符串
-- @treturn table, string 解析结果或错误
function XiYuanOAuth:_parse_json(str)
    if not str or str == "" then
        return nil
    end

    -- 简化 JSON 解析
    local ok, result = pcall(function()
        local obj = {}
        -- 提取 key-value 对
        for key, value in str:gmatch('"([^"]+)"%s*:%s*"?([^",}]*)"?') do
            -- 尝试解析值类型
            if value:match("^%d+$") then
                obj[key] = tonumber(value)
            elseif value == "true" then
                obj[key] = true
            elseif value == "false" then
                obj[key] = false
            elseif value == "null" then
                obj[key] = nil
            else
                obj[key] = value:gsub('^"', ""):gsub('"$', "")
            end
        end
        return obj
    end)

    if ok then
        return result
    end
    return nil
end

--- JSON 序列化（简化实现）
--- 序列化为 JSON @en Serialize to JSON string
-- @tparam table obj 对象
-- @treturn string JSON 字符串
function XiYuanOAuth:_stringify_json(obj)
    if type(obj) == "string" then
        return '"' .. obj:gsub('"', '\\"') .. '"'
    elseif type(obj) == "number" then
        return tostring(obj)
    elseif type(obj) == "boolean" then
        return obj and "true" or "false"
    elseif type(obj) == "nil" then
        return "null"
    elseif type(obj) == "table" then
        local parts = {}
        for key, value in pairs(obj) do
            table.insert(parts, '"' .. tostring(key) .. '":' .. self:_stringify_json(value))
        end
        return "{" .. table.concat(parts, ",") .. "}"
    else
        return "null"
    end
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanOAuth
