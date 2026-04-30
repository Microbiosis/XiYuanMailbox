--[[
  xiyuan_e2ee/encrypt - PGP 消息加密与解密

  支持对称加密、公钥加密、混合加密
]]

local M = {}

-- 依赖
local xiyuan_crypto = require("xiyuan_crypto")
local xiyuan_random = require("xiyuan_crypto.random")

-- 对称加密算法
local SYMMETRIC_ALGO = {
    PLAIN = 0,
    IDEA = 1,
    TRIPLE_DES = 2,
    CAST5 = 3,
    BLOWFISH = 4,
    RESERVED_5 = 5,
    RESERVED_6 = 6,
    AES128 = 7,
    AES192 = 8,
    AES256 = 9,
    TWOFISH256 = 10,
}

-- 加密包
local EncryptedDataPacket = {}
EncryptedDataPacket.__index = EncryptedDataPacket

function EncryptedDataPacket.new(options)
    local self = setmetatable({}, EncryptedDataPacket)
    self.version = options.version or 1
    self.sym_algo = options.sym_algo or SYMMETRIC_ALGO.AES256
    self.session_key = options.session_key  -- 加密后的会话密钥
    self.encrypted_data = options.encrypted_data
    return self
end

-- 加密会话密钥包
local EncryptedSessionKeyPacket = {}
EncryptedSessionKeyPacket.__index = EncryptedSessionKeyPacket

function EncryptedSessionKeyPacket.new(options)
    local self = setmetatable({}, EncryptedSessionKeyPacket)
    self.version = options.version or 3
    self.sym_algo = options.sym_algo or SYMMETRIC_ALGO.AES256
    self.key_data = options.key_data  -- 用接收者公钥加密的会话密钥
    self.hash = options.hash  -- SHA1 校验
    return self
end

-- 加密消息
function M.encrypt(message, recipient_keys, options)
    options = options or {}

    local sym_algo = options.symmetric_algo or SYMMETRIC_ALGO.AES256
    local armored = options.armored ~= false
    local compress = options.compress ~= false
    local compression_algo = options.compression_algo or 1  -- ZIP

    -- 预处理消息
    local data = message

    -- 压缩
    if compress then
        data = M.compress(data, compression_algo)
    end

    -- 生成会话密钥
    local session_key = M.generate_session_key(sym_algo)

    -- 加密消息
    local encrypted_data = M.encrypt_data(data, session_key, sym_algo)

    -- 构建加密数据包
    local enc_packet = EncryptedDataPacket.new({
        sym_algo = sym_algo,
        encrypted_data = encrypted_data,
    })

    -- 加密会话密钥（为每个接收者）
    local esk_packets = {}
    for _, key in ipairs(recipient_keys) do
        local esk = M.encrypt_session_key(session_key, key, sym_algo)
        table.insert(esk_packets, esk)
    end

    -- 构建输出
    if armored then
        return M.encode_encrypted(enc_packet, esk_packets)
    end

    return {
        encrypted_packet = enc_packet,
        esk_packets = esk_packets,
    }
end

-- 解密消息
function M.decrypt(encrypted_message, decryption_key, options)
    options = options or {}

    local passphrase = options.passphrase

    -- 解析消息
    local enc_packet, esk_packets
    if type(encrypted_message) == "string" then
        local parsed = M.parse_encrypted(encrypted_message)
        if not parsed then
            return nil, "Invalid encrypted message format"
        end
        enc_packet = parsed.encrypted_packet
        esk_packets = parsed.esk_packets
    else
        enc_packet = encrypted_message.encrypted_packet
        esk_packets = encrypted_message.esk_packets
    end

    -- 获取会话密钥
    local session_key

    -- 尝试从 ESK 包解密
    for _, esk in ipairs(esk_packets or {}) do
        if esk and decryption_key then
            local key_id = decryption_key.key_id
            if esk.key_id == key_id or esk.key_id == string.rep("\0", 8) then
                session_key = M.decrypt_session_key(esk, decryption_key, passphrase)
                if session_key then
                    break
                end
            end
        end
    end

    -- 如果没有 ESK 包，尝试直接解密（对称加密）
    if not session_key and passphrase then
        session_key = M.derive_session_key_from_passphrase(passphrase, enc_packet.sym_algo)
    end

    if not session_key then
        return nil, "Could not decrypt session key"
    end

    -- 解密数据
    local decrypted_data = M.decrypt_data(enc_packet.encrypted_data, session_key, enc_packet.sym_algo)

    if not decrypted_data then
        return nil, "Decryption failed"
    end

    -- 解压缩
    local decompressed = M.decompress(decrypted_data)

    return decompressed or decrypted_data
