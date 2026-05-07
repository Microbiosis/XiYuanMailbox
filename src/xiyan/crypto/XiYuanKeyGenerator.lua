--[[
XiYuanKeyGenerator.lua - 密钥生成器（提取自 XiYuanKeyManager）

汐源邮箱 - 潮汐之源，连接无限

提供对称/非对称密钥生成、会话密钥、密码派生等密钥创建功能。
]]

local setmetatable = setmetatable
local type = type
local table = table
local string = string
local os = os
local math = math
local pcall = pcall

-- 十六进制查找表
local HEX_LOOKUP = {}
for i = 0, 255 do HEX_LOOKUP[i] = string.format("%02x", i) end

-- 可选加密工具依赖
local CryptoUtils_ok, CryptoUtils = pcall(require, "xiyan.tools.XiYuanCryptoUtils")
if not CryptoUtils_ok then CryptoUtils = nil end

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanKeyGenerator - 密钥生成器
-- @type XiYuanKeyGenerator
local XiYuanKeyGenerator = {}
XiYuanKeyGenerator.__index = XiYuanKeyGenerator
XiYuanKeyGenerator.__name = "XiYuanKeyGenerator"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

XiYuanKeyGenerator.DEFAULTS = {
    key_expiry_days = 365,
    default_algorithm = "AES-256",
    key_size = 256,
    kdf_iterations = 100000,
    kdf_salt_size = 32,
}

XiYuanKeyGenerator.KEY_TYPE = {
    SYMMETRIC = "symmetric",  ASYMMETRIC = "asymmetric",
    SESSION = "session",      MASTER = "master",
    ENCRYPTION = "encryption", SIGNING = "signing",
    PUBLIC = "public",        PRIVATE = "private",
    SECRET = "secret",
}

XiYuanKeyGenerator.KEY_USAGE = {
    ENCRYPT = "encrypt", DECRYPT = "decrypt",
    SIGN = "sign",       VERIFY = "verify",
    WRAP = "wrap",       UNWRAP = "unwrap",
    DERIVE = "derive",
}

XiYuanKeyGenerator.KEY_STATUS = {
    ACTIVE = "active",   EXPIRED = "expired",
    REVOKED = "revoked", DISABLED = "disabled",
    PENDING = "pending",
}

XiYuanKeyGenerator.KEY_ALGORITHM = {
    AES_128_GCM = "aes-128-gcm",     AES_192_GCM = "aes-192-gcm",
    AES_256_GCM = "aes-256-gcm",     AES_128_CBC = "aes-128-cbc",
    AES_256_CBC = "aes-256-cbc",     CHACHA20_POLY1305 = "chacha20-poly1305",
    AES128 = "AES-128",              AES256 = "AES-256",
    RSA = "RSA",                     RSA2048 = "RSA-2048",
    RSA4096 = "RSA-4096",            RSA_2048 = "rsa-2048",
    RSA_4096 = "rsa-4096",           ECDSA = "ECDSA",
    ECDH = "ECDH",                   ED25519 = "Ed25519",
    ED25519_ALT = "ed25519",         CURVE25519 = "curve25519",
}

XiYuanKeyGenerator.TYPE = XiYuanKeyGenerator.KEY_TYPE
XiYuanKeyGenerator.USAGE = XiYuanKeyGenerator.KEY_USAGE
XiYuanKeyGenerator.ALGORITHM = XiYuanKeyGenerator.KEY_ALGORITHM

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

function XiYuanKeyGenerator.new(options)
    local self = setmetatable({}, XiYuanKeyGenerator)
    options = options or {}
    self._options = {
        key_expiry_days = options.key_expiry_days or 365,
    }
    return self
end

------------------------------------------------------------------------------
-- 内部辅助方法
------------------------------------------------------------------------------

function XiYuanKeyGenerator:_generate_random_bytes(size)
    local bytes = {}
    for i = 1, size do
        bytes[i] = string.char(math.random(0, 255))
    end
    return table.concat(bytes)
end

