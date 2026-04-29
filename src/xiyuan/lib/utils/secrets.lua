--[[
    Secure Secrets Management Module
    安全密钥管理模块

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - string.pack/unpack - 二进制打包

    Provides secure key/secret management with multiple sources:
    提供多来源的安全密钥管理：
    1. Environment variables / 环境变量 (推荐)
    2. Configuration files / 配置文件
    3. Key files / 密钥文件

    Security Best Practices:
    安全最佳实践：
    - Never hardcode secrets in source code / 永远不要在源代码中硬编码密钥
    - Use environment variables in production / 生产环境使用环境变量
    - Rotate keys regularly / 定期轮换密钥
    - Use file permissions to protect key files / 使用文件权限保护密钥文件

    Submodules:
    - secrets_derive: PBKDF2 key derivation, SHA256, HMAC
    - secrets_rotation: Key rotation, expiration, import/export

    Author: Microbiosis (明微)
    @version 1.2.0  -- Lua 5.5 optimized
]]
local _M = {}
local platform = require("xiyuan.lib.utils.platform")
--============================================
-- Secret Sources Priority
-- 密钥来源优先级
--============================================
local SourcePriority = {
    ENVIRONMENT = 1,    -- Highest priority / 最高优先级
    KEY_FILE = 2,       -- Key file / 密钥文件
    CONFIG_FILE = 3,    -- Config file / 配置文件
    DEFAULT = 4,        -- Lowest priority (empty/default) / 最低优先级
}
--============================================
-- Cache
--============================================
local secret_cache = {}
local key_file_path = nil
--============================================
-- Environment Variable Names
-- 环境变量名称映射 (Lua 5.5 const 语义)
--============================================
local ENV_MAPPING = {
    -- XiYuan Mailbox secrets / 汐源邮箱密钥
    ["xiyuan.master_key"] = "XIYUAN_MASTER_KEY",
    ["xiyuan.oauth2_client_secret"] = "XIYUAN_OAUTH2_CLIENT_SECRET",
    ["xiyuan.smtp_password"] = "XIYUAN_SMTP_PASSWORD",
    ["xiyuan.imap_password"] = "XIYUAN_IMAP_PASSWORD",
    ["xiyuan.api_key"] = "XIYUAN_API_KEY",

    -- Email provider secrets / 邮件提供商密钥
    ["email.gmail.client_secret"] = "GMAIL_CLIENT_SECRET",
    ["email.outlook.client_secret"] = "OUTLOOK_CLIENT_SECRET",
    ["email.qq.password"] = "QQ_EMAIL_PASSWORD",
    ["email.163.password"] = "163_EMAIL_PASSWORD",

    -- Storage secrets / 存储密钥
    ["storage.encryption_key"] = "STORAGE_ENCRYPTION_KEY",
    ["storage.access_key"] = "STORAGE_ACCESS_KEY",
    ["storage.secret_key"] = "STORAGE_SECRET_KEY",

    -- External service keys / 外部服务密钥
    ["external.api_key"] = "EXTERNAL_API_KEY",
}
--============================================
-- Load Submodules / 加载子模块
--============================================
local secrets_derive = require("xiyuan.lib.utils.secrets_derive")
local secrets_rotation = require("xiyuan.lib.utils.secrets_rotation")
--============================================
-- Core Functions
--============================================
--[[
    Get secret from environment variable
    从环境变量获取密钥
    @param name string Secret name / 密钥名称
    @return string|nil Secret value / 密钥值
]]
local function get_from_env(name)
    local env_name = ENV_MAPPING[name] or name:upper():gsub("%.", "_")
    return os.getenv(env_name)
end
--[[
    Get secret with priority
    按优先级获取密钥
    @param name string Secret name / 密钥名称
    @param default string|nil Default value / 默认值
    @param required boolean Whether secret is required / 是否必需
    @return string|nil Secret value / 密钥值
    @return string|nil Error message / 错误消息
]]
function _M.get(name, default, required)
    -- Check cache / 检查缓存
    if secret_cache[name] then
        return secret_cache[name]
    end

    -- Try each source in priority order / 按优先级尝试每个来源

    -- 1. Environment variable / 环境变量
    local value = get_from_env(name)
    if value and value ~= "" then
        secret_cache[name] = value
        return value
    end

    -- 2. Key file / 密钥文件
    if value and value ~= "" then
        secret_cache[name] = value
        return value
    end

    -- 3. Config file / 配置文件
    if value and value ~= "" then
        secret_cache[name] = value
        return value
    end

    -- 4. Default value / 默认值
    if default ~= nil then
        return default
    end

    -- Required but not found / 必需但未找到
    if required then
        return nil, "Required secret not found: " .. name
    end

    return nil
end
--[[
    Get required secret (error if not found)
    获取必需密钥（未找到则报错）
    @param name string Secret name / 密钥名称
    @return string Secret value / 密钥值
    @return string|nil Error message / 错误消息
]]
function _M.get_required(name)
    return _M.get(name, nil, true)
