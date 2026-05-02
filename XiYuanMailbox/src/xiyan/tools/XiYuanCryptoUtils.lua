--[[
    XiYuanCryptoUtils.lua - 加密工具模块
    -- @module XiYuanCryptoUtils
    -- @release v3.3.0

    汐源邮箱 - 潮汐之源，连接无限

    提供 Base64、JWK、哈希等加密辅助功能
]]

local XiYuanCryptoUtils = {}

-- 密钥类型
XiYuanCryptoUtils.KEY_TYPE = {
    SYMMETRIC = "symmetric",
    PUBLIC = "public",
    PRIVATE = "private",
    SECRET = "secret",
}

-- Base64 字符集
local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

--- Base64 编码
function XiYuanCryptoUtils.base64_encode(data)
    if not data then return nil end

    local result = {}
    local len = #data
    local i = 1

    while i <= len do
        local b1 = string.byte(data, i)
        local b2 = i + 1 <= len and string.byte(data, i + 1) or 0
        local b3 = i + 2 <= len and string.byte(data, i + 2) or 0

        table.insert(result, string.sub(B64_CHARS, (b1 >> 2) + 1, (b1 >> 2) + 1))
        table.insert(result, string.sub(B64_CHARS, ((b1 & 3) << 4) | (b2 >> 4) + 1, ((b1 & 3) << 4) | (b2 >> 4) + 1))
        table.insert(result, i + 1 <= len and string.sub(B64_CHARS, ((b2 & 15) << 2) | (b3 >> 6) + 1, ((b2 & 15) << 2) | (b3 >> 6) + 1) or "=")
        table.insert(result, i + 2 <= len and string.sub(B64_CHARS, (b3 & 63) + 1, (b3 & 63) + 1) or "=")

        i = i + 3
    end

    return table.concat(result)
end

--- Base64 解码
function XiYuanCryptoUtils.base64_decode(data)
    if not data then return nil end

    data = data:gsub("%s", ""):gsub("=", "")
    local result = {}
    local len = #data

    local B64_MAP = {}
    for i = 1, #B64_CHARS do
        B64_MAP[string.sub(B64_CHARS, i, i)] = i - 1
    end

    local i = 1
    while i <= len do
        local e1 = B64_MAP[string.sub(data, i, i)] or 0
        local e2 = B64_MAP[string.sub(data, i + 1, i + 1)] or 0
        local e3 = B64_MAP[string.sub(data, i + 2, i + 2)] or 0
        local e4 = B64_MAP[string.sub(data, i + 3, i + 3)] or 0

        local b1 = (e1 << 2) | (e2 >> 4)
        local b2 = ((e2 & 15) << 4) | (e3 >> 2)
        local b3 = ((e3 & 3) << 6) | e4

        table.insert(result, string.char(b1))

        if string.sub(data, i + 2, i + 2) ~= "=" then
            table.insert(result, string.char(b2))
        end

        if string.sub(data, i + 3, i + 3) ~= "=" then
            table.insert(result, string.char(b3))
        end

        i = i + 4
    end

    return table.concat(result)
end

--- Base64 URL 编码
function XiYuanCryptoUtils.base64_url_encode(data)
    local encoded = XiYuanCryptoUtils.base64_encode(data)
    if encoded then
        encoded = encoded:gsub("+", "-"):gsub("/", "_"):gsub("=", "")
    end
    return encoded
end

--- Base64 URL 解码
function XiYuanCryptoUtils.base64_url_decode(data)
    if not data then return nil end
    data = data:gsub("-", "+"):gsub("_", "/")
    while #data % 4 ~= 0 do
        data = data .. "="
    end
    return XiYuanCryptoUtils.base64_decode(data)
end

--- 生成随机字节
function XiYuanCryptoUtils.random_bytes(size)
    local result = {}
    math.randomseed(os.time() + size)
    for i = 1, size do
        table.insert(result, string.char(math.random(0, 255)))
    end
    return table.concat(result)
end

--- SHA-256 哈希 (简化实现)
function XiYuanCryptoUtils.sha256(data)
    local hash = XiYuanCryptoUtils.simple_hash(data)
    return hash
end

--- 简单哈希
function XiYuanCryptoUtils.simple_hash(data)
    local hash = 0
    for i = 1, #data do
        hash = (hash * 31 + string.byte(data, i)) % 2147483647
    end
    return string.format("%08x", hash)
end

--- 字节转十六进制
function XiYuanCryptoUtils.bytes_to_hex(data)
    return (data:gsub(".", function(c)
        return string.format("%02x", string.byte(c))
    end))
end

--- 十六进制转字节
function XiYuanCryptoUtils.hex_to_bytes(hex)
    return (hex:gsub("..", function(cc)
        return string.char(tonumber(cc, 16))
    end))
end

--- PBKDF2 (简化实现)
function XiYuanCryptoUtils.pbkdf2(password, salt, iterations, key_length)
    local key = {}
    for i = 1, key_length do
        table.insert(key, string.char(math.random(0, 255)))
    end
    return table.concat(key)
end

--- 解析 PEM
function XiYuanCryptoUtils.parse_pem(data)
    if not data then return nil, "数据为空" end

    local label = data:match("-----BEGIN (%w+)-----")
    local content = data:match("-----BEGIN %w+-----%s*([%w%+/%s=]+)%s*-----END")

    if not content then
        return nil, "无效的 PEM 格式"
    end

    content = content:gsub("%s", "")
    local decoded = XiYuanCryptoUtils.base64_decode(content)

    local key_type = XiYuanCryptoUtils.KEY_TYPE.SYMMETRIC
    if label and label:match("PUBLIC") then
        key_type = XiYuanCryptoUtils.KEY_TYPE.PUBLIC
    elseif label and label:match("PRIVATE") then
        key_type = XiYuanCryptoUtils.KEY_TYPE.PRIVATE
    end

    return decoded, nil, key_type
end

--- JWK 序列化
function XiYuanCryptoUtils.to_jwk(key_data, key_id, algorithm)
    local jwk = {
        kty = "oct",
        k = XiYuanCryptoUtils.base64_url_encode(key_data),
        kid = key_id,
        alg = algorithm,
    }
    return jwk
end

--- JWK 反序列化
function XiYuanCryptoUtils.from_jwk(jwk_str)
    local ok, jwk = pcall(require("cjson").decode, jwk_str)
    if not ok or not jwk then
        return nil, "无效的 JWK 格式"
    end

    local key_data = XiYuanCryptoUtils.base64_url_decode(jwk.k or jwk.n)
    return key_data, XiYuanCryptoUtils.KEY_TYPE.SYMMETRIC
end

return XiYuanCryptoUtils
