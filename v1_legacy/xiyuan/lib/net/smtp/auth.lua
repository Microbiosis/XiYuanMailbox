--[[
    SMTP Authentication Module
    SMTP 认证模块

    Provides SMTP authentication mechanisms
    提供 SMTP 认证机制

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
]]
local _M = {}
-- Supported authentication mechanisms / 支持的认证机制
_M.Mechanisms = {
    PLAIN = "PLAIN",
    LOGIN = "LOGIN",
    CRAM_MD5 = "CRAM-MD5",
    SCRAM_SHA_1 = "SCRAM-SHA-1",
    SCRAM_SHA_256 = "SCRAM-SHA-256"
}
--[[
    Encode PLAIN authentication credentials
    编码 PLAIN 认证凭据

    @param username string Username / 用户名
    @param password string Password / 密码
    @return string Base64 encoded credentials / Base64 编码的凭据
]]
function _M.encode_plain(username, password)
    local credentials = string.format("%s\0%s\0%s", username, username, password)
    return _M.base64_encode(credentials)
end
--[[
    Create PLAIN authentication response
    创建 PLAIN 认证响应

    @param username string Username / 用户名
    @param password string Password / 密码
    @return string Response string / 响应字符串
]]
function _M.create_plain_response(username, password)
    return _M.encode_plain(username, password)
end
--[[
    Create LOGIN authentication response
    创建 LOGIN 认证响应

    @param username string Username / 用户名
    @param password string Password / 密码
    @return string|nil Username response / 用户名响应
    @return string|nil Password response / 密码响应
]]
function _M.create_login_response(username, password)
    return _M.base64_encode(username), _M.base64_encode(password)
end
--[[
    Create CRAM-MD5 authentication response
    创建 CRAM-MD5 认证响应

    @param username string Username / 用户名
    @param password string Password / 密码
    @param challenge string Server challenge / 服务器挑战
    @return string Response string / 响应字符串
]]
function _M.create_cram_md5_response(username, password, challenge)
    -- Decode challenge / 解码挑战
    local decoded_challenge = _M.base64_decode(challenge)

    -- Create digest / 创建摘要
    local crypto_ok, crypto = pcall(require, "xiyuan.lib.crypto.hash")
    if not crypto_ok then
        return nil, "Crypto hash module not available: " .. tostring(crypto)
    end
    local hmac = crypto.hmac_sha256(password, decoded_challenge)
    local hex_hmac = crypto.to_hex(hmac)

    return _M.base64_encode(username .. " " .. hex_hmac)
end
--[[
    Verify CRAM-MD5 response
    验证 CRAM-MD5 响应

    @param response string Response / 响应
    @param password string Password / 密码
    @param challenge string Server challenge / 服务器挑战
    @return boolean Whether response is valid / 响应是否有效
]]
function _M.verify_cram_md5(response, password, challenge)
    local crypto_ok, crypto = pcall(require, "xiyuan.lib.crypto.hash")
    if not crypto_ok then
        return false, "Crypto hash module not available: " .. tostring(crypto)
    end
    local decoded = _M.base64_decode(response)

    local username, hex_hmac = decoded:match("^(%S+)%s+(%S+)$")
    if not username then return false end

    local decoded_challenge = _M.base64_decode(challenge)
    local expected_hmac = crypto.to_hex(crypto.hmac_sha256(password, decoded_challenge))

    return hex_hmac == expected_hmac
end
--[[
    Base64 encode
    Base64 编码

    @param data string Data to encode / 要编码的数据
    @return string Base64 encoded data / Base64 编码的数据
]]
function _M.base64_encode(data)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}

    for i = 1, #data, 3 do
        local b1, b2, b3 = string.byte(data, i, i + 2)
        b2 = b2 or 0
        b3 = b3 or 0

        table.insert(result, b64chars:sub((b1 >> 2) + 1, (b1 >> 2) + 1))
        table.insert(result, b64chars:sub(((b1 & 3) << 4) | (b2 >> 4) + 1, ((b1 & 3) << 4) | (b2 >> 4) + 1))
        table.insert(result, b64chars:sub(((b2 & 15) << 2) | (b3 >> 6) + 1, ((b2 & 15) << 2) | (b3 >> 6) + 1))
        table.insert(result, b64chars:sub((b3 & 63) + 1, (b3 & 63) + 1))
    end

    -- Padding / 填充
    local padding = (#data % 3)
    if padding == 1 then
        result[#result] = "="
        result[#result] = "="
    elseif padding == 2 then
        result[#result] = "="
    end

    return table.concat(result)
end
--[[
    Base64 decode
    Base64 解码

    @param data string Base64 encoded data / Base64 编码的数据
    @return string Decoded data / 解码后的数据
]]
function _M.base64_decode(data)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}
    local padding = 0

    -- Remove padding and whitespace / 移除填充和空白
    data = data:gsub("%s", "")
    if data:sub(-1) == "=" then padding = padding + 1 end
    if data:sub(-2, -1) == "==" then padding = 2 end
    data = data:gsub("=+$", "")

    for i = 1, #data, 4 do
        local b = {}
        for j = 0, 3 do
            local idx = data:sub(i + j, i + j)
            if idx == "" then
                b[j + 1] = 0
            else
                b[j + 1] = b64chars:find(idx) - 1
            end
        end

        table.insert(result, string.char((b[1] << 2) | (b[2] >> 6)))
        if i + 2 <= #data then
            table.insert(result, string.char(((b[2] & 63) << 4) | (b[3] >> 2)))
        end
        if i + 3 <= #data then
            table.insert(result, string.char(((b[3] & 3) << 6) | b[4]))
        end
    end

    return table.concat(result):sub(1, -padding - 1)
end
--[[
    Get authentication mechanism details
    获取认证机制详情

    @param mechanism string Mechanism name / 机制名称
    @return table Mechanism details / 机制详情
]]
function _M.get_mechanism_info(mechanism)
    local info = {
        name = mechanism,
        secure = false,
        requires_password = true,
        description = ""
    }

    if mechanism == _M.Mechanisms.PLAIN then
        info.secure = false
        info.description = "Simple username/password authentication"
    elseif mechanism == _M.Mechanisms.LOGIN then
        info.secure = false
        info.description = "Legacy login authentication"
    elseif mechanism == _M.Mechanisms.CRAM_MD5 then
        info.secure = true
        info.description = "Challenge-response with MD5"
    elseif mechanism == _M.Mechanisms.SCRAM_SHA_1 then
        info.secure = true
        info.description = "SCRAM-SHA-1 challenge-response"
    elseif mechanism == _M.Mechanisms.SCRAM_SHA_256 then
        info.secure = true
        info.description = "SCRAM-SHA-256 challenge-response"
    end

    return info
end
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
return _M
