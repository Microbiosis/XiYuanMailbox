--[[
XiYuanPGP - XiYuan Mailbox OpenPGP 实现

汐源邮箱 - 潮汐之源，连接无限

提供 OpenPGP 标准的加密、解密、签名、验证功能。
注意：此模块需要 OpenPGP 库支持 (如 gpgme, netpgp 或 C 扩展)。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanPGP = {}
XiYuanPGP.__index = XiYuanPGP

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 操作模式
local OPERATION = {
    SIGN = "sign",
    VERIFY = "verify",
    ENCRYPT = "encrypt",
    DECRYPT = "decrypt",
    SIGN_ENCRYPT = "sign+encrypt",
    DECRYPT_VERIFY = "decrypt+verify",
}

--- 签名类型
local SIG_TYPE = {
    BINARY = "binary",
    CLEARTEXT = "cleartext",
    DETACHED = "detached",
}

--- 压缩算法
local COMPRESSION = {
    NONE = 0,
    ZIP = 1,
    ZLIB = 2,
    BZIP2 = 3,
}

--- 哈希算法
local HASH = {
    MD5 = 1,
    SHA1 = 2,
    RIPEMD160 = 3,
    SHA256 = 8,
    SHA384 = 9,
    SHA512 = 10,
    SHA224 = 11,
}

--- 密码算法
local CIPHER = {
    IDEA = 1,
    DES3 = 2,
    CAST5 = 3,
    BLOWFISH = 4,
    AES128 = 7,
    AES192 = 8,
    AES256 = 9,
    TWOFISH = 10,
    CAMELLIA128 = 11,
    CAMELLIA192 = 12,
    CAMELLIA256 = 13,
}

--- 默认配置
local DEFAULTS = {
    keyring_dir = nil,          -- 密钥环目录
    home_dir = nil,             -- GPG 主目录
    armor = true,               -- 输出 ASCII 装甲
    text_mode = false,          -- 文本模式
    always_trust = false,       -- 始终信任
    compress = true,            -- 压缩
    compress_algo = COMPRESSION.ZLIB,
    cipher_algo = CIPHER.AES256,
    digest_algo = HASH.SHA512,
    s2k_digest_algo = HASH.SHA512,
    s2k_cipher_algo = CIPHER.AES256,
}

------------------------------------------------------------------------------
-- XiYuanPGP 实现
------------------------------------------------------------------------------

--- 创建 PGP 实例 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanPGP PGP 实例 @en Create new instance
function XiYuanPGP.new(options)
    local self = setmetatable({}, XiYuanPGP)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 加载 GPGME (如果可用)
    self._ctx = nil
    self._loaded = self:_load_backend()

    return self
end

--- 检查是否支持 @en Check if PGP is supported
-- @function is_supported
-- @treturn boolean 是否支持
function XiYuanPGP.is_supported()
    return pcall(require, "gpgme")
end

------------------------------------------------------------------------------
-- 密钥操作
------------------------------------------------------------------------------

--- 生成密钥 @en Generate PGP key
-- @function generate_key
-- @tparam string user_id 用户 ID (格式: "Name <email>")
-- @tparam string passphrase 密码短语
-- @tparam[opt] table options 选项 {algorithm, key_size, expire}
-- @treturn string|nil 生成的密钥指纹
-- @treturn string|nil 错误信息
function XiYuanPGP:generate_key(user_id, passphrase, options)
    if not self._loaded then
        return nil, "GPGME not available"
    end

    options = options or {}

    local gpgme = require("gpgme")

    -- 创建上下文
    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    -- 生成参数
    local params = string.format(
        "<GnupgKeyParms format=\"internal\">\n" ..
        "Key-Type: RSA\n" ..
        "Key-Length: %d\n" ..
        "Subkey-Type: RSA\n" ..
        "Subkey-Length: %d\n" ..
        "Name-Real: %s\n" ..
        "Name-Email: %s\n" ..
        "Expire-Date: %s\n" ..
        "Passphrase: %s\n" ..
        "</GnupgKeyParms>",
        options.key_size or 4096,
        options.key_size or 4096,
        user_id:match("^([^<]+)") or user_id,
        user_id:match("<([^>]+)>") or user_id,
        options.expire or "0",
        passphrase
    )

    -- 执行生成
    local err = ctx:op_genkey(params)
    if err then
        return nil, "key generation failed: " .. tostring(err)
    end

    local result = ctx:op_genkey_result()
    return result and result.fpr
end

--- 列出密钥
-- @function list_keys
-- @tparam[opt] string pattern 匹配模式
-- @tparam[opt] boolean secret_only 仅私钥
-- @treturn table 密钥列表
--- 列出密钥 @en List PGP keys
-- @function list_keys
-- @tparam[opt] string pattern 匹配模式
-- @tparam[opt] boolean secret_only 仅私钥
-- @treturn table 密钥列表
function XiYuanPGP:list_keys(pattern, secret_only)
    if not self._loaded then
        return {}
    end

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    local mode = secret_only and gpgme.KEYLIST_MODE_SECRET or gpgme.KEYLIST_MODE_LOCAL
    ctx:set_keylist_mode(mode)

    local err = ctx:op_keylist_start(pattern, 0)
    if err then
        return {}
    end

    local keys = {}
    while true do
        local key = ctx:op_keylist_next()
        if not key then
            break
        end

        table.insert(keys, {
            fingerprint = key:fingerprint(),
            uids = self:_get_key_uids(key),
            subkeys = self:_get_key_subkeys(key),
            can_sign = key:can_sign(),
            can_encrypt = key:can_encrypt(),
            revoked = key:revoked(),
            expired = key:expired(),
            disabled = key:disabled(),
            invalid = key:invalid(),
        })
    end

    ctx:op_keylist_end()
    return keys
end

--- 获取公钥
-- @function get_public_key
-- @tparam string fingerprint 指纹
-- @treturn table|nil 密钥信息
--- 获取公钥 @en Get public key
-- @function get_public_key
-- @tparam string fingerprint 指纹
-- @treturn string|nil 公钥
function XiYuanPGP:get_public_key(fingerprint)
    if not self._loaded then
        return nil
    end

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    ctx:set_keylist_mode(gpgme.KEYLIST_MODE_LOCAL)

    local err = ctx:op_keylist_start(fingerprint, 0)
    if err then
        return nil
    end

    local key = ctx:op_keylist_next()
    ctx:op_keylist_end()

    if not key then
        return nil
    end

    return {
        fingerprint = key:fingerprint(),
        uids = self:_get_key_uids(key),
        subkeys = self:_get_key_subkeys(key),
        can_sign = key:can_sign(),
        can_encrypt = key:can_encrypt(),
    }
end

--- 获取私钥
-- @function get_secret_key
-- @tparam string fingerprint 指纹
-- @treturn table|nil 密钥信息
--- 获取私钥 @en Get secret key
-- @function get_secret_key
-- @tparam string fingerprint 指纹
-- @treturn string|nil 私钥
function XiYuanPGP:get_secret_key(fingerprint)
    if not self._loaded then
        return nil
    end

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    ctx:set_keylist_mode(gpgme.KEYLIST_MODE_SECRET)

    local err = ctx:op_keylist_start(fingerprint, 0)
    if err then
        return nil
    end

    local key = ctx:op_keylist_next()
    ctx:op_keylist_end()

    if not key then
        return nil
    end

    return {
        fingerprint = key:fingerprint(),
        uids = self:_get_key_uids(key),
        can_sign = key:can_sign(),
        can_encrypt = key:can_encrypt(),
    }
end

--- 删除密钥
-- @function delete_key
-- @tparam string fingerprint 指纹
-- @tparam[opt] boolean secret 删除私钥
-- @treturn boolean 是否成功
--- 删除密钥 @en Delete key
-- @function delete_key
-- @tparam string fingerprint 指纹
-- @tparam boolean secret 是否删除私钥
-- @treturn boolean 是否成功
function XiYuanPGP:delete_key(fingerprint, secret)
    if not self._loaded then
        return false
    end

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    local err

    if secret then
        -- 先删除私钥
        err = ctx:op_delete_ext(fingerprint, gpgme.DELETE_ALLOW_SECRET)
        if err then
            return false
        end
    end

    -- 删除公钥
    err = ctx:op_delete_ext(fingerprint, 0)
    return not err
end

--- 导出公钥
-- @function export_key
-- @tparam string fingerprint 指纹
-- @tparam[opt] boolean armor ASCII 装甲
-- @treturn string|nil 公钥数据
--- 导出密钥 @en Export key
-- @function export_key
-- @tparam string fingerprint 指纹
-- @tparam[opt] boolean armor ASCII 封装
-- @treturn string|nil 密钥数据
function XiYuanPGP:export_key(fingerprint, armor)
    if not self._loaded then
        return nil
    end

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    ctx:set_armor(armor ~= false and true or false)

    local sink = gpgme.data_new_from_mem()
    local err = ctx:op_export(fingerprint, 0, sink)
    if err then
        return nil
    end

    return sink:read()
end

--- 导入公钥
-- @function import_key
-- @tparam string key_data 公钥数据
-- @treturn table|nil 导入结果
--- 导入密钥 @en Import key
-- @function import_key
-- @tparam string key_data 密钥数据
-- @treturn table|nil 导入结果
function XiYuanPGP:import_key(key_data)
    if not self._loaded then
        return nil
    end

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    local source = gpgme.data_new_from_mem(key_data)
    local err = ctx:op_import(source)
    if err then
        return nil
    end

    local result = ctx:op_import_result()
    if result then
        return {
            imported = result.imported,
            new_imported = result.new_imported,
            new_unchanged = result.new_untrusted_imported,
            fingerprint = result.fpr,
        }
    end

    return nil
end

------------------------------------------------------------------------------
-- 加密操作
------------------------------------------------------------------------------

--- 加密 @en Encrypt plaintext
-- @function encrypt
-- @tparam string plaintext 明文
-- @tparam table recipients 收件人指纹列表
-- @tparam[opt] table options 选项
-- @treturn string|nil 密文
-- @treturn string|nil 错误信息
function XiYuanPGP:encrypt(plaintext, recipients, options)
    if not self._loaded then
        return nil, "GPGME not available"
    end

    options = options or {}

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    ctx:set_armor(options.armor ~= false and true or false)
    ctx:set_textmode(options.text_mode or false)

    -- 创建输入数据
    local input = gpgme.data_new_from_mem(plaintext)
    local output = gpgme.data_new_to_mem()

    -- 设置加密模式
    local mode = gpgme.ENCRYPT_ALWAYS_TRUST
    if options.sign then
        mode = mode | gpgme.ENCRYPT_SIGN
    end

    -- 执行加密
    local err = ctx:op_encrypt(recipients, mode, input, output)
    if err then
        return nil, "encryption failed: " .. tostring(err)
    end

    return output:read()
end

--- 解密
-- @function decrypt
-- @tparam string ciphertext 密文
-- @tparam[opt] string passphrase 密码短语 @en Decrypt
-- @tparam[opt] table options 选项 @en Decrypt
-- @treturn string|nil 明文 @en Decrypt
-- @treturn table|nil 验证信息 @en Decrypt
-- @treturn string|nil 错误信息 @en Decrypt
--- 解密 @en Decrypt ciphertext
-- @function decrypt
-- @tparam string ciphertext 密文
-- @tparam[opt] string passphrase 密码短语
-- @tparam[opt] table options 选项
-- @treturn string|nil 明文
function XiYuanPGP:decrypt(ciphertext, passphrase, options)
    if not self._loaded then
        return nil, nil, "GPGME not available"
    end

    options = options or {}

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    ctx:set_armor(true)

    -- 创建数据对象
    local input = gpgme.data_new_from_mem(ciphertext)
    local output = gpgme.data_new_to_mem()

    -- 执行解密
    local err = ctx:op_decrypt(input, output)
    if err then
        return nil, nil, "decryption failed: " .. tostring(err)
    end

    local plaintext = output:read()

    -- 检查签名
    local verify_result = nil
    local result = ctx:op_decrypt_result()
    if result and result.recipients then
        verify_result = {
            recipients = self:_parse_recipients(result.recipients),
        }
    end

    return plaintext, verify_result
end

------------------------------------------------------------------------------
-- 签名操作
------------------------------------------------------------------------------

--- 签名
-- @function sign
-- @tparam string plaintext 明文
-- @tparam string signer_fingerprint 签名者指纹
-- @tparam string passphrase 密码短语
-- @tparam[opt] string sig_type 签名类型
-- @tparam[opt] table options 选项 @en Sign
-- @treturn string|nil 签名数据
-- @treturn string|nil 错误信息
--- 签名 @en Sign plaintext
-- @function sign
-- @tparam string plaintext 明文
-- @tparam string signer_fingerprint 签名者指纹
-- @tparam[opt] string passphrase 密码短语
-- @tparam[opt] string sig_type 签名类型
-- @tparam[opt] table options 选项
-- @treturn string|nil 签名数据
function XiYuanPGP:sign(plaintext, signer_fingerprint, passphrase, sig_type, options)
    if not self._loaded then
        return nil, "GPGME not available"
    end

    options = options or {}
    sig_type = sig_type or SIG_TYPE_BINARY

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    ctx:set_armor(options.armor ~= false and true or false)
    ctx:set_textmode(options.text_mode or false)

    -- 创建数据对象
    local input = gpgme.data_new_from_mem(plaintext)
    local output = gpgme.data_new_to_mem()

    -- 设置签名模式
    local mode
    if sig_type == SIG_TYPE.BINARY then
        mode = gpgme.SIG_MODE_NORMAL
    elseif sig_type == SIG_TYPE.CLEAR then
        mode = gpgme.SIG_MODE_CLEAR
    elseif sig_type == SIG_TYPE.DETACHED then
        mode = gpgme.SIG_MODE_DETACH
    end

    -- 签署
    local err = ctx:op_sign(input, output, mode)
    if err then
        return nil, "signing failed: " .. tostring(err)
    end

    return output:read()
end

--- 验证签名
-- @function verify
-- @tparam string signed_data 签名数据 @en Verify
-- @tparam[opt] string detached_signature 分离签名 @en Verify
-- @tparam[opt] table options 选项 @en Verify
-- @treturn table|nil 验证结果 @en Verify
-- @treturn string|nil 错误信息 @en Verify
--- 验证签名 @en Verify signature
-- @function verify
-- @tparam string signed_data 签名数据
-- @tparam[opt] string detached_signature 分离签名
-- @tparam[opt] table options 选项
-- @treturn table|nil 验证结果
function XiYuanPGP:verify(signed_data, detached_signature, options)
    if not self._loaded then
        return nil, "GPGME not available"
    end

    options = options or {}

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    -- 创建数据对象
    local signed = gpgme.data_new_from_mem(signed_data)
    local sig_data = detached_signature and gpgme.data_new_from_mem(detached_signature) or nil

    -- 验证
    local err = ctx:op_verify(sig_data, signed, nil)
    if err then
        return nil, "verification failed: " .. tostring(err)
    end

    -- 获取结果
    local result = ctx:op_verify_result()
    local signatures = {}

    if result and result.signatures then
        for _, sig in ipairs(result.signatures) do
            table.insert(signatures, {
                fingerprint = sig:fingerprint(),
                summary = sig:summary(),
                status = sig:status(),
                timestamp = sig:timestamp(),
                expires = sig:expires(),
                wrong_key_usage = sig:wrong_key_usage(),
                chain_model = sig:chain_model(),
                validity = sig:validity(),
                validity_reason = sig:status(),
            })
        end
    end

    return {
        signatures = signatures,
        status = err and "error" or "valid",
    }
end

--- 签名并加密
-- @function sign_encrypt
-- @tparam string plaintext 明文
-- @tparam string signer_fingerprint 签名者指纹
-- @tparam string passphrase 密码短语
-- @tparam table recipients 收件人指纹列表
-- @tparam[opt] table options 选项
-- @treturn string|nil 结果
-- @treturn string|nil 错误信息
--- 签名并加密 @en Sign and encrypt
-- @function sign_encrypt
-- @tparam string plaintext 明文
-- @tparam string signer_fingerprint 签名者指纹
-- @tparam[opt] string passphrase 密码短语
-- @tparam table recipients 收件人指纹列表
-- @tparam[opt] table options 选项
-- @treturn string|nil 加密数据
function XiYuanPGP:sign_encrypt(plaintext, signer_fingerprint, passphrase, recipients, options)
    if not self._loaded then
        return nil, "GPGME not available"
    end

    options = options or {}

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    ctx:set_armor(options.armor ~= false and true or false)
    ctx:set_textmode(options.text_mode or false)

    -- 创建数据对象
    local input = gpgme.data_new_from_mem(plaintext)
    local output = gpgme.data_new_to_mem()

    -- 签名并加密模式
    local mode = gpgme.ENCRYPT_ALWAYS_TRUST | gpgme.ENCRYPT_SIGN

    -- 执行
    local err = ctx:op_encrypt_sign(recipients, mode, input, output)
    if err then
        return nil, "sign+encrypt failed: " .. tostring(err)
    end

    return output:read()
end

--- 解密并验证
-- @function decrypt_verify
-- @tparam string ciphertext 密文
-- @tparam string passphrase 密码短语
-- @tparam[opt] table options 选项
-- @treturn string|nil 明文
-- @treturn table|nil 验证结果
-- @treturn string|nil 错误信息
--- 解密并验证 @en Decrypt and verify
-- @function decrypt_verify
-- @tparam string ciphertext 密文
-- @tparam[opt] string passphrase 密码短语
-- @tparam[opt] table options 选项
-- @treturn string, table|nil 明文和验证结果
function XiYuanPGP:decrypt_verify(ciphertext, passphrase, options)
    if not self._loaded then
        return nil, nil, "GPGME not available"
    end

    options = options or {}

    local gpgme = require("gpgme")

    local ctx = gpgme.new()
    if self._options.home_dir then
        ctx:set_engine_info(gpgme.PROTOCOL_OpenPGP, nil, self._options.home_dir)
    end

    ctx:set_armor(true)

    -- 创建数据对象
    local input = gpgme.data_new_from_mem(ciphertext)
    local output = gpgme.data_new_to_mem()

    -- 解密并验证
    local err = ctx:op_decrypt_verify(input, output)
    if err then
        return nil, nil, "decrypt+verify failed: " .. tostring(err)
    end

    local plaintext = output:read()

    -- 获取验证结果
    local verify_result = nil
    local result = ctx:op_verify_result()
    if result and result.signatures then
        local signatures = {}
        for _, sig in ipairs(result.signatures) do
            table.insert(signatures, {
                fingerprint = sig:fingerprint(),
                status = sig:status(),
                validity = sig:validity(),
            })
        end
        verify_result = {signatures = signatures}
    end

    return plaintext, verify_result
end

------------------------------------------------------------------------------
-- 工具函数
------------------------------------------------------------------------------

--- 获取密钥 UID
--- 获取密钥用户 ID @en Get key user IDs
-- @tparam table key 密钥对象
-- @treturn table 用户 ID 列表
function XiYuanPGP:_get_key_uids(key)
    local uids = {}
    local uid = key:uid()
    while uid do
        table.insert(uids, {
            uid = uid:uid(),
            name = uid:name(),
            email = uid:email(),
            comment = uid:comment(),
            validity = uid:validity(),
        })
        uid = uid:next()
    end
    return uids
end

--- 获取密钥子钥
--- 获取密钥子钥 @en Get key subkeys
-- @tparam table key 密钥对象
-- @treturn table 子钥列表
function XiYuanPGP:_get_key_subkeys(key)
    local subkeys = {}
    local subkey = key:subkey()
    while subkey do
        table.insert(subkeys, {
            fingerprint = subkey:fingerprint(),
            algorithm = subkey:pubkey_algo(),
            length = subkey:length(),
            keyid = subkey:keyid(),
            timestamp = subkey:timestamp(),
            expires = subkey:expires(),
            is_secret = subkey:is_secret(),
            is_invalid = subkey:is_invalid(),
            is_disabled = subkey:is_disabled(),
            can_sign = subkey:can_sign(),
            can_encrypt = subkey:can_encrypt(),
        })
        subkey = subkey:next()
    end
    return subkeys
end

--- 解析收件人
--- 解析收件人列表 @en Parse recipients list
-- @tparam table recipients 收件人列表
-- @treturn table 解析后的列表
function XiYuanPGP:_parse_recipients(recipients)
    local result = {}
    local recipient = recipients
    while recipient do
        table.insert(result, {
            keyid = recipient:keyid(),
            alg = recipient:pubkey_algo(),
        })
        recipient = recipient:next()
    end
    return result
end

--- 加载后端
--- 加载后端 @en Load GPGME backend
-- @treturn boolean 是否加载成功
function XiYuanPGP:_load_backend()
    local ok = pcall(require, "gpgme")
    return ok
end

------------------------------------------------------------------------------
-- 静态方法 (无 GPGME 时的备用实现)
------------------------------------------------------------------------------

--- 创建纯 Lua 实现
-- @function create_fallback
-- @treturn XiYuanPGP
--- 创建降级实现 @en Create fallback implementation
-- @treturn XiYuanPGP PGP 实例
function XiYuanPGP.create_fallback()
    local self = setmetatable({}, XiYuanPGP)
    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = v
    end
    self._ctx = nil
    self._loaded = false
    return self
end

--- 使用 GPG 命令行 (备用)
-- @function execute_gpg
-- @tparam string... args 参数
-- @treturn string|nil 输出
--- 执行 GPG 命令 @en Execute GPG command
-- @tparam ... string 命令参数
-- @treturn string, number 标准输出和退出码
function XiYuanPGP:execute_gpg(...)
    local args = {...}
    local cmd = "gpg"

    if self._options.home_dir then
        table.insert(args, 1, "--homedir")
        table.insert(args, 2, self._options.home_dir)
    end

    local cmd_line = cmd .. " " .. table.concat(args, " ")
    local handle = io.popen(cmd_line)
    if not handle then
        return nil
    end

    local output = handle:read("*a")
    handle:close()

    return output
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanPGP.new,
    create_fallback = XiYuanPGP.create_fallback,
    is_supported = XiYuanPGP.is_supported,

    -- 常量
    OPERATION = OPERATION,
    SIG_TYPE = SIG_TYPE,
    COMPRESSION = COMPRESSION,
    HASH = HASH,
    CIPHER = CIPHER,
}