end

-- 签名并加密
function M.sign_and_encrypt(message, recipient_keys, signing_key, options)
    -- 先签名
    local xiyuan_e2ee_signature = require("xiyuan_e2ee.signature")
    local signed = xiyuan_e2ee_signature.sign(message, signing_key, options)

    -- 再加密
    return M.encrypt(signed, recipient_keys, options)
end

-- 解密并验证
function M.decrypt_and_verify(encrypted_message, decryption_key, sender_key, options)
    -- 先解密
    local decrypted = M.decrypt(encrypted_message, decryption_key, options)

    if not decrypted then
        return nil, nil, "Decryption failed"
    end

    -- 再验证签名
    local xiyuan_e2ee_signature = require("xiyuan_e2ee.signature")

    -- 从解密消息中提取签名和原文
    local signature, clear_text = M.extract_signature(decrypted)

    if signature then
        local valid, signer = xiyuan_e2ee_signature.verify(clear_text, signature, sender_key)
        return clear_text, signer, valid
    end

    return decrypted, nil, nil
end

-- 生成会话密钥
function M.generate_session_key(algo)
    local key_lengths = {
        [SYMMETRIC_ALGO.IDEA] = 16,
        [SYMMETRIC_ALGO.TRIPLE_DES] = 24,
        [SYMMETRIC_ALGO.CAST5] = 16,
        [SYMMETRIC_ALGO.BLOWFISH] = 16,
        [SYMMETRIC_ALGO.AES128] = 16,
        [SYMMETRIC_ALGO.AES192] = 24,
        [SYMMETRIC_ALGO.AES256] = 32,
        [SYMMETRIC_ALGO.TWOFISH256] = 32,
    }

    local key_len = key_lengths[algo] or 32
    return xiyuan_random.bytes(key_len)
end

-- 加密会话密钥
function M.encrypt_session_key(session_key, recipient_key, sym_algo)
    -- 将算法 ID 添加到会话密钥前面
    local key_data = string.char(sym_algo) .. session_key

    -- 获取接收者的公钥
    local public_key = recipient_key.public_key

    if not public_key then
        return nil, "No public key available"
    end

    -- RSA 加密
    local encrypted_key
    if public_key.n and public_key.e then
        encrypted_key = xiyuan_crypto.rsa.encrypt(key_data, public_key.n, public_key.e)
    else
        return nil, "Unsupported key type"
    end

    -- 计算校验和
    local checksum = 0
    for i = 1, #key_data do
        checksum = (checksum + string.byte(key_data, i)) % 65536
    end
    local checksum_bytes = string.char(checksum >> 8, checksum & 0xFF)

    -- 构建 ESK 包
    local esk = EncryptedSessionKeyPacket.new({
        sym_algo = sym_algo,
        key_data = encrypted_key .. checksum_bytes,
        hash = xiyuan_crypto.sha1(key_data .. checksum_bytes),
    })
    esk.key_id = recipient_key.key_id

    return esk
end

