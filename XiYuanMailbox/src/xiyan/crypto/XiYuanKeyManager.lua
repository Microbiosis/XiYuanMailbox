--[[
XiYuanKeyManager.lua - 统一密钥管理器 (合并自 XiYuanKey + XiYuanKeyManager)

汐源邮箱 - 潮汐之源，连接无限

提供密钥生成、存储、轮换、撤销、导入导出、锁定解锁等完整生命周期管理。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local ipairs = ipairs
local table = table
local string = string
local os = os
local io = io
local math = math
local pcall = pcall

-- 可选加密工具依赖
local CryptoUtils_ok, CryptoUtils = pcall(require, "xiyan.tools.XiYuanCryptoUtils")
if not CryptoUtils_ok then CryptoUtils = nil end

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanKeyManager - 统一密钥管理器
-- @type XiYuanKeyManager
local XiYuanKeyManager = {}
XiYuanKeyManager.__index = XiYuanKeyManager
XiYuanKeyManager.__name = "XiYuanKeyManager"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

-- 默认配置
XiYuanKeyManager.DEFAULTS = {
    storage_path = "~/.xiyan/keys",
    key_expiry_days = 365,
    auto_rotate = false,
    rotation_days = 90,
    max_keys = 100,
    default_algorithm = "AES-256",
    key_size = 256,
    kdf_iterations = 100000,
    kdf_salt_size = 32,
}

-- 密钥类型
XiYuanKeyManager.KEY_TYPE = {
    SYMMETRIC = "symmetric",
    ASYMMETRIC = "asymmetric",
    SESSION = "session",
    MASTER = "master",
    ENCRYPTION = "encryption",
    SIGNING = "signing",
    PUBLIC = "public",
    PRIVATE = "private",
    SECRET = "secret",
}

-- 密钥用途
XiYuanKeyManager.KEY_USAGE = {
    ENCRYPT = "encrypt",
    DECRYPT = "decrypt",
    SIGN = "sign",
    VERIFY = "verify",
    WRAP = "wrap",
    UNWRAP = "unwrap",
    DERIVE = "derive",
}

-- 密钥状态
XiYuanKeyManager.KEY_STATUS = {
    ACTIVE = "active",
    EXPIRED = "expired",
    REVOKED = "revoked",
    DISABLED = "disabled",
    PENDING = "pending",
}

-- 密钥算法 (合并自 XiYuanKey 和 XiYuanKeyManager)
XiYuanKeyManager.KEY_ALGORITHM = {
    -- 对称
    AES_128_GCM = "aes-128-gcm",
    AES_192_GCM = "aes-192-gcm",
    AES_256_GCM = "aes-256-gcm",
    AES_128_CBC = "aes-128-cbc",
    AES_256_CBC = "aes-256-cbc",
    CHACHA20_POLY1305 = "chacha20-poly1305",
    AES128 = "AES-128",
    AES256 = "AES-256",
    -- 非对称
    RSA = "RSA",
    RSA2048 = "RSA-2048",
    RSA4096 = "RSA-4096",
    RSA_2048 = "rsa-2048",
    RSA_4096 = "rsa-4096",
    ECDSA = "ECDSA",
    ECDH = "ECDH",
    ED25519 = "Ed25519",
    ED25519_ALT = "ed25519",
    CURVE25519 = "curve25519",
}

-- 向后兼容别名
XiYuanKeyManager.TYPE = XiYuanKeyManager.KEY_TYPE
XiYuanKeyManager.USAGE = XiYuanKeyManager.KEY_USAGE
XiYuanKeyManager.ALGORITHM = XiYuanKeyManager.KEY_ALGORITHM

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建密钥管理器 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanKeyManager 密钥管理器实例 @en Create new instance
function XiYuanKeyManager.new(options)
    local self = setmetatable({}, XiYuanKeyManager)

    options = options or {}
    self._options = {
        storage_path = options.storage_path or "~/.xiyan/keys",
        master_key = options.master_key,  -- 主密钥（用于加密存储）
        key_expiry_days = options.key_expiry_days or 365,
        auto_rotate = options.auto_rotate or false,
        rotation_days = options.rotation_days or 90,
        max_keys = options.max_keys or 100,
    }

    -- 密钥存储
    self._keys = {}        -- key_id -> KeyInfo
    self._keyring = {}     -- user_id -> key_ids[]
    self._revoked = {}     -- revoked key_ids

    -- 缓存
    self._cache = {}
    self._cache_enabled = options.cache_enabled ~= false

    return self
end

------------------------------------------------------------------------------
-- 密钥生成
------------------------------------------------------------------------------

--- 生成对称密钥 @en Generate symmetric key
-- @tparam string algorithm 算法 (AES-128, AES-256)
-- @tparam table options 选项
-- @treturn string, string 密钥和错误信息
function XiYuanKeyManager:generate_symmetric_key(algorithm, options)
    algorithm = algorithm or XiYuanKeyManager.KEY_ALGORITHM.AES256

    local key_size
    if algorithm == XiYuanKeyManager.KEY_ALGORITHM.AES128 then
        key_size = 16
    elseif algorithm == XiYuanKeyManager.KEY_ALGORITHM.AES256 then
        key_size = 32
    else
        return nil, "Unsupported algorithm: " .. algorithm
    end

    -- 生成随机密钥
    local key = self:_generate_random_bytes(key_size)

    return key, nil
end

--- 生成非对称密钥对
-- @tparam string algorithm 算法 (RSA-2048, RSA-4096, Ed25519)
-- @tparam table options 选项
-- @treturn table, table 私钥和公钥信息，以及错误信息
--- 生成密钥对 @en Generate keypair
-- @tparam string algorithm 算法
-- @tparam table options 选项
-- @treturn table, string 密钥对和错误信息
function XiYuanKeyManager:generate_keypair(algorithm, options)
    options = options or {}
    algorithm = algorithm or XiYuanKeyManager.KEY_ALGORITHM.RSA2048

    if algorithm == XiYuanKeyManager.KEY_ALGORITHM.RSA2048 then
        return self:_generate_rsa_keypair(2048, options)
    elseif algorithm == XiYuanKeyManager.KEY_ALGORITHM.RSA4096 then
        return self:_generate_rsa_keypair(4096, options)
    elseif algorithm == XiYuanKeyManager.KEY_ALGORITHM.ED25519 then
        return self:_generate_ed25519_keypair(options)
    end

    return nil, nil, "Unsupported algorithm: " .. algorithm
end

--- 生成 RSA 密钥对（模拟）
--- 生成 RSA 密钥对 @en Generate RSA keypair
-- @tparam number bits 位数
-- @tparam table options 选项
-- @treturn table, string 密钥对和错误信息
function XiYuanKeyManager:_generate_rsa_keypair(bits, options)
    -- 简化实现，实际应使用真实的 RSA 密钥生成
    local public_key_id = self:_generate_key_id()
    local private_key_id = self:_generate_key_id()
    local created = os.time()

    local public_key = {
        key_id = public_key_id,
        algorithm = "RSA-" .. bits,
        bits = bits,
        type = XiYuanKeyManager.KEY_TYPE.ASYMMETRIC,
        usage = { XiYuanKeyManager.KEY_USAGE.ENCRYPT, XiYuanKeyManager.KEY_USAGE.VERIFY },
        created = created,
        expires = created + (options.expires_days or self._options.key_expiry_days) * 86400,
        fingerprint = self:_generate_fingerprint(),
    }

    local private_key = {
        key_id = private_key_id,
        algorithm = "RSA-" .. bits,
        bits = bits,
        type = XiYuanKeyManager.KEY_TYPE.ASYMMETRIC,
        usage = { XiYuanKeyManager.KEY_USAGE.DECRYPT, XiYuanKeyManager.KEY_USAGE.SIGN },
        created = created,
        expires = public_key.expires,
        encrypted = true,
    }

    return public_key, private_key, nil
end

--- 生成 Ed25519 密钥对（模拟）
--- 生成 Ed25519 密钥对 @en Generate Ed25519 keypair
-- @tparam table options 选项
-- @treturn table, string 密钥对和错误信息
function XiYuanKeyManager:_generate_ed25519_keypair(options)
    local public_key_id = self:_generate_key_id()
    local private_key_id = self:_generate_key_id()
    local created = os.time()

    local public_key = {
        key_id = public_key_id,
        algorithm = "Ed25519",
        bits = 256,
        type = XiYuanKeyManager.KEY_TYPE.ASYMMETRIC,
        usage = { XiYuanKeyManager.KEY_USAGE.VERIFY },
        created = created,
        expires = created + (options.expires_days or self._options.key_expiry_days) * 86400,
        fingerprint = self:_generate_fingerprint(),
    }

    local private_key = {
        key_id = private_key_id,
        algorithm = "Ed25519",
        bits = 256,
        type = XiYuanKeyManager.KEY_TYPE.ASYMMETRIC,
        usage = { XiYuanKeyManager.KEY_USAGE.SIGN },
        created = created,
        expires = public_key.expires,
        encrypted = true,
    }

    return public_key, private_key, nil
end

--- 生成会话密钥
-- @tparam table options 选项
-- @treturn table 会话密钥信息
--- 生成会话密钥 @en Generate session key
-- @tparam table options 选项
-- @treturn table, string 密钥信息和错误信息
function XiYuanKeyManager:generate_session_key(options)
    options = options or {}

    local key_id = self:_generate_key_id()
    local created = os.time()

    local key_data = {
        key_id = key_id,
        algorithm = options.algorithm or XiYuanKeyManager.KEY_ALGORITHM.AES256,
        type = XiYuanKeyManager.KEY_TYPE.SESSION,
        usage = { XiYuanKeyManager.KEY_USAGE.ENCRYPT, XiYuanKeyManager.KEY_USAGE.DECRYPT },
        created = created,
        expires = created + (options.ttl or 3600),  -- 默认 1 小时
        metadata = options.metadata or {},
    }

    -- 生成实际的密钥材料
    local key_bytes = self:_generate_random_bytes(32)
    key_data.key = key_bytes

    return key_data
end

--- 从密码派生密钥 @en Derive key from password
-- @tparam string password 密码 @en Password
-- @tparam[opt] string salt 盐 @en Salt
-- @tparam[opt] string algorithm 算法 @en Algorithm
-- @tparam[opt] table options 选项 @en Options
-- @treturn table|nil 密钥信息 @en Derived key info
function XiYuanKeyManager:derive_key(password, salt, algorithm, options)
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
    local key_info = {
        key_id = key_id,
        type = XiYuanKeyManager.KEY_TYPE.SYMMETRIC,
        algorithm = algorithm,
        key = key,
        usage = { XiYuanKeyManager.KEY_USAGE.ENCRYPT, XiYuanKeyManager.KEY_USAGE.DECRYPT, XiYuanKeyManager.KEY_USAGE.DERIVE },
        created = created,
        expires = created + (options.expires_days or self._options.key_expiry_days) * 86400,
        metadata = {
            salt = self:_bytes_to_hex(salt),
            iterations = self._options.kdf_iterations or 100000,
        },
        status = XiYuanKeyManager.KEY_STATUS.ACTIVE,
    }

    self._keys[key_id] = key_info
    return key_info
end

------------------------------------------------------------------------------
-- 密钥导入导出 (通用)
------------------------------------------------------------------------------

--- 导入密钥 (支持 PEM/DER/JWK/RAW) @en Import key
-- @tparam string data 密钥数据 @en Key data
-- @tparam string format 格式 ("pem", "der", "jwk", "raw") @en Format
-- @tparam[opt] table options 选项 @en Options
-- @treturn string|nil 密钥 ID @en Key ID
-- @treturn string|nil 错误信息 @en Error
function XiYuanKeyManager:import_key(data, format, options)
    format = format or "raw"
    options = options or {}

    local key_data, key_type, algorithm
    if format == "pem" then
        if CryptoUtils and CryptoUtils.parse_pem then
            key_data, _, key_type, algorithm = CryptoUtils.parse_pem(data)
        else
            key_data = self:_from_pem(data)
            key_type = options.type
            algorithm = options.algorithm
        end
    elseif format == "jwk" then
        if CryptoUtils and CryptoUtils.to_jwk then
            -- parse from JWK
            local jwk = self:_deserialize(data)
            if not jwk then return nil, "invalid jwk" end
            key_data = self:_base64_decode(jwk.k or "")
            key_type = jwk.kty or options.type
            algorithm = jwk.alg or options.algorithm
        else
            return nil, "jwk format requires CryptoUtils"
        end
    else
        key_data = data
        key_type = options.type or "symmetric"
        algorithm = options.algorithm
    end

    if not key_data then
        return nil, "invalid key format"
    end

    local key_id = self:_generate_key_id()
    local created = os.time()
    local key_info = {
        key_id = key_id,
        type = key_type,
        algorithm = algorithm or self._options.default_algorithm,
        key = key_data,
        usage = options.usage or { XiYuanKeyManager.KEY_USAGE.ENCRYPT },
        created = created,
        expires = created + (options.expires_days or self._options.key_expiry_days) * 86400,
        metadata = options.metadata or {},
        fingerprint = self:_generate_fingerprint(),
        status = XiYuanKeyManager.KEY_STATUS.ACTIVE,
    }

    self._keys[key_id] = key_info
    return key_info, nil
end

--- 导出密钥 @en Export key
-- @tparam string key_id 密钥 ID @en Key ID
-- @tparam[opt] string format 格式 ("pem", "der", "jwk", "json") @en Format
-- @tparam[opt] string password 密码保护 @en Password
-- @treturn string|nil 导出数据 @en Exported data
-- @treturn string|nil 错误信息 @en Error
function XiYuanKeyManager:export_key(key_id, format, password)
    local key_info = self._keys[key_id]
    if not key_info then
        return nil, "key not found: " .. key_id
    end

    format = format or "json"
    if format == "pem" then
        return self:_to_pem(key_info), nil
    elseif format == "jwk" then
        local jwk = {
            kty = key_info.type,
            alg = key_info.algorithm,
            kid = key_info.key_id,
            k = key_info.key and self:_base64_encode(key_info.key) or nil,
        }
        return self:_serialize(jwk), nil
    elseif format == "json" then
        local export_data = {}
        for k, v in pairs(key_info) do
            if k ~= "key" then export_data[k] = v end
        end
        return self:_serialize(export_data), nil
    else
        return key_info.key
    end
end

------------------------------------------------------------------------------
-- 密钥存储
------------------------------------------------------------------------------

--- 存储密钥
-- @tparam string key_id 密钥 ID
-- @tparam table key_info 密钥信息
-- @tparam string user_id 用户 ID（可选）
-- @treturn boolean, string 是否成功和错误信息
--- 存储密钥 @en Store key
-- @tparam string key_id 密钥 ID
-- @tparam table key_info 密钥信息
-- @tparam string user_id 用户 ID
-- @treturn boolean, string 是否成功和错误信息
function XiYuanKeyManager:store_key(key_id, key_info, user_id)
    if self._keys[key_id] then
        return false, "Key already exists: " .. key_id
    end

    if #self._keys >= self._options.max_keys then
        return false, "Maximum keys reached"
    end

    -- 添加元数据
    key_info.key_id = key_id
    key_info.stored_at = os.time()
    key_info.status = XiYuanKeyManager.KEY_STATUS.ACTIVE

    self._keys[key_id] = key_info

    -- 添加到密钥环
    if user_id then
        if not self._keyring[user_id] then
            self._keyring[user_id] = {}
        end
        table.insert(self._keyring[user_id], key_id)
    end

    return true, nil
end

--- 获取密钥
-- @tparam string key_id 密钥 ID
-- @treturn table, table 密钥信息和错误信息
--- 获取密钥 @en Get key
-- @tparam string key_id 密钥 ID
-- @treturn table|nil 密钥信息
function XiYuanKeyManager:get_key(key_id)
    -- 检查缓存
    if self._cache_enabled and self._cache[key_id] then
        return self._cache[key_id], nil
    end

    local key_info = self._keys[key_id]
    if not key_info then
        return nil, "Key not found: " .. key_id
    end

    -- 检查状态
    if key_info.status == XiYuanKeyManager.KEY_STATUS.REVOKED then
        return nil, "Key has been revoked"
    end

    if key_info.expires and os.time() > key_info.expires then
        key_info.status = XiYuanKeyManager.KEY_STATUS.EXPIRED
        return nil, "Key has expired"
    end

    -- 缓存
    if self._cache_enabled then
        self._cache[key_id] = key_info
    end

    return key_info, nil
end

--- 获取用户的所有密钥
-- @tparam string user_id 用户 ID
-- @tparam string key_type 密钥类型（可选）
-- @treturn table 密钥列表
--- 获取用户密钥 @en Get user keys
-- @tparam string user_id 用户 ID
-- @tparam[opt] string key_type 密钥类型
-- @treturn table 密钥列表
function XiYuanKeyManager:get_user_keys(user_id, key_type)
    local key_ids = self._keyring[user_id]
    if not key_ids then
        return {}
    end

    local keys = {}
    for _, key_id in ipairs(key_ids) do
        local key_info, err = self:get_key(key_id)
        if key_info then
            if not key_type or key_info.type == key_type then
                table.insert(keys, key_info)
            end
        end
    end

    return keys
end

--- 删除密钥
-- @tparam string key_id 密钥 ID
-- @treturn boolean, string 是否成功和错误信息
--- 删除密钥 @en Delete key
-- @tparam string key_id 密钥 ID
-- @treturn boolean, string 是否成功和错误信息
function XiYuanKeyManager:delete_key(key_id)
    local key_info = self._keys[key_id]
    if not key_info then
        return false, "Key not found"
    end

    -- 从存储中删除
    self._keys[key_id] = nil

    -- 从缓存中删除
    self._cache[key_id] = nil

    -- 从密钥环中删除
    for user_id, key_ids in pairs(self._keyring) do
        for i, kid in ipairs(key_ids) do
            if kid == key_id then
                table.remove(key_ids, i)
                break
            end
        end
    end

    return true, nil
end

--- 列出所有密钥
-- @tparam table filters 过滤条件
-- @treturn table 密钥列表
--- 列出密钥 @en List keys
-- @tparam table filters 过滤器
-- @treturn table 密钥列表
function XiYuanKeyManager:list_keys(filters)
    filters = filters or {}

    local keys = {}
    for key_id, key_info in pairs(self._keys) do
        local match = true

        if filters.type and key_info.type ~= filters.type then
            match = false
        end

        if filters.status and key_info.status ~= filters.status then
            match = false
        end

        if filters.algorithm and key_info.algorithm ~= filters.algorithm then
            match = false
        end

        if filters.user_id then
            local user_keys = self._keyring[filters.user_id]
            if not user_keys or not self:_table_contains(user_keys, key_id) then
                match = false
            end
        end

        if match then
            table.insert(keys, key_info)
        end
    end

    return keys
end

------------------------------------------------------------------------------
-- 密钥操作
------------------------------------------------------------------------------

--- 加密数据 @en Encrypt
-- @tparam string key_id 密钥 ID @en Encrypt
-- @tparam string data 数据 @en Encrypt
-- @tparam table options 选项 @en Encrypt
-- @treturn string, string 加密结果和错误信息 @en Encrypt
--- 加密数据 @en Encrypt data
-- @tparam string key_id 密钥 ID
-- @tparam string data 数据
-- @tparam table options 选项
-- @treturn string, string 加密结果和错误信息
function XiYuanKeyManager:encrypt(key_id, data, options)
    local key_info, err = self:get_key(key_id)
    if not key_info then
        return nil, err
    end

    if not self:_table_contains(key_info.usage, XiYuanKeyManager.KEY_USAGE.ENCRYPT) then
        return nil, "Key cannot be used for encryption"
    end

    -- 简化实现
    local encrypted = self:_xor_encrypt(data, key_info.key or key_id)
    return self:_base64_encode(encrypted), nil
end

--- 解密数据 @en Decrypt
-- @tparam string key_id 密钥 ID @en Decrypt
-- @tparam string encrypted_data 加密数据 @en Decrypt
-- @tparam table options 选项 @en Decrypt
-- @treturn string, string 解密结果和错误信息 @en Decrypt
--- 解密数据 @en Decrypt data
-- @tparam string key_id 密钥 ID
-- @tparam string encrypted_data 加密数据
-- @tparam table options 选项
-- @treturn string, string 解密结果和错误信息
function XiYuanKeyManager:decrypt(key_id, encrypted_data, options)
    local key_info, err = self:get_key(key_id)
    if not key_info then
        return nil, err
    end

    if not self:_table_contains(key_info.usage, XiYuanKeyManager.KEY_USAGE.DECRYPT) then
        return nil, "Key cannot be used for decryption"
    end

    -- 简化实现
    local data = self:_base64_decode(encrypted_data)
    return self:_xor_encrypt(data, key_info.key or key_id), nil
end

--- 签名
-- @tparam string key_id 密钥 ID
-- @tparam string data 数据 @en Sign
-- @tparam table options 选项
-- @treturn string, string 签名和错误信息
--- 签名数据 @en Sign data
-- @tparam string key_id 密钥 ID
-- @tparam string data 数据
-- @tparam table options 选项
-- @treturn string, string 签名和错误信息
function XiYuanKeyManager:sign(key_id, data, options)
    local key_info, err = self:get_key(key_id)
    if not key_info then
        return nil, err
    end

    if not self:_table_contains(key_info.usage, XiYuanKeyManager.KEY_USAGE.SIGN) then
        return nil, "Key cannot be used for signing"
    end

    -- 简化实现
    local signature = self:_simple_hash(data .. (key_info.key_id or ""))
    return signature, nil
end

--- 验证签名
-- @tparam string key_id 密钥 ID @en Verify
-- @tparam string data 数据 @en Verify
-- @tparam string signature 签名 @en Verify signature
-- @tparam table options 选项 @en Verify
-- @treturn boolean, string 是否有效和错误信息 @en Verify
--- 验证签名 @en Verify signature
-- @tparam string key_id 密钥 ID
-- @tparam string data 数据
-- @tparam string signature 签名
-- @tparam table options 选项
-- @treturn boolean, string 验证结果和错误信息
function XiYuanKeyManager:verify(key_id, data, signature, options)
    local key_info, err = self:get_key(key_id)
    if not key_info then
        return false, err
    end

    if not self:_table_contains(key_info.usage, XiYuanKeyManager.KEY_USAGE.VERIFY) then
        return false, "Key cannot be used for verification"
    end

    -- 简化实现
    local expected = self:_simple_hash(data .. (key_info.key_id or ""))
    return signature == expected, nil
end

------------------------------------------------------------------------------
-- 密钥安全
------------------------------------------------------------------------------

--- 锁定密钥 (密码加密密钥材料) @en Lock key with password
-- @tparam string key_id 密钥 ID @en Key ID
-- @tparam string password 密码 @en Password
-- @treturn boolean 是否成功 @en Success
function XiYuanKeyManager:lock_key(key_id, password)
    local key_info = self._keys[key_id]
    if not key_info then return false end
    if key_info.encrypted then return true end

    key_info.key = self:_xor_encrypt(key_info.key or "", password)
    key_info.encrypted = true
    return true
end

--- 解锁密钥 (密码解密密钥材料) @en Unlock key with password
-- @tparam string key_id 密钥 ID @en Key ID
-- @tparam string password 密码 @en Password
-- @treturn boolean 是否成功 @en Success
function XiYuanKeyManager:unlock_key(key_id, password)
    local key_info = self._keys[key_id]
    if not key_info then return false end
    if not key_info.encrypted then return true end

    key_info.key = self:_xor_encrypt(key_info.key or "", password)
    key_info.encrypted = false
    return true
end

--- 获取密钥材料 (原始字节) @en Get raw key material
-- @tparam string key_id 密钥 ID @en Key ID
-- @treturn string|nil 密钥材料 @en Key material
function XiYuanKeyManager:get_key_material(key_id)
    local key_info = self._keys[key_id]
    if not key_info then return nil end
    return key_info.key
end

--- 检查密钥是否存在 @en Check if key exists
-- @tparam string key_id 密钥 ID @en Key ID
-- @treturn boolean 是否存在 @en Exists
function XiYuanKeyManager:key_exists(key_id)
    return self._keys[key_id] ~= nil
end

--- 检查密钥是否过期 @en Check if key is expired
-- @tparam string key_id 密钥 ID @en Key ID
-- @treturn boolean 是否过期 @en Is expired
function XiYuanKeyManager:is_key_expired(key_id)
    local key_info = self._keys[key_id]
    if not key_info then return true end
    if key_info.expires and key_info.expires < os.time() then return true end
    return false
end

--- 通过指纹获取密钥 @en Get key by fingerprint
-- @tparam string fingerprint 指纹 @en Fingerprint
-- @treturn table|nil 密钥信息 @en Key info
function XiYuanKeyManager:get_key_by_fingerprint(fingerprint)
    for _, key_info in pairs(self._keys) do
        if key_info.fingerprint == fingerprint then
            return key_info, nil
        end
    end
    return nil, "key not found by fingerprint"
end

--- 获取密钥 @en Get key
-- @tparam string key_id 密钥 ID @en Key ID
-- @treturn table|nil 密钥信息 @en Key info
function XiYuanKeyManager:get(key_id)
    return self._keys[key_id]
end

--- 列出密钥 @en List keys
-- @tparam[opt] table filter 过滤器 @en Filter
-- @treturn table 密钥列表 @en Key list
function XiYuanKeyManager:list(filter)
    return self:list_keys(filter)
end

--- 保存密钥库 (save 别名，兼容旧 XiYuanKey API) @en Save key store
-- @tparam[opt] string path 路径 @en Path
-- @treturn boolean 是否成功 @en Success
function XiYuanKeyManager:save_to_file(path)
    local result, err = self.save(path)
    return result, err
end

--- 加载密钥库 (load 别名，兼容旧 XiYuanKey API) @en Load key store
-- @tparam[opt] string path 路径 @en Path
-- @treturn boolean 是否成功 @en Success
function XiYuanKeyManager:load_from_file(path)
    local result, err = self.load(path)
    return result, err
end

------------------------------------------------------------------------------
-- 密钥管理
------------------------------------------------------------------------------

--- 撤销密钥
-- @tparam string key_id 密钥 ID
-- @tparam string reason 撤销原因
-- @treturn boolean, string 是否成功和错误信息
--- 撤销密钥 @en Revoke key
-- @tparam string key_id 密钥 ID
-- @tparam string reason 撤销原因
-- @treturn boolean, string 是否成功和错误信息
function XiYuanKeyManager:revoke_key(key_id, reason)
    local key_info = self._keys[key_id]
    if not key_info then
        return false, "Key not found"
    end

    key_info.status = XiYuanKeyManager.KEY_STATUS.REVOKED
    key_info.revoked_at = os.time()
    key_info.revocation_reason = reason or "No reason provided"

    -- 添加到撤销列表
    self._revoked[key_id] = {
        revoked_at = os.time(),
        reason = reason,
    }

    -- 清除缓存
    self._cache[key_id] = nil

    return true, nil
end

--- 禁用密钥
-- @tparam string key_id 密钥 ID
-- @tparam string reason 禁用原因
-- @treturn boolean, string 是否成功和错误信息
--- 禁用密钥 @en Disable key
-- @tparam string key_id 密钥 ID
-- @tparam string reason 禁用原因
-- @treturn boolean, string 是否成功和错误信息
function XiYuanKeyManager:disable_key(key_id, reason)
    local key_info = self._keys[key_id]
    if not key_info then
        return false, "Key not found"
    end

    key_info.status = XiYuanKeyManager.KEY_STATUS.DISABLED
    key_info.disabled_at = os.time()
    key_info.disabled_reason = reason

    return true, nil
end

--- 启用密钥
-- @tparam string key_id 密钥 ID
-- @treturn boolean, string 是否成功和错误信息
--- 启用密钥 @en Enable key
-- @tparam string key_id 密钥 ID
-- @treturn boolean, string 是否成功和错误信息
function XiYuanKeyManager:enable_key(key_id)
    local key_info = self._keys[key_id]
    if not key_info then
        return false, "Key not found"
    end

    if key_info.status == XiYuanKeyManager.KEY_STATUS.REVOKED then
        return false, "Cannot enable revoked key"
    end

    key_info.status = XiYuanKeyManager.KEY_STATUS.ACTIVE

    return true, nil
end

--- 更新密钥元数据
-- @tparam string key_id 密钥 ID
-- @tparam table metadata 元数据
-- @treturn boolean, string 是否成功和错误信息
--- 更新密钥元数据 @en Update key metadata
-- @tparam string key_id 密钥 ID
-- @tparam table metadata 元数据
-- @treturn boolean, string 是否成功和错误信息
function XiYuanKeyManager:update_key_metadata(key_id, metadata)
    local key_info = self._keys[key_id]
    if not key_info then
        return false, "Key not found"
    end

    for key, value in pairs(metadata) do
        key_info[key] = value
    end

    key_info.updated_at = os.time()

    return true, nil
end

------------------------------------------------------------------------------
-- 密钥轮换
------------------------------------------------------------------------------

--- 轮换密钥
-- @tparam string key_id 要轮换的密钥 ID
-- @tparam table options 选项
-- @treturn table, table 新密钥信息和错误信息
--- 轮换密钥 @en Rotate key
-- @tparam string key_id 密钥 ID
-- @tparam table options 选项
-- @treturn table, string 新密钥信息和错误信息
function XiYuanKeyManager:rotate_key(key_id, options)
    local old_key, err = self:get_key(key_id)
    if not old_key then
        return nil, err
    end

    options = options or {}
    options.expires_days = options.expires_days or self._options.key_expiry_days

    -- 生成新密钥
    local new_public, new_private, gen_err
    if old_key.algorithm:find("RSA") then
        local bits = tonumber(old_key.algorithm:match("RSA-(%d+)")) or 2048
        new_public, new_private, gen_err = self:_generate_rsa_keypair(bits, options)
    else
        new_public, new_private, gen_err = self:_generate_ed25519_keypair(options)
    end

    if not new_public then
        return nil, gen_err
    end

    -- 存储新密钥
    local user_id = options.user_id
    self:store_key(new_public.key_id, new_private, user_id)

    -- 标记旧密钥为过期
    old_key.status = XiYuanKeyManager.KEY_STATUS.EXPIRED
    old_key.rotated_at = os.time()
    old_key.replaced_by = new_public.key_id

    -- 清除缓存
    self._cache[key_id] = nil

    return new_public, nil
end

--- 检查需要轮换的密钥
-- @tparam number days 提前天数
-- @treturn table 需要轮换的密钥 ID 列表
--- 检查需要轮换的密钥 @en Check keys for rotation
-- @tparam number days 天数
-- @treturn table 需要轮换的密钥列表
function XiYuanKeyManager:check_keys_for_rotation(days)
    days = days or 30
    local threshold = os.time() + days * 86400

    local keys_to_rotate = {}
    for key_id, key_info in pairs(self._keys) do
        if key_info.status == XiYuanKeyManager.KEY_STATUS.ACTIVE then
            if key_info.expires and key_info.expires < threshold then
                table.insert(keys_to_rotate, key_id)
            end
        end
    end

    return keys_to_rotate
end

--- 批量轮换密钥
-- @tparam number days 提前天数
-- @tparam table options 选项
-- @treturn table, table 结果和错误信息
--- 自动轮换密钥 @en Auto rotate keys
-- @tparam number days 天数
-- @tparam table options 选项
-- @treturn table, string 结果和错误信息
function XiYuanKeyManager:auto_rotate_keys(days, options)
    local keys_to_rotate = self:check_keys_for_rotation(days)
    local results = {
        rotated = {},
        failed = {},
    }

    for _, key_id in ipairs(keys_to_rotate) do
        local new_key, err = self:rotate_key(key_id, options)
        if new_key then
            table.insert(results.rotated, { old = key_id, new = new_key.key_id })
        else
            table.insert(results.failed, { key_id = key_id, error = err })
        end
    end

    return results, nil
end

------------------------------------------------------------------------------
-- 持久化
------------------------------------------------------------------------------ @en Save

--- 保存到文件 @en Save
-- @tparam string path 路径 @en Save
-- @treturn boolean, string 是否成功和错误信息 @en Save
--- 保存密钥库 @en Save key store
-- @tparam string path 路径
-- @treturn boolean, string 是否成功和错误信息
function XiYuanKeyManager:save(path)
    path = path or self._options.storage_path

    local data = {
        keys = self._keys,
        keyring = self._keyring,
        revoked = self._revoked,
        saved_at = os.time(),
    }

    -- 序列化（简化实现）
    local json_str = self:_serialize(data)

    local file, err = io.open(path, "w")
    if not file then
        return false, err
    end

    file:write(json_str)
    file:close()

    return true, nil
end

--- 从文件加载 @en Load
-- @tparam string path 路径 @en Load
-- @treturn boolean, string 是否成功和错误信息 @en Load
--- 加载密钥库 @en Load key store
-- @tparam string path 路径
-- @treturn boolean, string 是否成功和错误信息
function XiYuanKeyManager:load(path)
    path = path or self._options.storage_path

    local file, err = io.open(path, "r")
    if not file then
        return false, err
    end

    local content = file:read("*a")
    file:close()

    local data = self:_deserialize(content)
    if not data then
        return false, "Invalid key store format"
    end

    self._keys = data.keys or {}
    self._keyring = data.keyring or {}
    self._revoked = data.revoked or {}

    return true, nil
end

--- 导出公钥
-- @tparam string key_id 密钥 ID
-- @tparam string format 格式 (pem, der, json)
-- @treturn string, string 导出数据和错误信息
--- 导出公钥 @en Export public key
-- @tparam string key_id 密钥 ID
-- @tparam[opt] string format 格式
-- @treturn string|nil 公钥数据
function XiYuanKeyManager:export_public_key(key_id, format)
    format = format or "json"

    local key_info, err = self:get_key(key_id)
    if not key_info then
        return nil, err
    end

    -- 只导出公钥信息
    local public_info = {}
    for k, v in pairs(key_info) do
        if k ~= "key" and k ~= "private" then
            public_info[k] = v
        end
    end

    if format == "json" then
        return self:_serialize(public_info), nil
    elseif format == "pem" then
        return self:_to_pem(public_info), nil
    end

    return nil, "Unsupported format"
end

--- 导入公钥
-- @tparam string data 公钥数据
-- @tparam string format 格式
-- @tparam string user_id 用户 ID（可选）
-- @treturn string, string 密钥 ID 和错误信息
--- 导入公钥 @en Import public key
-- @tparam string data 密钥数据
-- @tparam[opt] string format 格式
-- @tparam string user_id 用户 ID
-- @treturn string, string 密钥 ID 和错误信息
function XiYuanKeyManager:import_public_key(data, format, user_id)
    format = format or "json"

    local key_info
    if format == "json" then
        key_info = self:_deserialize(data)
    elseif format == "pem" then
        key_info = self:_from_pem(data)
    else
        return nil, "Unsupported format"
    end

    if not key_info then
        return nil, "Invalid key data"
    end

    -- 验证必需字段
    if not key_info.key_id then
        key_info.key_id = self:_generate_key_id()
    end

    -- 存储
    key_info.imported_at = os.time()
    local ok, err = self:store_key(key_info.key_id, key_info, user_id)
    if not ok then
        return nil, err
    end

    return key_info.key_id, nil
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 生成随机字节
--- 生成随机字节 @en Generate random bytes
-- @tparam number size 大小
-- @treturn string 随机字节
function XiYuanKeyManager:_generate_random_bytes(size)
    local bytes = {}
    for i = 1, size do
        bytes[i] = string.char(math.random(0, 255))
    end
    return table.concat(bytes)
end

--- 生成密钥 ID
--- 生成密钥 ID @en Generate key ID
-- @treturn string 密钥 ID
function XiYuanKeyManager:_generate_key_id()
    local chars = "0123456789ABCDEF"
    local id = {}
    for i = 1, 16 do
        id[i] = chars:sub(math.random(1, #chars), math.random(1, #chars))
    end
    return table.concat(id)
end

--- 生成指纹
--- 生成指纹 @en Generate fingerprint
-- @treturn string 指纹
function XiYuanKeyManager:_generate_fingerprint()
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

--- XOR 加密（简化实现）
--- XOR 加密 @en XOR encrypt
-- @tparam string data 数据
-- @tparam string key 密钥
-- @treturn string 加密数据
function XiYuanKeyManager:_xor_encrypt(data, key)
    local result = {}
    for i = 1, #data do
        local ki = ((i - 1) % #key) + 1
        result[i] = string.char(string.byte(data, i) ~ string.byte(key, ki))
    end
    return table.concat(result)
end

--- Base64 编码（简化实现）
--- Base64 编码 @en Base64 encode
-- @tparam string data 数据
-- @treturn string 编码结果
function XiYuanKeyManager:_base64_encode(data)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}
    local i = 1
    local len = #data

    while i <= len do
        local b1 = string.byte(data, i)
        local b2 = i + 1 <= len and string.byte(data, i + 1) or 0
        local b3 = i + 2 <= len and string.byte(data, i + 2) or 0

        result[#result + 1] = b64chars:sub((b1 >> 2) + 1, (b1 >> 2) + 1)
        result[#result + 1] = b64chars:sub((((b1 & 3) << 4) | (b2 >> 4)) + 1, (((b1 & 3) << 4) | (b2 >> 4)) + 1)
        result[#result + 1] = i + 1 <= len and b64chars:sub((((b2 & 15) << 2) | (b3 >> 6)) + 1, (((b2 & 15) << 2) | (b3 >> 6)) + 1) or "="
        result[#result + 1] = i + 2 <= len and b64chars:sub((b3 & 63) + 1, (b3 & 63) + 1) or "="

        i = i + 3
    end

    return table.concat(result)
end

--- Base64 解码（简化实现）
--- Base64 解码 @en Base64 decode
-- @tparam string data 数据
-- @treturn string|nil 解码结果
function XiYuanKeyManager:_base64_decode(data)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}
    local i = 1
    local len = #data

    data = data:gsub("%s", ""):gsub("=+$", "")

    while i <= len do
        local c1 = b64chars:find(data:sub(i, i), 1, true) - 1
        local c2 = i + 1 <= len and b64chars:find(data:sub(i + 1, i + 1), 1, true) - 1 or 0
        local c3 = i + 2 <= len and b64chars:find(data:sub(i + 2, i + 2), 1, true) - 1 or 0
        local c4 = i + 3 <= len and b64chars:find(data:sub(i + 3, i + 3), 1, true) - 1 or 0

        result[#result + 1] = string.char(((c1 << 2) | (c2 >> 4)))
        if data:sub(i + 2, i + 2) ~= "=" then
            result[#result + 1] = string.char(((c2 & 15) << 4) | (c3 >> 2))
        end
        if data:sub(i + 3, i + 3) ~= "=" then
            result[#result + 1] = string.char(((c3 & 3) << 6) | c4)
        end

        i = i + 4
    end

    return table.concat(result)
end

--- 简单哈希（简化实现）
--- 简单哈希 @en Simple hash
-- @tparam string data 数据
-- @treturn string 哈希值
function XiYuanKeyManager:_simple_hash(data)
    local hash = 0
    for i = 1, #data do
        hash = ((hash * 31) + string.byte(data, i)) % 2147483647
    end
    return string.format("%08x", hash)
end

--- 获取密钥算法的密钥大小 (字节) @en Get key size for algorithm
-- @tparam string algorithm 算法 @en Algorithm
-- @treturn number 大小(字节) @en Size in bytes
function XiYuanKeyManager:_get_key_size_for_algorithm(algorithm)
    if algorithm:match("128") then return 16
    elseif algorithm:match("192") then return 24
    elseif algorithm:match("256") then return 32
    elseif algorithm:match("2048") then return 256
    elseif algorithm:match("4096") then return 512
    end
    return 32
end

--- 简化的 PBKDF2 实现 @en Simple PBKDF2 fallback
function XiYuanKeyManager:_simple_pbkdf2(password, salt, iterations, key_length)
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

--- 字节转十六进制 @en Bytes to hex
function XiYuanKeyManager:_bytes_to_hex(data)
    local hex = {}
    for i = 1, #data do
        hex[i] = string.format("%02x", string.byte(data, i))
    end
    return table.concat(hex)
end

--- 序列化（简化实现）
--- 序列化数据 @en Serialize data
-- @tparam table data 数据
-- @treturn string 序列化字符串
function XiYuanKeyManager:_serialize(data)
    local function serialize_value(v, indent)
        indent = indent or 0
        local prefix = string.rep("  ", indent)

        if type(v) == "nil" then
            return "nil"
        elseif type(v) == "boolean" then
            return v and "true" or "false"
        elseif type(v) == "number" then
            return tostring(v)
        elseif type(v) == "string" then
            return string.format("%q", v)
        elseif type(v) == "table" then
            local parts = { "{" }
            for k2, v2 in pairs(v) do
                local key_str
                if type(k2) == "number" then
                    key_str = "[" .. k2 .. "]"
                else
                    key_str = "[" .. string.format("%q", k2) .. "]"
                end
                table.insert(parts, prefix .. "  " .. key_str .. " = " .. serialize_value(v2, indent + 1))
            end
            table.insert(parts, prefix .. "}")
            return table.concat(parts, "\n")
        else
            return "nil"
        end
    end

    return "return " .. serialize_value(data)
end

--- 反序列化（简化实现）
--- 反序列化数据 @en Deserialize data
-- @tparam string str 字符串
-- @treturn table|nil 反序列化结果
function XiYuanKeyManager:_deserialize(str)
    local fn, err = load("return " .. str)
    if not fn then
        return nil
    end
    local ok, result = pcall(fn)
    if ok then
        return result
    end
    return nil
end

--- PEM 格式转换
--- 转换为 PEM @en Convert to PEM
-- @tparam string data 数据
-- @treturn string PEM 格式
function XiYuanKeyManager:_to_pem(data)
    local key_str = self:_serialize(data)
    local encoded = self:_base64_encode(key_str)
    local lines = {}
    for i = 1, #encoded, 64 do
        lines[#lines + 1] = encoded:sub(i, i + 63)
    end
    return "-----BEGIN KEY-----\n" .. table.concat(lines, "\n") .. "\n-----END KEY-----"
end

--- 从 PEM 解析 @en Parse from PEM
-- @tparam string pem PEM 字符串
-- @treturn string|nil 原始数据
function XiYuanKeyManager:_from_pem(pem)
    local content = pem:gsub("-----BEGIN KEY-----", ""):gsub("-----END KEY-----", ""):gsub("%s", "")
    local decoded = self:_base64_decode(content)
    return self:_deserialize(decoded)
end

--- 检查表是否包含值
--- 检查表是否包含值 @en Check if table contains value
-- @tparam table t 表
-- @tparam string value 值
-- @treturn boolean 是否包含
function XiYuanKeyManager:_table_contains(t, value)
    for _, v in ipairs(t) do
        if v == value then
            return true
        end
    end
    return false
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanKeyManager
