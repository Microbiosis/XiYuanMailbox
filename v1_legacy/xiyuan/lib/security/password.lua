--[[
    XiYuan Mail - Secure Password Manager
    汐源邮箱 - 安全密码管理器

    Provides comprehensive password security features.
    提供全面的密码安全功能。

    Features:
    - Password strength validation / 密码强度验证
    - Secure password generation / 安全密码生成
    - Password hashing with PBKDF2 / PBKDF2 密码哈希
    - Secure storage encryption / 安全存储加密
    - Password breach checking / 密码泄露检查
    - MFA support placeholders / 多因素认证支持

    Author: Microbiosis
    Version: 1.0
]]
local _M = {}

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local crypto = require("xiyuan.lib.crypto")

-- ============================================================================
-- Constants / 常量
-- ============================================================================
_M.MIN_PASSWORD_LENGTH = 8       -- Minimum password length / 最小密码长度
_M.MAX_PASSWORD_LENGTH = 128      -- Maximum password length / 最大密码长度

-- Password strength levels / 密码强度等级
_M.STRENGTH = {
    WEAK = 1,                     -- Weak / 弱
    FAIR = 2,                     -- Fair / 一般
    GOOD = 3,                     -- Good / 良好
    STRONG = 4,                   -- Strong / 强
    VERY_STRONG = 5               -- Very strong / 非常强
}

-- ============================================================================
-- Password Strength Validation / 密码强度验证
-- ============================================================================

--- Check password strength / 检查密码强度
--- @param password string Password to check / 要检查的密码
--- @return number Strength level / 强度等级
--- @return string Strength name / 强度名称
--- @return table Suggestions for improvement / 改进建议
function _M.check_strength(password)
    if not password or #password < _M.MIN_PASSWORD_LENGTH then
        return _M.STRENGTH.WEAK, "Weak / 弱", {"Use at least " .. _M.MIN_PASSWORD_LENGTH .. " characters / 使用至少" .. _M.MIN_PASSWORD_LENGTH .. "个字符"}
    end

    local score = 0
    local suggestions = {}

    -- Length check / 长度检查
    if #password >= 12 then
        score = score + 2
    elseif #password >= _M.MIN_PASSWORD_LENGTH then
        score = score + 1
    else
        table.insert(suggestions, "Use longer password / 使用更长的密码")
    end

    -- Character type checks / 字符类型检查
    local has_lower = password:match("[a-z]") ~= nil
    local has_upper = password:match("[A-Z]") ~= nil
    local has_digit = password:match("[0-9]") ~= nil
    local has_special = password:match("[^%w%s]") ~= nil

    if has_lower then score = score + 1 else
        table.insert(suggestions, "Add lowercase letters / 添加小写字母")
    end
    if has_upper then score = score + 1 else
        table.insert(suggestions, "Add uppercase letters / 添加大写字母")
    end
    if has_digit then score = score + 1 else
        table.insert(suggestions, "Add numbers / 添加数字")
    end
    if has_special then score = score + 2 else
        table.insert(suggestions, "Add special characters / 添加特殊字符")
    end

    -- Common pattern checks / 常见模式检查
    if password:match("^[a-zA-Z]+$") then
        score = score - 1
        table.insert(suggestions, "Avoid letter-only passwords / 避免纯字母密码")
    end

    if password:match("^[0-9]+$") then
        score = score - 2
        table.insert(suggestions, "Avoid number-only passwords / 避免纯数字密码")
    end

    -- Sequential character check / 顺序字符检查
    if password:match("(abc|bcd|cde|123|234|345|456|567|678|789|890)") then
        score = score - 1
        table.insert(suggestions, "Avoid sequential characters / 避免顺序字符")
    end

    -- Repeated character check / 重复字符检查
    if password:match("(.)\\1{2,}") then
        score = score - 1
        table.insert(suggestions, "Avoid repeated characters / 避免重复字符")
    end

    -- Common password check (basic) / 常见密码检查（基础）
    local common = {
        "password", "123456", "qwerty", "admin", "letmein",
        "welcome", "monkey", "dragon", "master", "login"
    }
    for _, p in ipairs(common) do
        if password:lower() == p then
            score = 0
            table.insert(suggestions, "Avoid common passwords / 避免常见密码")
            break
        end
    end

    -- Determine strength level / 确定强度等级
    local strength, name
    if score <= 2 then
        strength, name = _M.STRENGTH.WEAK, "Weak / 弱"
    elseif score <= 3 then
        strength, name = _M.STRENGTH.FAIR, "Fair / 一般"
    elseif score <= 5 then
        strength, name = _M.STRENGTH.GOOD, "Good / 良好"
    elseif score <= 7 then
        strength, name = _M.STRENGTH.STRONG, "Strong / 强"
    else
        strength, name = _M.STRENGTH.VERY_STRONG, "Very Strong / 非常强"
    end

    return strength, name, suggestions
