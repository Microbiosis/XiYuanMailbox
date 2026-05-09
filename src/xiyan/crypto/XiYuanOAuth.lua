--[[
XiYuanOAuth.lua - OAuth 2.0 认证模块（兼容包装）

汐源邮箱 - 潮汐之源，连接无限

委托给 protocol/XiYuanOAuth2 完整实现。保留本模块用于向后兼容。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local table = table
local string = string
local os = os
local io = io

-- 委托到 protocol/XiYuanOAuth2
local XiYuanOAuth2 = require("xiyan.protocol.XiYuanOAuth2")

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanOAuth - OAuth 2.0 认证模块（兼容包装）
-- @type XiYuanOAuth
local XiYuanOAuth = {}
XiYuanOAuth.__index = XiYuanOAuth
XiYuanOAuth.__name = "XiYuanOAuth"

-- 常量从 OAuth2 继承
XiYuanOAuth.TYPE = XiYuanOAuth2.TYPE or { AUTHORIZATION_CODE = "authorization_code", IMPLICIT = "implicit", REFRESH_TOKEN = "refresh_token", CLIENT_CREDENTIALS = "client_credentials" }
XiYuanOAuth.GRANT_TYPE = XiYuanOAuth2.GRANT_TYPE or {
    AUTHORIZATION_CODE = "authorization_code",
    REFRESH_TOKEN = "refresh_token",
    CLIENT_CREDENTIALS = "client_credentials",
    PASSWORD = "password",
}
-- 将 PROVIDER 值映射为配置对象，同时保留原始字符串键
XiYuanOAuth._PROVIDER_KEYS = {}
for k, v in pairs(XiYuanOAuth2.PROVIDER) do
    XiYuanOAuth._PROVIDER_KEYS[k] = v
end
XiYuanOAuth.PROVIDER = setmetatable({}, {
    __index = function(_, k)
        local key = XiYuanOAuth._PROVIDER_KEYS[k]
        if key then
            local cfg = XiYuanOAuth2.PROVIDER_CONFIG[key] or {}
            cfg._id = key  -- 保留原始字符串 ID
            return cfg
        end
    end,
    __pairs = function()
        return pairs(XiYuanOAuth._PROVIDER_KEYS)
    end,
})
XiYuanOAuth.PROVIDER_CONFIG = XiYuanOAuth2.PROVIDER_CONFIG or {}

------------------------------------------------------------------------------
-- 构造函数（创建 OAuth2 实例并包装）
------------------------------------------------------------------------------

function XiYuanOAuth.new(options)
    local self = setmetatable({}, XiYuanOAuth)
    -- 如果 provider 是包装后的配置表，提取原始字符串 ID
    local opts = {}
    for k, v in pairs(options or {}) do
        if k == "provider" and type(v) == "table" and v._id then
            opts[k] = v._id
        else
            opts[k] = v
        end
    end
    local oauth2 = XiYuanOAuth2.new(opts)
    self._oauth2 = oauth2
    -- 委托字段访问到 OAuth2 实例（兼容直接访问 _client_id 等私有字段）
    self._client_id = oauth2._client_id
    self._client_secret = oauth2._client_secret
    self._redirect_uri = oauth2._redirect_uri
    return self
end

------------------------------------------------------------------------------
-- 委托方法
------------------------------------------------------------------------------

function XiYuanOAuth:get_authorization_url(options)
    return self._oauth2:get_authorization_url(options)
end

function XiYuanOAuth:build_auth_url(options)
    return self._oauth2:get_authorization_url(options)
end

function XiYuanOAuth:exchange_code(code)
    return self._oauth2:exchange_code(code)
end

function XiYuanOAuth:refresh(refresh_token)
    return self._oauth2:refresh_token(refresh_token)
end

function XiYuanOAuth:refresh_token(refresh_token)
    return self._oauth2:refresh_token(refresh_token)
end

function XiYuanOAuth:get_access_token()
    return self._oauth2:get_access_token()
end

function XiYuanOAuth:get_authorization_header()
    local token = self._oauth2:get_token()
    if not token then return nil end
    return self._oauth2:get_auth_header(token)
end

function XiYuanOAuth:is_token_valid()
    return not self._oauth2:is_token_expired()
end

function XiYuanOAuth:needs_refresh()
    return self._oauth2:is_token_expired()
end

function XiYuanOAuth:revoke(token)
    return self._oauth2:revoke_token(token or self._oauth2:get_token())
end

-- 委托 OAuth2 私有方法（测试兼容）
function XiYuanOAuth:_url_encode(str)
    return self._oauth2:_url_encode(str)
end

function XiYuanOAuth:_encode_params(params)
    return self._oauth2:_encode_params(params)
end

function XiYuanOAuth:save_token(path)
    return self._oauth2:save_token(path)
end

function XiYuanOAuth:load_token(path)
    return self._oauth2:load_token(path)
end

function XiYuanOAuth:get_gmail_xoauth2_string(email)
    return self._oauth2:get_gmail_xoauth2_string(email)
end

function XiYuanOAuth:get_outlook_xoauth2_string(email)
    return self._oauth2:get_outlook_xoauth2_string(email)
end

------------------------------------------------------------------------------
-- 内部辅助（保留用于兼容）
------------------------------------------------------------------------------

function XiYuanOAuth:_generate_state()
    return XiYuanOAuth2._generate_state and XiYuanOAuth2._generate_state() or tostring(os.time())
end

function XiYuanOAuth:_encode_params(params)
    return self._oauth2:_encode_params(params)
end

function XiYuanOAuth:_url_decode(str)
    return str:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
end

function XiYuanOAuth:_parse_json(str)
    return XiYuanOAuth2._parse_json and XiYuanOAuth2._parse_json(str)
end

function XiYuanOAuth:_stringify_json(obj)
    return XiYuanOAuth2._stringify_json and XiYuanOAuth2._stringify_json(obj)
end

function XiYuanOAuth:_normalize_token(new_token, old_token)
    return new_token or old_token
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanOAuth
