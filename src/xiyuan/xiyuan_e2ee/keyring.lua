--[[
  xiyuan_e2ee/keyring - PGP 密钥环管理

  管理公钥环和私钥环，支持导入、导出、搜索密钥
]]

local M = {}

-- 依赖
local xiyuan_crypto = require("xiyuan_crypto")
local xiyuan_e2ee_key = require("xiyuan_e2ee.key")

-- 密钥环存储路径
local KEYRING_PATH = {
    PUBLIC = "pubring.gpg",
    PRIVATE = "secring.gpg",
    TRUST = "trustdb.gpg",
}

-- 信任级别
local TRUST_LEVEL = {
    UNKNOWN = 0,       -- 未知
    NONE = 1,          -- 不信任
    MARGINAL = 2,      -- 边缘信任
    FULL = 3,          -- 完全信任
    ULTIMATE = 4,      -- 最终信任（仅本地）
}

-- 公钥环
local PublicKeyring = {}
PublicKeyring.__index = PublicKeyring

function PublicKeyring.new(path)
    local self = setmetatable({}, PublicKeyring)
    self.path = path or KEYRING_PATH.PUBLIC
    self.keys = {}       -- key_id -> SecretKey
    self.subkeys = {}    -- key_id -> SubKey
    self.user_ids = {}   -- key_id -> {email -> UserID}
    return self
end

function PublicKeyring:add_key(key)
    self.keys[key.key_id] = key

    -- 索引用户 ID
    for _, uid in ipairs(key.user_id or {}) do
        if uid.email then
            if not self.user_ids[key.key_id] then
                self.user_ids[key.key_id] = {}
            end
            self.user_ids[key.key_id][uid.email:lower()] = uid
        end
    end

    -- 索引子密钥
    for _, sub in ipairs(key.subkeys or {}) do
        self.subkeys[sub.key_id] = sub
    end
end

function PublicKeyring:remove_key(key_id)
    self.keys[key_id] = nil
    self.user_ids[key_id] = nil
end

function PublicKeyring:get_key(key_id)
    return self.keys[key_id]
end

function PublicKeyring:find_by_key_id(key_id_pattern)
    local results = {}
    for kid, key in pairs(self.keys) do
        if kid:match(key_id_pattern) then
            table.insert(results, key)
        end
    end
    return results
end

function PublicKeyring:find_by_email(email)
    local results = {}
    local normalized_email = email:lower()

    for kid, emails in pairs(self.user_ids) do
        for e, uid in pairs(emails) do
            if e == normalized_email or e:match(email:lower()) then
                table.insert(results, self.keys[kid])
                break
            end
        end
    end
    return results
end

function PublicKeyring:find_by_name(name)
    local results = {}
    local normalized_name = name:lower()

    for _, key in pairs(self.keys) do
        for _, uid in ipairs(key.user_id or {}) do
            if uid.name and uid.name:lower():match(normalized_name) then
                table.insert(results, key)
                break
            end
        end
    end
    return results
end

function PublicKeyring:count()
    local count = 0
    for _ in pairs(self.keys) do
        count = count + 1
    end
    return count
end

function PublicKeyring:list()
    local list = {}
    for _, key in pairs(self.keys) do
        table.insert(list, key)
    end
    table.sort(list, function(a, b) return a.created > b.created end)
    return list
end

-- 私钥环
local SecretKeyring = {}
SecretKeyring.__index = SecretKeyring

function SecretKeyring.new(path)
    local self = setmetatable({}, SecretKeyring)
    self.path = path or KEYRING_PATH.PRIVATE
    self.keys = {}  -- key_id -> SecretKey
    self.passphrases = {}  -- key_id -> passphrase (内存中，不持久化)
    return self
end

function SecretKeyring:add_key(key, passphrase)
    self.keys[key.key_id] = key
    if passphrase then
        self.passphrases[key.key_id] = passphrase
    end
end

function SecretKeyring:remove_key(key_id)
    self.keys[key_id] = nil
    self.passphrases[key_id] = nil
end

function SecretKeyring:get_key(key_id)
    return self.keys[key_id]
end

function SecretKeyring:has_passphrase(key_id)
    return self.passphrases[key_id] ~= nil
end

function SecretKeyring:set_passphrase(key_id, passphrase)
    self.passphrases[key_id] = passphrase
end

function SecretKeyring:get_passphrase(key_id)
    return self.passphrases[key_id]
end

function SecretKeyring:is_locked(key_id)
    local key = self.keys[key_id]
    if not key then return true end
    return key.private_key.encrypted == true
end

function SecretKeyring:unlock(key_id, passphrase)
    local key = self.keys[key_id]
    if not key then return false, "Key not found" end

    -- 解密私钥
    local ok, decrypted = pcall(function()
        return xiyuan_e2ee_key.decrypt_private_key(key.private_key, passphrase)
    end)

    if ok then
        key.private_key = decrypted
        key.private_key.encrypted = false
        self.passphrases[key_id] = passphrase
        return true
    end

    return false, "Invalid passphrase"
end

function SecretKeyring:lock(key_id)
    local key = self.keys[key_id]
    if not key then return false, "Key not found" end
    key.private_key.encrypted = true
    return true
end

function SecretKeyring:count()
    local count = 0
    for _ in pairs(self.keys) do
        count = count + 1
    end
    return count
end

function SecretKeyring:list()
    local list = {}
    for _, key in pairs(self.keys) do
        table.insert(list, key)
    end
    table.sort(list, function(a, b) return a.created > b.created end)
    return list
end

-- 信任数据库
local TrustDB = {}
TrustDB.__index = TrustDB

