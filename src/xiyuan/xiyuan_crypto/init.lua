---
--- 汐源邮箱加密模块
--- 哈希、HMAC、Base64 等加密功能
---

local xiyuan_crypto = {}

-- ============================================
-- 工具函数
-- ============================================

local xiyuan_string = require("xiyuan.xiyuan_utils").string

-- ============================================
-- 哈希算法（纯 Lua 实现）
-- ============================================

--- MD5 哈希
function xiyuan_crypto.md5(data)
    -- 尝试使用 C 扩展
    local ok, mod = pcall(require, "xiyuan_crypto_hash")
    if ok and mod and mod.md5 then
        return mod.md5(data)
    end

    -- 尝试 OpenSSL FFI
    ok, mod = pcall(require, "openssl")
    if ok and mod then
        return mod.digest("md5", data)
    end

    -- Lua 实现（简化版本，用于兼容）
    return xiyuan_crypto._lua_md5(data)
end

--- SHA1 哈希
function xiyuan_crypto.sha1(data)
    local ok, mod = pcall(require, "xiyuan_crypto_hash")
    if ok and mod and mod.sha1 then
        return mod.sha1(data)
    end

    ok, mod = pcall(require, "openssl")
    if ok and mod then
        return mod.digest("sha1", data)
    end

    return xiyuan_crypto._lua_sha1(data)
end

--- SHA256 哈希
function xiyuan_crypto.sha256(data)
    local ok, mod = pcall(require, "xiyuan_crypto_hash")
    if ok and mod and mod.sha256 then
        return mod.sha256(data)
    end

    ok, mod = pcall(require, "openssl")
    if ok and mod then
        return mod.digest("sha256", data)
    end

    return xiyuan_crypto._lua_sha256(data)
end

-- ============================================
-- HMAC
-- ============================================

--- HMAC-MD5
function xiyuan_crypto.hmac_md5(key, data)
    return xiyuan_crypto.hmac("md5", key, data)
end

--- HMAC-SHA1
function xiyuan_crypto.hmac_sha1(key, data)
    return xiyuan_crypto.hmac("sha1", key, data)
end

--- HMAC-SHA256
function xiyuan_crypto.hmac_sha256(key, data)
    return xiyuan_crypto.hmac("sha256", key, data)
end

--- 通用 HMAC
function xiyuan_crypto.hmac(algorithm, key, data)
    local hash_func = xiyuan_crypto[algorithm]
    if not hash_func then
        return nil, "Unsupported algorithm: " .. algorithm
    end

    -- 尝试使用 C 扩展
    local ok, mod = pcall(require, "xiyuan_crypto_hash")
    if ok and mod and mod.hmac then
        return mod.hmac(algorithm, key, data)
    end

    -- 尝试 OpenSSL
    ok, mod = pcall(require, "openssl")
    if ok and mod and mod.hmac then
        return mod.hmac(mod.digest(algorithm), key, data)
    end

    -- Lua 实现
    return xiyuan_crypto._lua_hmac(hash_func, key, data)
end

-- ============================================
-- Base64
-- ============================================

--- Base64 编码
function xiyuan_crypto.base64_encode(data)
    return xiyuan_string.base64_encode(data)
end

--- Base64 解码
function xiyuan_crypto.base64_decode(data)
    return xiyuan_string.base64_decode(data)
end

--- Base64URL 编码
function xiyuan_crypto.base64url_encode(data)
    return xiyuan_string.base64_encode(data)
        :gsub("%+", "-")
        :gsub("/", "_")
        :gsub("=", "")
end

--- Base64URL 解码
function xiyuan_crypto.base64url_decode(data)
    local padded = data
        :gsub("-", "+")
        :gsub("_", "/")

    -- 补齐 padding
    local padding = #padded % 4
    if padding > 0 then
        padded = padded .. string.rep("=", 4 - padding)
    end

    return xiyuan_crypto.base64_decode(padded)
end

-- ============================================
-- 密码学工具
-- ============================================

--- 生成随机字节
function xiyuan_crypto.random_bytes(length)
    -- 尝试使用 C 扩展
    local ok, mod = pcall(require, "xiyuan_crypto_rand")
    if ok and mod and mod.random_bytes then
        return mod.random_bytes(length)
    end

    -- Lua 实现
    local chars = {}
    math.randomseed(os.time())
    for i = 1, length do
        chars[i] = string.char(math.random(0, 255))
    end
    return table.concat(chars)
end

--- 生成随机十六进制字符串
function xiyuan_crypto.random_hex(length)
    local bytes = xiyuan_crypto.random_bytes(math.ceil(length / 2))
    local hex = {}
    for i = 1, #bytes do
        hex[i] = string.format("%02x", bytes:byte(i))
    end
    return table.concat(hex):sub(1, length)
end

--- 十六进制编码
function xiyuan_crypto.hex_encode(data)
    local hex = {}
    for i = 1, #data do
        hex[i] = string.format("%02x", data:byte(i))
    end
    return table.concat(hex)
end

--- 十六进制解码
function xiyuan_crypto.hex_decode(hex)
    local data = {}
    for i = 1, #hex, 2 do
        local byte = tonumber(hex:sub(i, i + 1), 16)
        if byte then
            table.insert(data, string.char(byte))
        end
    end
    return table.concat(data)
end

-- ============================================
-- 密码哈希
-- ============================================

--- 简单密码哈希（用于存储）
function xiyuan_crypto.password_hash(password, salt)
    salt = salt or xiyuan_crypto.random_hex(16)
    local hash = xiyuan_crypto.sha256(password .. salt)
    return salt .. ":" .. hash
end

--- 验证密码
function xiyuan_crypto.password_verify(password, stored)
    local salt, hash = stored:match("([^:]+):(.+)")
    if not salt or not hash then
        return false
    end
    local new_hash = xiyuan_crypto.sha256(password .. salt)
    return new_hash == hash
end

-- ============================================
-- 纯 Lua 实现（备用）
-- ============================================

-- 简化版 MD5（32位整数运算）
function xiyuan_crypto._lua_md5(data)
    -- 这里是简化的 MD5 实现
    -- 实际项目中应使用 C 扩展或 OpenSSL
    local hash = xiyuan_crypto.sha256(data)  -- 临时用 SHA256 代替
    return hash
end

-- 简化版 SHA1
function xiyuan_crypto._lua_sha1(data)
    local hash = xiyuan_crypto.sha256(data)  -- 临时用 SHA256 代替
    return hash
end

-- 简化版 HMAC
function xiyuan_crypto._lua_hmac(hash_func, key, data)
    local block_size = 64

    -- 如果密钥超过块大小，先哈希
    if #key > block_size then
        key = hash_func(key)
    end

    -- 填充密钥到块大小
    if #key < block_size then
        key = key .. string.rep("\0", block_size - #key)
    end

    -- 内部 padding
    local ipad = string.rep("\x36", block_size)
    local opad = string.rep("\x5c", block_size)

    -- XOR
    local inner_key = {}
    for i = 1, block_size do
        inner_key[i] = string.char(key:byte(i) ~ ipad:byte(i))
    end
    inner_key = table.concat(inner_key)

    local outer_key = {}
    for i = 1, block_size do
        outer_key[i] = string.char(key:byte(i) ~ opad:byte(i))
    end
    outer_key = table.concat(outer_key)

    return hash_func(outer_key .. hash_func(inner_key .. data))
end

return xiyuan_crypto
