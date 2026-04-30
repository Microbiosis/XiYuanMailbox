--[[
  xiyuan_crypto/hash.lua - 密码学哈希函数

  提供 MD5、SHA1、SHA256 等哈希算法
]]

local Hash = {}
Hash.__index = Hash

-- 哈希算法类型
Hash.ALGORITHM = {
    MD5 = "md5",
    SHA1 = "sha1",
    SHA256 = "sha256",
    SHA512 = "sha512",
}

-- 初始化向量
local MD5_IV = {
    0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476
}

local SHA1_IV = {
    0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0
}

-- 创建 Hash 实例
function Hash.new(algorithm)
    local self = setmetatable({}, Hash)

    self.algorithm = algorithm or Hash.ALGORITHM.MD5
    self._reset()

    return self
end

-- 重置状态
function Hash:_reset()
    if self.algorithm == Hash.ALGORITHM.MD5 then
        self._h = { unpack(MD5_IV) }
    elseif self.algorithm == Hash.ALGORITHM.SHA1 then
        self._h = { unpack(SHA1_IV) }
    elseif self.algorithm == Hash.ALGORITHM.SHA256 then
        self._h = {
            0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
            0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
        }
    else
        self._h = { 0 }
    end

    self._buffer = ""
    self._length = 0
end

-- 添加数据
function Hash:update(data)
    self._buffer = self._buffer .. data
    self._length = self._length + #data

    while #self._buffer >= 64 do
        self:_process_block(self._buffer:sub(1, 64))
        self._buffer = self._buffer:sub(65)
    end

    return self
end

