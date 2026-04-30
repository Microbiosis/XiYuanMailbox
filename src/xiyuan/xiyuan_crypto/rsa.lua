--[[
  xiyuan_crypto/rsa.lua - RSA 加密

  提供 RSA 密钥生成、加密、解密、签名功能
  注意：这是教学实现，生产环境建议使用 OpenSSL 或专用库
]]

local RSA = {}
RSA.__index = RSA

--[[
  RSA 关键参数:
  - p, q: 两个大素数
  - n = p * q: 模数
  - e: 公开指数 (通常为 65537)
  - d: 私有指数 (e^-1 mod (p-1)(q-1))
]]

-- 创建 RSA 实例
function RSA.new(key)
    local self = setmetatable({}, RSA)

    if type(key) == "table" then
        -- 使用提供的密钥
        self.n = key.n
        self.e = key.e or 65537
        self.d = key.d
        self.p = key.p
        self.q = key.q
    else
        -- 存储 PEM 格式密钥
        self.pem = key
    end

    -- 计算密钥大小 (字节)
    if self.n then
        self.key_size = math.ceil(#tostring(self.n) / 4.15)
    end

    return self
end

-- 生成密钥对
function RSA.generate_key(size)
    size = size or 2048
    local key_size = math.ceil(size / 8)

    -- 选择公开指数
    local e = 65537

    -- 生成素数 p 和 q
    local p = RSA._generate_prime(key_size / 2)
    local q = RSA._generate_prime(key_size / 2)

    -- 确保 p 和 q 不相等
    while q == p do
        q = RSA._generate_prime(key_size / 2)
    end

    -- 计算 n = p * q
    local n = p * q

    -- 计算 φ(n) = (p-1)(q-1)
    local phi = (p - 1) * (q - 1)

    -- 计算 d = e^-1 mod φ(n)
    local d = RSA._mod_inverse(e, phi)

    return RSA.new({
        n = n,
        e = e,
        d = d,
        p = p,
        q = q,
    })
end

-- 生成素数
function RSA._generate_prime(bits)
    math.randomseed(os.time() + math.random(1, 1000000))

    while true do
        local candidate = RSA._random_odd_number(bits)
        if RSA._is_prime(candidate, 20) then
            return candidate
        end
    end
end

-- 生成随机奇数
function RSA._random_odd_number(bits)
    local num = 0

    for i = 1, bits do
        local bit = math.random(0, 1)
        num = num * 2 + bit
    end

    -- 确保是奇数
    return num | 1
end

-- Miller-Rabin 素性测试
function RSA._is_prime(n, iterations)
    if n < 2 then
        return false
    end
    if n == 2 or n == 3 then
        return true
    end
    if n % 2 == 0 then
        return false
    end

    local r, s = 0, n - 1
    while s % 2 == 0 do
        r = r + 1
        s = s / 2
    end

    for i = 1, iterations do
        local a = math.random(2, n - 2)
        local x = RSA._mod_pow(a, s, n)

        if x == 1 or x == n - 1 then
            goto continue
        end

        for j = 1, r - 1 do
            x = RSA._mod_pow(x, 2, n)
            if x == n - 1 then
                break
            end
        end

        if x ~= n - 1 then
            return false
        end

        ::continue::
    end

    return true
end

-- 模幂运算
function RSA._mod_pow(base, exp, mod)
    local result = 1
    base = base % mod

    while exp > 0 do
        if exp % 2 == 1 then
            result = (result * base) % mod
        end
        exp = math.floor(exp / 2)
        base = (base * base) % mod
    end

    return result
end

-- 扩展欧几里得算法
function RSA._extended_gcd(a, b)
    if a == 0 then
        return b, 0, 1
    end

    local gcd, x1, y1 = RSA._extended_gcd(b % a, a)

    local x = y1 - math.floor(b / a) * x1
    local y = x1

    return gcd, x, y
end

-- 模逆元
function RSA._mod_inverse(a, m)
    local gcd, x, y = RSA._extended_gcd(a, m)

    if gcd ~= 1 then
        error("Modular inverse does not exist")
    end

    return (x % m + m) % m
end

-- 加密
function RSA:encrypt(message)
    if not self.n or not self.e then
        error("Public key not available")
    end

    -- 转换为数字
    local m = RSA._bytes_to_number(message)

    -- 检查消息大小
    if m >= self.n then
        error("Message too large for RSA key")
    end

    -- 加密: c = m^e mod n
    local c = RSA._mod_pow(m, self.e, self.n)

    return RSA._number_to_bytes(c, self.key_size)
end

-- 解密
function RSA:decrypt(ciphertext)
    if not self.n or not self.d then
        error("Private key not available")
    end

    -- 转换为数字
    local c = RSA._number_to_number(ciphertext)

    -- 解密: m = c^d mod n
    local m = RSA._mod_pow(c, self.d, self.n)

    return RSA._number_to_bytes(m)
end

-- 签名
function RSA:sign(message)
    -- 使用私钥解密消息哈希
    return self:decrypt(message)
end

-- 验证签名
function RSA:verify(message, signature)
    -- 使用公钥加密签名
    return self:encrypt(signature) == message
end

-- 加密字符串 (使用 OAEP 填充)
function RSA:encrypt_oaep(message, label)
    if not self.n or not self.e then
        error("Public key not available")
    end

    local k = self.key_size
    local h_len = 20  -- SHA1 哈希长度

    local m_len = #message
    if m_len > k - 2 * h_len - 2 then
        error("Message too long")
    end

    -- 生成随机盐
    local Random = require("src.xiyuan.xiyuan_crypto.random")
    local salt = Random.bytes(h_len)

    -- 计算 DB = lHash || PS || 01 || M
    local Hash = require("src.xiyuan.xiyuan_crypto.hash")
    local l_hash = Hash.sha1(label or "")
    local ps = string.rep("\0", k - m_len - 2 * h_len - 2)
    local db = l_hash .. ps .. "\0" .. message

    -- 生成随机 seed
    local seed = Random.bytes(h_len)

    -- 计算 db_mask
    local db_mask = RSA._mgf1(seed, k - h_len - 1)
    local masked_db = RSA._xor_bytes(db, db_mask)

    -- 计算 seed_mask
    local seed_mask = RSA._mgf1(masked_db, h_len)

    -- 计算 masked_seed
    local masked_seed = RSA._xor_bytes(seed, seed_mask)

    -- 组装 EM = 00 || masked_seed || masked_db
    local em = "\0" .. masked_seed .. masked_db

    return em
end

-- 解密字符串 (使用 OAEP 解填充)
function RSA:decrypt_oaep(ciphertext, label)
    if not self.n or not self.d then
        error("Private key not available")
    end

    local k = self.key_size
    local h_len = 20

    if #ciphertext ~= k then
        error("Ciphertext length incorrect")
    end

    -- 解析 EM = 00 || masked_seed || masked_db
    local y = ciphertext:byte(1)
    if y ~= 0 then
        error("Invalid OAEP padding")
    end

    local masked_seed = ciphertext:sub(2, 1 + h_len)
    local masked_db = ciphertext:sub(2 + h_len)

    -- 计算 seed_mask
    local seed_mask = RSA._mgf1(masked_db, h_len)

    -- 计算 seed
    local seed = RSA._xor_bytes(masked_seed, seed_mask)

    -- 计算 db_mask
    local db_mask = RSA._mgf1(seed, k - h_len - 1)

    -- 计算 DB
    local db = RSA._xor_bytes(masked_db, db_mask)

    -- 解析 DB = lHash' || PS || 01 || M
    local l_hash = db:sub(1, h_len)
    local rest = db:sub(h_len + 1)

    -- 检查 lHash
    local Hash = require("src.xiyuan.xiyuan_crypto.hash")
    local expected_l_hash = Hash.sha1(label or "")
    if l_hash ~= expected_l_hash then
        error("Invalid OAEP padding")
    end

    -- 找到 01 分隔符
    local sep = rest:find("\0", 1, true)
    if not sep then
        error("Invalid OAEP padding")
    end

    local ps = rest:sub(1, sep - 1)
    local m = rest:sub(sep + 1)

    -- 检查 PS 全为 0
    if ps:match("[^\0]") then
        error("Invalid OAEP padding")
    end

    return m
end

-- MGF1 掩码生成函数
function RSA._mgf1(seed, length)
    local Hash = require("src.xiyuan.xiyuan_crypto.hash")
    local counter = 0
    local mask = ""

    while #mask < length do
        local data = seed .. string.pack(">I4", counter)
        mask = mask .. Hash.sha1(data)
        counter = counter + 1
    end

    return mask:sub(1, length)
end

-- XOR 字节串
function RSA._xor_bytes(a, b)
    local result = {}
    local len = math.min(#a, #b)

    for i = 1, len do
        table.insert(result, string.char(a:byte(i) ~ b:byte(i)))
    end

    return table.concat(result)
end

-- 字节转数字
function RSA._bytes_to_number(bytes)
    local n = 0
    for i = 1, #bytes do
        n = n * 256 + bytes:byte(i)
    end
    return n
end

-- 数字转字节
function RSA._number_to_bytes(n, length)
    length = length or math.ceil(RSA._bit_length(n) / 8)
    local bytes = {}

    for i = 1, length do
        table.insert(bytes, string.char(n % 256))
        n = math.floor(n / 256)
    end

    return table.concat(bytes):reverse()
end

-- 字节转数字 (重载)
function RSA._number_to_number(bytes)
    return RSA._bytes_to_number(bytes)
end

-- 计算位数
function RSA._bit_length(n)
    local bits = 0
    while n > 0 do
        bits = bits + 1
        n = math.floor(n / 2)
    end
    return bits
end

-- 导出公钥
function RSA:export_public_key()
    return {
        n = self.n,
        e = self.e,
    }
end

-- 导出私钥
function RSA:export_private_key()
    return {
        n = self.n,
        e = self.e,
        d = self.d,
        p = self.p,
        q = self.q,
    }
end

-- 导出 PEM 格式
function RSA:to_pem(key_type)
    local key = key_type == "private" and self:export_private_key() or self:export_public_key()

    local pem = key_type == "private" and "RSA PRIVATE KEY" or "RSA PUBLIC KEY"

    -- 简化 PEM (实际应使用 ASN.1 编码)
    local key_str = tostring(key.n) .. "," .. tostring(key.e)
    if key_type == "private" then
        key_str = key_str .. "," .. tostring(key.d)
    end

    -- Base64 编码
    local Crypto = require("src.xiyuan.xiyuan_crypto")
    local encoded = Crypto.Base64.encode(key_str)

    -- 分行
    local lines = {}
    for i = 1, #encoded, 64 do
        table.insert(lines, encoded:sub(i, i + 63))
    end

    return "-----BEGIN " .. pem .. "-----\n" ..
           table.concat(lines, "\n") ..
           "\n-----END " .. pem .. "-----\n"
end

return RSA