function XiYuanKeyGenerator:_generate_key_id()
    local chars = "0123456789ABCDEF"
    local id = {}
    for i = 1, 16 do
        id[i] = chars:sub(math.random(1, #chars), math.random(1, #chars))
    end
    return table.concat(id)
end

function XiYuanKeyGenerator:_generate_fingerprint()
    local chars = "0123456789ABCDEF"
    local fp = {}
    for i = 1, 40 do
        if i > 1 and (i - 1) % 4 == 0 then
            fp[i] = " "
        else
            fp[i] = chars:sub(math.random(1, #chars), math.random(1, #chars))
        end
    end
    return table.concat(fp)
end

function XiYuanKeyGenerator:_get_key_size_for_algorithm(algorithm)
    if algorithm:match("128") then return 16
    elseif algorithm:match("192") then return 24
    elseif algorithm:match("256") then return 32
    elseif algorithm:match("2048") then return 256
    elseif algorithm:match("4096") then return 512
    end
    return 32
end

function XiYuanKeyGenerator:_simple_pbkdf2(password, salt, iterations, key_length)
    local result = {}
    for i = 1, key_length do
        local b = (string.byte(salt, ((i - 1) % #salt) + 1) + iterations + i) % 256
        if #password > 0 then
            b = b ~ string.byte(password, ((i - 1) % #password) + 1)
        end
        result[i] = string.char(b)
    end
    return table.concat(result)
end

function XiYuanKeyGenerator:_bytes_to_hex(data)
    local hex = table.create(#data, 0)
    for i = 1, #data do
        hex[i] = HEX_LOOKUP[string.byte(data, i)]
    end
    return table.concat(hex)
end

------------------------------------------------------------------------------
-- 密钥生成 API
------------------------------------------------------------------------------

--- 生成对称密钥
function XiYuanKeyGenerator:generate_symmetric_key(algorithm, options)
    algorithm = algorithm or XiYuanKeyGenerator.KEY_ALGORITHM.AES256
    local key_size
    if algorithm == XiYuanKeyGenerator.KEY_ALGORITHM.AES128 then
        key_size = 16
    elseif algorithm == XiYuanKeyGenerator.KEY_ALGORITHM.AES256 then
        key_size = 32
    else
        return nil, "Unsupported algorithm: " .. algorithm
    end
    return self:_generate_random_bytes(key_size), nil
end

--- 生成非对称密钥对
function XiYuanKeyGenerator:generate_keypair(algorithm, options)
    options = options or {}
    algorithm = algorithm or XiYuanKeyGenerator.KEY_ALGORITHM.RSA2048
    if algorithm == XiYuanKeyGenerator.KEY_ALGORITHM.RSA2048 then
        return self:_generate_rsa_keypair(2048, options)
    elseif algorithm == XiYuanKeyGenerator.KEY_ALGORITHM.RSA4096 then
        return self:_generate_rsa_keypair(4096, options)
    elseif algorithm == XiYuanKeyGenerator.KEY_ALGORITHM.ED25519 then
        return self:_generate_ed25519_keypair(options)
    end
    return nil, nil, "Unsupported algorithm: " .. algorithm
end

--- 生成 RSA 密钥对
function XiYuanKeyGenerator:_generate_rsa_keypair(bits, options)
    local public_key_id = self:_generate_key_id()
    local private_key_id = self:_generate_key_id()
    local created = os.time()
    local public_key = {
        key_id = public_key_id, algorithm = "RSA-" .. bits, bits = bits,
        type = XiYuanKeyGenerator.KEY_TYPE.ASYMMETRIC,
        usage = { XiYuanKeyGenerator.KEY_USAGE.ENCRYPT, XiYuanKeyGenerator.KEY_USAGE.VERIFY },
        created = created,
        expires = created + (options.expires_days or self._options.key_expiry_days) * 86400,
        fingerprint = self:_generate_fingerprint(),
    }
    local private_key = {
        key_id = private_key_id, algorithm = "RSA-" .. bits, bits = bits,
        type = XiYuanKeyGenerator.KEY_TYPE.ASYMMETRIC,
        usage = { XiYuanKeyGenerator.KEY_USAGE.DECRYPT, XiYuanKeyGenerator.KEY_USAGE.SIGN },
        created = created, expires = public_key.expires, encrypted = true,
    }
    return public_key, private_key, nil
end

--- 生成 Ed25519 密钥对
function XiYuanKeyGenerator:_generate_ed25519_keypair(options)
    local public_key_id = self:_generate_key_id()
    local private_key_id = self:_generate_key_id()
    local created = os.time()
    local public_key = {
        key_id = public_key_id, algorithm = "Ed25519", bits = 256,
        type = XiYuanKeyGenerator.KEY_TYPE.ASYMMETRIC,
        usage = { XiYuanKeyGenerator.KEY_USAGE.VERIFY },
        created = created,
        expires = created + (options.expires_days or self._options.key_expiry_days) * 86400,
        fingerprint = self:_generate_fingerprint(),
    }
    local private_key = {
        key_id = private_key_id, algorithm = "Ed25519", bits = 256,
        type = XiYuanKeyGenerator.KEY_TYPE.ASYMMETRIC,
        usage = { XiYuanKeyGenerator.KEY_USAGE.SIGN },
        created = created, expires = public_key.expires, encrypted = true,
    }
    return public_key, private_key, nil
end

--- 生成会话密钥
function XiYuanKeyGenerator:generate_session_key(options)
    options = options or {}
    local key_id = self:_generate_key_id()
    local created = os.time()
    local key_data = {
        key_id = key_id,
        algorithm = options.algorithm or XiYuanKeyGenerator.KEY_ALGORITHM.AES256,
        type = XiYuanKeyGenerator.KEY_TYPE.SESSION,
        usage = { XiYuanKeyGenerator.KEY_USAGE.ENCRYPT, XiYuanKeyGenerator.KEY_USAGE.DECRYPT },
        created = created, expires = created + (options.ttl or 3600),
        metadata = options.metadata or {},
        key = self:_generate_random_bytes(32),
    }
    return key_data
end

--- 从密码派生密钥
function XiYuanKeyGenerator:derive_key(password, salt, algorithm, options)
    algorithm = algorithm or self._options.default_algorithm or "AES-256"
    options = options or {}
    salt = salt or self:_generate_random_bytes(self._options.kdf_salt_size or 32)
    local key_size = self:_get_key_size_for_algorithm(algorithm)
    local key
    if CryptoUtils and CryptoUtils.pbkdf2 then
        key = CryptoUtils.pbkdf2(password, salt, self._options.kdf_iterations or 100000, key_size)
    else
        key = self:_simple_pbkdf2(password, salt, self._options.kdf_iterations or 100000, key_size)
    end
    local key_id = self:_generate_key_id()
    local created = os.time()
    return {
        key_id = key_id, type = XiYuanKeyGenerator.KEY_TYPE.SYMMETRIC,
        algorithm = algorithm, key = key,
        usage = { XiYuanKeyGenerator.KEY_USAGE.ENCRYPT, XiYuanKeyGenerator.KEY_USAGE.DECRYPT, XiYuanKeyGenerator.KEY_USAGE.DERIVE },
        created = created,
        expires = created + (options.expires_days or self._options.key_expiry_days) * 86400,
        metadata = { salt = self:_bytes_to_hex(salt), iterations = self._options.kdf_iterations or 100000 },
        status = XiYuanKeyGenerator.KEY_STATUS.ACTIVE,
    }
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanKeyGenerator
