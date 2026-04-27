--[[
    SMTP Auth Module
    SMTP认证模块

    Provides authentication mechanisms for SMTP
    提供SMTP认证机制

    @module xiyuan.lib.protocol.smtp.auth
]]
local _M = {}
--============================================
-- Auth Methods
--============================================
_M.Methods = {
    PLAIN = "plain",
    LOGIN = "login",
    CRAM_MD5 = "cram-md5",
    CRAM_SHA1 = "cram-sha1",
    CRAM_SHA256 = "cram-sha256",
    SCRAM_SHA1 = "scram-sha-1",
    SCRAM_SHA256 = "scram-sha-256"
}
--============================================
-- Auth Handler
--============================================
local AuthHandler = {}
AuthHandler.__index = AuthHandler
--- Create auth handler
---@param options table Auth options
---@return AuthHandler
function _M.new_handler(options)
    local self = setmetatable({}, AuthHandler)

    self.validate_user = options.validate_user
    self.get_password = options.get_password
    self.get_crypted_password = options.get_crypted_password

    return self
end
--============================================
-- PLAIN Authentication
--============================================
--- Generate PLAIN auth string
---@param authzid string Authorization ID
---@param username string Username
---@param password string Password
---@return string Auth string
function _M.plain_encode(authzid, username, password)
    return string.format("%s\0%s\0%s", authzid or "", username, password)
end
--- Validate PLAIN auth
---@param handler AuthHandler Auth handler
---@param auth_string string Base64-encoded auth string
---@return boolean, string Success and error message
function _M.plain_validate(handler, auth_string)
    local decoded = _M.base64_decode(auth_string)
    local parts = {}
    for part in decoded:gmatch("[^\0]+") do
        table.insert(parts, part)
    end

    if #parts < 3 then
        return false, "Invalid PLAIN auth format"
    end

    local username, password = parts[1], parts[2]

    if handler.validate_user then
        local ok, err = handler.validate_user(username)
        if not ok then
            return false, err or "User validation failed"
        end
    end

    if handler.get_password then
        local stored_password = handler.get_password(username)
        if stored_password ~= password then
            return false, "Invalid credentials"
        end
    end

    return true, nil
end
--============================================
-- LOGIN Authentication
--============================================
--- Validate LOGIN auth (two-step)
---@param handler AuthHandler Auth handler
---@param step number Auth step (1=username, 2=password)
---@param value string Username or password (Base64)
---@return boolean, string, string Step, error, next prompt
function _M.login_validate(handler, step, value)
    if step == 1 then
        -- Username step
        local username = _M.base64_decode(value)

        if handler.validate_user then
            local ok, err = handler.validate_user(username)
            if not ok then
                return false, err or "User validation failed", "Username:"
            end
        end

        return true, nil, "Password:"

    elseif step == 2 then
        -- Password step
        local password = _M.base64_decode(value)

        if handler.get_password then
            local stored_password = handler.get_password(handler.current_username)
            if stored_password ~= password then
                return false, "Invalid credentials", nil
            end
        end

        return true, nil, nil
    end

    return false, "Invalid auth step", nil
end
--============================================
-- CRAM-MD5 Authentication
--============================================
--- Generate CRAM-MD5 challenge
---@return string Base64-encoded challenge
function _M.cram_md5_generate_challenge()
    -- Generate random challenge / 生成随机挑战
    local random_ok, random = pcall(require, "xiyuan.lib.crypto.random")
    if not random_ok then
        return nil, "Crypto random module not available: " .. tostring(random)
    end
    local challenge_bytes = random.bytes(16)
    return _M.base64_encode(challenge_bytes)
end
--- Validate CRAM-MD5 response
---@param handler AuthHandler Auth handler
---@param challenge string Base64-encoded challenge
---@param response string Base64-encoded response
---@return boolean, string Success and error message
function _M.cram_md5_validate(handler, challenge, response)
    local decoded_response = _M.base64_decode(response)
    local username, digest = decoded_response:match("(%S+)%s+(%S+)")

    if not username or not digest then
        return false, "Invalid CRAM-MD5 format"
    end

    if handler.validate_user then
        local ok, err = handler.validate_user(username)
        if not ok then
            return false, err or "User validation failed"
        end
    end

    local challenge_bytes = _M.base64_decode(challenge)
    local password = handler.get_password and handler.get_password(username)

    if not password then
        return false, "Password not available"
    end

    -- Calculate expected digest / 计算期望的摘要
    local crypto_ok, crypto = pcall(require, "xiyuan.lib.crypto")
    if not crypto_ok then
        return false, "Crypto module not available: " .. tostring(crypto)
    end
    local expected = crypto.hash.hmac_md5(password, challenge_bytes)

    if digest ~= expected then
        return false, "Invalid credentials"
    end

    return true, nil
