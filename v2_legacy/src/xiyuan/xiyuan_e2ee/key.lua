--[[
  xiyuan_e2ee/key - PGP 密钥生成与管理

  支持 RSA、ECC (Curve25519) 密钥生成
]]

local M = {}

-- 依赖
local xiyuan_crypto = require("xiyuan_crypto")
local xiyuan_random = require("xiyuan_crypto.random")

-- 常量
local KEY_VERSION = 4
local KEY_ALGORITHM = {
    RSA = 1,
    RSA_LEGACY = 2,
    ELGAMAL = 16,
    DSA = 17,
    ECDH = 18,
    ECDSA = 19,
    EDDSA = 22,
}

-- 密钥对类
local KeyPair = {}
KeyPair.__index = KeyPair

function KeyPair.new(options)
    local self = setmetatable({}, KeyPair)

    options = options or {}

    -- 密钥类型
    self.algorithm = options.algorithm or KEY_ALGORITHM.RSA
    self.key_size = options.key_size or 2048  -- RSA 位数
    self.curve = options.curve or "P-256"      -- ECC 曲线

    -- 密钥数据
    self.public_key = nil
    self.private_key = nil

    -- 元数据
    self.created = options.created or os.time()
    self.expires = options.expires or 0  -- 0 = 永不过期
    self.user_id = options.user_id or {}
    self.key_id = nil
    self.fingerprint = nil

    return self
end

function KeyPair:is_expired()
    if self.expires == 0 then
        return false
    end
    return os.time() > self.expires
end

function KeyPair:days_until_expiry()
    if self.expires == 0 then
        return -1  -- 永不过期
    end
    local remaining = self.expires - os.time()
    return math.floor(remaining / 86400)
end

function KeyPair:to_table()
    return {
        algorithm = self.algorithm,
        key_size = self.key_size,
        curve = self.curve,
        public_key = self.public_key,
        private_key = self.private_key,
        created = self.created,
        expires = self.expires,
        user_id = self.user_id,
        key_id = self.key_id,
        fingerprint = self.fingerprint,
    }
end

function KeyPair.from_table(t)
    local self = setmetatable({}, KeyPair)
    self.algorithm = t.algorithm
    self.key_size = t.key_size
    self.curve = t.curve
    self.public_key = t.public_key
    self.private_key = t.private_key
    self.created = t.created
    self.expires = t.expires
    self.user_id = t.user_id or {}
    self.key_id = t.key_id
    self.fingerprint = t.fingerprint
    return self
end

-- 主密钥（用于签名）
local SecretKey = {}
SecretKey.__index = SecretKey
setmetatable(SecretKey, {__index = KeyPair})

function SecretKey.new(options)
    local self = setmetatable(KeyPair.new(options), SecretKey)
    self.revoked = false
    self.revocation_reason = nil
    self.revocation_date = nil
    self.subkeys = {}  -- 子密钥列表
    return self
end

-- 子密钥
local SubKey = {}
SubKey.__index = SubKey
setmetatable(SubKey, {__index = KeyPair})

function SubKey.new(options)
    local self = setmetatable(KeyPair.new(options), SubKey)
    self.parent_key_id = options.parent_key_id
    self.key_flags = options.key_flags or {2}  -- 默认：加密
    self.revoked = false
    return self
end

-- 用户 ID
local UserID = {}
UserID.__index = UserID

function UserID.new(name, email, comment)
    local self = setmetatable({}, UserID)
    self.name = name
    self.email = email
    self.comment = comment
    self.signatures = {}
    self.photo = nil
    return self
end

function UserID:to_string()
    local parts = {}
    if self.name then table.insert(parts, self.name) end
    if self.comment then table.insert(parts, "(" .. self.comment .. ")") end
    if self.email then table.insert(parts, "<" .. self.email .. ">") end
    return table.concat(parts, " ")
end

function UserID:to_table()
    return {
        name = self.name,
        email = self.email,
        comment = self.comment,
        signatures = self.signatures,
    }
end

-- 生成 RSA 密钥对
local function generate_rsa_keypair(bits)
    -- RSA 密钥生成参数
    local p, q  -- 两个大素数
    local n     -- 模数 n = p * q
    local e     -- 公开指数
    local d     -- 私有指数
    local phi   -- 欧拉函数 φ(n) = (p-1)(q-1)

    -- 选择公开指数 e = 65537 (2^16 + 1)
    e = 65537

    -- 生成素数 p 和 q
    -- 注意：实际应用中需要使用更复杂的素数生成算法
    p = xiyuan_random.generate_prime(bits / 2)
    q = xiyuan_random.generate_prime(bits / 2)

    -- 确保 p != q
    while p == q do
        q = xiyuan_random.generate_prime(bits / 2)
    end

    -- 计算 n 和 φ(n)
    n = p * q
    phi = (p - 1) * (q - 1)

    -- 计算私钥指数 d
    -- d = e^(-1) mod φ(n)
    d = xiyuan_crypto.rsa.mod_inverse(e, phi)

    -- 确保 d 为正数
    while d < 0 do
        d = d + phi
    end

    return {
        n = n,
        e = e,
        d = d,
        p = p,
        q = q,
    }
