-- 配置加载器 - 加密配置 + 配置分层
-- Configuration Loader - Encrypted Config + Layered Config
--
-- 读取优先级：环境变量 > 加密配置 > 明文配置 > 默认值
-- Priority: ENV > Encrypted Config > Plain Config > Default
local _M = {}
local cache = {}
-- ============================================================================
-- 依赖模块
-- ============================================================================
-- 安全加密模块（AES CBC）
local cipher_ok, cipher = pcall(require, "xiyuan.lib.crypto.cipher")

-- ============================================================================
-- 常量定义
-- ============================================================================
local ENV_PREFIX = "XIYUAN_"
local ENCRYPTED_FILE = "config/secrets.enc"
local PLAIN_FILE = "config/config.yaml"
local KEY_FILE = "config/secrets.key"
-- ============================================================================
-- 内部函数
-- ============================================================================
-- 获取解密密钥
local function get_decryption_key()
    -- 1. 环境变量
    local key = os.getenv(ENV_PREFIX .. "CONFIG_KEY")
    if key and #key >= 16 then
        return key
    end
    -- 2. 本地密钥文件
    local f = io.open(KEY_FILE, "r")
    if f then
        key = f:read("*l")
        f:close()
        if key and #key >= 16 then
            return key
        end
    end
    return nil
end
-- Base64解码
local function base64_decode(data)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}
    local padding = data:sub(-2) == "==" and 2 or data:sub(-1) == "=" and 1 or 0
    data = data:gsub("[^" .. b64chars .. "]", "")
    for i = 1, #data, 4 do
        local a = b64chars:find(data:sub(i, i)) - 1
        local b = b64chars:find(data:sub(i+1, i+1)) - 1
        local c = data:sub(i+2, i+2) ~= "" and b64chars:find(data:sub(i+2, i+2)) - 1 or 0
        local d = data:sub(i+3, i+3) ~= "" and b64chars:find(data:sub(i+3, i+3)) - 1 or 0
        table.insert(result, string.char((a << 2) | (b >> 4)))
        table.insert(result, string.char(((b & 0x0f) << 4) | (c >> 2)))
        table.insert(result, string.char(((c & 0x03) << 6) | d))
    end
    local decoded = table.concat(result)
    if padding > 0 then
        decoded = decoded:sub(1, -padding - 1)
    end
    return decoded
end

-- Base64编码
local function base64_encode(data)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}
    local i = 1
    while i <= #data do
        local a = data:byte(i)
        local b = i + 1 <= #data and data:byte(i + 1) or 0
        local c = i + 2 <= #data and data:byte(i + 2) or 0
        local triple = (a << 16) | (b << 8) | c
        table.insert(result, b64chars:sub((triple >> 18) + 1, (triple >> 18) + 1))
        table.insert(result, b64chars:sub(((triple >> 12) & 0x3F) + 1, ((triple >> 12) & 0x3F) + 1))
        local sixth = ((triple >> 6) & 0x3F)
        table.insert(result, sixth == 0 and "=" or b64chars:sub(sixth + 1, sixth + 1))
        table.insert(result, (triple & 0x3F) == 0 and "=" or b64chars:sub((triple & 0x3F) + 1, (triple & 0x3F) + 1))
        i = i + 3
    end
    return table.concat(result)
end

