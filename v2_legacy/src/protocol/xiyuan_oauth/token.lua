--[[
  xiyuan_oauth/token.lua - OAuth Token 管理

  提供 OAuth 令牌的存储、刷新和管理
]]

local Token = {}
Token.__index = Token

-- Token 类型
local TOKEN_TYPE = {
    ACCESS = "access_token",
    REFRESH = "refresh_token",
    ID = "id_token",
    BEARER = "Bearer",
}

-- 创建 Token 对象
function Token.new(data)
    local self = setmetatable({}, Token)

    self.access_token = data.access_token
    self.refresh_token = data.refresh_token
    self.id_token = data.id_token
    self.token_type = data.token_type or "Bearer"

    -- 时间戳
    self.created_at = data.created_at or os.time()
    self.expires_at = nil

    -- 有效期（秒）
    self.expires_in = data.expires_in or 3600

    -- 范围
    self.scope = data.scope or ""

    -- 元数据
    self.provider = data.provider
    self.user_id = data.user_id
    self.client_id = data.client_id

    -- 计算过期时间
    if self.expires_in then
        self.expires_at = self.created_at + self.expires_in
    end

    return self
end

-- 检查是否过期
function Token:is_expired()
    if not self.expires_at then
        return false
    end

    return os.time() >= self.expires_at
end

-- 检查是否即将过期（提前5分钟）
function Token:is_expiring_soon()
    if not self.expires_at then
        return false
    end

    return os.time() >= (self.expires_at - 300)
end

-- 获取剩余有效期
function Token:get_remaining_time()
    if not self.expires_at then
        return nil
    end

    return math.max(0, self.expires_at - os.time())
end

-- 获取访问令牌
function Token:get_access_token()
    return self.access_token
end

-- 获取刷新令牌
function Token:get_refresh_token()
    return self.refresh_token
end

-- 获取 ID 令牌
function Token:get_id_token()
    return self.id_token
end

-- 构建 Authorization header
function Token:build_authorization_header()
    return self.token_type .. " " .. self.access_token
end

-- 构建 Bearer token
function Token:build_bearer_token()
    return self.access_token
end

-- 获取范围列表
function Token:get_scopes()
    if not self.scope or self.scope == "" then
        return {}
    end

    local scopes = {}
    for scope in self.scope:gmatch("%S+") do
        table.insert(scopes, scope)
    end

    return scopes
end

-- 检查是否有指定范围
function Token:has_scope(scope)
    for _, s in ipairs(self:get_scopes()) do
        if s == scope then
            return true
        end
    end
    return false
end

-- 更新 Token
function Token:update(new_data)
    if new_data.access_token then
        self.access_token = new_data.access_token
    end

    if new_data.refresh_token then
        self.refresh_token = new_data.refresh_token
    end

    if new_data.id_token then
        self.id_token = new_data.id_token
    end

    if new_data.expires_in then
        self.expires_in = new_data.expires_in
        self.created_at = os.time()
        self.expires_at = self.created_at + self.expires_in
    end

    if new_data.scope then
        self.scope = new_data.scope
    end

    return self
end

-- 序列化
function Token:serialize()
    return {
        access_token = self.access_token,
        refresh_token = self.refresh_token,
        id_token = self.id_token,
        token_type = self.token_type,
        created_at = self.created_at,
        expires_in = self.expires_in,
        scope = self.scope,
        provider = self.provider,
        user_id = self.user_id,
        client_id = self.client_id,
    }
end

-- 从存储恢复
function Token:restore()
    -- 如果有刷新令牌且即将过期，需要刷新
    if self:is_expiring_soon() and self.refresh_token then
        return false, "Token expiring soon"
    end

    return true
end

-- 获取过期时间（RFC 7231 格式）
function Token:get_expiry_rfc7231()
    if not self.expires_at then
        return nil
    end

    return os.date("!%a, %d %b %Y %H:%M:%S GMT", self.expires_at)
end

Token.TYPE = TOKEN_TYPE

return Token
