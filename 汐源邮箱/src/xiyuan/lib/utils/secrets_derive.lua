--[[
    Secrets - Key Derivation Module
    安全密钥管理 - 密钥派生模块

    PBKDF2密钥派生、SHA256哈希、HMAC实现

    Author: Microbiosis (明微)
]]
local _M = {}
--[[
    Validate parameters for key derivation
    验证密钥派生参数

    @param password string Password to derive from / 要派生的密码
    @param salt string Salt value / 盐值
    @param iterations number Iteration count / 迭代次数
    @param key_length number Desired key length / 期望密钥长度
    @return table|nil Validated params / 验证后的参数
    @return string|nil Error message / 错误消息
]]
--[[
    Pure Lua SHA256 implementation (fallback)
    纯 Lua SHA256 实现（回退方案）

    @param data string Data to hash / 要哈希的数据
    @return string SHA256 hash / SHA256 哈希
]]
local function sha256_fallback(data)
    -- SHA256 initial hash values / SHA256 初始哈希值
    local h0, h1, h2, h3, h4, h5, h6, h7 =
        0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
        0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19

    -- Right rotate function / 右旋转函数
    local function rot_right(n, s)
        return ((n >> s) | ((n << (32 - s)) & 0xFFFFFFFF)) & 0xFFFFFFFF
    end

    -- Pad message to 64-byte blocks / 填充消息为64字节块
    local msg = data
    local len = #msg * 8
    msg = msg .. string.char(0x80)
    while (#msg % 64) ~= 56 do
        msg = msg .. string.char(0)
    end
    msg = msg .. string.pack(">I8", len)

    -- SHA256 round constants / SHA256 轮常量
    local k = {
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9dc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
    }

    -- SHA256 helper functions / SHA256 辅助函数
    local function ch(x, y, z) return (x & y) ~ (~x & z) end
    local function maj(x, y, z) return (x & y) ~ (x & z) ~ (y & z) end
    local function sum0(x) return rot_right(x, 2) ~ rot_right(x, 13) ~ rot_right(x, 22) end
    local function sum1(x) return rot_right(x, 6) ~ rot_right(x, 11) ~ rot_right(x, 25) end
    local function ep0(x) return rot_right(x, 7) ~ rot_right(x, 18) ~ (x >> 3) end
    local function ep1(x) return rot_right(x, 17) ~ rot_right(x, 19) ~ (x >> 10) end

    -- Process each 64-byte block / 处理每个64字节块
    for i = 1, #msg, 64 do
        local w = {}
        local chunk = msg:sub(i, i + 63)

        -- Unpack first 16 words / 解包前16个字
        for j = 0, 15 do
            w[j] = string.unpack(">I4", chunk, j * 4 + 1)
        end

        -- Extend to 64 words / 扩展到64个字
        for j = 16, 63 do
            local s0 = ep1(w[j-2]) + w[j-7] + ep0(w[j-15]) + w[j-16]
            w[j] = (s0 & 0xFFFFFFFF)
        end

        -- Initialize working variables / 初始化工作变量
        local a, b, c, d, e, f, g, h = h0, h1, h2, h3, h4, h5, h6, h7

        -- 64 rounds of compression / 64轮压缩
        for j = 0, 63 do
            local S1 = sum1(e)
            local ch_val = ch(e, f, g)
            local temp1 = (h + S1 + ch_val + k[j+1] + w[j]) & 0xFFFFFFFF
            local S0 = sum0(a)
            local maj_val = maj(a, b, c)
            local temp2 = (S0 + maj_val) & 0xFFFFFFFF

            h, g, f, e, d, c, b, a =
                g, f, e, (d + temp1) & 0xFFFFFFFF,
                c, b, a, (temp1 + temp2) & 0xFFFFFFFF
        end

        -- Add compressed chunk to current hash / 将压缩块添加到当前哈希
        h0 = (h0 + a) & 0xFFFFFFFF
        h1 = (h1 + b) & 0xFFFFFFFF
        h2 = (h2 + c) & 0xFFFFFFFF
        h3 = (h3 + d) & 0xFFFFFFFF
        h4 = (h4 + e) & 0xFFFFFFFF
        h5 = (h5 + f) & 0xFFFFFFFF
        h6 = (h6 + g) & 0xFFFFFFFF
        h7 = (h7 + h) & 0xFFFFFFFF
    end

    -- Return final hash as bytes / 返回最终哈希为字节
    return string.pack(">I4I4I4I4I4I4I4I4", h0, h1, h2, h3, h4, h5, h6, h7)
end
--[[
    Get SHA256 function (try OpenSSL first, fallback to pure Lua)
    获取 SHA256 函数（优先使用 OpenSSL，回退到纯 Lua）

    @return function SHA256 function / SHA256 函数
]]
local function get_sha256()
    -- Try OpenSSL first / 优先使用 OpenSSL
    local ok, openssl = pcall(require, "openssl")
    if ok and openssl and openssl.digest then
        return function(data)
            local digest = openssl.digest.new("sha256")
            digest:update(data)
            return digest:final()
        end
    end
    -- Fallback to pure Lua / 回退到纯 Lua
    return sha256_fallback
end
--[[
    HMAC-SHA256 implementation
    HMAC-SHA256 实现

    @param key string Secret key / 密钥
    @param msg string Message to authenticate / 要认证的消息
    @param sha256_fn function SHA256 function to use / 要使用的 SHA256 函数
    @return string HMAC-SHA256 digest / HMAC-SHA256 摘要
]]
local function hmac_sha256(key, msg, sha256_fn)
    local block_size = 64

    -- Normalize key length / 标准化密钥长度
    if #key > block_size then
        key = sha256_fn(key)
    end
    if #key < block_size then
        key = key .. string.rep("\0", block_size - #key)
    end

    -- Generate ipad and opad / 生成 ipad 和 opad
    local ipad = ""
    local opad = ""
    for i = 1, block_size do
        local b = string.byte(key, i)
        ipad = ipad .. string.char(b ~ 0x36)
        opad = opad .. string.char(b ~ 0x5c)
    end

    -- Compute HMAC / 计算 HMAC
    local inner = sha256_fn(ipad .. msg)
    return sha256_fn(opad .. inner)
end
--[[
    Compute PBKDF2 using OpenSSL (fast path)
    使用 OpenSSL 计算 PBKDF2（快速路径）

    @param password string Password / 密码
    @param salt string Salt value / 盐值
    @param iterations number Iteration count / 迭代次数
    @param key_length number Key length / 密钥长度
    @return string|nil Derived key / 派生的密钥
    @return string|nil Error message / 错误消息
]]
function _M.pbkdf2_with_openssl(password, salt, iterations, key_length)
    local ok, openssl = pcall(require, "openssl")
    if not (ok and openssl and openssl.pbkdf2) then
        return nil, "OpenSSL not available"
    end

    local key, err = openssl.pbkdf2(password, salt, iterations, key_length, "sha256")
    if key then
        return key
    end
    return nil, err
end
--[[
    Compute PBKDF2 using resty.hmac (middle path)
    使用 resty.hmac 计算 PBKDF2（中间路径）

    @param password string Password / 密码
    @param salt string Salt value / 盐值
    @param iterations number Iteration count / 迭代次数
    @param key_length number Key length / 密钥长度
    @return string|nil Derived key / 派生的密钥
]]
function _M.pbkdf2_with_resty_hmac(password, salt, iterations, key_length)
    local ok_hmac, hmac = pcall(require, "resty.hmac")
    if not (ok_hmac and hmac) then
        return nil
    end

    local sha256_fn = get_sha256()
    local derived_key = ""
    local output_size = 32  -- SHA256 output size / SHA256 输出大小
    local block_count = math.ceil(key_length / output_size)

    -- Process each block / 处理每个块
    for block = 1, block_count do
        -- Salt || INT(i) / 盐值 || 块索引
        local salt_block = salt .. string.pack(">I4", block)

        -- U1 = HMAC(password, salt || INT(i)) / 第一次 HMAC
        local u = hmac_sha256(password, salt_block, sha256_fn)
        local result = u

        -- Subsequent iterations / 后续迭代
        for _ = 2, iterations do
            u = hmac_sha256(password, u, sha256_fn)
            -- XOR with previous result / 与之前结果异或
            local xr = {}
            for k = 1, output_size do
                local b1 = string.byte(result, k)
                local b2 = string.byte(u, k) or 0
                xr[k] = string.char(b1 ~ b2)
            end
            result = table.concat(xr)
        end

        derived_key = derived_key .. result
    end

    return derived_key:sub(1, key_length)
end
--[[
    Compute PBKDF2 using pure Lua (slowest fallback)
    使用纯 Lua 计算 PBKDF2（最慢的回退方案）

    @param password string Password / 密码
    @param salt string Salt value / 盐值
    @param iterations number Iteration count / 迭代次数
    @param key_length number Key length / 密钥长度
    @return string|nil Derived key / 派生的密钥
]]
function _M.pbkdf2_pure_lua(password, salt, iterations, key_length)
    local sha256_fn = get_sha256()
    local output_size = 32
    local derived_key = ""
    local block_count = math.ceil(key_length / output_size)

    -- Process each block / 处理每个块
    for block = 1, block_count do
        -- Salt || INT(block_index) / 盐值 || 块索引
        local salt_block = salt .. string.pack(">I4", block)

        -- U1 = HMAC(password, salt || INT(i)) / 第一次 HMAC
        local u = hmac_sha256(password, salt_block, sha256_fn)
        local result = u

        -- Ui = HMAC(password, U(i-1)) for i = 2 to iterations / 后续 HMAC
        for _ = 2, iterations do
            u = hmac_sha256(password, u, sha256_fn)
            -- XOR with previous / 与之前结果异或
            local xr = {}
            for j = 1, output_size do
                xr[j] = string.char(string.byte(result, j) ~ string.byte(u, j))
            end
            result = table.concat(xr)
        end

        derived_key = derived_key .. result
    end

    return derived_key:sub(1, key_length)
end
--[[
    Get SHA256 hash function
    获取 SHA256 哈希函数

    @return function SHA256 function
]]
function _M.get_sha256()
    return get_sha256()
end
--[[
    Compute HMAC-SHA256
    计算 HMAC-SHA256

    @param key string Secret key
    @param msg string Message
    @return string HMAC digest
]]
function _M.hmac_sha256(key, msg)
    local sha256_fn = get_sha256()
    return hmac_sha256(key, msg, sha256_fn)
end
--[[
    Hash a secret value using SHA256 (returns hex string)
    使用 SHA256 计算密钥哈希（返回十六进制字符串）

    @param value string Value to hash / 要哈希的值
    @return string|nil SHA256 hash (hex encoded) / SHA256 哈希（十六进制编码）
]]
function _M.hash_secret_hex(value)
    if not value then
        return nil
    end

    -- Try OpenSSL first / 优先使用 OpenSSL
    local ok, openssl = pcall(require, "openssl")
    if ok and openssl and openssl.digest then
        local digest = openssl.digest.new("sha256")
        digest:update(value)
        local hash = digest:final()
        -- Convert to hex / 转换为十六进制
        return (hash:gsub(".", function(c)
            return string.format("%02x", string.byte(c))
        end))
    end

    -- Fallback: Pure Lua SHA256 / 回退：纯 Lua SHA256
    local hash = sha256_fallback(value)
    return (hash:gsub(".", function(c)
        return string.format("%02x", string.byte(c))
    end))
end
return _M