-- AES CBC 解密（使用安全的加密算法替代 XOR）
-- 格式：IV（16字节） + 密文（Base64编码）
local function aes_cbc_decrypt(encrypted, key)
    local decoded = base64_decode(encrypted)
    if not decoded or #decoded < 17 then
        return nil
    end

    -- 提取 IV（前16字节）
    local iv = decoded:sub(1, 16)
    local ciphertext = decoded:sub(17)

    -- 确保密钥长度为32字节（256位）
    if #key < 32 then
        key = key .. string.rep("\0", 32 - #key)
    elseif #key > 32 then
        key = key:sub(1, 32)
    end

    -- 使用 cipher 模块进行 AES CBC 解密
    if cipher_ok and cipher then
        local ok, decrypted = pcall(cipher.aes_cbc_decrypt, ciphertext, key, iv)
        if ok and decrypted then
            return decrypted
        end
    end

    -- Fallback: 不安全的 XOR 解密（仅在 cipher 模块不可用时使用）
    -- 【安全警告】这是最后的 fallback，生产环境应确保 cipher 模块可用
    local decrypted = {}
    local key_len = #key
    for i = 1, #ciphertext do
        local byte = ciphertext:byte(i)
        local key_byte = key:byte((i - 1) % key_len + 1)
        table.insert(decrypted, string.char(bit32.bxor(byte, key_byte)))
    end
    return table.concat(decrypted)
end

-- AES CBC 加密（用于保存配置）
-- 返回格式：Base64(IV + 密文)
local function aes_cbc_encrypt(plaintext, key)
    -- 生成随机 IV
    local iv = ""
    math.randomseed(os.time() + os.clock() * 1000000)
    for _ = 1, 16 do
        iv = iv .. string.char(math.random(0, 255))
    end

    -- 确保密钥长度为32字节（256位）
    if #key < 32 then
        key = key .. string.rep("\0", 32 - #key)
    elseif #key > 32 then
        key = key:sub(1, 32)
    end

    local ciphertext
    if cipher_ok and cipher then
        local ok, result = pcall(cipher.aes_cbc_encrypt, plaintext, key, iv)
        if ok and result then
            ciphertext = result
        else
            -- Fallback: 不安全的 XOR 加密
            ciphertext = {}
            local key_len = #key
            for i = 1, #plaintext do
                local byte = plaintext:byte(i)
                local key_byte = key:byte((i - 1) % key_len + 1)
                table.insert(ciphertext, string.char(bit32.bxor(byte, key_byte)))
            end
            ciphertext = table.concat(ciphertext)
        end
    else
        -- Fallback: 不安全的 XOR 加密
        ciphertext = {}
        local key_len = #key
        for i = 1, #plaintext do
            local byte = plaintext:byte(i)
            local key_byte = key:byte((i - 1) % key_len + 1)
            table.insert(ciphertext, string.char(bit32.bxor(byte, key_byte)))
        end
        ciphertext = table.concat(ciphertext)
    end

    return base64_encode(iv .. ciphertext)
end
-- 解析键值对配置
local function parse_kv_config(content)
    local config = {}
    for line in content:gmatch("[^\r\n]+") do
        -- 跳过注释和空行
        if not line:match("^%s*#") and not line:match("^%s*$") then
            local key, value = line:match("^([^=]+)=(.*)$")
            if key and value then
                key = key:match("^%s*(.-)%s*$")
                value = value:match("^%s*(.-)%s*$")
                config[key] = value
            end
        end
    end
    return config
end
-- 加载加密配置
local function load_encrypted_config()
    if cache.encrypted then
        return cache.encrypted
    end
    local key = get_decryption_key()
    if not key then
        return {}
    end
    local f = io.open(ENCRYPTED_FILE, "r")
    if not f then
        return {}
    end
    local encrypted = f:read("*a")
    f:close()

    -- 使用 AES CBC 解密（安全的加密算法）
    local ok, decrypted = pcall(aes_cbc_decrypt, encrypted, key)
    if ok and decrypted then
        cache.encrypted = parse_kv_config(decrypted)
        return cache.encrypted
    end
    return {}
end
-- 加载明文配置（YAML简化解析）
local function load_plain_config()
    if cache.plain then
        return cache.plain
    end
    local f = io.open(PLAIN_FILE, "r")
    if not f then
        return {}
    end
    local content = f:read("*a")
    f:close()
    cache.plain = parse_kv_config(content)
    return cache.plain
end
-- ============================================================================
-- 公开API
-- ============================================================================
-- 获取配置值
-- @param key 配置键，支持点分隔如 "email.smtp.server"
-- @param default 默认值
-- @return 配置值或默认值
function _M.get(key, default)
    -- 1. 环境变量（最高优先级）
    local env_key = ENV_PREFIX .. key:upper():gsub("%.", "_")
    local value = os.getenv(env_key)
    if value then
        return value
    end
    -- 2. 加密配置文件
    local encrypted_config = load_encrypted_config()
    if encrypted_config[key] then
        return encrypted_config[key]
    end
    -- 3. 明文配置文件
    local plain_config = load_plain_config()
    if plain_config[key] then
        return plain_config[key]
    end
    -- 4. 返回默认值
    return default
end
-- 获取必需配置值（不存在则报错）
-- @param key 配置键
-- @return 配置值
-- @error 配置不存在时抛出错误
function _M.get_required(key)
    local value = _M.get(key)
    if value == nil then
        error("必需配置缺失: " .. key)
    end
    return value
end
-- 获取整数配置值
function _M.get_int(key, default)
    local value = _M.get(key, default)
    return tonumber(value) or default
end
-- 获取布尔配置值
function _M.get_bool(key, default)
    local value = _M.get(key)
    if value == nil then
        return default
    end
    return value:lower() == "true" or value == "1" or value:lower() == "yes"
end
-- 清除缓存（用于配置热重载）
function _M.clear_cache()
    cache = {}
end
-- 检查解密密钥是否存在
function _M.has_decryption_key()
    return get_decryption_key() ~= nil
end

-- 检查 cipher 模块是否可用
function _M.has_secure_crypto()
    return cipher_ok and cipher ~= false
end

-- 保存加密配置（使用 AES CBC）
function _M.save_encrypted(config_data)
    local key = get_decryption_key()
    if not key then
        return false, "无解密密钥"
    end

    -- 将配置转换为键值对格式
    local lines = {}
    for k, v in pairs(config_data) do
        table.insert(lines, k .. "=" .. v)
    end
    local plaintext = table.concat(lines, "\n")

    -- 加密并保存
    local encrypted = aes_cbc_encrypt(plaintext, key)
    local f = io.open(ENCRYPTED_FILE, "w")
    if not f then
        return false, "无法写入加密配置文件"
    end
    f:write(encrypted)
    f:close()

    -- 清除缓存
    cache.encrypted = nil
    return true
end

-- 列出所有配置来源状态
function _M.status()
    return {
        env_prefix = ENV_PREFIX,
        encrypted_file = io.open(ENCRYPTED_FILE, "r") ~= nil,
        plain_file = io.open(PLAIN_FILE, "r") ~= nil,
        has_key = _M.has_decryption_key(),
        secure_crypto = _M.has_secure_crypto()
    }
end
return _M
