--[[
  xiyuan_crypto/hmac.lua - HMAC 消息认证码

  提供 HMAC-SHA1, HMAC-SHA256, HMAC-MD5 等算法实现
]]

local HMAC = {}
HMAC.__index = HMAC

-- 哈希块大小
local BLOCK_SIZE = 64
local HASH_OUTPUT_SIZE = {
    md5 = 16,
    sha1 = 20,
    sha256 = 32,
    sha512 = 64,
}

-- 创建 HMAC 实例
function HMAC.new(key, algorithm)
    local self = setmetatable({}, HMAC)

    self.algorithm = (algorithm or "sha256"):lower()
    self.key = key
    self._inner = nil
    self._outer = nil
    self._block_size = BLOCK_SIZE

    -- 初始化
    self:_init()

    return self
end

-- 初始化
function HMAC:_init()
    local key = self.key

    -- 如果密钥长度大于块大小，先哈希
    if #key > self._block_size then
        key = self:_hash(key)
    end

    -- 如果密钥长度小于块大小，填充
    if #key < self._block_size then
        key = key .. string.rep("\0", self._block_size - #key)
    end

    -- 创建内外部填充
    local ipad = string.rep(string.char(0x36), self._block_size)
    local opad = string.rep(string.char(0x5c), self._block_size)

    -- XOR 密钥与填充
    local inner_key = {}
    for i = 1, self._block_size do
        local k = key:byte(i)
        local i_byte = ipad:byte(i)
        local o_byte = opad:byte(i)
        table.insert(inner_key, string.char(bit_xor(k, i_byte)))
    end
    inner_key = table.concat(inner_key)

    local outer_key = {}
    for i = 1, self._block_size do
        local k = key:byte(i)
        local o_byte = opad:byte(i)
        table.insert(outer_key, string.char(bit_xor(k, o_byte)))
    end
    outer_key = table.concat(outer_key)

    self._inner_key = inner_key
    self._outer_key = outer_key
end

-- XOR 两个数字
local function bit_xor(a, b)
    local result = 0
    local power = 1

    while a > 0 or b > 0 do
        local bit_a = a % 2
        local bit_b = b % 2
        result = result + (bit_a ~ bit_b) * power
        power = power * 2
        a = math.floor(a / 2)
        b = math.floor(b / 2)
    end

    return result
end

-- 计算哈希
function HMAC:_hash(data)
    if self.algorithm == "md5" then
        local Hash = require("src.xiyuan.xiyuan_crypto.hash")
        return Hash.md5(data)
    elseif self.algorithm == "sha1" then
        local Hash = require("src.xiyuan.xiyuan_crypto.hash")
        return Hash.sha1(data)
    elseif self.algorithm == "sha256" then
        local Hash = require("src.xiyuan.xiyuan_crypto.hash")
        return Hash.sha256(data)
    elseif self.algorithm == "sha512" then
        local Hash = require("src.xiyuan.xiyuan_crypto.hash")
        return Hash.sha512(data)
    else
        error("Unsupported algorithm: " .. self.algorithm)
    end
end

-- 更新数据
function HMAC:update(data)
    -- 内层哈希
    local inner_data = self._inner_key .. data
    self._inner = self:_hash(inner_data)
    return self
end

-- 计算最终 HMAC
function HMAC:sum(data)
    if data then
        self:update(data)
    end

    if not self._inner then
        self._inner = self:_hash(self._inner_key)
    end

    -- 外层哈希
    local outer_data = self._outer_key .. self._inner
    return self:_hash(outer_data)
end

-- 获取十六进制格式
function HMAC:hex(data)
    local result = self:sum(data)
    return to_hex(result)
end

-- 一键 HMAC 计算
function HMAC.compute(key, data, algorithm)
    local h = HMAC.new(key, algorithm)
    return h:sum(data)
end

function HMAC.hex(key, data, algorithm)
    local h = HMAC.new(key, algorithm)
    return h:hex(data)
end

-- 转换为十六进制
local function to_hex(str)
    local hex = {}
    for i = 1, #str do
        table.insert(hex, string.format("%02x", str:byte(i)))
    end
    return table.concat(hex)
end

-- PBKDF2 密钥派生
function HMAC.pbkdf2(password, salt, iterations, keylen, algorithm)
    algorithm = algorithm or "sha256"

    local hash_len = HASH_OUTPUT_SIZE[algorithm] or 32
    local blocks_needed = math.ceil(keylen / hash_len)

    local derived_key = {}

    for block_num = 1, blocks_needed do
        local block = HMAC._pbkdf2_block(password, salt, iterations, block_num, algorithm)
        table.insert(derived_key, block)
    end

    local result = table.concat(derived_key)
    return result:sub(1, keylen)
end

function HMAC._pbkdf2_block(password, salt, iterations, block_num, algorithm)
    local salt_block = salt .. string.pack(">I4", block_num)

    -- 第一个迭代
    local u = HMAC.compute(password, salt_block, algorithm)
    local result = u

    -- 后续迭代
    for i = 2, iterations do
        u = HMAC.compute(password, u, algorithm)

        -- XOR
        local xored = {}
        for j = 1, #result do
            table.insert(xored, string.char(bit_xor(result:byte(j), u:byte(j))))
        end
        result = table.concat(xored)
    end

    return result
end

return HMAC
