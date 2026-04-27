--[[
    Secrets - Key Rotation Module
    安全密钥管理 - 密钥轮换模块

    密钥轮换、过期检查、导入导出功能

    Author: Microbiosis (明微)
]]
local _M = {}
--[[
    Key rotation records
    密钥轮换记录表

    Structure:
    结构：
    {
        [name] = {
            current = string,           -- Current key / 当前密钥
            old_hash = string,           -- SHA256 hash of old key / 旧密钥的 SHA256 哈希
            old_key = string,            -- Old key (for grace period) / 旧密钥（用于宽限期）
            rotated_at = number,         -- Rotation timestamp / 轮换时间戳
            grace_end = number,          -- Grace period end timestamp / 宽限期结束时间戳
            metadata = table             -- Additional metadata / 附加元数据
        }
    }
]]
local key_rotation_records = {}
-- Get secrets_derive for hash functions
local secrets_derive = require("xiyuan.lib.utils.secrets_derive")
--[[
    Generate random salt for key derivation
    生成用于密钥派生的随机盐

    @param length number Salt length in bytes (default: 16)
    @return string Random salt / 随机盐
]]
function _M.generate_salt(length)
    length = length or 16
    return _M.generate_random_key(length)
end
--[[
    Generate a random key
    生成随机密钥
    @param length number Key length in bytes / 密钥长度（字节）
    @return string Random key / 随机密钥
]]
function _M.generate_random_key(length)
    length = length or 32

    -- Try OpenSSL first / 优先使用 OpenSSL
    local ok, openssl = pcall(require, "openssl")
    if ok and openssl and openssl.rand then
        return openssl.rand.bytes(length)
    end

    -- Fallback to math.random / 回退到 math.random
    local key = {}
    math.randomseed(os.time())
    for i = 1, length do
        key[i] = string.char(math.random(0, 255))
    end
    return table.concat(key)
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
    if not name or name == "" then
        return false, "Key name is required"
    end
    if not new_value or new_value == "" then
        return false, "New value is required"
    end

    grace_period = grace_period or 86400  -- Default: 1 day / 默认：1天
    local now = os.time()

    local record = key_rotation_records[name]

    -- Store old key info if exists / 如果存在则存储旧密钥信息
    if record and record.current then
        record.old_hash = _M.hash_secret(record.current)
        record.old_key = record.current
    else
        -- Initialize new record / 初始化新记录
        record = {
            old_hash = nil,
            old_key = nil,
            metadata = {}
        }
    end

    -- Update record with new key / 用新密钥更新记录
    record.current = new_value
    record.rotated_at = now
    record.grace_end = now + grace_period
    record.metadata = metadata or {}

    key_rotation_records[name] = record

    return true
end
--[[
    Get key value with rotation support
    获取密钥值（支持轮换）

    During grace period, this function accepts both old and new keys.
    If the provided value matches either, returns the current key.
    在宽限期内，此函数同时接受旧密钥和新密钥。
    如果提供的值匹配其中之一，返回当前密钥。

    @param name string Key name / 密钥名称
    @param value string|nil Value to verify / 要验证的值（可选）
    @return string|nil Key value / 密钥值
    @return boolean Whether old key was used / 是否使用了旧密钥
    @return string|nil Error message / 错误消息
]]
function _M.get_with_rotation(name, value)
    local record = key_rotation_records[name]

    if not record then
        -- No rotation record, use normal get / 没有轮换记录，使用普通获取
        return nil, false, "No rotation record"
    end

    local current = record.current
    if not current then
        return nil, false, "No current key"
    end

    -- If no value provided, return current / 如果没有提供值，返回当前值
    if not value then
        return current, false
    end

    local now = os.time()

    -- Check if value matches current key / 检查值是否匹配当前密钥
    if value == current then
        return current, false
    end

    -- Check grace period / 检查宽限期
    if now <= record.grace_end then
        -- Check if value matches old key / 检查值是否匹配旧密钥
        if record.old_key and value == record.old_key then
            return current, true  -- Return current, but flag as old / 返回当前密钥，但标记为旧密钥
        end
    end

    -- Value doesn't match / 值不匹配
    return nil, false, "Value does not match current or valid old key"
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
    if not name then
        return nil, "Key name is required"
    end

    local record = key_rotation_records[name]

    if not record or not record.rotated_at then
        -- No rotation record, check if key has max_age constraint
        -- 没有轮换记录，检查密钥是否有 max_age 约束
        return nil
    end

    if not max_age or max_age <= 0 then
        return false  -- No max_age constraint / 没有最大有效期约束
    end

    local now = os.time()
    local age = now - record.rotated_at

    return age >= max_age, nil
end
--[[
    Get rotation status for a key
    获取密钥轮换状态

    @param name string Key name / 密钥名称
    @return table|nil Rotation status / 轮换状态
]]
function _M.get_rotation_status(name)
    local record = key_rotation_records[name]

    if not record then
        return nil
    end

    local now = os.time()
    local status = {
        has_current = record.current ~= nil,
        has_old = record.old_key ~= nil,
        rotated_at = record.rotated_at,
        grace_end = record.grace_end,
        in_grace_period = record.grace_end and now <= record.grace_end,
        time_until_grace_end = record.grace_end and (record.grace_end - now) or nil,
        metadata = record.metadata
    }

    return status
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
    local record = key_rotation_records[name]

    if not record then
        return false, "No rotation record found"
    end

    if not force then
        local now = os.time()
        if record.grace_end and now < record.grace_end then
            return false, "Still in grace period"
        end
    end

    record.old_key = nil
    record.old_hash = nil

    return true
end
--[[
    Clear rotation record for a key
    清除密钥的轮换记录

    @param name string Key name / 密钥名称
]]
function _M.clear_rotation(name)
    if name then
        key_rotation_records[name] = nil
    end
end
--[[
    Get all rotation records (for debugging/auditing)
    获取所有轮换记录（用于调试/审计）

    @return table All rotation records / 所有轮换记录
]]
function _M.get_all_rotation_records()
    return key_rotation_records
end
--[[
    Export rotation record for persistence
    导出轮换记录以持久化存储

    @return table Serializable rotation data / 可序列化的轮换数据
]]
function _M.export_rotation_data()
    local export = {}
    for name, record in pairs(key_rotation_records) do
        export[name] = {
            current = record.current,
            old_hash = record.old_hash,
            -- old_key is intentionally excluded for security
            -- old_key 为安全起见故意排除
            rotated_at = record.rotated_at,
            grace_end = record.grace_end,
            metadata = record.metadata
        }
    end
    return export
end
--[[
    Import rotation record from persistence
    从持久化存储导入轮换记录

    @param data table Rotation data from export_rotation_data
    @param old_keys table|nil Map of name to old_key values (for offline keys)
]]
function _M.import_rotation_data(data, old_keys)
    if not data then return end

    for name, record in pairs(data) do
        local import_record = {
            current = record.current,
            old_hash = record.old_hash,
            old_key = nil,
            rotated_at = record.rotated_at,
            grace_end = record.grace_end,
            metadata = record.metadata or {}
        }

        -- Restore old key if provided / 如果提供了旧密钥则恢复
        if old_keys and old_keys[name] then
            import_record.old_key = old_keys[name]
        end

        key_rotation_records[name] = import_record
    end
end
return _M
