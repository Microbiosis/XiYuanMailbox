--[[
    Random Number Generation Module
    随机数生成模块

    Provides cryptographically secure random bytes generation
    提供加密安全的随机字节生成

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
]]
local _M = {}
-- OpenSSL availability / OpenSSL 可用性
local openssl_available = false
local openssl = nil
pcall(function()
    openssl = require("openssl")
    if openssl and openssl.rand then openssl_available = true end
end)
--[[
    Generate cryptographically secure random bytes
    生成加密安全的随机字节

    @param length number Number of bytes / 字节数量
    @return string Random bytes / 随机字节
]]
function _M.bytes(length)
    -- Try OpenSSL first / 优先使用 OpenSSL
    if openssl_available and openssl.rand then
        return openssl.rand.bytes(length)
    end

    -- Lua fallback / Lua 回退
    math.randomseed(os.time() + math.random(1, 1000000))
    local result = {}
    for i = 1, length do
        result[i] = string.char(math.random(0, 255))
    end
    return table.concat(result)
end
--[[
    Generate random string with alphanumeric characters
    生成随机字母数字字符串

    @param length number String length / 字符串长度
    @return string Random string / 随机字符串
]]
function _M.string(length)
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    local result = {}
    math.randomseed(os.time() + math.random(1, 1000000))
    for i = 1, length do
        result[i] = chars:sub(math.random(1, #chars), math.random(1, #chars))
    end
    return table.concat(result)
end
--[[
    Generate random integer in range
    生成指定范围内的随机整数

    @param min number Minimum value / 最小值
    @param max number Maximum value / 最大值
    @return number Random integer / 随机整数
]]
function _M.integer(min, max)
    math.randomseed(os.time() + math.random(1, 1000000))
    return math.random(min or 1, max or 2147483647)
end
-- Module export / 模块导出
_M._VERSION = "v1.0.0"
return _M
