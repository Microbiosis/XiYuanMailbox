---
--- OAuth 认证模块
--- 汐源邮箱协议服务层 - OAuth 入口
---

local xiyuan_oauth_oauth2 = require("protocol.xiyuan_oauth.oauth2")

local xiyuan_oauth = {
    -- 版本
    version = "2.0.0",

    -- OAuth2 客户端
    Client = xiyuan_oauth_oauth2.Client,

    -- 提供商配置
    PROVIDERS = xiyuan_oauth_oauth2.PROVIDERS,

    -- 创建客户端
    create_client = xiyuan_oauth_oauth2.create_client,
}

--- 创建 OAuth 客户端
function xiyuan_oauth.new(config)
    return xiyuan_oauth_oauth2.create_client(config)
end

--- Google OAuth
function xiyuan_oauth.google(config)
    return xiyuan_oauth_oauth2.google(config)
end

--- Microsoft OAuth
function xiyuan_oauth.microsoft(config)
    return xiyuan_oauth_oauth2.microsoft(config)
end

--- Generic OAuth
function xiyuan_oauth.generic(config)
    return xiyuan_oauth_oauth2.create_client(xiyuan_utils.table.merge({
        provider = "generic"
    }, config))
end

-- ============================================
-- 令牌管理
-- ============================================

local token_manager = {}
token_manager.__index = token_manager

--- 创建令牌管理器
function token_manager.new(config)
    local self = setmetatable({}, token_manager)

    self.config = config or {}
    self.storage = self.config.storage or {}  -- 简单内存存储，可替换为文件/数据库

    return self
end

--- 保存令牌
function token_manager:save(provider, account, tokens)
    local key = provider .. ":" .. account
    self.storage[key] = {
        access_token = tokens.access_token,
        refresh_token = tokens.refresh_token,
        expires_at = tokens.expires_at,
        scope = tokens.scope,
    }
end

--- 加载令牌
function token_manager:load(provider, account)
    local key = provider .. ":" .. account
    return self.storage[key]
end

--- 删除令牌
function token_manager:delete(provider, account)
    local key = provider .. ":" .. account
    self.storage[key] = nil
end

--- 检查令牌是否有效
function token_manager:is_valid(provider, account)
    local token = self:load(provider, account)
    if not token then
        return false
    end
    if token.expires_at and os.time() >= token.expires_at then
        return false
    end
    return true
end

--- 获取有效令牌
function token_manager:get_valid_token(provider, account, oauth_client)
    local token = self:load(provider, account)
    if not token then
        return nil
    end

    -- 检查是否需要刷新
    if token.expires_at and os.time() >= token.expires_at - 300 then
        if oauth_client and token.refresh_token then
            local ok, err = oauth_client:refresh(token.refresh_token)
            if ok then
                token = self:load(provider, account)
                token.access_token = oauth_client.access_token
                token.refresh_token = oauth_client.refresh_token
                token.expires_at = oauth_client.expires_at
                self:save(provider, account, token)
            end
        end
    end

    return token
end

xiyuan_oauth.TokenManager = token_manager

--- 创建令牌管理器
function xiyuan_oauth.create_token_manager(config)
    return token_manager.new(config)
end

-- ============================================
-- 工具函数
-- ============================================

--- 验证 OAuth 回调
function xiyuan_oauth.validate_callback(query, expected_state)
    if query.error then
        return false, query.error_description or query.error
    end

    if query.state ~= expected_state then
        return false, "State mismatch"
    end

    if not query.code then
        return false, "No authorization code"
    end

    return true, query.code
end

--- 解析 URL 查询参数
function xiyuan_oauth.parse_callback(url)
    local query_start = url:find("?")
    if not query_start then
        return {}
    end

    local query_string = url:sub(query_start + 1)
    local params = {}

    for pair in query_string:gmatch("[^&]+") do
        local key, value = pair:match("([^=]+)=([^=]*)")
        if key then
            key = xiyuan_string.url_decode(key)
            value = xiyuan_string.url_decode(value)
            params[key] = value
        end
    end

    return params
end

--- 构建回调 URL
function xiyuan_oauth.build_callback_url(base_url, params)
    local url = base_url
    if params then
        url = url .. "?"
        local parts = {}
        for k, v in pairs(params) do
            table.insert(parts, xiyuan_string.url_encode(k) .. "=" .. xiyuan_string.url_encode(v))
        end
        url = url .. table.concat(parts, "&")
    end
    return url
end

-- ============================================
-- 预配置的邮件服务
-- ============================================

local MAIL_SERVICES = {
    gmail = {
        provider = "google",
        imap_host = "imap.gmail.com",
        imap_port = 993,
        smtp_host = "smtp.gmail.com",
        smtp_port = 465,
    },
    outlook = {
        provider = "microsoft",
        imap_host = "outlook.office365.com",
        imtp_port = 993,
        smtp_host = "smtp.office365.com",
        smtp_port = 587,
    },
    office365 = {
        provider = "microsoft",
        imap_host = "outlook.office365.com",
        imap_port = 993,
        smtp_host = "smtp.office365.com",
        smtp_port = 587,
    },
    yahoo = {
        provider = "generic",
        imap_host = "imap.mail.yahoo.com",
        imap_port = 993,
        smtp_host = "smtp.mail.yahoo.com",
        smtp_port = 465,
    },
}

xiyuan_oauth.MAIL_SERVICES = MAIL_SERVICES

--- 获取邮件服务配置
function xiyuan_oauth.get_mail_service(name)
    return MAIL_SERVICES[name]
end

--- 创建邮件服务 OAuth
function xiyuan_oauth.create_mail_oauth(service_name, config)
    local service = MAIL_SERVICES[service_name]
    if not service then
        return nil, "Unknown service: " .. service_name
    end

    local oauth_config = xiyuan_utils.table.merge({
        provider = service.provider,
    }, config)

    local client = xiyuan_oauth.create_client(oauth_config)

    return client, service
end

return xiyuan_oauth
