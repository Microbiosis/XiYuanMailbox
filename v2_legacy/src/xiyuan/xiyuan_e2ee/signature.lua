--[[
  xiyuan_e2ee/signature - PGP 签名与验证

  支持消息签名、签名验证、清除文本签名、分离签名
]]

local M = {}

-- 依赖
local xiyuan_crypto = require("xiyuan_crypto")
local xiyuan_random = require("xiyuan_crypto.random")

-- 签名类型
local SIGNATURE_TYPE = {
    BINARY = 0x00,           -- 二进制文档签名
    CANONICAL_TEXT = 0x01,   -- 规范文本签名
    STANDALONE = 0x02,       -- 独立签名
    GENERAL_cert = 0x10,     -- 通用密钥认证签名
    PERSONA_cert = 0x11,     -- 个人认证签名
    CASUAL_cert = 0x12,       -- 随意认证签名
    POSITIVE_cert = 0x13,    -- 正面认证签名
    SUBKEY_binding = 0x18,   -- 子密钥绑定签名
    PRIMARYKEY_binding = 0x19, -- 主密钥绑定签名
    DIRECT = 0x1F,           -- 直接签名
    KEY_revocation = 0x20,  -- 密钥撤销签名
    SUBKEY_revocation = 0x28, -- 子密钥撤销签名
    USERID_revocation = 0x30, -- 用户 ID 撤销签名
    POLICY = 0x50,           -- 策略签名
    ACCEPTABLE = 0x60,       -- 可接受签名
}

-- 签名类
local Signature = {}
Signature.__index = Signature

function Signature.new(options)
    local self = setmetatable({}, Signature)

    options = options or {}

    -- 签名类型
    self.type = options.type or SIGNATURE_TYPE.CANONICAL_TEXT

    -- 签名的哈希算法
    self.hash_algorithm = options.hash_algorithm or 8  -- SHA256

    -- 创建时间
    self.created = options.created or os.time()

    -- 签名者密钥信息
    self.issuer_key_id = options.issuer_key_id
    self.issuer_fingerprint = options.issuer_fingerprint

    -- 签名数据
    self.hash_header = options.hash_header  -- 哈希前两字节
    self.signature_data = options.signature_data  -- 实际签名

    -- 签名验证结果
    self.verified = options.verified
    self.valid = options.valid

    return self
end

function Signature:to_table()
    return {
        type = self.type,
        hash_algorithm = self.hash_algorithm,
        created = self.created,
        issuer_key_id = self.issuer_key_id,
        issuer_fingerprint = self.issuer_fingerprint,
        hash_header = self.hash_header,
        signature_data = self.signature_data,
    }
end

-- 创建签名
function M.sign(message, signing_key, options)
    options = options or {}

    local signature_type = options.type or SIGNATURE_TYPE.CANONICAL_TEXT
    local hash_algorithm = options.hash_algorithm or 8  -- SHA256
    local armored = options.armored ~= false

    -- 获取私钥
    local private_key
    if type(signing_key) == "string" then
        -- 假设是密钥 ID，需要从密钥环获取
        -- 简化处理
        private_key = signing_key
    else
        private_key = signing_key.private_key
    end

    if not private_key then
        return nil, "No private key provided"
    end

    -- 规范化消息
    local normalized_message
    if signature_type == SIGNATURE_TYPE.CANONICAL_TEXT then
        normalized_message = M.canonicalize_text(message)
    else
        normalized_message = message
    end

    -- 计算消息哈希
    local hash = M.hash_message(normalized_message, hash_algorithm)

    -- 添加签名头（哈希的前两字节）
    local hash_header = string.sub(hash, 1, 2)

    -- 创建签名数据
    local signature_data = M.create_signature(hash, private_key, signing_key.algorithm)

    -- 创建签名对象
    local signature = Signature.new({
        type = signature_type,
        hash_algorithm = hash_algorithm,
        created = os.time(),
        issuer_key_id = signing_key.key_id,
        issuer_fingerprint = signing_key.fingerprint,
        hash_header = hash_header,
        signature_data = signature_data,
    })

    -- 如果需要 armored 格式
    if armored then
        return M.encode_signature(signature, normalized_message)
    end

    return signature
end

