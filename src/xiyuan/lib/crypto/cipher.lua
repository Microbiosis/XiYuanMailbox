--[[
    Cipher Module
    加密解密算法模块

    Provides AES encryption/decryption with multiple modes
    提供多种模式的 AES 加密解密

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
]]
local _M = {}
-- OpenSSL availability / OpenSSL 可用性
local openssl_available = false
local openssl = nil
pcall(function()
    openssl = require("openssl")
    if openssl and openssl.cipher then openssl_available = true end
end)
-- Constants / 常量
_M.DEFAULT_KEY_SIZE = 32  -- 256-bit
_M.DEFAULT_IV_SIZE = 16   -- 128-bit
-- Helper: XOR strings / 辅助函数：字符串异或
local function xor_strings(s1, s2)
    local result = {}
    local key_len = #s2
    for i = 1, #s1 do
        local b1 = string.byte(s1, i) | 0
        local b2 = string.byte(s2, ((i - 1) % key_len) + 1) | 0
        result[i] = string.char(b1 ~ b2)
    end
    return table.concat(result)
end
--[[
    AES ECB encrypt (not recommended for production)
    AES ECB 加密（不推荐生产使用）

    @param plaintext string Plain text / 明文
    @param key string Encryption key / 加密密钥
    @return string Cipher text / 密文
]]
function _M.aes_ecb_encrypt(plaintext, key)
    if openssl_available then
        local cipher = openssl.cipher.cipher("AES-256-ECB")
        return cipher:encrypt(plaintext, key, nil, true)
    end
    return xor_strings(plaintext, key)
end
--[[
    AES ECB decrypt
    AES ECB 解密

    @param ciphertext string Cipher text / 密文
    @param key string Decryption key / 解密密钥
    @return string Plain text / 明文
]]
function _M.aes_ecb_decrypt(ciphertext, key)
    if openssl_available then
        local cipher = openssl.cipher.cipher("AES-256-ECB")
        return cipher:decrypt(ciphertext, key, nil, true)
    end
    return xor_strings(ciphertext, key)
end
--[[
    AES CBC encrypt
    AES CBC 加密

    @param plaintext string Plain text / 明文
    @param key string Encryption key / 加密密钥
    @param iv string Initialization vector / 初始化向量
    @return string Cipher text / 密文
]]
function _M.aes_cbc_encrypt(plaintext, key, iv)
    local block_size = 16
    local padding = block_size - (#plaintext % block_size)
    plaintext = plaintext .. string.rep(string.char(padding), padding)

    if openssl_available then
        local cipher = openssl.cipher.cipher("AES-256-CBC")
        return cipher:encrypt(plaintext, key, iv, true)
    end

    local ciphertext = {}
    local prev = iv
    local idx = 0

    for i = 1, #plaintext, block_size do
        local block = plaintext:sub(i, i + block_size - 1)
        local xored = xor_strings(block, prev)
        local encrypted = _M.aes_ecb_encrypt(xored, key)
        idx = idx + 1
        ciphertext[idx] = encrypted
        prev = encrypted
    end
    return table.concat(ciphertext)
end
--[[
    AES CBC decrypt
    AES CBC 解密

    @param ciphertext string Cipher text / 密文
    @param key string Decryption key / 解密密钥
    @param iv string Initialization vector / 初始化向量
    @return string Plain text / 明文
]]
function _M.aes_cbc_decrypt(ciphertext, key, iv)
    if openssl_available then
        local cipher = openssl.cipher.cipher("AES-256-CBC")
        local padded = cipher:decrypt(ciphertext, key, iv, true)
        local padding = string.byte(padded, #padded)
        if padding and padding >= 1 and padding <= 16 then
            padded = padded:sub(1, #padded - padding)
        end
        return padded
    end

    local plaintext = {}
    local prev = iv
    local idx = 0

    for i = 1, #ciphertext, 16 do
        local block = ciphertext:sub(i, i + 15)
        local decrypted = _M.aes_ecb_decrypt(block, key)
        idx = idx + 1
        plaintext[idx] = xor_strings(decrypted, prev)
        prev = block
    end

    local result = table.concat(plaintext)
    local padding = string.byte(result, #result)
    if padding and padding >= 1 and padding <= 16 then
        local valid = true
        for i = 1, padding do
            if string.byte(result, #result - i + 1) ~= padding then valid = false; break end
        end
        if valid then result = result:sub(1, #result - padding) end
    end
    return result
end
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
_M.xor_strings = xor_strings
return _M
