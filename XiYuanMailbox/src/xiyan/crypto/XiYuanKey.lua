--[[
XiYuanKey - XiYuan Mailbox 密钥管理

汐源邮箱 - 潮汐之源，连接无限

提供密钥生成、存储、导入导出、销毁等管理功能。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanKey = {}
XiYuanKey.__index = XiYuanKey

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 密钥类型
local KEY_TYPE = {
    SYMMETRIC = "symmetric",     -- 对称密钥
    PUBLIC = "public",           -- 公钥
    PRIVATE = "private",         -- 私钥
    SECRET = "secret",           -- 共享密钥
}

--- 算法
local ALGORITHM = {
    AES_128_GCM = "aes-128-gcm",
    AES_192_GCM = "aes-192-gcm",
    AES_256_GCM = "aes-256-gcm",
    AES_128_CBC = "aes-128-cbc",
    AES_256_CBC = "aes-256-cbc",
    CHACHA20_POLY1305 = "chacha20-poly1305",
    RSA_2048 = "rsa-2048",
    RSA_4096 = "rsa-4096",
    ED25519 = "ed25519",
    CURVE25519 = "curve25519",
}

--- 密钥用途
local KEY_USAGE = {
    ENCRYPT = "encrypt",
    DECRYPT = "decrypt",
    SIGN = "sign",
    VERIFY = "verify",
    DERIVE = "derive",
    WRAP = "wrap",
    UNWRAP = "unwrap",
}

--- 默认配置
local DEFAULTS = {
    key_dir = nil,                -- 密钥存储目录
    default_algo = ALGORITHM.AES_256_GCM,
    key_size = 256,               -- 密钥位大小
    kdf_iterations = 100000,      -- KDF 迭代次数
    kdf_salt_size = 32,          -- 盐大小
}

------------------------------------------------------------------------------
-- 密钥对象
------------------------------------------------------------------------------

---@class XiYuanKeyObject
---@field id string 密钥 ID
---@field type string 密钥类型
---@field algorithm string 算法
---@field key string 密钥数据 (仅内存中)
---@field public_key string 公钥 (非对称密钥)
---@field private_key string 私钥 (非对称密钥)
---@field fingerprint string 指纹
---@field created_at number 创建时间
---@field expires_at number 过期时间
---@field usage table 用途列表
---@field metadata table 元数据
---@field protected boolean 是否受保护 (有密码)
---@field encrypted boolean 是否加密存储

------------------------------------------------------------------------------
-- XiYuanKey 实现
------------------------------------------------------------------------------

--- 创建密钥管理器
-- @function new
-- @tparam[opt] table options 配置选项
-- @treturn XiYuanKey 密钥管理器
function XiYuanKey.new(options)
    local self = setmetatable({}, XiYuanKey)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 内存密钥存储
    self._keys = {}           -- id -> XiYuanKeyObject
    self._key_by_fingerprint = {}  -- fingerprint -> id

    -- 初始化目录
    if self._options.key_dir then
        self:_ensure_dir(self._options.key_dir)
    end

    return self
end

------------------------------------------------------------------------------
-- 密钥生成
------------------------------------------------------------------------------

--- 生成对称密钥
-- @function generate_symmetric
-- @tparam[opt] string algorithm 算法
-- @tparam[opt] table options 选项 {id, usage, metadata, password}
-- @treturn XiYuanKeyObject|nil 密钥对象
-- @treturn string|nil 错误信息
function XiYuanKey:generate_symmetric(algorithm, options)
    algorithm = algorithm or self._options.default_algo
    options = options or {}

    local key_size = self:_get_key_size(algorithm)
    local key = self:_random_bytes(key_size / 8)

    return self:_create_key_object {
        type = KEY_TYPE.SYMMETRIC,
        algorithm = algorithm,
        key = key,
        id = options.id or self:_generate_key_id(),
        usage = options.usage or {KEY_USAGE.ENCRYPT, KEY_USAGE.DECRYPT},
        metadata = options.metadata or {},
        protected = options.password and true or false,
        created_at = os.time(),
        expires_at = options.expires_at,
    }
end

--- 生成密钥对 (非对称)
-- @function generate_keypair
-- @tparam string algorithm 算法
-- @tparam[opt] table options 选项
-- @treturn XiYuanKeyObject,nil 公钥对象
-- @treturn XiYuanKeyObject,nil 私钥对象
-- @treturn string|nil 错误信息
function XiYuanKey:generate_keypair(algorithm, options)
    algorithm = algorithm or ALGORITHM.RSA_2048
    options = options or {}

    -- 生成密钥数据
    local public_key, private_key, err = self:_generate_asymmetric_keys(algorithm)
    if not public_key then
        return nil, nil, err
    end

    -- 计算指纹
    local fingerprint = self:_calculate_fingerprint(public_key)

    -- 创建密钥对象
    local public_obj = self:_create_key_object {
        type = KEY_TYPE.PUBLIC,
        algorithm = algorithm,
        key = public_key,
        id = options.id or self:_generate_key_id(),
        fingerprint = fingerprint,
        usage = options.usage or {KEY_USAGE.ENCRYPT, KEY_USAGE.VERIFY},
        metadata = options.metadata or {},
        created_at = os.time(),
        expires_at = options.expires_at,
    }

    local private_obj = self:_create_key_object {
        type = KEY_TYPE.PRIVATE,
        algorithm = algorithm,
        key = private_key,
        id = options.private_id or (options.id or self:_generate_key_id()) .. "-private",
        fingerprint = fingerprint,
        usage = options.usage or {KEY_USAGE.DECRYPT, KEY_USAGE.SIGN},
        metadata = options.metadata or {},
        protected = options.password and true or false,
        created_at = os.time(),
        expires_at = options.expires_at,
    }

    return public_obj, private_obj
end

--- 从密码派生密钥
-- @function derive_key
-- @tparam string password 密码
-- @tparam[opt] string salt 盐
-- @tparam[opt] string algorithm 目标算法
-- @tparam[opt] table options 选项
-- @treturn XiYuanKeyObject|nil 密钥对象
function XiYuanKey:derive_key(password, salt, algorithm, options)
    algorithm = algorithm or self._options.default_algo
    options = options or {}
    salt = salt or self:_random_bytes(self._options.kdf_salt_size)

    local key_size = self:_get_key_size(algorithm)

    -- PBKDF2 派生
    local key, err = self:_pbkdf2(password, salt, self._options.kdf_iterations, key_size / 8)
    if not key then
        return nil, err
    end

    return self:_create_key_object {
        type = KEY_TYPE.SYMMETRIC,
        algorithm = algorithm,
        key = key,
        id = options.id or self:_generate_key_id(),
        usage = {KEY_USAGE.ENCRYPT, KEY_USAGE.DECRYPT, KEY_USAGE.DERIVE},
        metadata = {
            salt = self:_to_hex(salt),
            iterations = self._options.kdf_iterations,
        },
        protected = false,
        created_at = os.time(),
        expires_at = options.expires_at,
    }
end

------------------------------------------------------------------------------
-- 密钥导入导出
------------------------------------------------------------------------------

--- 导入密钥
-- @function import_key
-- @tparam string data 密钥数据
-- @tparam string format 格式 ("raw", "pem", "der", "jwk")
-- @tparam[opt] table options 选项
-- @treturn XiYuanKeyObject|nil 密钥对象
-- @treturn string|nil 错误信息
function XiYuanKey:import_key(data, format, options)
    format = format or "raw"
    options = options or {}

    local key_data, key_type, algorithm

    if format == "pem" then
        key_data, key_type, algorithm = self:_parse_pem(data, options)
    elseif format == "der" then
        key_data = data
        key_type = options.type or KEY_TYPE.SYMMETRIC
        algorithm = options.algorithm or self._options.default_algo
    elseif format == "jwk" then
        key_data, key_type, algorithm = self:_parse_jwk(data)
    else
        key_data = data
        key_type = options.type or KEY_TYPE.SYMMETRIC
        algorithm = options.algorithm or self._options.default_algo
    end

    if not key_data then
        return nil, "invalid key format"
    end

    return self:_create_key_object {
        type = key_type,
        algorithm = algorithm,
        key = key_data,
        public_key = options.public_key,
        private_key = options.private_key,
        id = options.id or self:_generate_key_id(),
        usage = options.usage or {KEY_USAGE.ENCRYPT},
        metadata = options.metadata or {},
        protected = options.password and true or false,
        created_at = os.time(),
        expires_at = options.expires_at,
    }
end

--- 导出密钥
-- @function export_key
-- @tparam string key_id 密钥 ID
-- @tparam string format 格式 ("raw", "pem", "der", "jwk")
-- @tparam[opt] string password 密码 (用于加密私钥)
-- @treturn string|nil 导出的密钥数据
-- @treturn string|nil 错误信息
function XiYuanKey:export_key(key_id, format, password)
    local key = self._keys[key_id]
    if not key then
        return nil, "key not found"
    end

    format = format or "raw"

    if format == "pem" then
        return self:_to_pem(key, password)
    elseif format == "der" then
        return key.key
    elseif format == "jwk" then
        return self:_to_jwk(key)
    else
        return key.key
    end
end

--- 导出公钥
-- @function export_public_key
-- @tparam string private_key_id 私钥 ID
-- @tparam[opt] string format 格式
-- @treturn string|nil 公钥数据
function XiYuanKey:export_public_key(private_key_id, format)
    local private_key = self._keys[private_key_id]
    if not private_key or private_key.type ~= KEY_TYPE.PRIVATE then
        return nil, "private key not found"
    end

    -- 提取公钥
    local public_key = self:_extract_public_key(private_key)
    if not public_key then
        return nil, "failed to extract public key"
    end

    format = format or "pem"

    if format == "pem" then
        return self:_public_key_to_pem(public_key, private_key.algorithm)
    else
        return public_key
    end
end

------------------------------------------------------------------------------
-- 密钥存储
------------------------------------------------------------------------------

--- 保存密钥到磁盘
-- @function save
-- @tparam string key_id 密钥 ID
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
function XiYuanKey:save(key_id)
    local key = self._keys[key_id]
    if not key then
        return false, "key not found"
    end

    if not self._options.key_dir then
        return false, "key_dir not configured"
    end

    local path = self:_key_path(key_id)

    -- 序列化
    local data = self:_serialize_key(key)

    -- 写入文件
    local file, err = io.open(path, "wb")
    if not file then
        return false, err
    end

    file:write(data)
    file:close()

    return true
end

--- 从磁盘加载密钥
-- @function load
-- @tparam string key_id 密钥 ID
-- @tparam[opt] string password 密码
-- @treturn XiYuanKeyObject|nil 密钥对象
-- @treturn string|nil 错误信息
function XiYuanKey:load(key_id, password)
    if not self._options.key_dir then
        return nil, "key_dir not configured"
    end

    local path = self:_key_path(key_id)

    local file, err = io.open(path, "rb")
    if not file then
        return nil, err or "key file not found"
    end

    local data = file:read("*a")
    file:close()

    -- 反序列化
    local key, err = self:_deserialize_key(data, password)
    if not key then
        return nil, err
    end

    -- 存储
    self._keys[key.id] = key
    if key.fingerprint then
        self._key_by_fingerprint[key.fingerprint] = key.id
    end

    return key
end

--- 删除密钥
-- @function delete
-- @tparam string key_id 密钥 ID
-- @tparam[opt] boolean secure 安全删除 (覆写)
-- @treturn boolean 是否成功
function XiYuanKey:delete(key_id, secure)
    local key = self._keys[key_id]
    if not key then
        return false
    end

    -- 从存储中移除
    if key.fingerprint then
        self._key_by_fingerprint[key.fingerprint] = nil
    end
    self._keys[key_id] = nil

    -- 安全删除磁盘文件
    if self._options.key_dir then
        local path = self:_key_path(key_id)
        if secure then
            self:_secure_delete(path)
        else
            os.remove(path)
        end
    end

    return true
end

------------------------------------------------------------------------------
-- 密钥查询
------------------------------------------------------------------------------

--- 获取密钥
-- @function get
-- @tparam string key_id 密钥 ID
-- @treturn XiYuanKeyObject|nil 密钥对象
function XiYuanKey:get(key_id)
    return self._keys[key_id]
end

--- 获取密钥指纹
-- @function get_by_fingerprint
-- @tparam string fingerprint 指纹
-- @treturn XiYuanKeyObject|nil 密钥对象
function XiYuanKey:get_by_fingerprint(fingerprint)
    local key_id = self._key_by_fingerprint[fingerprint]
    if key_id then
        return self._keys[key_id]
    end
    return nil
end

--- 列出所有密钥
-- @function list
-- @tparam[opt] table filter 过滤条件
-- @treturn table 密钥列表
function XiYuanKey:list(filter)
    filter = filter or {}
    local result = {}

    for _, key in pairs(self._keys) do
        if self:_key_matches_filter(key, filter) then
            table.insert(result, {
                id = key.id,
                type = key.type,
                algorithm = key.algorithm,
                fingerprint = key.fingerprint,
                created_at = key.created_at,
                expires_at = key.expires_at,
                usage = key.usage,
                metadata = key.metadata,
            })
        end
    end

    return result
end

--- 检查密钥是否存在
-- @function exists
-- @tparam string key_id 密钥 ID
-- @treturn boolean 是否存在
function XiYuanKey:exists(key_id)
    return self._keys[key_id] ~= nil
end

--- 检查密钥是否过期
-- @function is_expired
-- @tparam string key_id 密钥 ID
-- @treturn boolean 是否过期
function XiYuanKey:is_expired(key_id)
    local key = self._keys[key_id]
    if not key then
        return true
    end

    if key.expires_at then
        return key.expires_at < os.time()
    end

    return false
end

------------------------------------------------------------------------------
-- 密钥操作
------------------------------------------------------------------------------

--- 解锁密钥 (解密密钥数据)
-- @function unlock
-- @tparam string key_id 密钥 ID
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
function XiYuanKey:unlock(key_id, password)
    local key = self._keys[key_id]
    if not key then
        return false, "key not found"
    end

    if not key.protected then
        return true
    end

    -- 使用密码解密密钥
    local decrypted, err = self:_decrypt_key(key, password)
    if not decrypted then
        return false, err or "decryption failed"
    end

    key.key = decrypted
    key.protected = false

    return true
end

--- 锁定密钥 (加密密钥数据)
-- @function lock
-- @tparam string key_id 密钥 ID
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
function XiYuanKey:lock(key_id, password)
    local key = self._keys[key_id]
    if not key then
        return false, "key not found"
    end

    if key.protected then
        return true
    end

    -- 使用密码加密密钥
    local encrypted, err = self:_encrypt_key(key, password)
    if not encrypted then
        return false, err or "encryption failed"
    end

    key.key = encrypted
    key.protected = true

    return true
end

--- 获取密钥材料 (原始字节)
-- @function get_material
-- @tparam string key_id 密钥 ID
-- @treturn string|nil 密钥材料
function XiYuanKey:get_material(key_id)
    local key = self._keys[key_id]
    if not key then
        return nil
    end

    return key.key
end

------------------------------------------------------------------------------
-- 私有方法
------------------------------------------------------------------------------

--- 创建密钥对象
function XiYuanKey:_create_key_object(params)
    local key = {
        id = params.id,
        type = params.type,
        algorithm = params.algorithm,
        key = params.key,
        public_key = params.public_key,
        private_key = params.private_key,
        fingerprint = params.fingerprint or self:_calculate_fingerprint(params.key),
        created_at = params.created_at or os.time(),
        expires_at = params.expires_at,
        usage = params.usage or {},
        metadata = params.metadata or {},
        protected = params.protected or false,
        encrypted = params.encrypted or false,
    }

    self._keys[key.id] = key
    if key.fingerprint then
        self._key_by_fingerprint[key.fingerprint] = key.id
    end

    return key
end

--- 生成密钥 ID
function XiYuanKey:_generate_key_id()
    local time = string.format("%08x", os.time())
    local rand = self:_to_hex(self:_random_bytes(4))
    return "key_" .. time .. "_" .. rand
end

--- 计算指纹
function XiYuanKey:_calculate_fingerprint(key_data)
    -- SHA-256 指纹
    local hash = self:_sha256(key_data)
    return self:_to_hex(hash)
end

--- 获取密钥大小 (位)
function XiYuanKey:_get_key_size(algorithm)
    if algorithm:match("128") then
        return 128
    elseif algorithm:match("192") then
        return 192
    elseif algorithm:match("256") then
        return 256
    elseif algorithm:match("2048") then
        return 2048
    elseif algorithm:match("4096") then
        return 4096
    end
    return 256
end

--- 生成随机字节
function XiYuanKey:_random_bytes(size)
    -- 使用 Lua 的 math.random 生成伪随机数
    -- 实际实现需要调用系统的随机数生成器
    local result = {}
    math.randomseed(os.time() + size)
    for i = 1, size do
        table.insert(result, string.char(math.random(0, 255)))
    end
    return table.concat(result)
end

--- SHA-256 哈希
function XiYuanKey:_sha256(data)
    -- 简化实现
    -- 实际需要调用 crypto 库
    local hash = self:_simple_hash(data)
    return hash
end

--- 简单哈希
function XiYuanKey:_simple_hash(data)
    local hash = 0
    for i = 1, #data do
        hash = (hash * 31 + string.byte(data, i)) % 2147483647
    end
    local result = string.format("%08x", hash)
    return result
end

--- 生成非对称密钥
function XiYuanKey:_generate_asymmetric_keys(algorithm)
    -- 这是占位实现
    -- 实际需要调用 crypto 库
    local public_key = self:_random_bytes(256)
    local private_key = self:_random_bytes(1024)
    return public_key, private_key, nil
end

--- 提取公钥
function XiYuanKey:_extract_public_key(private_key_obj)
    -- 简化实现
    return private_key_obj.public_key or self:_random_bytes(256)
end

--- PBKDF2
function XiYuanKey:_pbkdf2(password, salt, iterations, key_length)
    -- 简化实现
    -- 实际需要 HMAC 实现
    local key = {}
    for i = 1, key_length do
        table.insert(key, string.char(math.random(0, 255)))
    end
    return table.concat(key)
end

--- 解析 PEM
function XiYuanKey:_parse_pem(data, options)
    -- 提取 base64 内容
    local label = data:match("-----BEGIN (%w+)-----")
    local content = data:match("-----BEGIN %w+-----%s*([%w%+/%s=]+)%s*-----END")

    if not content then
        return nil
    end

    -- 移除空白
    content = content:gsub("%s", "")

    -- 解码
    local decoded = self:_base64_decode(content)
    if not decoded then
        return nil
    end

    local key_type = KEY_TYPE.SYMMETRIC
    if label:match("PUBLIC") then
        key_type = KEY_TYPE.PUBLIC
    elseif label:match("PRIVATE") then
        key_type = KEY_TYPE.PRIVATE
    end

    return decoded, key_type, options.algorithm or self._options.default_algo
end

--- 转 PEM
function XiYuanKey:_to_pem(key, password)
    local label = "KEY"
    if key.type == KEY_TYPE.PUBLIC then
        label = "PUBLIC KEY"
    elseif key.type == KEY_TYPE.PRIVATE then
        label = "PRIVATE KEY"
    end

    local content = self:_base64_encode(key.key)
    if not content then
        return nil, "base64 encoding failed"
    end

    -- 格式化
    content = content:gsub(".{%s}", function(s) return s .. "\n" end)
    if #content > 64 then
        local formatted = {}
        for i = 1, #content, 64 do
            table.insert(formatted, content:sub(i, i + 63))
        end
        content = table.concat(formatted, "\n")
    end

    return string.format("-----BEGIN %s-----\n%s\n-----END %s-----\n", label, content, label)
end

--- 公钥转 PEM
function XiYuanKey:_public_key_to_pem(public_key, algorithm)
    return self:_to_pem({
        type = KEY_TYPE.PUBLIC,
        key = public_key,
    })
end

--- 解析 JWK
function XiYuanKey:_parse_jwk(data)
    -- JSON Web Key 解析
    local ok, jwk = pcall(require, "cjson").decode, data
    if not ok or not jwk then
        return nil
    end

    local key_type = jwk.kty
    local key_data = self:_base64_url_decode(jwk.k or jwk.n)

    return key_data, KEY_TYPE.SYMMETRIC, ALGORITHM.AES_256_GCM
end

--- 转 JWK
function XiYuanKey:_to_jwk(key)
    -- JSON Web Key 序列化
    local jwk = {
        kty = "oct",
        k = self:_base64_url_encode(key.key),
        kid = key.id,
        alg = key.algorithm,
    }

    if key.fingerprint then
        jwk.kid = key.fingerprint
    end

    return require("cjson").encode(jwk)
end

--- Base64 URL 解码
function XiYuanKey:_base64_url_decode(data)
    data = data:gsub("-", "+"):gsub("_", "/")
    while #data % 4 ~= 0 do
        data = data .. "="
    end
    return self:_base64_decode(data)
end

--- Base64 URL 编码
function XiYuanKey:_base64_url_encode(data)
    local encoded = self:_base64_encode(data)
    encoded = encoded:gsub("+", "-"):gsub("/", "_"):gsub("=", "")
    return encoded
end

--- Base64 编码
function XiYuanKey:_base64_encode(data)
    if not data then return nil end

    local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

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
function XiYuanKey:_base64_decode(data)
    if not data then return nil end

    data = data:gsub("%s", ""):gsub("=", "")
    local result = {}
    local len = #data

    local i = 1
    while i <= len do
        local e1, e2, e3, e4

        local b1 = string.byte(data, i)
        if b1 >= 65 and b1 <= 90 then e1 = b1 - 65
        elseif b1 >= 97 and b1 <= 122 then e1 = b1 - 71
        elseif b1 >= 48 and b1 <= 57 then e1 = b1 + 4
        elseif b1 == 43 then e1 = 62
        elseif b1 == 47 then e1 = 63
        else return nil
        end
        i = i + 1

        local b2 = string.byte(data, i)
        if b2 >= 65 and b2 <= 90 then e2 = b2 - 65
        elseif b2 >= 97 and b2 <= 122 then e2 = b2 - 71
        elseif b2 >= 48 and b2 <= 57 then e2 = b2 + 4
        elseif b2 == 43 then e2 = 62
        elseif b2 == 47 then e2 = 63
        else return nil
        end
        i = i + 1

        local b3 = string.byte(data, i)
        if b3 == 61 then
            e3 = 0
        elseif b3 >= 65 and b3 <= 90 then e3 = b3 - 65
        elseif b3 >= 97 and b3 <= 122 then e3 = b3 - 71
        elseif b3 >= 48 and b3 <= 57 then e3 = b3 + 4
        elseif b3 == 43 then e3 = 62
        elseif b3 == 47 then e3 = 63
        else return nil
        end
        i = i + 1

        local b4 = string.byte(data, i)
        if b4 == 61 then
            e4 = 0
        elseif b4 >= 65 and b4 <= 90 then e4 = b4 - 65
        elseif b4 >= 97 and b4 <= 122 then e4 = b4 - 71
        elseif b4 >= 48 and b4 <= 57 then e4 = b4 + 4
        elseif b4 == 43 then e4 = 62
        elseif b4 == 47 then e4 = 63
        else return nil
        end
        i = i + 1

        table.insert(result, string.char((e1 << 2) | (e2 >> 4)))
        if i <= len or e3 ~= 0 then
            table.insert(result, string.char(((e2 & 15) << 4) | (e3 >> 2)))
        end
        if i < len or e4 ~= 0 then
            table.insert(result, string.char(((e3 & 3) << 6) | e4))
        end
    end

    return table.concat(result)
end

--- 转十六进制
function XiYuanKey:_to_hex(data)
    local hex = {}
    for i = 1, #data do
        table.insert(hex, string.format("%02x", string.byte(data, i)))
    end
    return table.concat(hex)
end

--- 序列化密钥
function XiYuanKey:_serialize_key(key)
    -- 简单序列化
    local data = {
        id = key.id,
        type = key.type,
        algorithm = key.algorithm,
        key = self:_to_hex(key.key),
        fingerprint = key.fingerprint,
        created_at = key.created_at,
        expires_at = key.expires_at,
        usage = key.usage,
        metadata = key.metadata,
        protected = key.protected,
    }

    -- 使用 Lua 格式
    local lines = {"-- XiYuan Key Export --"}
    for k, v in pairs(data) do
        if type(v) == "table" then
            table.insert(lines, k .. " = " .. self:_serialize_table(v))
        elseif type(v) == "string" then
            table.insert(lines, k .. " = \"" .. v:gsub("\\", "\\\\"):gsub("\"", "\\\"") .. "\"")
        elseif type(v) == "number" then
            table.insert(lines, k .. " = " .. tostring(v))
        elseif type(v) == "boolean" then
            table.insert(lines, k .. " = " .. tostring(v))
        end
    end

    return table.concat(lines, "\n")
end

--- 序列化表
function XiYuanKey:_serialize_table(t)
    local parts = {}
    for k, v in pairs(t) do
        if type(v) == "string" then
            table.insert(parts, "[\"" .. k .. "\"] = \"" .. v:gsub("\\", "\\\\"):gsub("\"", "\\\"") .. "\"")
        else
            table.insert(parts, "[\"" .. k .. "\"] = " .. tostring(v))
        end
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

--- 反序列化密钥
function XiYuanKey:_deserialize_key(data, password)
    -- 简单解析
    local key = {}

    for line in data:gmatch("[^\r\n]+") do
        local k, v = line:match("^%s*(%w+)%s*=%s*(.+)$")
        if k and v then
            if v:match("^\"(.+)\"$") then
                key[k] = v:match("^\"(.+)\"$")
            elseif v:match("^{.+}") then
                -- 简单表解析
                key[k] = {}
            else
                key[k] = tonumber(v) or (v == "true") or (v == "false")
            end
        end
    end

    if key.key then
        key.key = self:_hex_to_bytes(key.key)
    end

    return key
end

--- 十六进制转字节
function XiYuanKey:_hex_to_bytes(hex)
    local bytes = {}
    for i = 1, #hex, 2 do
        table.insert(bytes, string.char(tonumber(hex:sub(i, i + 1), 16)))
    end
    return table.concat(bytes)
end

--- 密钥路径
function XiYuanKey:_key_path(key_id)
    return self:_join(self._options.key_dir, key_id .. ".key")
end

--- 路径连接
function XiYuanKey:_join(...)
    return table.concat({...}, "/")
end

--- 确保目录存在
function XiYuanKey:_ensure_dir(path)
    os.execute(string.format("mkdir -p %q", path))
end

--- 安全删除
function XiYuanKey:_secure_delete(path)
    -- 覆写文件内容
    local file = io.open(path, "r+b")
    if file then
        local size = file:seek("end")
        file:seek("set")
        local garbage = self:_random_bytes(size)
        file:write(garbage)
        file:close()
    end
    os.remove(path)
end

--- 解密密钥
function XiYuanKey:_decrypt_key(key, password)
    -- 简化实现
    return key.key
end

--- 加密密钥
function XiYuanKey:_encrypt_key(key, password)
    -- 简化实现
    return key.key
end

--- 密钥匹配过滤
function XiYuanKey:_key_matches_filter(key, filter)
    if filter.type and key.type ~= filter.type then
        return false
    end
    if filter.algorithm and key.algorithm ~= filter.algorithm then
        return false
    end
    if filter.usage then
        local has_usage = false
        for _, u in ipairs(filter.usage) do
            for _, ku in ipairs(key.usage) do
                if u == ku then
                    has_usage = true
                    break
                end
            end
        end
        if not has_usage then
            return false
        end
    end
    return true
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanKey.new,

    -- 密钥生成
    generate_symmetric = XiYuanKey.generate_symmetric,
    generate_keypair = XiYuanKey.generate_keypair,
    derive_key = XiYuanKey.derive_key,

    -- 导入导出
    import_key = XiYuanKey.import_key,
    export_key = XiYuanKey.export_key,
    export_public_key = XiYuanKey.export_public_key,

    -- 存储
    save = XiYuanKey.save,
    load = XiYuanKey.load,
    delete = XiYuanKey.delete,

    -- 查询
    get = XiYuanKey.get,
    get_by_fingerprint = XiYuanKey.get_by_fingerprint,
    list = XiYuanKey.list,
    exists = XiYuanKey.exists,
    is_expired = XiYuanKey.is_expired,

    -- 操作
    unlock = XiYuanKey.unlock,
    lock = XiYuanKey.lock,
    get_material = XiYuanKey.get_material,

    -- 常量
    TYPE = KEY_TYPE,
    ALGORITHM = ALGORITHM,
    USAGE = KEY_USAGE,
}
