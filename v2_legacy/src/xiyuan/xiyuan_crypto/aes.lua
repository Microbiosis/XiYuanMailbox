--[[
  xiyuan_crypto/aes.lua - AES 加密

  提供 AES-128/192/256 加密解密
  注意：这是简化实现，生产环境建议使用 OpenSSL FFI 或原生扩展
]]

local AES = {}
AES.__index = AES

-- AES 模式
local MODE = {
    CBC = "cbc",
    ECB = "ecb",
    CFB = "cfb",
    OFB = "ofb",
    CTR = "ctr",
}

-- 填充模式
local PADDING = {
    NONE = "none",
    PKCS7 = "pkcs7",
    ANSI_X923 = "ansi_x923",
    ISO_7816 = "iso_7816",
}

-- AES 块大小 (字节)
local BLOCK_SIZE = 16

-- S-Box (简化)
local S_BOX = {
    0x63, 0x7c, 0x77, 0x7b, 0xf2, 0x6b, 0x6f, 0xc5, 0x30, 0x01, 0x67, 0x2b, 0xfe, 0xd7, 0xab, 0x76,
    0xca, 0x82, 0xc9, 0x7d, 0xfa, 0x59, 0x47, 0xf0, 0xad, 0xd4, 0xa2, 0xaf, 0x9c, 0xa4, 0x72, 0xc0,
    0xb7, 0xfd, 0x93, 0x26, 0x36, 0x3f, 0xf7, 0xcc, 0x34, 0xa5, 0xe5, 0xf1, 0x71, 0xd8, 0x31, 0x15,
    0x04, 0xc7, 0x23, 0xc3, 0x18, 0x96, 0x05, 0x9a, 0x07, 0x12, 0x80, 0xe2, 0xeb, 0x27, 0xb2, 0x75,
    0x09, 0x83, 0x2c, 0x1a, 0x1b, 0x6e, 0x5a, 0xa0, 0x52, 0x3b, 0xd6, 0xb3, 0x29, 0xe3, 0x2f, 0x84,
    0x53, 0xd1, 0x00, 0xed, 0x20, 0xfc, 0xb1, 0x5b, 0x6a, 0xcb, 0xbe, 0x39, 0x4a, 0x4c, 0x58, 0xcf,
    0xd0, 0xef, 0xaa, 0xfb, 0x43, 0x4d, 0x33, 0x85, 0x45, 0xf9, 0x02, 0x7f, 0x50, 0x3c, 0x9f, 0xa8,
    0x51, 0xa3, 0x40, 0x8f, 0x92, 0x9d, 0x38, 0xf5, 0xbc, 0xb6, 0xda, 0x21, 0x10, 0xff, 0xf3, 0xd2,
    0xcd, 0x0c, 0x13, 0xec, 0x5f, 0x97, 0x44, 0x17, 0xc4, 0xa7, 0x7e, 0x3d, 0x64, 0x5d, 0x19, 0x73,
    0x60, 0x81, 0x4f, 0xdc, 0x22, 0x2a, 0x90, 0x88, 0x46, 0xee, 0xb8, 0x14, 0xde, 0x5e, 0x0b, 0xdb,
    0xe0, 0x32, 0x3a, 0x0a, 0x49, 0x06, 0x24, 0x5c, 0xc2, 0xd3, 0xac, 0x62, 0x91, 0x95, 0xe4, 0x79,
    0xe7, 0xc8, 0x37, 0x6d, 0x8d, 0xd5, 0x4e, 0xa9, 0x6c, 0x56, 0xf4, 0xea, 0x65, 0x7a, 0xae, 0x08,
    0xba, 0x78, 0x25, 0x2e, 0x1c, 0xa6, 0xb4, 0xc6, 0xe8, 0xdd, 0x74, 0x1f, 0x4b, 0xbd, 0x8b, 0x8a,
    0x70, 0x3e, 0xb5, 0x66, 0x48, 0x03, 0xf6, 0x0e, 0x61, 0x35, 0x57, 0xb9, 0x86, 0xc1, 0x1d, 0x9e,
    0xe1, 0xf8, 0x98, 0x11, 0x69, 0xd9, 0x8e, 0x94, 0x9b, 0x1e, 0x87, 0xe9, 0xce, 0x55, 0x28, 0xdf,
    0x8c, 0xa1, 0x89, 0x0d, 0xbf, 0xe6, 0x42, 0x68, 0x41, 0x99, 0x2d, 0x0f, 0xb0, 0x54, 0xbb, 0x16,
}