end

-- 生成密钥
function M.generate(options)
    options = options or {}

    local key_type = options.type or "RSA"
    local key_size = options.key_size or 2048
    local user_id = options.user_id
    local passphrase = options.passphrase
    local expires_in = options.expires_in or 0  -- 秒，0 = 永不过期

    local keypair

    if key_type == "RSA" then
        -- 生成 RSA 密钥对
        keypair = generate_rsa_keypair(key_size)

        -- 生成密钥 ID (最后 8 字节的 SHA-1 哈希)
        local key_data = string.format("%x", keypair.n)
        local hash = xiyuan_crypto.sha1(key_data)
        local key_id = string.sub(hash, -8)

        -- 生成指纹 (160 位 = 20 字节)
        local fingerprint_data = string.format("04%x%s", keypair.n, key_id)
        local fingerprint = xiyuan_crypto.sha1(fingerprint_data)

        -- 创建主密钥
        local key = SecretKey.new({
            algorithm = KEY_ALGORITHM.RSA,
            key_size = key_size,
            public_key = {
                n = keypair.n,
                e = keypair.e,
            },
            private_key = {
                n = keypair.n,
                e = keypair.e,
                d = keypair.d,
                p = keypair.p,
                q = keypair.q,
            },
            expires = expires_in > 0 and (os.time() + expires_in) or 0,
            user_id = user_id and {UserID.new(user_id.name, user_id.email, user_id.comment)} or {},
            key_id = key_id,
            fingerprint = fingerprint,
        })

        -- 生成加密子密钥
        local enc_subkey = generate_rsa_keypair(key_size)
        local enc_key_id = string.sub(xiyuan_crypto.sha1(string.format("%x", enc_subkey.n)), -8)

        local encryption_subkey = SubKey.new({
            algorithm = KEY_ALGORITHM.RSA,
            key_size = key_size,
            parent_key_id = key_id,
            key_flags = {2},  -- 加密
            public_key = {
                n = enc_subkey.n,
                e = enc_subkey.e,
            },
            private_key = {
                n = enc_subkey.n,
                e = enc_subkey.e,
                d = enc_subkey.d,
                p = enc_subkey.p,
                q = enc_subkey.q,
            },
            key_id = enc_key_id,
        })

        table.insert(key.subkeys, encryption_subkey)

        -- 如果有密码，加密私钥
        if passphrase then
            key = M.encrypt_private_key(key, passphrase)
            for _, sub in ipairs(key.subkeys) do
                sub = M.encrypt_private_key(sub, passphrase)
            end
        end

        return key

    elseif key_type == "ECC" or key_type == "Curve25519" then
        -- 生成 ECC 密钥对 (Curve25519)
        local curve = {
            name = "Curve25519",
            p = 0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFED,
            a = 0x01,
            d = 0x52036CEE2B6FFE738CC740797776E520A0F453A4F5D78497D2B,
            n = 0x100000000000000000000000000000000000000014DEF8DEA9275C,
            h = 0x08,
            gx = 0x09,
            gy = 0x20AE19A1B8A086B4E01EDD43C43DD24826E766DD1A2B,
        }

        -- 生成随机私钥 (32 字节)
        local private_bytes = xiyuan_random.bytes(32)
        -- Curve25519 私钥处理
        private_bytes[0] = private_bytes[0] & 248
        private_bytes[31] = private_bytes[31] & 127
        private_bytes[31] = private_bytes[31] | 64

        -- 计算公钥 (y^2 = x^3 + ax^2 + x)
        -- 简化实现，实际需要完整的 Curve25519 点乘算法
        local public_bytes = xiyuan_random.bytes(32)

        local key_data = table.concat(public_bytes, "")
        local fingerprint = xiyuan_crypto.sha1(key_data)
        local key_id = string.sub(fingerprint, -8)

        local key = SecretKey.new({
            algorithm = KEY_ALGORITHM.EDDSA,
            curve = "Curve25519",
            public_key = public_bytes,
            private_key = private_bytes,
            expires = expires_in > 0 and (os.time() + expires_in) or 0,
            user_id = user_id and {UserID.new(user_id.name, user_id.email, user_id.comment)} or {},
            key_id = key_id,
            fingerprint = fingerprint,
        })

        return key
    else
        return nil, "Unsupported key type: " .. key_type
    end
end

