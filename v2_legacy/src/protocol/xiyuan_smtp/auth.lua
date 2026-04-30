--[[
  xiyuan_smtp/auth.lua - SMTP 认证机制

  支持 PLAIN、LOGIN、CRAM-MD5 等认证方式
]]

local Auth = {}
Auth.__index = Auth

-- 认证类型
local AUTH_TYPE = {
    PLAIN = "PLAIN",
    LOGIN = "LOGIN",
    CRAM_MD5 = "CRAM-MD5",
    CRAM_SHA1 = "CRAM-SHA1",
    CRAM_SHA256 = "CRAM-SHA256",
    XOAUTH2 = "XOAUTH2",
    OAUTHBEARER = "OAUTHBEARER",
}

-- 创建认证处理器
function Auth.new(client)
    local self = setmetatable({}, Auth)

    self.client = client
    self.mechanism = nil
    self.username = nil
    self.password = nil
    self.token = nil  -- OAuth token

    return self
end

-- 设置凭证
function Auth:set_credentials(username, password)
    self.username = username
    self.password = password
    return self
end

-- 设置 OAuth token
function Auth:set_token(token)
    self.token = token
    return self
end

-- 获取支持的认证机制
function Auth.get_supported_mechanisms()
    return {
        AUTH_TYPE.PLAIN,
        AUTH_TYPE.LOGIN,
        AUTH_TYPE.CRAM_MD5,
        AUTH_TYPE.CRAM_SHA1,
        AUTH_TYPE.CRAM_SHA256,
        AUTH_TYPE.XOAUTH2,
        AUTH_TYPE.OAUTHBEARER,
    }
end

-- 选择最佳认证机制
function Auth.choose_mechanism(server_mechanisms)
    if not server_mechanisms then
        return nil
    end

    -- 按优先级排序
    local priority = {
        "XOAUTH2",
        "OAUTHBEARER",
        "CRAM-SHA256",
        "CRAM-SHA1",
        "CRAM-MD5",
        "PLAIN",
        "LOGIN",
    }

    for _, mechanism in ipairs(priority) do
        for _, server_mech in ipairs(server_mechanisms) do
            if server_mech:upper() == mechanism then
                return mechanism
            end
        end
    end

    return nil
end

-- 执行认证
function Auth:authenticate(mechanism)
    if not self.client then
        return false, "No client"
    end

    self.mechanism = mechanism:upper()

    local ok, err

    if self.mechanism == AUTH_TYPE.PLAIN then
        ok, err = self:_auth_plain()
    elseif self.mechanism == AUTH_TYPE.LOGIN then
        ok, err = self:_auth_login()
    elseif self.mechanism == AUTH_TYPE.CRAM_MD5 then
        ok, err = self:_auth_cram("MD5")
    elseif self.mechanism == AUTH_TYPE.CRAM_SHA1 then
        ok, err = self:_auth_cram("SHA1")
    elseif self.mechanism == AUTH_TYPE.CRAM_SHA256 then
        ok, err = self:_auth_cram("SHA256")
    elseif self.mechanism == AUTH_TYPE.XOAUTH2 then
        ok, err = self:_auth_xoauth2()
    elseif self.mechanism == AUTH_TYPE.OAUTHBEARER then
        ok, err = self:_auth_oauthbearer()
    else
        return false, "Unsupported mechanism: " .. mechanism
    end

    return ok, err
end

-- PLAIN 认证
function Auth:_auth_plain()
    if not self.username or not self.password then
        return false, "No credentials"
    end

    -- 构造 PLAIN 响应
    local identity = self.username
    local auth_string = string.format("%s\x00%s\x00%s", identity, self.username, self.password)

    local Crypto = require("src.xiyuan.xiyuan_crypto")
    local encoded = Crypto.Base64.encode(auth_string)

    local Command = require("src.protocol.xiyuan_smtp.command")
    local cmd = Command.new("AUTH", { "PLAIN", encoded })

    return self.client:send_command(cmd)
end