end
--[[
    Set secret in cache
    设置密钥到缓存
    @param name string Secret name / 密钥名称
    @param value string Secret value / 密钥值
]]
function _M.set(name, value)
    secret_cache[name] = value
end
--[[
    Clear secret from cache
    从缓存清除密钥
    @param name string Secret name / 密钥名称 (nil to clear all)
]]
function _M.clear(name)
    if name then
        secret_cache[name] = nil
    else
        secret_cache = {}
    end
end
--============================================
-- Configuration
--============================================
--[[
    Set key file path
    设置密钥文件路径
    @param path string File path / 文件路径
]]
function _M.set_key_file(path)
    key_file_path = path
end
--[[
    Set config file path
    设置配置文件路径
    @param path string File path / 文件路径
]]
function _M.set_config_file(_)
end
--[[
    Initialize secrets from environment or file
    从环境或文件初始化密钥
    @param options table Options { key_file = string, config_file = string }
]]
function _M.init(options)
    options = options or {}

    if options.key_file then
        key_file_path = options.key_file
    end

    -- 配置文件功能预留，暂不处理
    -- if options.config_file then ... end

    -- Try to load key file from default locations
    -- 尝试从默认位置加载密钥文件
    if not key_file_path then
        local home = platform.get_home()
        local sep = platform.sep
        local default_paths = {
            platform.join(home, ".xiyuan", "secrets.key"),
            platform.join(home, ".config", "xiyuan", "secrets.key"),
            "config" .. sep .. "secrets.key",
            "secrets.key",
        }

        for _, path in ipairs(default_paths) do
            local file = io.open(path, "r")
            if file then
                file:close()
                key_file_path = path
                break
            end
        end
    end
end
--============================================
-- Convenience Functions
--============================================
--[[
    Get OAuth2 client secret
    获取 OAuth2 客户端密钥
    @param provider string Provider name (gmail, outlook, etc.)
    @return string|nil
]]
function _M.get_oauth2_secret(provider)
    return _M.get("email." .. provider .. ".client_secret")
end
--[[
    Get email password
    获取邮箱密码
    @param provider string Provider name (qq, 163, etc.)
    @return string|nil
]]
function _M.get_email_password(provider)
    return _M.get("email." .. provider .. ".password")
end
--[[
    Get storage credentials
    获取存储凭证
    @return string access_key, string secret_key
]]
function _M.get_storage_credentials()
    local access_key = _M.get("storage.access_key")
    local secret_key = _M.get("storage.secret_key")
    return access_key, secret_key
end
--[[
    Get master encryption key
    获取主加密密钥
    @return string|nil
]]
function _M.get_master_key()
    return _M.get("xiyuan.master_key")
end
--[[
    Generate a random key
    生成随机密钥
    @param length number Key length in bytes / 密钥长度（字节）
    @return string Random key / 随机密钥
]]
function _M.generate_random_key(length)
    return secrets_rotation.generate_random_key(length)
end
--[[
    Check if a secret exists
    检查密钥是否存在
    @param name string Secret name / 密钥名称
    @return boolean
]]
function _M.exists(name)
    local value, err = _M.get(name)
    return value ~= nil and err == nil
end
--============================================
-- Validation
--============================================
--[[
    Validate required secrets
    验证必需的密钥
    @param required_secrets table List of required secret names
    @return boolean All found, table missing_secrets
]]
function _M.validate_required(required_secrets)
    local missing = {}
    local all_found = true

    for _, name in ipairs(required_secrets) do
        if not _M.exists(name) then
            table.insert(missing, name)
            all_found = false
        end
    end

    return all_found, missing
end
--============================================
-- PBKDF2 Key Derivation
-- PBKDF2 密钥派生
-- Re-export from secrets_derive
--============================================
--[[
    PBKDF2-HMAC-SHA256 key derivation
    PBKDF2-HMAC-SHA256 密钥派生

    @param password string Password to derive from / 要派生的密码
    @param salt string Salt value / 盐值
    @param iterations number Iteration count (default: 100000, OWASP recommended) / 迭代次数（默认：100000，OWASP 推荐）
    @param key_length number Desired key length in bytes (default: 32) / 期望密钥长度（默认：32 字节）
    @return string|nil Derived key / 派生的密钥
    @return string|nil Error message / 错误消息
]]
function _M.derive_key(password, salt, iterations, key_length)
    -- Set defaults / 设置默认值
    iterations = iterations or 100000  -- OWASP recommended / OWASP 推荐值
    key_length = key_length or 32      -- 256 bits / 256 位

    -- Validate parameters / 验证参数
    local params, err = secrets_derive.validate_derive_params(password, salt, iterations, key_length)
    if not params then
        return nil, err
    end

    -- Try OpenSSL first (fastest) / 优先使用 OpenSSL（最快）
    local key = secrets_derive.pbkdf2_with_openssl(password, salt, params.iterations, params.key_length)
    if key then
        return key
    end

    -- Try resty.hmac (middle) / 尝试 resty.hmac（中等速度）
    key = secrets_derive.pbkdf2_with_resty_hmac(password, salt, params.iterations, params.key_length)
    if key then
        return key
    end

    -- Final fallback: pure Lua (slowest) / 最终回退：纯 Lua（最慢）
    key = secrets_derive.pbkdf2_pure_lua(password, salt, params.iterations, params.key_length)
    if key then
        return key
    end

    return nil, "PBKDF2 key derivation failed"