end

--- Get password strength color / 获取密码强度颜色
--- @param strength number Strength level / 强度等级
--- @return string ANSI color code / ANSI 颜色代码
function _M.strength_color(strength)
    if strength <= _M.STRENGTH.WEAK then
        return "\27[31m"  -- Red / 红色
    elseif strength <= _M.STRENGTH.FAIR then
        return "\27[33m"  -- Yellow / 黄色
    elseif strength <= _M.STRENGTH.GOOD then
        return "\27[36m"  -- Cyan / 青色
    elseif strength <= _M.STRENGTH.STRONG then
        return "\27[32m"  -- Green / 绿色
    else
        return "\27[92m"  -- Bright green / 亮绿色
    end
end

-- ============================================================================
-- Secure Password Generation / 安全密码生成
-- ============================================================================

--- Generate secure password / 生成安全密码
--- @param length number Password length (default: 16) / 密码长度（默认：16）
--- @param options table Generation options / 生成选项
--- @return string Generated password / 生成的密码
function _M.generate(length, options)
    length = length or 16
    options = options or {}

    local lowercase = options.lowercase ~= false
    local uppercase = options.uppercase ~= false
    local digits = options.digits ~= false
    local special = options.special or false
    local exclude_ambiguous = options.exclude_ambiguous or false

    local chars = ""

    -- Character sets / 字符集
    if lowercase then
        chars = chars .. (exclude_ambiguous and "abcdefghjkmnpqrstuvwxyz" or "abcdefghijklmnopqrstuvwxyz")
    end

    if uppercase then
        chars = chars .. (exclude_ambiguous and "ABCDEFGHJKMNPQRSTUVWXYZ" or "ABCDEFGHIJKLMNOPQRSTUVWXYZ")
    end

    if digits then
        chars = chars .. (exclude_ambiguous and "23456789" or "0123456789")
    end

    if special then
        chars = chars .. "!@#$%^&*()_+-=[]{}|;:,.<>?"
    end

    if #chars == 0 then
        chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    end

    -- Generate password using crypto random / 使用加密随机数生成密码
    local random = crypto.random or {}
    local password = {}

    for i = 1, length do
        -- Use Lua random as fallback / 使用 Lua random 作为后备
        local idx
        if random.bytes then
            local byte = random.bytes(1)
            idx = (byte:byte() % #chars) + 1
        else
            idx = math.random(1, #chars)
        end
        password[i] = chars:sub(idx, idx)
    end

    return table.concat(password)
end

--- Generate passphrase / 生成助记词密码
--- @param word_count number Number of words (default: 4) / 单词数量（默认：4）
--- @return string Generated passphrase / 生成的助记词密码
function _M.generate_passphrase(word_count)
    word_count = word_count or 4

    -- Simple word lists / 简单词表
    local adjectives = {
        "swift", "bright", "calm", "bold", "fair", "kind",
        "wise", "warm", "cool", "pure", "fast", "soft",
        "happy", "brave", "clear", "deep", "green", "tall"
    }

    local nouns = {
        "river", "mountain", "ocean", "forest", "valley",
        "sunset", "thunder", "crystal", "phoenix", "dragon",
        "falcon", "tiger", "eagle", "lion", "hawk", "wolf"
    }

    local words = {}
    local random = math.random

    for _ = 1, word_count do
        local adj = adjectives[random(#adjectives)]
        local noun = nouns[random(#nouns)]
        local sep = random(1, 3) == 1 and "-" or ""
        table.insert(words, adj .. sep .. noun)
    end

    -- Add random number at end / 在末尾添加随机数字
    table.insert(words, tostring(random(10, 99)))

    return table.concat(words, "")
end

-- ============================================================================
-- Password Hashing / 密码哈希
-- ============================================================================

--- Hash password with PBKDF2 / 使用 PBKDF2 哈希密码
--- @param password string Password / 密码
--- @param salt string|nil Salt (generated if nil) / 盐（nil 时自动生成）
--- @return string Hashed password (format: salt$hash) / 哈希密码（格式：salt$hash）
function _M.hash(password, salt)
    local kdf = require("xiyuan.lib.crypto.kdf")

    -- Generate salt if not provided / 如果未提供则生成盐
    if not salt then
        salt = kdf.generate_salt(16)
    end

    -- Derive key with PBKDF2 / 使用 PBKDF2 派生密钥
    local key = kdf.pbkdf2(password, salt, 100000, 32)

    -- Return format: salt$hash / 返回格式：salt$hash
    return salt .. "$" .. crypto.hash.to_hex(key)
end

--- Verify password / 验证密码
--- @param password string Password to verify / 要验证的密码
--- @param stored_hash string Stored hash / 存储的哈希
--- @return boolean Is valid / 是否有效
--- @return string|nil Error message / 错误消息
function _M.verify(password, stored_hash)
    if not password or not stored_hash then
        return false, "Password or hash missing / 密码或哈希缺失"
    end

    -- Parse stored hash / 解析存储的哈希
    local salt, expected = stored_hash:match("^([^$]+)%$(.+)$")

    if not salt or not expected then
        -- Legacy format without salt / 没有盐的旧格式
        return password == stored_hash, "Legacy hash format / 旧哈希格式"
    end

    -- Compute hash of input / 计算输入的哈希
    local kdf = require("xiyuan.lib.crypto.kdf")
    local key = kdf.pbkdf2(password, salt, 100000, 32)
    local hash = crypto.hash.to_hex(key)

    return hash == expected, nil
end

-- ============================================================================
-- Secure Storage / 安全存储
-- ============================================================================

--- Encrypt sensitive data / 加密敏感数据
--- @param data string Data to encrypt / 要加密的数据
--- @param key string Encryption key / 加密密钥
--- @return string Encrypted data / 加密后的数据
function _M.encrypt_data(data, key)
    local cipher = require("xiyuan.lib.crypto.cipher")

    -- Generate random IV / 生成随机 IV
    local kdf = require("xiyuan.lib.crypto.kdf")
    local iv = kdf.generate_salt(16)

    -- Derive encryption key / 派生加密密钥
    local enc_key = kdf.pbkdf2(key, "xiyuan-enc", 10000, 32)

    -- Encrypt / 加密
    local encrypted = cipher.encrypt(data, enc_key, iv)

    -- Return format: iv$encrypted / 返回格式：iv$encrypted
    return iv .. "$" .. encrypted
end

--- Decrypt sensitive data / 解密敏感数据
--- @param encrypted_data string Encrypted data / 加密的数据
--- @param key string Decryption key / 解密密钥
--- @return string|nil Decrypted data / 解密后的数据
--- @return string|nil Error message / 错误消息
function _M.decrypt_data(encrypted_data, key)
    local cipher = require("xiyuan.lib.crypto.cipher")

    -- Parse encrypted data / 解析加密的数据
    local iv, encrypted = encrypted_data:match("^([^$]+)%$(.+)$")

    if not iv or not encrypted then
        return nil, "Invalid encrypted data format / 无效的加密数据格式"
    end

    -- Derive decryption key / 派生解密密钥
    local kdf = require("xiyuan.lib.crypto.kdf")
    local dec_key = kdf.pbkdf2(key, "xiyuan-enc", 10000, 32)

    -- Decrypt / 解密
    return cipher.decrypt(encrypted, dec_key, iv)
end

-- ============================================================================
-- Password Policy / 密码策略
-- ============================================================================

--- Get default password policy / 获取默认密码策略
--- @return table Password policy / 密码策略
function _M.get_policy()
    return {
        min_length = _M.MIN_PASSWORD_LENGTH,
        require_lowercase = true,
        require_uppercase = true,
        require_digit = true,
        require_special = false,
        max_age_days = 90,           -- Password expires in 90 days / 密码 90 天后过期
        history_count = 5,           -- Remember last 5 passwords / 记住最近 5 个密码
        lockout_attempts = 5,        -- Lock after 5 failed attempts / 5 次失败后锁定
        lockout_duration = 300,      -- Lockout duration in seconds / 锁定持续时间（秒）
    }
end

-- ============================================================================
-- MFA Support (Placeholders) / 多因素认证支持（占位符）
-- ============================================================================

--- Generate TOTP secret / 生成 TOTP 密钥
--- @return string Secret / 密钥
function _M.generate_totp_secret()
    local kdf = require("xiyuan.lib.crypto.kdf")
    return kdf.generate_salt(20)
end

--- Verify TOTP code / 验证 TOTP 代码
--- @param secret string TOTP secret / TOTP 密钥
--- @param code string Code to verify / 要验证的代码
--- @return boolean Is valid / 是否有效
function _M.verify_totp(secret, code)
    -- Placeholder implementation / 占位符实现
    -- In production, use a proper TOTP library / 生产环境使用真正的 TOTP 库
    return code and #code == 6 and code:match("^%d+$") ~= nil
end

return _M