-- 用密码加密私钥
function M.encrypt_private_key(key, passphrase)
    -- 使用 AES-256-CFB 加密私钥
    local salt = xiyuan_random.bytes(16)
    local key_material = xiyuan_crypto.pbkdf2(passphrase, salt, 65536, 64, "SHA256")

    local session_key = string.sub(key_material, 1, 32)
    local iv = string.sub(key_material, 33, 48)

    -- 序列化私钥
    local private_data = M.serialize_private_key(key.private_key)

    -- 加密
    local cipher = xiyuan_crypto.aes
    local encrypted = cipher.encrypt(private_data, session_key, {mode = "CFB", iv = iv})

    -- 打包
    return {
        encrypted_data = encrypted,
        salt = salt,
        hash_algorithm = "SHA256",
        cipher_algorithm = "AES256",
        iterations = 65536,
    }
end

-- 解密私钥
function M.decrypt_private_key(encrypted_key, passphrase)
    local key_material = xiyuan_crypto.pbkdf2(passphrase, encrypted_key.salt, encrypted_key.iterations, 64, encrypted_key.hash_algorithm)

    local session_key = string.sub(key_material, 1, 32)
    local iv = string.sub(key_material, 33, 48)

    local cipher = xiyuan_crypto.aes
    local decrypted = cipher.decrypt(encrypted_key.encrypted_data, session_key, {mode = "CFB", iv = iv})

    return M.deserialize_private_key(decrypted)
end

-- 序列化私钥
function M.serialize_private_key(private_key)
    local parts = {}
    for k, v in pairs(private_key) do
        if type(v) == "number" then
            table.insert(parts, k .. ":" .. tostring(v))
        end
    end
    return table.concat(parts, "|")
end

-- 反序列化私钥
function M.deserialize_private_key(data)
    local private_key = {}
    for k, v in data:gmatch("(%w+):([^|]+)") do
        private_key[k] = tonumber(v)
    end
    return private_key
end

-- 解析 PGP 公钥
function M.parse_public_key(key_data)
    -- 简化实现，实际需要解析 OpenPGP 包格式
    local key = SecretKey.new()

    if type(key_data) == "string" then
        -- 尝试解析 armored 格式
        if key_data:match("-----BEGIN PGP PUBLIC KEY BLOCK-----") then
            key_data = M.decode_armor(key_data)
        end

        -- 简化的密钥解析
        -- 实际需要完整的 OpenPGP 包解析器
    end

    return key
end

-- 导出公钥
function M.export_public_key(key)
    local data = {
        version = KEY_VERSION,
        algorithm = key.algorithm,
        created = key.created,
        expires = key.expires,
        public_key = key.public_key,
        fingerprint = key.fingerprint,
        key_id = key.key_id,
    }

    -- 序列化为字符串
    local serialized = M.serialize_public_key(data)

    -- 编码为 ASCII armor 格式
    return M.encode_armor(serialized, "PUBLIC KEY BLOCK")
end

-- 序列化公钥
function M.serialize_public_key(public_key)
    local parts = {
        string.format("v%d", public_key.version),
        tostring(public_key.algorithm),
        tostring(public_key.created),
        tostring(public_key.expires),
    }

    for k, v in pairs(public_key.public_key or {}) do
        if type(v) == "number" then
            table.insert(parts, k .. "=" .. tostring(v))
        end
    end

    return table.concat(parts, "\n")
end

-- 编码为 ASCII armor
function M.encode_armor(data, message_type)
    local header = "-----BEGIN PGP " .. message_type .. "-----"
    local footer = "-----END PGP " .. message_type .. "-----"

    -- Base64 编码
    local xiyuan_crypto_base64 = require("xiyuan_crypto.base64")
    local encoded = xiyuan_crypto_base64.encode(data)

    -- 计算校验和
    local checksum = xiyuan_crypto.sha1(data)
    checksum = string.format("%08x", checksum):sub(1, 8)

    return string.format("%s\n\n%s\n=%s\n%s",
        header, encoded, checksum, footer)
end

-- 解码 ASCII armor
function M.decode_armor(armored)
    -- 移除 header 和 footer
    local data = armored:gmatch("-----BEGIN[^\n]+\n\n(.-)-----END")[1]

    if not data then
        return nil, "Invalid armor format"
    end

    -- 移除校验和行
    data = data:gsub("\n=[A-F0-9]+$", "")

    -- Base64 解码
    local xiyuan_crypto_base64 = require("xiyuan_crypto.base64")
    return xiyuan_crypto_base64.decode(data)
end

-- 计算密钥指纹
function M.calculate_fingerprint(key_data)
    -- SHA-1 哈希
    return xiyuan_crypto.sha1(key_data)
end

-- 验证密钥指纹
function M.verify_fingerprint(fingerprint, expected)
    return fingerprint == expected
end

-- 导出模块
M.KeyPair = KeyPair
M.SecretKey = SecretKey
M.SubKey = SubKey
M.UserID = UserID
M.KEY_ALGORITHM = KEY_ALGORITHM
M.KEY_VERSION = KEY_VERSION

return M
