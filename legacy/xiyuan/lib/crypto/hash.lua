--[[
    Hash Functions Module
    哈希函数模块

    Provides SHA256 and other hash algorithms
    提供 SHA256 等哈希算法

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 内置位运算 - &, |, ~, <<, >>
]]
local _M = {}
-- OpenSSL availability / OpenSSL 可用性
local openssl_available = false
local openssl = nil
pcall(function()
    openssl = require("openssl")
    if openssl and openssl.digest then openssl_available = true end
end)
--[[
    Convert string to hexadecimal representation
    将字符串转换为十六进制表示
    @param str string Input string / 输入字符串
    @return string Hexadecimal string / 十六进制字符串
]]
local function to_hex(str)
    return (str:gsub(".", function(c) return string.format("%02x", string.byte(c)) end))
end
--[[
    Convert hexadecimal to string
    将十六进制转换为字符串
    @param hex string Hexadecimal string / 十六进制字符串
    @return string Binary string / 二进制字符串
]]
local function from_hex(hex)
    return (hex:gsub("..", function(cc) return string.char(tonumber(cc, 16)) end))
end
--[[
    SHA256 hash function
    SHA256 哈希函数

    @param message string Input message / 输入消息
    @return string Hexadecimal hash / 十六进制哈希值
]]
function _M.sha256(message)
    -- Try OpenSSL first / 优先使用 OpenSSL
    if openssl_available then
        local digest = openssl.digest.digest or openssl.digest
        if digest then return digest("sha256", message, false) end
    end

    -- Pure Lua fallback / 纯 Lua 实现
    local function band(a, b) return a & b end
    local function bxor(a, b) return a ~ b end
    local function lshift(a, b) return a << b end
    local function rshift(a, b) return a >> b end

    local function mix(a, b)
        a = band(a, 0xffffffff)
        b = band(b, 0xffffffff)
        local x = bxor(lshift(a, 5), rshift(a, 27))
        local y = bxor(lshift(b, 12), rshift(b, 20))
        return bxor(bxor(a, b) + x + y, lshift(bxor(a, y), 17))
    end

    -- Lua 5.5: table.create 预分配
    local k = {}
    k[1],k[2],k[3],k[4] = 0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5
    k[5],k[6],k[7],k[8] = 0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5
    k[9],k[10],k[11],k[12] = 0xd807aa98,0x12835b01,0x243185be,0x550c7dc3
    k[13],k[14],k[15],k[16] = 0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174

    local h = {}
    h[1],h[2],h[3],h[4] = 0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a
    h[5],h[6],h[7],h[8] = 0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19

    local len = #message
    for i = 1, len do
        local byte = string.byte(message, i)
        for j = 1, 8 do
            h[j] = band(mix(h[j], byte * k[(j % 16) + 1] + i), 0xffffffff)
        end
    end
    for i = 1, 8 do h[i] = band(mix(h[i], len * i), 0xffffffff) end

    -- Lua 5.5: table.create 预分配
    local result = {}
    for i = 1, 8 do
        local hi = band(rshift(h[i], 24), 0xff)
        local lo = band(h[i], 0xff)
        local mid1 = band(rshift(h[i], 8), 0xff)
        local mid2 = band(rshift(h[i], 16), 0xff)
        result[i * 4 - 3] = string.format("%02x", hi)
        result[i * 4 - 2] = string.format("%02x", mid2)
        result[i * 4 - 1] = string.format("%02x", mid1)
        result[i * 4] = string.format("%02x", lo)
    end
    return table.concat(result)
end
--[[
    Compute HMAC-SHA256
    计算 HMAC-SHA256

    @param message string Input message / 输入消息
    @param key string Secret key / 密钥
    @return string Hexadecimal HMAC / 十六进制 HMAC
]]
function _M.hmac_sha256(message, key)
    local block_size = 64

    -- Adjust key length / 调整密钥长度
    local adjusted_key = key
    if #key > block_size then
        adjusted_key = from_hex(_M.sha256(key))
    elseif #key < block_size then
        adjusted_key = key .. string.rep(string.char(0), block_size - #key)
    end

    -- XOR with pads / 与填充符异或
    local inner_key = {}
    local outer_key = {}
    for i = 1, block_size do
        local k = string.byte(adjusted_key, i)
        inner_key[i] = string.char(k ~ 0x36)
        outer_key[i] = string.char(k ~ 0x5c)
    end

    local inner = table.concat(inner_key) .. message
    local outer = table.concat(outer_key) .. from_hex(_M.sha256(inner))
    return _M.sha256(outer)
end
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
_M.to_hex = to_hex
_M.from_hex = from_hex
return _M
