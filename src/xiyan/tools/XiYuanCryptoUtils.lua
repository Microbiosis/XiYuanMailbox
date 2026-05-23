--[[
    XiYuanCryptoUtils.lua - 加密工具（薄封装层）
    -- @module XiYuanCryptoUtils

    V3.5.2: 委托给 Rust ext.crypto.* 实现，修复不安全的纯 Lua SHA-256/PBKDF2。
]]

local XiYuanCryptoUtils = {}

-- 密钥类型
XiYuanCryptoUtils.KEY_TYPE = {
    SYMMETRIC = "symmetric",
    PUBLIC = "public",
    PRIVATE = "private",
    SECRET = "secret",
}

--- Base64 编码 (委托给 Rust)
function XiYuanCryptoUtils.base64_encode(data)
    if not data then return nil end
    return ext.crypto.base64_encode(data)
end

--- Base64 解码 (委托给 Rust)
function XiYuanCryptoUtils.base64_decode(data)
    if not data then return nil end
    return ext.crypto.base64_decode(data)
end

--- Base64URL 编码 (委托给 Rust)
function XiYuanCryptoUtils.base64_url_encode(data)
    if not data then return nil end
    return ext.crypto.base64_url_encode(data)
end

--- Base64URL 解码 (委托给 Rust)
function XiYuanCryptoUtils.base64_url_decode(data)
    if not data then return nil end
    return ext.crypto.base64_url_decode(data)
end

--- 生成随机字节 (委托给 Rust，加密安全)
function XiYuanCryptoUtils.random_bytes(size)
    return ext.crypto.random_bytes(size)
end

--- SHA-256 哈希 (委托给 Rust，真正的 SHA-256)
function XiYuanCryptoUtils.sha256(data)
    if not data then return nil end
    return ext.crypto.sha256(data)
end

--- 字节转十六进制
function XiYuanCryptoUtils.bytes_to_hex(data)
    if not data then return nil end
    return ext.crypto.bytes_to_hex(data)
end

--- 十六进制转字节
function XiYuanCryptoUtils.hex_to_bytes(hex)
    if not hex then return nil end
    return ext.crypto.hex_to_bytes(hex)
end

--- PBKDF2 密钥派生 (委托给 Rust，真正的 PBKDF2-HMAC-SHA256)
function XiYuanCryptoUtils.pbkdf2(password, salt, iterations, key_length)
    return ext.crypto.pbkdf2(password or "", salt or "", iterations or 10000, key_length or 32)
end

--- PBKDF2 密钥派生 (返回十六进制)
function XiYuanCryptoUtils.pbkdf2_hex(password, salt, iterations, key_length)
    return ext.crypto.pbkdf2_hex(password or "", salt or "", iterations or 10000, key_length or 32)
end

--- 解析 PEM
function XiYuanCryptoUtils.parse_pem(data)
    if not data then return nil, "数据为空" end
    -- 提取标签
    local label = data:match("-----BEGIN (%w+)-----")
    local key_type = XiYuanCryptoUtils.KEY_TYPE.SYMMETRIC
    if label and label:match("PUBLIC") then
        key_type = XiYuanCryptoUtils.KEY_TYPE.PUBLIC
    elseif label and label:match("PRIVATE") then
        key_type = XiYuanCryptoUtils.KEY_TYPE.PRIVATE
    end
    -- 提取内容并解码
    local content = data:match("-----BEGIN %w+-----%s*([%w%+/%s=]+)%s*-----END")
    if not content then
        return nil, "无效的 PEM 格式"
    end
    content = content:gsub("%s", "")
    local decoded = ext.crypto.base64_decode(content)
    return decoded, nil, key_type
end

--- JWK 序列化
function XiYuanCryptoUtils.to_jwk(key_data, key_id, algorithm)
    return {
        kty = "oct",
        k = ext.crypto.base64_url_encode(key_data),
        kid = key_id,
        alg = algorithm,
    }
end

--- JWK 反序列化
function XiYuanCryptoUtils.from_jwk(jwk_str)
    local ok, jwk = pcall(ext.json.parse, jwk_str)
    if not ok or not jwk then
        return nil, "无效的 JWK 格式"
    end
    local key_data = ext.crypto.base64_url_decode(jwk.k or jwk.n)
    return key_data, XiYuanCryptoUtils.KEY_TYPE.SYMMETRIC
end

--- HMAC-SHA256
function XiYuanCryptoUtils.hmac_sha256(key, data)
    return ext.crypto.hmac_sha256(key, data)
end

--- HMAC-SHA256 验证
function XiYuanCryptoUtils.hmac_verify(key, data, expected)
    return ext.crypto.hmac_verify(key, data, expected)
end

return XiYuanCryptoUtils