-- 获取结果
function Hash:sum()
    local result

    -- 处理剩余数据
    local block = self._buffer
    local len = self._length

    -- 添加填充
    local pad_len = 64 - (#block + 9) % 64
    if #block + 9 > 64 then
        pad_len = pad_len + 64
    end

    block = block .. "\x80" .. string.rep("\0", pad_len)

    -- 添加长度（64位大端）
    local bits = len * 8
    block = block .. string.pack(">I8", bits)

    -- 处理所有块
    local pos = 1
    while pos <= #block do
        self:_process_block(block:sub(pos, pos + 63))
        pos = pos + 64
    end

    -- 返回结果
    if self.algorithm == Hash.ALGORITHM.MD5 then
        result = string.char(
            bit_band(self._h[1], 0xff),
            bit_band(bit_rshift(self._h[1], 8), 0xff),
            bit_band(bit_rshift(self._h[1], 16), 0xff),
            bit_band(bit_rshift(self._h[1], 24), 0xff),
            bit_band(self._h[2], 0xff),
            bit_band(bit_rshift(self._h[2], 8), 0xff),
            bit_band(bit_rshift(self._h[2], 16), 0xff),
            bit_band(bit_rshift(self._h[2], 24), 0xff),
            bit_band(self._h[3], 0xff),
            bit_band(bit_rshift(self._h[3], 8), 0xff),
            bit_band(bit_rshift(self._h[3], 16), 0xff),
            bit_band(bit_rshift(self._h[3], 24), 0xff),
            bit_band(self._h[4], 0xff),
            bit_band(bit_rshift(self._h[4], 8), 0xff),
            bit_band(bit_rshift(self._h[4], 16), 0xff),
            bit_band(bit_rshift(self._h[4], 24), 0xff)
        )
    elseif self.algorithm == Hash.ALGORITHM.SHA1 then
        result = string.char(
            bit_band(bit_rshift(self._h[1], 24), 0xff),
            bit_band(bit_rshift(self._h[1], 16), 0xff),
            bit_band(bit_rshift(self._h[1], 8), 0xff),
            bit_band(self._h[1], 0xff),
            bit_band(bit_rshift(self._h[2], 24), 0xff),
            bit_band(bit_rshift(self._h[2], 16), 0xff),
            bit_band(bit_rshift(self._h[2], 8), 0xff),
            bit_band(self._h[2], 0xff),
            bit_band(bit_rshift(self._h[3], 24), 0xff),
            bit_band(bit_rshift(self._h[3], 16), 0xff),
            bit_band(bit_rshift(self._h[3], 8), 0xff),
            bit_band(self._h[3], 0xff),
            bit_band(bit_rshift(self._h[4], 24), 0xff),
            bit_band(bit_rshift(self._h[4], 16), 0xff),
            bit_band(bit_rshift(self._h[4], 8), 0xff),
            bit_band(self._h[4], 0xff),
            bit_band(bit_rshift(self._h[5], 24), 0xff),
            bit_band(bit_rshift(self._h[5], 16), 0xff),
            bit_band(bit_rshift(self._h[5], 8), 0xff),
            bit_band(self._h[5], 0xff)
        )
    else
        result = ""
    end

    return result
end

-- 获取十六进制结果
function Hash:hex()
    local result = self:sum()
    local hex = {}

    for i = 1, #result do
        table.insert(hex, string.format("%02x", result:byte(i)))
    end

    return table.concat(hex)
end

-- 处理数据块 (MD5)
function Hash:_process_block(block)
    if self.algorithm == Hash.ALGORITHM.MD5 then
        self:_md5_block(block)
    elseif self.algorithm == Hash.ALGORITHM.SHA1 then
        self:_sha1_block(block)
    elseif self.algorithm == Hash.ALGORITHM.SHA256 then
        self:_sha256_block(block)
    end
end

-- MD5 块处理
function Hash:_md5_block(block)
    -- 初始化消息 schedule
    local w = {}
    for i = 0, 15 do
        w[i] = block:byte(i * 4 + 1) +
               (block:byte(i * 4 + 2) << 8) +
               (block:byte(i * 4 + 3) << 16) +
               (block:byte(i * 4 + 4) << 24)
    end

    -- 扩展到 64 个词
    for i = 16, 63 do
        local x = w[i-15] ~ w[i-2]
        w[i] = bit_rotate_left(x, 7) ~ bit_rotate_left(w[i-7], 12) ~ bit_rotate_left(w[i-16], 17) + w[i]
    end

    local a, b, c, d = self._h[1], self._h[2], self._h[3], self._h[4]

    -- 64 轮
    for i = 0, 63 do
        local f, g

        if i < 16 then
            f = c ~ (b ~ bit_band(~d, c))
            g = i
        elseif i < 32 then
            f = bit_band(b, d) ~ bit_band(~b, c)
            g = (5 * i + 1) % 16
        elseif i < 48 then
            f = b ~ c ~ d
            g = (3 * i + 5) % 16
        else
            f = c ~ (b ~ bit_band(~d, b))
            g = (7 * i) % 16
        end

        local temp = d
        d = c
        c = b
        b = b + bit_rotate_left(a + f + w[g] + self:_md5_k(i), self:_md5_s(i))
        a = temp
    end

    self._h[1] = (self._h[1] + a) % 0x100000000
    self._h[2] = (self._h[2] + b) % 0x100000000
    self._h[3] = (self._h[3] + c) % 0x100000000
    self._h[4] = (self._h[4] + d) % 0x100000000
end

function Hash:_md5_k(i)
    return math.floor(math.abs(math.sin(i + 1)) * 0x100000000) % 0x100000000
end

function Hash:_md5_s(i)
    return { 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
             5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
             4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
             6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21 }[i + 1]
end

-- SHA1 块处理
function Hash:_sha1_block(block)
    local w = {}

    for i = 0, 15 do
        w[i] = block:byte(i * 4 + 1) * 0x1000000 +
               block:byte(i * 4 + 2) * 0x10000 +
               block:byte(i * 4 + 3) * 0x100 +
               block:byte(i * 4 + 4)
    end

    for i = 16, 79 do
        w[i] = bit_rotate_left(w[i-3] ~ w[i-8] ~ w[i-14] ~ w[i-16], 1)
    end

    local a, b, c, d, e = self._h[1], self._h[2], self._h[3], self._h[4], self._h[5]

    for i = 0, 79 do
        local f, k

        if i < 20 then
            f = bit_band(b, c) ~ bit_band(bit_band(~b, 0xffffffff), d)
            k = 0x5A827999
        elseif i < 40 then
            f = b ~ c ~ d
            k = 0x6ED9EBA1
        elseif i < 60 then
            f = bit_band(b, c) ~ bit_band(b, d) ~ bit_band(c, d)
            k = 0x8F1BBCDC
        else
            f = b ~ c ~ d
            k = 0xCA62C1D6
        end

        local temp = (bit_rotate_left(a, 5) + f + e + w[i] + k) % 0x100000000
        e = d
        d = c
        c = bit_rotate_left(b, 30) % 0x100000000
        b = a
        a = temp
    end

    self._h[1] = (self._h[1] + a) % 0x100000000
    self._h[2] = (self._h[2] + b) % 0x100000000
    self._h[3] = (self._h[3] + c) % 0x100000000
    self._h[4] = (self._h[4] + d) % 0x100000000
    self._h[5] = (self._h[5] + e) % 0x100000000
end

-- SHA256 块处理
function Hash:_sha256_block(block)
    local w = {}

    for i = 0, 15 do
        w[i] = block:byte(i * 4 + 1) * 0x1000000 +
               block:byte(i * 4 + 2) * 0x10000 +
               block:byte(i * 4 + 3) * 0x100 +
               block:byte(i * 4 + 4)
    end

    for i = 16, 63 do
        local s0 = bit_rotate_right(w[i-15], 7) ~ bit_rotate_right(w[i-15], 18) ~ bit_rshift(w[i-15], 3)
        local s1 = bit_rotate_right(w[i-2], 17) ~ bit_rotate_right(w[i-2], 19) ~ bit_rshift(w[i-2], 10)
        w[i] = (w[i-16] + s0 + w[i-7] + s1) % 0x100000000
    end

    local a, b, c, d, e, f, g, h = unpack(self._h)

    for i = 0, 63 do
        local S1 = bit_rotate_right(e, 6) ~ bit_rotate_right(e, 11) ~ bit_rotate_right(e, 25)
        local ch = bit_band(e, f) ~ bit_band(bit_band(~e, 0xffffffff), g)
        local temp1 = (h + S1 + ch + self._sha256_k[i] + w[i]) % 0x100000000
        local S0 = bit_rotate_right(a, 2) ~ bit_rotate_right(a, 13) ~ bit_rotate_right(a, 22)
        local maj = bit_band(a, b) ~ bit_band(a, c) ~ bit_band(b, c)
        local temp2 = (S0 + maj) % 0x100000000

        h = g
        g = f
        f = e
        e = (d + temp1) % 0x100000000
        d = c
        c = b
        b = a
        a = (temp1 + temp2) % 0x100000000
    end

    self._h[1] = (self._h[1] + a) % 0x100000000
    self._h[2] = (self._h[2] + b) % 0x100000000
    self._h[3] = (self._h[3] + c) % 0x100000000
    self._h[4] = (self._h[4] + d) % 0x100000000
    self._h[5] = (self._h[5] + e) % 0x100000000
    self._h[6] = (self._h[6] + f) % 0x100000000
    self._h[7] = (self._h[7] + g) % 0x100000000
    self._h[8] = (self._h[8] + h) % 0x100000000
end

-- SHA256 常量
Hash._sha256_k = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
    0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
    0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
    0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
    0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
    0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

-- 辅助函数
function bit_rotate_left(n, bits)
    local mask = 0xFFFFFFFF
    n = n % 0x100000000
    return bit_band(bit_lshift(n, bits) + bit_rshift(n, 32 - bits), mask)
end

function bit_rotate_right(n, bits)
    local mask = 0xFFFFFFFF
    n = n % 0x100000000
    return bit_band(bit_rshift(n, bits) + bit_lshift(n, 32 - bits), mask)
end

-- 便捷函数
function Hash.md5(data)
    return Hash.new(Hash.ALGORITHM.MD5):update(data):hex()
end

function Hash.sha1(data)
    return Hash.new(Hash.ALGORITHM.SHA1):update(data):hex()
end

function Hash.sha256(data)
    return Hash.new(Hash.ALGORITHM.SHA256):update(data):hex()
end

-- 静态方法
function Hash.compute(data, algorithm)
    return Hash.new(algorithm):update(data):sum()
end

function Hash.compute_hex(data, algorithm)
    return Hash.new(algorithm):update(data):hex()
end

return Hash