-- 解密会话密钥
function M.decrypt_session_key(esk, decryption_key, passphrase)
    local private_key = decryption_key.private_key

    if not private_key then
        return nil, "No private key available"
    end

    -- 检查是否加密
    if private_key.encrypted and passphrase then
        -- 解密私钥
        local xiyuan_e2ee_key = require("xiyuan_e2ee.key")
        private_key = xiyuan_e2ee_key.decrypt_private_key(private_key, passphrase)
    end

    if not private_key.n or not private_key.d then
        return nil, "Invalid private key format"
    end

    -- RSA 解密
    local key_data = xiyuan_crypto.rsa.decrypt(esk.key_data, private_key.n, private_key.d)

    if not key_data then
        return nil, "RSA decryption failed"
    end

    -- 提取算法和密钥
    local algo = string.byte(key_data, 1)
    local session_key = string.sub(key_data, 2)

    -- 验证校验和
    local stored_checksum = string.byte(key_data, #key_data - 1) * 256 + string.byte(key_data, #key_data)
    local checksum = 0
    for i = 1, #key_data - 2 do
        checksum = (checksum + string.byte(key_data, i)) % 65536
    end

    if checksum ~= stored_checksum then
        return nil, "Checksum mismatch"
    end

    return session_key
end

-- 从密码派生会话密钥（S2K - String to Key）
function M.derive_session_key_from_passphrase(passphrase, algo)
    -- 简化的 S2K 实现
    -- 实际应该使用 RFC 4880 中的 S2K 算法

    local salt = xiyuan_random.bytes(8)
    local key_material = xiyuan_crypto.pbkdf2(passphrase, salt, 65536, 32, "SHA256")

    return key_material
end

-- 加密数据（使用 AES）
function M.encrypt_data(data, session_key, algo)
    local cipher = xiyuan_crypto.aes

    -- 生成 IV
    local iv_len = 16  -- AES block size
    local iv = xiyuan_random.bytes(iv_len)

    -- 设置加密选项
    local options = {
        mode = "CFB",
        iv = iv,
    }

    -- 加密
    local encrypted = cipher.encrypt(data, session_key, options)

    -- 返回 IV + 密文
    return iv .. encrypted
end

-- 解密数据
function M.decrypt_data(encrypted_data, session_key, algo)
    local cipher = xiyuan_crypto.aes

    -- 提取 IV
    local iv = string.sub(encrypted_data, 1, 16)
    local ciphertext = string.sub(encrypted_data, 17)

    -- 设置解密选项
    local options = {
        mode = "CFB",
        iv = iv,
    }

    -- 解密
    return cipher.decrypt(ciphertext, session_key, options)
end

-- 压缩数据
function M.compress(data, algo)
    -- 简化的压缩实现
    -- 实际应该使用 zlib 或 bzip2

    if algo == 1 then
        -- ZIP 压缩
        -- TODO: 使用 zlib
        return data
    elseif algo == 2 then
        -- ZLIB 压缩
        -- TODO: 使用 zlib
        return data
    elseif algo == 3 then
        -- BZIP2 压缩
        -- TODO: 使用 bzip2
        return data
    end

    return data
end

-- 解压缩数据
function M.decompress(data)
    -- 简化实现
    -- 检测压缩算法（从第一个字节）
    local first_byte = string.byte(data, 1)

    if first_byte == 0x78 then
        -- ZLIB 或 ZIP
        -- TODO: 使用 zlib 解压
        return data
    elseif first_byte == 0x42 then
        -- BZIP2
        -- TODO: 使用 bzip2 解压
        return data
    end

    -- 未压缩或无法识别
    return data
end

-- 编码为 ASCII armor
function M.encode_encrypted(enc_packet, esk_packets)
    -- 构建包数据
    local packets = {}

    -- 添加 ESK 包
    for _, esk in ipairs(esk_packets or {}) do
        table.insert(packets, M.build_esk_packet(esk))
    end

    -- 添加加密数据包
    table.insert(packets, M.build_encrypted_packet(enc_packet))

    -- 合并
    local data = table.concat(packets)

    -- Base64 编码
    local xiyuan_crypto_base64 = require("xiyuan_crypto.base64")
    local encoded = xiyuan_crypto_base64.encode(data)

    -- 计算校验和
    local checksum = 0
    for i = 1, #data do
        checksum = (checksum + string.byte(data, i)) % 65536
    end
    local checksum_str = string.format("%04x", checksum)

    -- 构建 armor
    return string.format(
        "-----BEGIN PGP MESSAGE-----\n" ..
        "\n" ..
        "%s\n" ..
        "=%s\n" ..
        "-----END PGP MESSAGE-----\n",
        encoded,
        checksum_str
    )
end

-- 构建 ESK 包
function M.build_esk_packet(esk)
    local packet = {}

    -- 版本
    table.insert(packet, esk.version or 3)

    -- 保留字节
    table.insert(packet, 0)

    -- 密钥 ID（8 字节）
    if esk.key_id then
        for i = 1, 8 do
            table.insert(packet, string.byte(esk.key_id, i) or 0)
        end
    else
        for i = 1, 8 do
            table.insert(packet, 0)
        end
    end

    -- 公钥算法
    table.insert(packet, 1)  -- RSA

    -- 对称算法
    table.insert(packet, esk.sym_algo)

    -- ESK 数据
    if esk.key_data then
        for i = 1, #esk.key_data do
            table.insert(packet, string.byte(esk.key_data, i))
        end
    end

    return table.concat(packet)
end

-- 构建加密数据包
function M.build_encrypted_packet(enc_packet)
    local packet = {}

    -- 标签（加密数据包的标签是 18）
    table.insert(packet, 0xC3)  -- 1100 0011 = 新格式，标签 3 (加密)

    -- 长度（简化为自定长度）
    local body = enc_packet.encrypted_data or ""
    local length = #body

    if length < 192 then
        table.insert(packet, length)
    elseif length < 8384 then
        length = length - 192
        table.insert(packet, (length >> 8) + 192)
        table.insert(packet, length & 0xFF)
    else
        table.insert(packet, 0xFF)
        for i = 3, 0, -1 do
            table.insert(packet, (length >> (i * 8)) & 0xFF)
        end
    end

    -- 数据
    if enc_packet.encrypted_data then
        for i = 1, #enc_packet.encrypted_data do
            table.insert(packet, string.byte(enc_packet.encrypted_data, i))
        end
    end

    return table.concat(packet)
end

-- 解析加密消息
function M.parse_encrypted(armored)
    -- 移除 armor 包装
    local content = armored:gmatch("-----BEGIN PGP MESSAGE-----(.-)-----END PGP MESSAGE-----")[1]

    if not content then
        return nil, "Invalid message format"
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
    local data = xiyuan_crypto_base64.decode(encoded)

    -- 解析包
    local pos = 1
    local esk_packets = {}
    local enc_packet

    while pos <= #data do
        local first_byte = string.byte(data, pos)

        if (first_byte & 0xC0) == 0xC0 then
            -- 新格式
            local tag = (first_byte & 0x3C) >> 2

            if tag == 3 then
                -- 加密数据包
                enc_packet = M.parse_encrypted_packet(string.sub(data, pos))
                break
            elseif tag == 1 then
                -- ESK 包
                local esk = M.parse_esk_packet(string.sub(data, pos))
                if esk then
                    table.insert(esk_packets, esk)
                end
            end
        end

        -- 移动到下一个包
        pos = pos + 1
    end

    return {
        esk_packets = esk_packets,
        encrypted_packet = enc_packet,
    }
end

-- 解析 ESK 包
function M.parse_esk_packet(data)
    local pos = 1

    local version = string.byte(data, pos)
    pos = pos + 1

    local reserved = string.byte(data, pos)
    pos = pos + 1

    local key_id = string.sub(data, pos, pos + 7)
    pos = pos + 8

    local algo = string.byte(data, pos)
    pos = pos + 1

    local key_data = string.sub(data, pos)

    return EncryptedSessionKeyPacket.new({
        version = version,
        sym_algo = algo,
        key_data = key_data,
    })
end

-- 解析加密数据包
function M.parse_encrypted_packet(data)
    -- 简化解析
    local pos = 1

    -- 跳过标签和长度
    local first_byte = string.byte(data, pos)
    pos = pos + 1

    if first_byte == 0xC3 then
        -- 新格式
        local len_byte = string.byte(data, pos)
        pos = pos + 1

        if len_byte < 192 then
            -- 1 字节长度
        elseif len_byte < 224 then
            pos = pos + 1
        else
            pos = pos + 4
        end
    end

    local encrypted_data = string.sub(data, pos)

    return EncryptedDataPacket.new({
        encrypted_data = encrypted_data,
    })
end

-- 提取签名和原文（用于清除文本）
function M.extract_signature(signed_message)
    -- 解析清除文本签名格式
    local hash_name, message, signature

    -- 提取 Hash 行
    hash_name = signed_message:match("Hash:%s*([^\n]+)")
    message = signed_message:match("\n\n(.-)-----BEGIN PGP SIGNATURE-----")
    signature = signed_message:match("-----BEGIN PGP SIGNATURE-----.-\n(.-)\n-----END PGP SIGNATURE-----")

    return signature, message
end

-- 获取对称算法名称
function M.get_symmetric_algo_name(algo)
    local names = {
        [0] = "Plain",
        [1] = "IDEA",
        [2] = "TripleDES",
        [3] = "CAST5",
        [4] = "Blowfish",
        [7] = "AES128",
        [8] = "AES192",
        [9] = "AES256",
        [10] = "Twofish256",
    }
    return names[algo] or "Unknown"
end

-- 导出
M.EncryptedDataPacket = EncryptedDataPacket
M.EncryptedSessionKeyPacket = EncryptedSessionKeyPacket
M.SYMMETRIC_ALGO = SYMMETRIC_ALGO

return M