-- LOGIN 认证
function Auth:_auth_login()
    if not self.username or not self.password then
        return false, "No credentials"
    end

    local Crypto = require("src.xiyuan.xiyuan_crypto")
    local encoded_user = Crypto.Base64.encode(self.username)
    local encoded_pass = Crypto.Base64.encode(self.password)

    -- 发送 AUTH LOGIN
    local Command = require("src.protocol.xiyuan_smtp.command")
    local cmd = Command.new("AUTH", { "LOGIN" })

    local ok, err = self.client:send_command(cmd)

    if not ok then
        return false, err
    end

    -- 发送用户名
    ok, err = self.client:send_command(encoded_user)
    if not ok then
        return false, err
    end

    -- 发送密码
    ok, err = self.client:send_command(encoded_pass)

    return ok, err
end

-- CRAM 认证
function Auth:_auth_cram(algorithm)
    if not self.username or not self.password then
        return false, "No credentials"
    end

    -- 发送 AUTH CRAM-*
    local Command = require("src.protocol.xiyuan_smtp.command")
    local cmd = Command.new("AUTH", { "CRAM-" .. algorithm })

    local ok, response = self.client:send_command(cmd)

    if not ok then
        return false, response
    end

    -- 解析挑战
    local Parser = require("src.protocol.xiyuan_smtp.parser")
    local challenge = Parser.parse(response)

    if not challenge or not challenge.message then
        return false, "Invalid challenge"
    end

    -- 解码挑战
    local Crypto = require("src.xiyuan.xiyuan_crypto")
    local decoded_challenge = Crypto.Base64.decode(challenge.message)

    -- 计算响应
    local response_str

    if algorithm == "MD5" then
        local hmac = Crypto.HMAC.new(self.password, "md5")
        response_str = hmac:sum(decoded_challenge)
    elseif algorithm == "SHA1" then
        local hmac = Crypto.HMAC.new(self.password, "sha1")
        response_str = hmac:sum(decoded_challenge)
    elseif algorithm == "SHA256" then
        local hmac = Crypto.HMAC.new(self.password, "sha256")
        response_str = hmac:sum(decoded_challenge)
    end

    -- 构造响应: username hex(digest)
    local digest_hex = ""
    for i = 1, #response_str do
        digest_hex = digest_hex .. string.format("%02x", response_str:byte(i))
    end

    local response_data = self.username .. " " .. digest_hex
    local encoded_response = Crypto.Base64.encode(response_data)

    -- 发送响应
    ok, err = self.client:send_command(encoded_response)

    return ok, err
end

-- XOAUTH2 认证
function Auth:_auth_xoauth2()
    if not self.token then
        return false, "No OAuth token"
    end

    -- 构造 XOAUTH2 响应
    local auth_string = string.format("user=%s\x01auth=Bearer %s\x01\x04", self.username, self.token)

    local Command = require("src.protocol.xiyuan_smtp.command")
    local cmd = Command.new("AUTH", { "XOAUTH2", auth_string })

    return self.client:send_command(cmd)
end

-- OAUTHBEARER 认证
function Auth:_auth_oauthbearer()
    if not self.token then
        return false, "No OAuth token"
    end

    -- 构造 OAUTHBEARER 响应
    local auth_string = string.format("n,a=%s,p=%%x01host=%sport=%d\x01\x01", self.username, self.client.host, self.client.port or 587)

    -- 添加 Bearer token
    -- 简化实现
    auth_string = auth_string .. "Authorization: Bearer " .. self.token

    local Command = require("src.protocol.xiyuan_smtp.command")
    local cmd = Command.new("AUTH", { "OAUTHBEARER", auth_string })

    return self.client:send_command(cmd)
end

-- OAuth 2.0 Token 刷新
function Auth:refresh_oauth_token(refresh_token, client_id, client_secret)
    -- 这里需要调用 OAuth 提供商的 token 刷新接口
    -- 简化实现，返回错误
    return false, "Token refresh not implemented"
end

Auth.TYPE = AUTH_TYPE

return Auth
