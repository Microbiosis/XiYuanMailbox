--[[
  xiyuan_e2ee - 汐源邮箱端到端加密模块

  提供 PGP/GPG 标准的邮件端到端加密功能
]]

local M = {}

-- 模块信息
M._VERSION = "1.0.0"
M._NAME = "xiyuan_e2ee"
M._DESCRIPTION = "XiYuan Mailbox End-to-End Encryption"

-- 版本常量
M.VERSION = {
    PGP_2_6 = "2.6",
    PGP_5_0 = "5.0",
    PGP_6_5 = "6.5",
    PGP_10 = "10",
    PGP_11 = "11",
}

-- 算法常量
M.ALGORITHM = {
    -- 对称加密算法
    SYMMETRIC = {
        IDEA = 1,
        TRIPLE_DES = 2,
        CAST5 = 3,
        BLOWFISH = 4,
        AES128 = 7,
        AES192 = 8,
        AES256 = 9,
        TWOFISH256 = 10,
    },
    -- 公钥算法
    PUBLIC_KEY = {
        RSA = 1,
        RSA_LEGACY = 2,
        ELGAMAL = 16,
        DSA = 17,
        ECDH = 18,
        ECDSA = 19,
        EDDSA = 22,
    },
    -- 哈希算法
    HASH = {
        MD5 = 1,
        SHA1 = 2,
        RIPEMD160 = 3,
        SHA256 = 8,
        SHA384 = 9,
        SHA512 = 10,
        SHA224 = 11,
    },
    -- 压缩算法
    COMPRESSION = {
        UNCOMPRESSED = 0,
        ZIP = 1,
        ZLIB = 2,
        BZIP2 = 3,
    },
}

-- 子模块
M.Key = require("xiyuan_e2ee.key")
M.Keyring = require("xiyuan_e2ee.keyring")
M.Signature = require("xiyuan_e2ee.signature")
M.Encrypt = require("xiyuan_e2ee.encrypt")
M.KeyServer = require("xiyuan_e2ee.keyserver")
M.Packet = require("xiyuan_e2ee.packet")
M.Armor = require("xiyuan_e2ee.armor")

-- 初始化
function M.init(options)
    options = options or {}

    -- 初始化密钥环
    M.Keyring.init(options.keyring_path)

    return M
end

-- 生成新密钥对
function M.generate_key(options)
    return M.Key.generate(options)
end

-- 导入密钥
function M.import_key(key_data, armor)
    return M.Keyring.import(key_data, armor)
end

-- 导出密钥
function M.export_key(key_id, armor)
    return M.Keyring.export(key_id, armor)
end

-- 签名消息
function M.sign(message, signing_key, options)
    return M.Signature.sign(message, signing_key, options)
end

-- 验证签名
function M.verify(message, signature, verifying_key)
    return M.Signature.verify(message, signature, verifying_key)
end

-- 加密消息
function M.encrypt(message, recipient_keys, options)
    return M.Encrypt.encrypt(message, recipient_keys, options)
end

-- 解密消息
function M.decrypt(message, decryption_key, options)
    return M.Encrypt.decrypt(message, decryption_key, options)
end

-- 签名并加密
function M.sign_and_encrypt(message, recipient_keys, signing_key, options)
    local signed = M.sign(message, signing_key, options)
    return M.encrypt(signed, recipient_keys, options)
end

-- 解密并验证
function M.decrypt_and_verify(message, decryption_key, sender_key)
    local decrypted = M.decrypt(message, decryption_key)
    if decrypted then
        local verified, signer = M.verify(decrypted, options)
        return decrypted, signer
    end
    return nil
end

-- 从密钥服务器获取公钥
function M.lookup_key(email, keyserver)
    return M.KeyServer.lookup(email, keyserver)
end

-- 上传公钥到密钥服务器
function M.publish_key(key_id, keyserver)
    return M.KeyServer.publish(key_id, keyserver)
end

-- 解析 PGP 装甲格式
function M.read_armored(armored_text)
    return M.Armor.decode(armored_text)
end

-- 生成 PGP 装甲格式
function M.write_armored(data, message_type)
    return M.Armor.encode(data, message_type)
end

return M