-- 创建 AES 实例
function AES.new(key, options)
    local self = setmetatable({}, AES)

    options = options or {}

    self.key = key
    self.key_size = #key
    self.mode = options.mode or MODE.CBC
    self.padding = options.padding or PADDING.PKCS7

    -- 验证密钥长度
    if self.key_size ~= 16 and self.key_size ~= 24 and self.key_size ~= 32 then
        error("Invalid AES key size: " .. self.key_size .. " (expected 16, 24, or 32)")
    end

    -- IV
    self.iv = options.iv
    if self.mode ~= MODE.ECB and not self.iv then
        self.iv = string.rep("\0", BLOCK_SIZE)
    end

    -- 扩展密钥
    self._round_keys = self:_expand_key()

    return self
end

-- 扩展密钥
function AES:_expand_key()
    local Nk = math.floor(self.key_size / 4)
    local Nr = { 10, 12, 14 }[math.floor((Nk - 4) / 2) + 1]

    local w = {}

    -- 前 Nk 个字是原始密钥
    for i = 0, Nk - 1 do
        table.insert(w, self.key:sub(i * 4 + 1, (i + 1) * 4))
    end

    -- 扩展其余字
    for i = Nk, 4 * (Nr + 1) - 1 do
        local temp = w[#w]

        if i % Nk == 0 then
            temp = self:_sub_word(self:_rot_word(temp))
            local rcon = string.char(
                (self:_rcon(i / Nk)), 0, 0, 0
            )
            temp = self:_xor_strings(temp, rcon)
        elseif Nk > 6 and i % Nk == 4 then
            temp = self:_sub_word(temp)
        end

        local prev = w[#w - Nk + 1]
        table.insert(w, self:_xor_strings(temp, prev))
    end

    return w
end

function AES:_rot_word(word)
    return word:sub(2, 4) .. word:sub(1, 1)
end

function AES:_sub_word(word)
    local result = {}
    for i = 1, 4 do
        local byte = word:byte(i)
        result[i] = string.char(S_BOX[byte + 1])
    end
    return table.concat(result)
end

function AES:_rcon(n)
    local rcon = 1
    for i = 1, n - 1 do
        rcon = self:_xtime(rcon)
    end
    return rcon
end

function AES:_xtime(a)
    if a >= 0x80 then
        return ((a * 2) % 256) % 256
    else
        return (a * 2) % 256
    end
end

function AES:_xor_strings(a, b)
    local result = {}
    for i = 1, #a do
        table.insert(result, string.char(a:byte(i) ~ b:byte(i)))
    end
    return table.concat(result)
end

-- 加密
function AES:encrypt(plaintext)
    if not plaintext or #plaintext == 0 then
        return ""
    end

    -- 填充
    local data = self:_pad(plaintext)

    -- 分块加密
    local ciphertext = ""
    local prev_block = self.iv or string.rep("\0", BLOCK_SIZE)

    for i = 1, #data, BLOCK_SIZE do
        local block = data:sub(i, i + BLOCK_SIZE - 1)

        -- CBC 模式：先 XOR 前一个密文块
        if self.mode == MODE.CBC then
            block = self:_xor_strings(block, prev_block)
        end

        local encrypted = self:_encrypt_block(block)
        ciphertext = ciphertext .. encrypted
        prev_block = encrypted
    end

    return ciphertext
end

-- 解密
function AES:decrypt(ciphertext)
    if not ciphertext or #ciphertext == 0 then
        return ""
    end

    if #ciphertext % BLOCK_SIZE ~= 0 then
        error("Ciphertext length must be multiple of " .. BLOCK_SIZE)
    end

    -- 分块解密
    local plaintext = ""
    local prev_block = self.iv or string.rep("\0", BLOCK_SIZE)

    for i = 1, #ciphertext, BLOCK_SIZE do
        local block = ciphertext:sub(i, i + BLOCK_SIZE - 1)

        local decrypted = self:_decrypt_block(block)

        -- CBC 模式：后 XOR 前一个密文块
        if self.mode == MODE.CBC then
            decrypted = self:_xor_strings(decrypted, prev_block)
        end

        plaintext = plaintext .. decrypted
        prev_block = block
    end

    -- 去除填充
    return self:_unpad(plaintext)
end

-- 块加密
function AES:_encrypt_block(block)
    local state = self:_bytes_to_state(block)

    local Nr = { 10, 12, 14 }[math.floor((self.key_size / 4 - 4) / 2) + 1]

    -- 初始轮密钥加
    state = self:_add_round_key(state, 0)

    -- Nr-1 轮
    for round = 1, Nr - 1 do
        state = self:_sub_bytes(state)
        state = self:_shift_rows(state)
        state = self:_mix_columns(state)
        state = self:_add_round_key(state, round)
    end

    -- 最后一轮 (不混合列)
    state = self:_sub_bytes(state)
    state = self:_shift_rows(state)
    state = self:_add_round_key(state, Nr)

    return self:_state_to_bytes(state)
end

-- 块解密
function AES:_decrypt_block(block)
    local state = self:_bytes_to_state(block)

    local Nr = { 10, 12, 14 }[math.floor((self.key_size / 4 - 4) / 2) + 1]

    -- 初始轮密钥加
    state = self:_add_round_key(state, Nr)

    -- Nr-1 轮 (逆序)
    for round = Nr - 1, 1, -1 do
        state = self:_inv_shift_rows(state)
        state = self:_inv_sub_bytes(state)
        state = self:_add_round_key(state, round)
        state = self:_inv_mix_columns(state)
    end

    -- 最后一轮
    state = self:_inv_shift_rows(state)
    state = self:_inv_sub_bytes(state)
    state = self:_add_round_key(state, 0)

    return self:_state_to_bytes(state)
end

function AES:_bytes_to_state(bytes)
    local state = {}
    for i = 0, 15 do
        local col = i % 4
        local row = math.floor(i / 4)
        if not state[row] then state[row] = {} end
        state[row][col] = bytes:byte(i + 1)
    end
    return state
end

function AES:_state_to_bytes(state)
    local bytes = {}
    for row = 0, 3 do
        for col = 0, 3 do
            table.insert(bytes, string.char(state[row][col]))
        end
    end
    return table.concat(bytes)
end

function AES:_add_round_key(state, round)
    local start = round * 4
    for col = 0, 3 do
        local key_word = self._round_keys[start + col + 1]
        for row = 0, 3 do
            state[row][col] = state[row][col] ~ key_word:byte(row + 1)
        end
    end
    return state
end

function AES:_sub_bytes(state)
    for row = 0, 3 do
        for col = 0, 3 do
            local byte = state[row][col]
            state[row][col] = S_BOX[byte + 1]
        end
    end
    return state
end

function AES:_inv_sub_bytes(state)
    local INV_S_BOX = {}
    for i = 1, 256 do
        INV_S_BOX[S_BOX[i]] = i - 1
    end
    for row = 0, 3 do
        for col = 0, 3 do
            local byte = state[row][col]
            state[row][col] = INV_S_BOX[byte]
        end
    end
    return state
end

function AES:_shift_rows(state)
    -- 第二行循环左移 1
    local temp = state[1][0]
    state[1][0] = state[1][1]
    state[1][1] = state[1][2]
    state[1][2] = state[1][3]
    state[1][3] = temp

    -- 第三行循环左移 2
    temp = state[2][0]
    state[2][0] = state[2][2]
    state[2][2] = temp
    temp = state[2][1]
    state[2][1] = state[2][3]
    state[2][3] = temp

    -- 第四行循环左移 3
    temp = state[3][3]
    state[3][3] = state[3][2]
    state[3][2] = state[3][1]
    state[3][1] = state[3][0]
    state[3][0] = temp

    return state
end

function AES:_inv_shift_rows(state)
    -- 第二行循环右移 1
    local temp = state[1][3]
    state[1][3] = state[1][2]
    state[1][2] = state[1][1]
    state[1][1] = state[1][0]
    state[1][0] = temp

    -- 第三行循环右移 2
    temp = state[2][0]
    state[2][0] = state[2][2]
    state[2][2] = temp
    temp = state[2][1]
    state[2][1] = state[2][3]
    state[2][3] = temp

    -- 第四行循环右移 3
    temp = state[3][0]
    state[3][0] = state[3][1]
    state[3][1] = state[3][2]
    state[3][2] = state[3][3]
    state[3][3] = temp

    return state
end

function AES:_mix_columns(state)
    for col = 0, 3 do
        local a = state[0][col]
        local b = state[1][col]
        local c = state[2][col]
        local d = state[3][col]

        state[0][col] = self:_xtime(a) ~ self:_xtime(b) ~ b ~ c ~ d
        state[1][col] = a ~ self:_xtime(b) ~ self:_xtime(c) ~ c ~ d
        state[2][col] = a ~ b ~ self:_xtime(c) ~ self:_xtime(d) ~ d
        state[3][col] = self:_xtime(a) ~ a ~ b ~ self:_xtime(d) ~ d
    end
    return state
end

function AES:_inv_mix_columns(state)
    for col = 0, 3 do
        local a = state[0][col]
        local b = state[1][col]
        local c = state[2][col]
        local d = state[3][col]

        state[0][col] = self:_mult(0x0e, a) ~ self:_mult(0x0b, b) ~ self:_mult(0x0d, c) ~ self:_mult(0x09, d)
        state[1][col] = self:_mult(0x09, a) ~ self:_mult(0x0e, b) ~ self:_mult(0x0b, c) ~ self:_mult(0x0d, d)
        state[2][col] = self:_mult(0x0d, a) ~ self:_mult(0x09, b) ~ self:_mult(0x0e, c) ~ self:_mult(0x0b, d)
        state[3][col] = self:_mult(0x0b, a) ~ self:_mult(0x0d, b) ~ self:_mult(0x09, c) ~ self:_mult(0x0e, d)
    end
    return state
end

function AES:_mult(a, b)
    local p = 0
    for i = 0, 7 do
        if (b % 2) == 1 then
            p = p ~ a
        end
        if (a % 2) == 1 then
            a = 0x1b ~ (a * 2)
        else
            a = a * 2
        end
        b = math.floor(b / 2)
    end
    return p % 256
end

-- 填充
function AES:_pad(data)
    if self.padding == PADDING.NONE then
        return data
    elseif self.padding == PADDING.PKCS7 then
        local pad_len = BLOCK_SIZE - (#data % BLOCK_SIZE)
        return data .. string.rep(string.char(pad_len), pad_len)
    else
        return data
    end
end

-- 去除填充
function AES:_unpad(data)
    if self.padding == PADDING.NONE then
        return data
    elseif self.padding == PADDING.PKCS7 then
        local pad_len = data:byte(#data)
        if pad_len > BLOCK_SIZE then
            return data
        end
        return data:sub(1, #data - pad_len)
    else
        return data
    end
end

-- 便捷函数
function AES.encrypt(key, plaintext, options)
    local aes = AES.new(key, options)
    return aes:encrypt(plaintext)
end

function AES.decrypt(key, ciphertext, options)
    local aes = AES.new(key, options)
    return aes:decrypt(ciphertext)
end

AES.MODE = MODE
AES.PADDING = PADDING

return AES
