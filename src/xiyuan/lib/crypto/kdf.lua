--[[
    Key Derivation Functions Module
    密钥派生函数模块

    Provides PBKDF2 and other key derivation algorithms
    提供 PBKDF2 等密钥派生算法

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
]]
local _M = {}
-- Default parameters / 默认参数
_M.DEFAULT_ITERATIONS = 1000
_M.DEFAULT_KEY_SIZE = 32
_M.SALT_SIZE = 16
-- Dependencies / 依赖
local hash = require("xiyuan.lib.crypto.hash")
--[[
    XOR strings (helper)
    字符串异或（辅助函数）
]]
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
    PBKDF2-HMAC-SHA256 key derivation
    PBKDF2-HMAC-SHA256 密钥派生

    @param password string Password / 密码
    @param salt string Salt / 盐
    @param iterations number Iteration count / 迭代次数
    @param key_length number Desired key length / 目标密钥长度
    @return string Derived key / 派生的密钥
]]
function _M.pbkdf2(password, salt, iterations, key_length)
    iterations = iterations or _M.DEFAULT_ITERATIONS
    key_length = key_length or _M.DEFAULT_KEY_SIZE
    local hash_length = 32

    -- Lua 5.5: 整数除法 //
    local blocks_needed = (key_length + hash_length - 1) // hash_length
    local key = {}

    for block = 1, blocks_needed do
        -- Lua 5.5: 内置位运算
        local block_index = string.char(
            (block >> 24) & 0xff,
            (block >> 16) & 0xff,
            (block >> 8) & 0xff,
            block & 0xff
        )
        local u = hash.hmac_sha256(password .. salt .. block_index)
        local result = hash.from_hex(u)

        for _ = 2, iterations do
            u = hash.hmac_sha256(password, result)
            result = xor_strings(result, hash.from_hex(u))
        end
        key[block] = result
    end
    return table.concat(key):sub(1, key_length)
end
--[[
    Generate random salt for key derivation
    生成用于密钥派生的随机盐

    @param length number Salt length / 盐长度
    @return string Random salt / 随机盐
]]
function _M.generate_salt(length)
    length = length or _M.SALT_SIZE
    local random = require("xiyuan.lib.crypto.random")
    return random.bytes(length)
end
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
_M.xor_strings = xor_strings
return _M