-- 验证签名
function M.verify(message, signature, verifying_key, options)
    options = options or {}

    local hash_algorithm = options.hash_algorithm or signature.hash_algorithm

    -- 获取公钥
    local public_key
    if type(verifying_key) == "string" then
        -- 假设是密钥 ID
        public_key = verifying_key
    else
        public_key = verifying_key.public_key
    end

    if not public_key then
        return nil, "No public key provided"
    end

    -- 规范化消息
    local normalized_message
    if signature.type == SIGNATURE_TYPE.CANONICAL_TEXT then
        normalized_message = M.canonicalize_text(message)
    else
        normalized_message = message
    end

    -- 计算消息哈希
    local hash = M.hash_message(normalized_message, hash_algorithm)

    -- 验证哈希头
    if signature.hash_header then
        local expected_header = string.sub(hash, 1, 2)
        if signature.hash_header ~= expected_header then
            return false, "Hash header mismatch"
        end
    end

    -- 验证签名
    local valid = M.verify_signature(hash, signature.signature_data, public_key, signature.algorithm)

    -- 更新签名对象
    signature.verified = os.time()
    signature.valid = valid

    if valid then
        return true, verifying_key
    else
        return false, "Signature verification failed"
    end
end

-- 规范文本格式
function M.canonicalize_text(text)
    -- RFC 4880 规范文本规范化
    local result = {}

    -- 分割行
    for raw_line in text:gmatch("[^\r\n]*") do
        local line = raw_line
        -- 将所有换行符转换为 CRLF
        line = line:gsub("\r$", "")  -- 移除行尾 CR

        -- 移除行尾空格
        line = line:gsub("%s+$", "")

        -- 转换行
        table.insert(result, line .. "\r\n")
    end

    -- 移除最后一行的空行（不应该是 CRLF）
    if #result > 0 then
        result[#result] = result[#result]:gsub("\r\n$", "")
    end

    return table.concat(result, "")
end

-- 计算消息哈希
function M.hash_message(message, algorithm)
    local hash_func = {
        [1] = xiyuan_crypto.md5,      -- MD5
        [2] = xiyuan_crypto.sha1,     -- SHA1
        [3] = xiyuan_crypto.ripemd160, -- RIPEMD160
        [8] = xiyuan_crypto.sha256,   -- SHA256
        [9] = xiyuan_crypto.sha384,   -- SHA384
        [10] = xiyuan_crypto.sha512,  -- SHA512
        [11] = xiyuan_crypto.sha224,  -- SHA224
    }

    local func = hash_func[algorithm] or xiyuan_crypto.sha256
    return func(message)
end

-- 获取哈希算法名称
function M.get_hash_name(algorithm)
    local names = {
        [1] = "MD5",
        [2] = "SHA1",
        [3] = "RIPEMD160",
        [8] = "SHA256",
        [9] = "SHA384",
        [10] = "SHA512",
        [11] = "SHA224",
    }
    return names[algorithm] or "Unknown"
end

-- 创建签名（RSA）
function M.create_signature(hash, private_key, algorithm)
    if algorithm == 1 or algorithm == 2 then
        -- RSA 签名: signature = hash^d mod n
        local n = private_key.n
        local d = private_key.d

        -- RSA 签名运算
        -- 简化实现
        local signature = xiyuan_crypto.rsa.sign(hash, n, d)
        return signature
    elseif algorithm == 19 then
        -- ECDSA 签名
        -- TODO: 实现 ECDSA 签名
        return nil, "ECDSA not implemented"
    elseif algorithm == 22 then
        -- EdDSA 签名
        -- TODO: 实现 EdDSA 签名
        return nil, "EdDSA not implemented"
    end

    return nil, "Unsupported algorithm"
end

-- 验证签名（RSA）
function M.verify_signature(hash, signature_data, public_key, algorithm)
    if algorithm == 1 or algorithm == 2 then
        -- RSA 验证: hash == signature^e mod n
        local n = public_key.n
        local e = public_key.e

        -- RSA 验证运算
        local verified_hash = xiyuan_crypto.rsa.verify(signature_data, n, e)
        return verified_hash == hash
    elseif algorithm == 19 then
        -- ECDSA 验证
        -- TODO: 实现 ECDSA 验证
        return nil, "ECDSA not implemented"
    end

    return nil, "Unsupported algorithm"
end

-- 编码签名为 ASCII armor
function M.encode_signature(signature, message)
    -- 构建签名数据包
    local packet = M.build_signature_packet(signature)

    -- Base64 编码
    local xiyuan_crypto_base64 = require("xiyuan_crypto.base64")
    local encoded = xiyuan_crypto_base64.encode(packet)

    -- 计算校验和
    local checksum = 0
    for i = 1, #packet do
        checksum = (checksum + string.byte(packet, i)) % 65536
    end
    local checksum_str = string.format("%04x", checksum)

    -- 构建 armored 输出
    local hash_name = M.get_hash_name(signature.hash_algorithm)

    if message then
        -- 清除文本签名
        return string.format(
            "-----BEGIN PGP SIGNED MESSAGE-----\n" ..
            "Hash: %s\n" ..
            "\n" ..
            "%s\n" ..
            "-----BEGIN PGP SIGNATURE-----\n" ..
            "\n" ..
            "%s\n" ..
            "=%s\n" ..
            "-----END PGP SIGNATURE-----\n",
            hash_name,
            message,
            encoded,
            checksum_str
        )
    else
        -- 分离签名
        return string.format(
            "-----BEGIN PGP SIGNATURE-----\n" ..
            "\n" ..
            "%s\n" ..
            "=%s\n" ..
            "-----END PGP SIGNATURE-----\n",
            encoded,
            checksum_str
        )
    end
end

-- 构建签名数据包
function M.build_signature_packet(signature)
    local packet = {}

    -- 版本
    table.insert(packet, 4)  -- 版本 4

    -- 签名类型
    table.insert(packet, signature.type)

    -- 公钥算法
    table.insert(packet, 1)  -- RSA

    -- 哈希算法
    table.insert(packet, signature.hash_algorithm)

    -- 哈希前两字节
    if signature.hash_header then
        for i = 1, 2 do
            table.insert(packet, string.byte(signature.hash_header, i))
        end
    end

    -- 创建时间 (4 字节 big-endian)
    local created = signature.created
    for i = 3, 0, -1 do
        table.insert(packet, (created >> (i * 8)) & 0xFF)
    end

    -- 密钥 ID (8 字节)
    if signature.issuer_key_id then
        for i = 1, 8 do
            local byte = string.byte(signature.issuer_key_id, i) or 0
            table.insert(packet, byte)
        end
    else
        for i = 1, 8 do
            table.insert(packet, 0)
        end
    end

    -- 哈希算法（再次）
    table.insert(packet, signature.hash_algorithm)

    -- 签名数据
    if signature.signature_data then
        for i = 1, #signature.signature_data do
            table.insert(packet, string.byte(signature.signature_data, i))
        end
    end

    return table.concat(packet)
end

-- 解析签名
function M.parse_signature(armored)
    -- 移除 armor 包装
    local content = armored:gmatch("-----BEGIN PGP SIGNATURE-----(.-)-----END PGP SIGNATURE-----")[1]

    if not content then
        return nil, "Invalid signature format"
    end

    -- 提取 Base64 数据
    local lines = {}
    for raw_line in content:gmatch("[^\n]+") do
        local line = raw_line:gsub("\r$", ""):gsub("%s+$", "")
        if line ~= "" and not line:match("^=") then
            table.insert(lines, line)
        end
    end

    local encoded = table.concat(lines, "")

    -- Base64 解码
    local xiyuan_crypto_base64 = require("xiyuan_crypto.base64")
    local packet = xiyuan_crypto_base64.decode(encoded)

    -- 解析数据包
    return M.parse_signature_packet(packet)
end

-- 解析签名数据包
function M.parse_signature_packet(packet)
    local pos = 1

    -- 版本
    local version = string.byte(packet, pos)
    pos = pos + 1

    if version ~= 4 then
        return nil, "Unsupported signature version: " .. version
    end

    -- 签名类型
    local sig_type = string.byte(packet, pos)
    pos = pos + 1

    -- 公钥算法
    local pub_algo = string.byte(packet, pos)
    pos = pos + 1

    -- 哈希算法
    local hash_algo = string.byte(packet, pos)
    pos = pos + 1

    -- 哈希前两字节
    local hash_header = string.sub(packet, pos, pos + 1)
    pos = pos + 2

    -- 创建时间
    local created = 0
    for i = 0, 3 do
        created = (created << 8) + string.byte(packet, pos + i)
    end
    pos = pos + 4

    -- 密钥 ID
    local key_id = string.sub(packet, pos, pos + 7)
    pos = pos + 8

    -- 再次哈希算法
    pos = pos + 1  -- 跳过

    -- 签名数据（剩余部分）
    local signature_data = string.sub(packet, pos)

    return Signature.new({
        type = sig_type,
        hash_algorithm = hash_algo,
        created = created,
        issuer_key_id = key_id,
        hash_header = hash_header,
        signature_data = signature_data,
        algorithm = pub_algo,
    })
end

-- 导出模块
M.Signature = Signature
M.SIGNATURE_TYPE = SIGNATURE_TYPE

return M