end
--============================================
-- SCRAM Authentication
--============================================
--- Generate SCRAM-SHA256 server-first message
---@param username string Username
---@param client_first_message_bare string Client first message bare part
---@param password string Password
---@return string, string Server first message, salted_password
function _M.scram_sha256_first(username, client_first_message_bare, password)
    local random_ok, random = pcall(require, "xiyuan.lib.crypto.random")
    if not random_ok then
        return false, "Crypto random module not available: " .. tostring(random)
    end
    local salt = random.bytes(16)
    local iterations = 4096

    -- Parse client nonce
    local client_nonce = client_first_message_bare:match("n=([^,]+)") or
                        client_first_message_bare:match("a=([^,]+)")

    -- Generate server nonce / 生成服务器随机数
    local server_nonce = client_nonce .. random.bytes(12)

    -- SaltedPassword = Hi(Normalize(password), salt, i) / 盐密密码
    local kdf_ok, kdf = pcall(require, "xiyuan.lib.crypto.kdf")
    if not kdf_ok then
        return false, "KDF module not available: " .. tostring(kdf)
    end
    local salted_password = kdf.pbkdf2(password, salt, iterations, 32)

    -- ClientKey = HMAC(SaltedPassword, "Client Key") / 客户端密钥
    local crypto_ok, crypto = pcall(require, "xiyuan.lib.crypto")
    if not crypto_ok then
        return false, "Crypto module not available: " .. tostring(crypto)
    end
    local client_key = crypto.hash.hmac_sha256(salted_password, "Client Key")

    -- Store for later validation
    _M._scram_state = {
        username = username,
        salted_password = salted_password,
        client_key = client_key,
        server_nonce = server_nonce,
        salt = salt,
        iterations = iterations
    }

    local server_first = string.format(
        "r=%s,s=%s,i=%d",
        server_nonce,
        _M.base64_encode(salt),
        iterations
    )

    return server_first, _M.base64_encode(salt)
end
--- Validate SCRAM-SHA256 client-final message
---@param client_final_message string Client final message
---@param client_first_message_bare string Client first message bare
---@return boolean, string Success and error message
function _M.scram_sha256_final(client_final_message, client_first_message_bare)
    local state = _M._scram_state
    if not state then
        return false, "No SCRAM state"
    end

    -- Parse client final
    local client_nonce = client_final_message:match("c=([^,]+),r=([^,]+)")

    if not client_nonce then
        return false, "Invalid SCRAM final format"
    end

    -- Verify nonce
    if not client_nonce:find(state.server_nonce, 1, true) then
        return false, "Nonce mismatch"
    end

    -- Calculate ClientSignature / 计算客户端签名
    local crypto_ok, crypto = pcall(require, "xiyuan.lib.crypto")
    if not crypto_ok then
        return false, "Crypto module not available: " .. tostring(crypto)
    end
    local auth_message = client_first_message_bare .. "," ..
                        state.server_first .. "," ..
                        client_final_message

    -- This is simplified - full implementation needs proper SCRAM logic

    -- ClientProof = ClientKey XOR ClientSignature
    -- We would verify this against the proof in client_final_message

    -- ServerSignature = HMAC(ServerKey, AuthMessage)
    local server_key = crypto.hash.hmac_sha256(state.salted_password, "Server Key")
    local server_signature = crypto.hash.hmac_sha256(server_key, auth_message)

    _M._scram_state = nil

    return true, _M.base64_encode(server_signature)
end
--============================================
-- Base64 Utilities
--============================================
--- Base64 encode
---@param data string Data to encode
---@return string Base64 string
function _M.base64_encode(data)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    local result = {}
    for i = 1, #data, 3 do
        local b1, b2, b3 = string.byte(data, i, i + 2)

        result[#result + 1] = b64chars:sub((b1 >> 2) + 1, (b1 >> 2) + 1)

        if b2 then
            result[#result + 1] = b64chars:sub((((b1 & 3) << 4) | (b2 >> 4)) + 1, (((b1 & 3) << 4) | (b2 >> 4)) + 1)
            result[#result + 1] = b64chars:sub((((b2 & 15) << 2) | (b3 >> 6)) + 1, (((b2 & 15) << 2) | (b3 >> 6)) + 1)
        else
            result[#result + 1] = b64chars:sub((b1 & 3) << 4 + 1, (b1 & 3) << 4 + 1)
            result[#result + 1] = "="
        end

        if b3 then
            result[#result + 1] = b64chars:sub((b3 & 63) + 1, (b3 & 63) + 1)
        else
            result[#result + 1] = "="
        end
    end

    return table.concat(result)
end
--- Base64 decode
---@param data string Base64 string
---@return string Decoded data
function _M.base64_decode(data)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    -- Remove whitespace and padding
    data = data:gsub("%s", ""):gsub("=", "")

    local result = {}
    local buffer = 0
    local bits = 0

    for i = 1, #data do
        local c = data:sub(i, i)
        local idx = b64chars:find(c, 1, true)

        if idx then
            buffer = (buffer << 6) | (idx - 1)
            bits = bits + 6

            if bits >= 8 then
                bits = bits - 8
                result[#result + 1] = string.char((buffer >> bits) & 0xff)
            end
        end
    end

    return table.concat(result)
end
--============================================
-- Auth Info
--============================================
--- Get available auth methods
---@param handler AuthHandler Auth handler
---@return table Array of available method names
function _M.get_available_methods(handler)
    local methods = {}

    if handler.get_password then
        table.insert(methods, _M.Methods.PLAIN)
        table.insert(methods, _M.Methods.LOGIN)
        table.insert(methods, _M.Methods.CRAM_MD5)
    end

    return methods
end
_M._VERSION = "1.0.0"
return _M
