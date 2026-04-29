--[[
    Signature and Verification Module
    签名与验证模块

    Provides digital signature capabilities
    提供数字签名功能

    Lua 5.5 Features Used:
    - 内置位运算 - &, |, ~, <<, >>
]]
local _M = {}
-- Dependencies / 依赖
local hash = require("xiyuan.lib.crypto.hash")
local random = require("xiyuan.lib.crypto.random")
-- OpenSSL availability / OpenSSL 可用性
local openssl_available = false
local openssl = nil
pcall(function()
    openssl = require("openssl")
    if openssl and openssl.sign then openssl_available = true end
end)
--[[
    Create HMAC signature
    创建 HMAC 签名

    @param message string Message to sign / 待签名消息
    @param secret string Secret key / 密钥
    @return string Hexadecimal signature / 十六进制签名
]]
function _M.hmac_sign(message, secret)
    return hash.hmac_sha256(message, secret)
end
--[[
    Verify HMAC signature
    验证 HMAC 签名

    @param message string Original message / 原始消息
    @param signature string Signature to verify / 待验证签名
    @param secret string Secret key / 密钥
    @return boolean Whether signature is valid / 签名是否有效
]]
function _M.hmac_verify(message, signature, secret)
    local expected = _M.hmac_sign(message, secret)
    return signature == expected
end
--[[
    Create a message authentication code
    创建消息认证码

    @param message string Message / 消息
    @param key string Authentication key / 认证密钥
    @return string MAC bytes / MAC 字节
]]
function _M.create_mac(message, key)
    return hash.hmac_sha256(message, key)
end
--[[
    Verify a message authentication code
    验证消息认证码

    @param message string Message / 消息
    @param mac string MAC to verify / 待验证的 MAC
    @param key string Authentication key / 认证密钥
    @return boolean Whether MAC is valid / MAC 是否有效
]]
function _M.verify_mac(message, mac, key)
    return _M.hmac_verify(message, mac, key)
end
--[[
    Generate signature key pair (placeholder for RSA/ECDSA)
    生成签名密钥对（RSA/ECDSA 的占位符）

    @param key_type string Key type ("rsa" or "ec") / 密钥类型
    @param key_size number Key size / 密钥大小
    @return table Key pair / 密钥对
]]
function _M.generate_keypair(key_type, key_size)
    key_type = key_type or "rsa"
    key_size = key_size or 2048

    if openssl_available then
        if key_type == "rsa" then
            return openssl.pkey.new("RSA", key_size)
        elseif key_type == "ec" then
            return openssl.pkey.new("EC", "prime256v1")
        end
    end

    -- Fallback: simple symmetric key / 回退：简单对称密钥
    return {
        public = random.bytes(32),
        private = random.bytes(32),
        type = key_type
    }
end
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
return _M
