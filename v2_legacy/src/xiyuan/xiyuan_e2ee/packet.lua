--[[
  xiyuan_e2ee/packet - OpenPGP 数据包解析

  实现 RFC 4880 定义的数据包格式
]]

local M = {}

-- 数据包标签
local PACKET_TAG = {
    RESERVED = 0,
    PUBLIC_KEY_ENCRYPTED = 1,      -- 公钥加密会话密钥
    SIGNATURE = 2,                  -- 签名
    SYMMETETRIC_KEY_ENCRYPTED = 3,  -- 对称加密会话密钥
    ONE_PASS_SIGNATURE = 4,         -- 单遍签名
    SECRET_KEY = 5,                  -- 私钥
    PUBLIC_KEY = 6,                  -- 公钥
    SECRET_SUBKEY = 7,              -- 私钥子钥
    COMPRESSED_DATA = 8,            -- 压缩数据
    SYMMETRIC_DATA = 9,              -- 对称加密数据
    MARKER = 10,                     -- 标记
    LITERAL_DATA = 11,               -- 文本数据
    TRUST = 12,                      -- 信任
    USER_ID = 13,                    -- 用户 ID
    PUBLIC_SUBKEY = 14,              -- 公钥子钥
    USER_ATTRIBUTE = 17,             -- 用户属性
    SYMMETRIC_ENCRYPTED_MDC = 18,   -- 带 MDC 的对称加密
    MODIFICATION_DETECTION = 19,     -- 修改检测
}

-- 数据包基类
local Packet = {}
Packet.__index = Packet

function Packet.new(options)
    local self = setmetatable({}, Packet)
    self.tag = options.tag
    self.header_length = 0
    return self
end

function Packet:parse_header(data)
    local pos = 1
    local first_byte = string.byte(data, pos)

    -- 旧格式（位 7 设置 = 1）
    if (first_byte & 0x80) ~= 0 then
        self.tag = (first_byte & 0x3C) >> 2
        self.header_length = first_byte & 0x03

        if self.header_length == 0 then
            self.header_length = 1
        elseif self.header_length == 1 then
            self.header_length = 2
        elseif self.header_length == 2 then
            self.header_length = 4
        else
            self.header_length = string.byte(data, 2) + 4
        end

        self.old_format = true
    else
        -- 新格式（位 7 未设置 = 0）
        local length_type = first_byte & 0x03

        if (first_byte & 0x40) ~= 0 then
            -- 新格式
            self.tag = (first_byte & 0x3C) >> 2
            self.header_length = 1

            if length_type == 0 then
                self.body_length = string.byte(data, 2)
                self.header_length = 2
            elseif length_type == 1 then
                self.body_length = string.byte(data, 2) * 256 + string.byte(data, 3)
                self.header_length = 3
            elseif length_type == 2 then
                self.body_length = 0
                for i = 2, 5 do
                    self.body_length = (self.body_length << 8) + string.byte(data, i)
                end
                self.header_length = 5
            else
                -- 体长未知，需要特殊处理
                self.body_length = nil
            end

            self.new_format = true
        else
            -- 不支持的格式
            return nil, "Unsupported packet format"
        end
    end

    return self.header_length
end

-- 公钥数据包
local PublicKeyPacket = {}
PublicKeyPacket.__index = PublicKeyPacket
setmetatable(PublicKeyPacket, {__index = Packet})

function PublicKeyPacket.new(options)
    local self = setmetatable(Packet.new(options), PublicKeyPacket)
    self.tag = PACKET_TAG.PUBLIC_KEY
    self.version = options.version or 4
    self.algorithm = options.algorithm
    self.created = options.created
    self.expiry = options.expiry
    self.public_key = options.public_key
    self.fingerprint = nil
    self.key_id = nil
    return self
end

function PublicKeyPacket:parse_body(body)
    local pos = 1

    if self.version == 4 then
        -- 版本 4
        self.created = M.read_uint32(body, pos)
        pos = pos + 4

        self.algorithm = string.byte(body, pos)
        pos = pos + 1

        -- 解析公钥参数
        self.public_key = M.parse_public_key_params(body, pos, self.algorithm)

        -- 计算指纹
        self:calculate_fingerprint()
    else
        -- 版本 2 和 3（不推荐）
        self.version = string.byte(body, pos)
        pos = pos + 1

        local days_of_validity = M.read_uint16(body, pos)
        pos = pos + 2

        self.created = M.read_uint32(body, pos)
        pos = pos + 4

        self.algorithm = string.byte(body, pos)
        pos = pos + 1

        self.public_key = M.parse_public_key_params(body, pos, self.algorithm)
    end

    return self
end