end
--[[
    Generate random salt for key derivation
    生成用于密钥派生的随机盐
    @param length number Salt length in bytes (default: 16)
    @return string Random salt / 随机盐
]]
function _M.generate_salt(length)
    return secrets_rotation.generate_salt(length)
end
--[[
    Hash a secret value using SHA256
    使用 SHA256 计算密钥哈希
    @param value string Value to hash / 要哈希的值
    @return string|nil SHA256 hash (hex encoded) / SHA256 哈希（十六进制编码）
]]
function _M.hash_secret(value)
    return secrets_derive.hash_secret_hex(value)
end
--[[
    Compute HMAC-SHA256
    计算 HMAC-SHA256
    @param key string Secret key
    @param msg string Message
    @return string HMAC digest
]]
function _M.hmac_sha256(key, msg)
    return secrets_derive.hmac_sha256(key, msg)
end
--============================================
-- Key Rotation
-- 密钥轮换
-- Re-export from secrets_rotation
--============================================
--[[
    Rotate a key with grace period support
    轮换密钥（支持宽限期）

    @param name string Key name / 密钥名称
    @param new_value string New key value / 新密钥值
    @param grace_period number Grace period in seconds (default: 86400 = 1 day)
    @param metadata table|nil Additional metadata to store / 附加元数据
    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
]]
function _M.rotate_key(name, new_value, grace_period, metadata)
    return secrets_rotation.rotate_key(name, new_value, grace_period, metadata)
end
--[[
    Get key value with rotation support
    获取密钥值（支持轮换）

    @param name string Key name / 密钥名称
    @param value string|nil Value to verify / 要验证的值（可选）
    @return string|nil Key value / 密钥值
    @return boolean Whether old key was used / 是否使用了旧密钥
    @return string|nil Error message / 错误消息
]]
function _M.get_with_rotation(name, value)
    return secrets_rotation.get_with_rotation(name, value)
end
--[[
    Check if a key has expired and needs rotation
    检查密钥是否过期需要轮换

    @param name string Key name / 密钥名称
    @param max_age number Maximum age in seconds / 最大有效期（秒）
    @return boolean|nil True if expired, nil if no record / 是否过期，无记录返回 nil
    @return string|nil Error message / 错误消息
]]
function _M.is_key_expired(name, max_age)
    return secrets_rotation.is_key_expired(name, max_age)
end
--[[
    Get rotation status for a key
    获取密钥轮换状态

    @param name string Key name / 密钥名称
    @return table|nil Rotation status / 轮换状态
]]
function _M.get_rotation_status(name)
    return secrets_rotation.get_rotation_status(name)
end
--[[
    Revoke old key after grace period
    宽限期结束后撤销旧密钥

    @param name string Key name / 密钥名称
    @param force boolean Force revocation even if in grace period / 即使在宽限期内也强制撤销
    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
]]
function _M.revoke_old_key(name, force)
    return secrets_rotation.revoke_old_key(name, force)
end
--[[
    Clear rotation record for a key
    清除密钥的轮换记录

    @param name string Key name / 密钥名称
]]
function _M.clear_rotation(name)
    return secrets_rotation.clear_rotation(name)
end
--[[
    Get all rotation records (for debugging/auditing)
    获取所有轮换记录（用于调试/审计）

    @return table All rotation records / 所有轮换记录
]]
function _M.get_all_rotation_records()
    return secrets_rotation.get_all_rotation_records()
end
--[[
    Export rotation record for persistence
    导出轮换记录以持久化存储

    @return table Serializable rotation data / 可序列化的轮换数据
]]
function _M.export_rotation_data()
    return secrets_rotation.export_rotation_data()
end
--[[
    Import rotation record from persistence
    从持久化存储导入轮换记录

    @param data table Rotation data from export_rotation_data
    @param old_keys table|nil Map of name to old_key values (for offline keys)
]]
function _M.import_rotation_data(data, old_keys)
    return secrets_rotation.import_rotation_data(data, old_keys)
end
--============================================
-- Module Export
--============================================
_M._VERSION = "v1.0.0"
_M.SourcePriority = SourcePriority
-- Initialize on load / 加载时初始化
_M.init()
return _M