function TrustDB.new(path)
    local self = setmetatable({}, TrustDB)
    self.path = path or KEYRING_PATH.TRUST
    self.trust = {}  -- key_id -> trust_level
    self.validity = {}  -- key_id -> validity_level
    self.owners_trust = {}  -- signing_key_id -> trusted_signing_key_id -> trust_level
    return self
end

function TrustDB:set_trust(key_id, level)
    self.trust[key_id] = level
end

function TrustDB:get_trust(key_id)
    return self.trust[key_id] or TRUST_LEVEL.UNKNOWN
end

function TrustDB:set_validity(key_id, validity)
    self.validity[key_id] = validity
end

function TrustDB:get_validity(key_id)
    return self.validity[key_id] or TRUST_LEVEL.UNKNOWN
end

function TrustDB:set_owner_trust(signing_key_id, trusted_key_id, level)
    if not self.owners_trust[signing_key_id] then
        self.owners_trust[signing_key_id] = {}
    end
    self.owners_trust[signing_key_id][trusted_key_id] = level
end

function TrustDB:get_owner_trust(signing_key_id, trusted_key_id)
    if self.owners_trust[signing_key_id] then
        return self.owners_trust[signing_key_id][trusted_key_id] or TRUST_LEVEL.UNKNOWN
    end
    return TRUST_LEVEL.UNKNOWN
end

-- 完整密钥环管理器
local KeyringManager = {}
KeyringManager.__index = KeyringManager

function KeyringManager.new(base_path)
    local self = setmetatable({}, KeyringManager)
    self.base_path = base_path or os.getenv("HOME") .. "/.config/xiyuan/gnupg"
    self.public = PublicKeyring.new(self.base_path .. "/" .. KEYRING_PATH.PUBLIC)
    self.secret = SecretKeyring.new(self.base_path .. "/" .. KEYRING_PATH.PRIVATE)
    self.trust = TrustDB.new(self.base_path .. "/" .. KEYRING_PATH.TRUST)
    return self
end

function KeyringManager.init(base_path)
    local manager = KeyringManager.new(base_path)
    manager:ensure_directory()
    return manager
end

function KeyringManager:ensure_directory()
    -- 确保目录存在
    local lfs = require("lfs")
    lfs.mkdir(self.base_path)
end

function KeyringManager:import(data, armor, password)
    -- 解析数据
    if armor then
        local ok, decoded = pcall(xiyuan_e2ee_key.decode_armor, data)
        if not ok then
            return nil, "Failed to decode armor: " .. tostring(decoded)
        end
        data = decoded
    end

    -- 检测密钥类型
    local key = xiyuan_e2ee_key.KeyPair.new()

    if armor:match("PUBLIC KEY") then
        -- 公钥
        local ok, parsed = pcall(xiyuan_e2ee_key.parse_public_key, data)
        if ok then
            self.public:add_key(parsed)
            self:save_public()
            return parsed
        end
    elseif armor:match("PRIVATE KEY") then
        -- 私钥
        -- 需要进一步解析
        if password then
            self.secret:add_key(key, password)
        end
        self:save_secret()
        return key
    end

    return nil, "Unknown key type"
end

function KeyringManager:export(key_id, armor)
    local key = self.public:get_key(key_id) or self.secret:get_key(key_id)
    if not key then
        return nil, "Key not found"
    end

    if armor then
        return xiyuan_e2ee_key.export_public_key(key)
    else
        return key
    end
end

function KeyringManager:export_secret(key_id, armor, password)
    local key = self.secret:get_key(key_id)
    if not key then
        return nil, "Secret key not found"
    end

    -- TODO: 导出私钥实现
    return nil, "Not implemented"
end

function KeyringManager:delete(key_id)
    local deleted = false

    if self.public:get_key(key_id) then
        self.public:remove_key(key_id)
        self:save_public()
        deleted = true
    end

    if self.secret:get_key(key_id) then
        self.secret:remove_key(key_id)
        self:save_secret()
        deleted = true
    end

    if deleted then
        self.trust:set_trust(key_id, nil)
        self.trust:set_validity(key_id, nil)
        self:save_trust()
    end

    return deleted
end

function KeyringManager:generate(options)
    local key = xiyuan_e2ee_key.generate(options)
    if key then
        self.secret:add_key(key, options.passphrase)
        -- 复制公钥部分到公钥环
        local public_key = setmetatable({}, xiyuan_e2ee_key.SecretKey)
        for k, v in pairs(key) do
            public_key[k] = v
        end
        public_key.private_key = nil
        self.public:add_key(public_key)

        self:save_public()
        self:save_secret()
        return key
    end
    return nil, "Key generation failed"
end

function KeyringManager:lookup(email)
    return self.public:find_by_email(email)
end

function KeyringManager:list_public()
    return self.public:list()
end

function KeyringManager:list_secret()
    return self.secret:list()
end

function KeyringManager:save_public()
    -- 保存公钥环到文件
    -- TODO: 实现实际的文件保存
end

function KeyringManager:save_secret()
    -- 保存私钥环到文件
    -- TODO: 实现实际的文件保存
end

function KeyringManager:save_trust()
    -- 保存信任数据库到文件
    -- TODO: 实现实际的文件保存
end

function KeyringManager:load_public()
    -- 从文件加载公钥环
    -- TODO: 实现实际的文件加载
end

function KeyringManager:load_secret()
    -- 从文件加载私钥环
    -- TODO: 实现实际的文件加载
end

function KeyringManager:load_trust()
    -- 从文件加载信任数据库
    -- TODO: 实现实际的文件加载
end

-- 导出
M.KeyringManager = KeyringManager
M.PublicKeyring = PublicKeyring
M.SecretKeyring = SecretKeyring
M.TrustDB = TrustDB
M.TRUST_LEVEL = TRUST_LEVEL

return M