function PublicKeyPacket:calculate_fingerprint()
    if self.version == 4 then
        -- v4 指纹 = SHA1(0x99 || 长度 || 版本 || 时间戳 || 算法 || 参数)
        local body = string.char(0x99)
        local len = M.build_public_key_body(self)
        body = body .. string.char(len >> 8, len & 0xFF) .. len

        local xiyuan_crypto = require("xiyuan_crypto")
        self.fingerprint = xiyuan_crypto.sha1(body)

        -- 密钥 ID = 指纹的最后 8 字节
        self.key_id = string.sub(self.fingerprint, -8)
    end
end

function PublicKeyPacket:build()
    local body = M.build_public_key_body(self)

    -- 添加标签和长度
    local header = M.build_new_format_header(PACKET_TAG.PUBLIC_KEY, #body)

    return header .. body
end

function M.build_public_key_body(key)
    local body = {}

    -- 版本
    table.insert(body, key.version)

    -- 创建时间
    body[#body + 1] = (key.created >> 24) & 0xFF
    body[#body + 1] = (key.created >> 16) & 0xFF
    body[#body + 1] = (key.created >> 8) & 0xFF
    body[#body + 1] = key.created & 0xFF

    -- 算法
    table.insert(body, key.algorithm)

    -- 公钥参数
    if key.public_key then
        if key.algorithm == 1 or key.algorithm == 2 then
            -- RSA
            local n_bytes = M.mpint_to_bytes(key.public_key.n)
            local e_bytes = M.mpint_to_bytes(key.public_key.e)

            body[#body + 1] = (n_bytes >> 8) & 0xFF
            body[#body + 1] = n_bytes & 0xFF
            body = body + n_bytes

            body[#body + 1] = (e_bytes >> 8) & 0xFF
            body[#body + 1] = e_bytes & 0xFF
        end
    end

    return table.concat(body)
end

-- 用户 ID 数据包
local UserIDPacket = {}
UserIDPacket.__index = UserIDPacket
setmetatable(UserIDPacket, {__index = Packet})

function UserIDPacket.new(options)
    local self = setmetatable(Packet.new(options), UserIDPacket)
    self.tag = PACKET_TAG.USER_ID
    self.name = options.name
    self.comment = options.comment
    self.email = options.email
    return self
end

function UserIDPacket:parse_body(body)
    -- 解析用户 ID 字符串
    local uid = body

    -- 尝试提取姓名、邮件、注释
    local name_pattern = "([^<]+)"
    local email_pattern = "<([^>]+)>"
    local comment_pattern = "%(([^)]+)%)"

    local name = uid:match(name_pattern)
    local email = uid:match(email_pattern)
    local comment = uid:match(comment_pattern)

    self.name = name and name:gsub("%s+$", "")
    self.email = email
    self.comment = comment

    return self
end

-- 签名数据包
local SignaturePacket = {}
SignaturePacket.__index = SignaturePacket
setmetatable(SignaturePacket, {__index = Packet})

function SignaturePacket.new(options)
    local self = setmetatable(Packet.new(options), SignaturePacket)
    self.tag = PACKET_TAG.SIGNATURE
    self.version = options.version or 3
    self.signature_type = options.signature_type
    self.hash_algorithm = options.hash_algorithm
    self.public_key_algorithm = options.public_key_algorithm
    self.signer_key_id = options.signer_key_id
    self.signature = options.signature
    return self
end

function SignaturePacket:parse_body(body)
    local pos = 1

    if self.version == 4 then
        -- 版本 4 签名
        self.signature_type = string.byte(body, pos)
        pos = pos + 1

        self.public_key_algorithm = string.byte(body, pos)
        pos = pos + 1

        self.hash_algorithm = string.byte(body, pos)
        pos = pos + 1

        -- 哈希前两字节
        self.hash_prefix = string.sub(body, pos, pos + 1)
        pos = pos + 2

        -- 签名的密钥 ID
        self.signer_key_id = string.sub(body, pos, pos + 7)
        pos = pos + 8

        -- 时间戳
        self.created = M.read_uint32(body, pos)
        pos = pos + 4

        -- 签名数据
        self.signature = string.sub(body, pos)
    else
        -- 版本 3 签名
        local left_sig = string.sub(body, 1, 2)
        pos = 3

        self.signer_key_id = string.sub(body, pos, pos + 7)
        pos = pos + 8

        self.public_key_algorithm = string.byte(body, pos)
        pos = pos + 1

        self.hash_algorithm = string.byte(body, pos)
        pos = pos + 1

        self.signature_type = string.byte(body, pos)
        pos = pos + 1

        self.created = M.read_uint32(body, pos)
        pos = pos + 4

        self.signature = string.sub(body, pos)
    end

    return self
end

-- 辅助函数

-- 读取无符号 16 位整数
function M.read_uint16(data, pos)
    return string.byte(data, pos) * 256 + string.byte(data, pos + 1)
end

-- 读取无符号 32 位整数
function M.read_uint32(data, pos)
    local value = 0
    for i = 0, 3 do
        value = (value << 8) + string.byte(data, pos + i)
    end
    return value
end

-- 写入无符号 16 位整数
function M.write_uint16(value)
    return string.char((value >> 8) & 0xFF, value & 0xFF)
end

-- 写入无符号 32 位整数
function M.write_uint32(value)
    return string.char(
        (value >> 24) & 0xFF,
        (value >> 16) & 0xFF,
        (value >> 8) & 0xFF,
        value & 0xFF
    )
end

-- 多精度整数转换为字节
function M.mpint_to_bytes(mpint)
    -- 简化实现
    if type(mpint) == "number" then
        mpint = tostring(mpint)
    end

    local hex = string.format("%x", mpint)
    if #hex % 2 == 1 then
        hex = "0" .. hex
    end

    local bytes = {}
    for i = 1, #hex, 2 do
        table.insert(bytes, string.char(tonumber(hex:sub(i, i + 1), 16)))
    end

    return table.concat(bytes)
end

-- 构建新格式头
function M.build_new_format_header(tag, length)
    local header = {}

    -- 标签和格式位
    header[1] = 0xC0 | tag

    -- 长度编码
    if length < 192 then
        header[2] = length
    elseif length < 8384 then
        length = length - 192
        header[2] = (length >> 8) + 192
        header[3] = length & 0xFF
    else
        header[2] = 0xFF
        header[3] = (length >> 24) & 0xFF
        header[4] = (length >> 16) & 0xFF
        header[5] = (length >> 8) & 0xFF
        header[6] = length & 0xFF
    end

    return table.concat(header)
end

-- 解析公钥参数
function M.parse_public_key_params(body, pos, algorithm)
    if algorithm == 1 or algorithm == 2 then
        -- RSA
        local n_len = M.read_uint16(body, pos)
        pos = pos + 2
        local n = tonumber(body:sub(pos, pos + n_len - 1):gsub(".", function(c)
            return string.format("%02x", string.byte(c))
        end), 16)

        pos = pos + n_len
        local e_len = M.read_uint16(body, pos)
        pos = pos + 2
        local e = tonumber(body:sub(pos, pos + e_len - 1):gsub(".", function(c)
            return string.format("%02x", string.byte(c))
        end), 16)

        return {n = n, e = e}
    end

    return nil
end

-- 解析数据包流
function M.parse_packets(data)
    local packets = {}
    local pos = 1

    while pos <= #data do
        local packet_data = string.sub(data, pos)

        -- 确定数据包长度
        local first_byte = string.byte(packet_data, 1)

        local body_start, body_length

        if (first_byte & 0x80) ~= 0 then
            -- 旧格式
            local length_type = first_byte & 0x03

            if length_type == 0 then
                body_start = 2
                body_length = string.byte(packet_data, 2)
            elseif length_type == 1 then
                body_start = 3
                body_length = M.read_uint16(packet_data, 2)
            elseif length_type == 2 then
                body_start = 5
                body_length = M.read_uint32(packet_data, 2)
            else
                -- 不支持
                break
            end

            local tag = (first_byte & 0x3C) >> 2
            pos = pos + body_start + body_length - 1
            packet_data = string.sub(packet_data, body_start, body_start + body_length - 1)
        else
            -- 新格式
            local length_type = first_byte & 0x03
            local tag = (first_byte & 0x3C) >> 2

            if length_type == 0 then
                body_start = 2
                body_length = string.byte(packet_data, 2)
            elseif length_type == 1 then
                body_start = 3
                body_length = M.read_uint16(packet_data, 2)
            elseif length_type == 2 then
                body_start = 5
                body_length = 0
                for i = 2, 5 do
                    body_length = (body_length << 8) + string.byte(packet_data, i)
                end
            else
                -- 不确定长度，需要读取到数据包结束
                body_start = 2
                body_length = nil
            end

            local packet_body
            if body_length then
                pos = pos + body_start + body_length - 1
                packet_body = string.sub(packet_data, body_start, body_start + body_length - 1)
            else
                -- 处理不确定长度
                pos = #data + 1
                packet_body = string.sub(packet_data, body_start)
            end

            packet_data = packet_body

            -- 创建数据包对象
            local packet

            if tag == PACKET_TAG.PUBLIC_KEY then
                packet = PublicKeyPacket.new({tag = tag})
                packet:parse_body(packet_data)
            elseif tag == PACKET_TAG.USER_ID then
                packet = UserIDPacket.new({tag = tag})
                packet:parse_body(packet_data)
            elseif tag == PACKET_TAG.SIGNATURE then
                packet = SignaturePacket.new({tag = tag})
                packet:parse_body(packet_data)
            else
                packet = Packet.new({tag = tag, data = packet_data})
            end

            table.insert(packets, packet)
        end
    end

    return packets
end

-- 导出
M.Packet = Packet
M.PublicKeyPacket = PublicKeyPacket
M.UserIDPacket = UserIDPacket
M.SignaturePacket = SignaturePacket
M.PACKET_TAG = PACKET_TAG

return M
