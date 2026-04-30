--[[
  xiyuan_e2ee/armor - PGP ASCII Armor 编解码

  实现 RFC 4880 定义的 ASCII Armor 格式
]]

local M = {}

-- Armor 类型
local ARMOR_TYPE = {
    MESSAGE = "MESSAGE",
    PUBLIC_KEY = "PUBLIC KEY",
    PRIVATE_KEY = "PRIVATE KEY",
    SIGNATURE = "SIGNATURE",
}

-- Armor 块
local ArmorBlock = {}
ArmorBlock.__index = ArmorBlock

function ArmorBlock.new(options)
    local self = setmetatable({}, ArmorBlock)
    self.type = options.type
    self.headers = options.headers or {}
    self.data = options.data
    self.crc24 = options.crc24
    return self
end

-- CRC-24 计算（用于 Armor 校验）
local CRC24_INIT = 0xB704CE
local CRC24_POLY = 0x1864CFB

function M.crc24(data)
    local crc = CRC24_INIT

    for i = 1, #data do
        local byte = string.byte(data, i)
        crc = crc ~ (byte << 16)

        for _ = 0, 7 do
            crc = crc << 1
            if crc & 0x1000000 ~= 0 then
                crc = crc ~ CRC24_POLY
            end
        end
    end

    return crc & 0xFFFFFF
end

-- 编码为 Armor 格式
function M.encode(data, armor_type, headers)
    armor_type = armor_type or ARMOR_TYPE.MESSAGE
    headers = headers or {}

    -- 计算 CRC-24
    local crc = M.crc24(data)
    local crc_bytes = string.char(
        (crc >> 16) & 0xFF,
        (crc >> 8) & 0xFF,
        crc & 0xFF
    )

    -- Base64 编码
    local xiyuan_crypto_base64 = require("xiyuan_crypto.base64")
    local encoded_data = xiyuan_crypto_base64.encode(data)
    local encoded_crc = xiyuan_crypto_base64.encode(crc_bytes)

    -- 构建 Armor 块
    local lines = {}

    -- 头部
    table.insert(lines, "-----BEGIN PGP " .. armor_type .. "-----")

    -- 头部行
    for key, value in pairs(headers) do
        table.insert(lines, key .. ": " .. value)
    end

    -- 空行
    table.insert(lines, "")

    -- 数据行（每 64 字符换行）
    for i = 1, #encoded_data, 64 do
        table.insert(lines, encoded_data:sub(i, i + 63))
    end

    -- CRC 行
    table.insert(lines, "=" .. encoded_crc)

    -- 尾部
    table.insert(lines, "-----END PGP " .. armor_type .. "-----")

    return table.concat(lines, "\r\n") .. "\r\n"
end

-- 解码 Armor 格式
function M.decode(armored)
    -- 移除 BOM 和空白
    armored = armored:gsub("^\xEF\xBB\xBF", "")  -- UTF-8 BOM
    armored = armored:gsub("\r\n", "\n")
    armored = armored:gsub("\r", "\n")

    -- 查找头部
    local header_start, header_end = armored:find("-----BEGIN PGP ")

    if not header_start then
        return nil, "Invalid armor: missing header"
    end

    -- 提取 armor 类型（头部和尾部 ----- 之间）
    local rest = armored:sub(header_end + 1)
    local type_end = rest:find("-----") or 0
    local armor_type = rest:sub(1, type_end - 1)

    -- 重新计算 header_end（包含完整的 -----）
    header_end = header_end + type_end + 4

    -- 查找尾部
    local footer_start = armored:find("-----END PGP " .. armor_type .. "-----", header_end)
    if not footer_start then
        return nil, "Invalid armor: missing footer"
    end

    -- 提取正文
    local body = armored:sub(header_end + 1, footer_start - 1)

    -- 解析头部行
    local headers = {}
    local data_start = 1

    for raw_line in body:gmatch("[^\n]+") do
        local line = raw_line
        if line == "" then
            data_start = line:len() + 2
            break
        elseif line:match("^[A-Za-z-]+:") then
            local key, value = line:match("^([A-Za-z-]+):%s*(.*)$")
            headers[key] = value
        end
    end

    -- 提取数据
    local data_lines = {}
    local crc_line = nil

    -- 先找到空行的位置（数据开始）
    local data_start = body:find("\n\n") or body:find("\n\r\n") or 0
    if data_start > 0 then
        data_start = data_start + 2  -- 跳过空行
    end

    -- 从数据开始位置提取数据行
    if data_start > 0 and data_start <= #body then
        local data_section = body:sub(data_start)
        for line in data_section:gmatch("[^\n]+") do
            if line:sub(1, 1) == "=" then
                -- CRC 行
                crc_line = line:sub(2)
            else
                table.insert(data_lines, line)
            end
        end
    else
        -- 如果没有空行，整个 body 都是数据
        for line in body:gmatch("[^\n]+") do
            if line:sub(1, 1) == "=" then
                crc_line = line:sub(2)
            else
                table.insert(data_lines, line)
            end
        end
    end

    local encoded_data = table.concat(data_lines)

    -- Base64 解码
    local xiyuan_crypto_base64 = require("xiyuan_crypto.base64")
    local data = xiyuan_crypto_base64.decode(encoded_data)

    if not data then
        return nil, "Invalid armor: base64 decode failed"
    end

    -- 验证 CRC
    if crc_line then
        local expected_crc = xiyuan_crypto_base64.decode(crc_line)
        if expected_crc then
            local actual_crc = M.crc24(data)
            local expected = (string.byte(expected_crc, 1) << 16) +
                           (string.byte(expected_crc, 2) << 8) +
                           string.byte(expected_crc, 3)

            if actual_crc ~= expected then
                return nil, "CRC mismatch"
            end
        end
    end

    return ArmorBlock.new({
        type = armor_type,
        headers = headers,
        data = data,
    })
end

-- 检测 Armor 类型
function M.detect_type(armored)
    if armored:match("-----BEGIN PGP MESSAGE-----") then
        return ARMOR_TYPE.MESSAGE
    elseif armored:match("-----BEGIN PGP PUBLIC KEY-----") then
        return ARMOR_TYPE.PUBLIC_KEY
    elseif armored:match("-----BEGIN PGP PRIVATE KEY-----") then
        return ARMOR_TYPE.PRIVATE_KEY
    elseif armored:match("-----BEGIN PGP SIGNATURE-----") then
        return ARMOR_TYPE.SIGNATURE
    end
    return nil
end

-- 检查是否是有效的 Armor
function M.is_armored(data)
    if type(data) ~= "string" then
        return false
    end

    return data:match("-----BEGIN PGP ") ~= nil
end

-- 编码消息
function M.encode_message(data, headers)
    return M.encode(data, ARMOR_TYPE.MESSAGE, headers)
end

-- 解码消息
function M.decode_message(armored)
    local block = M.decode(armored)
    if not block then
        return nil, "Invalid armor message"
    end

    if block.type ~= ARMOR_TYPE.MESSAGE then
        return nil, "Expected message, got " .. block.type
    end

    return block.data, block
end

-- 编码公钥
function M.encode_public_key(key_data, headers)
    headers = headers or {}
    if not headers["Comment"] then
        headers["Comment"] = "XiYuan Mailbox E2EE Public Key"
    end
    return M.encode(key_data, ARMOR_TYPE.PUBLIC_KEY, headers)
end

-- 解码公钥
function M.decode_public_key(armored)
    local block = M.decode(armored)
    if not block then
        return nil, "Invalid armor public key"
    end

    if block.type ~= ARMOR_TYPE.PUBLIC_KEY then
        return nil, "Expected public key, got " .. block.type
    end

    return block.data, block
end

-- 编码私钥
function M.encode_private_key(key_data, headers)
    headers = headers or {}
    if not headers["Comment"] then
        headers["Comment"] = "XiYuan Mailbox E2EE Private Key"
    end
    return M.encode(key_data, ARMOR_TYPE.PRIVATE_KEY, headers)
end

-- 解码私钥
function M.decode_private_key(armored)
    local block = M.decode(armored)
    if not block then
        return nil, "Invalid armor private key"
    end

    if block.type ~= ARMOR_TYPE.PRIVATE_KEY then
        return nil, "Expected private key, got " .. block.type
    end

    return block.data, block
end

-- 编码签名
function M.encode_signature(data, headers)
    return M.encode(data, ARMOR_TYPE.SIGNATURE, headers)
end

-- 解码签名
function M.decode_signature(armored)
    local block = M.decode(armored)
    if not block then
        return nil, "Invalid armor signature"
    end

    if block.type ~= ARMOR_TYPE.SIGNATURE then
        return nil, "Expected signature, got " .. block.type
    end

    return block.data, block
end

-- 移除 Armor 包装，返回裸数据
function M.strip(armored)
    if not M.is_armored(armored) then
        return armored
    end

    local block, err = M.decode(armored)
    if not block then
        return nil, err
    end

    return block.data
end

-- 添加 Armor 包装
function M.wrap(data, armor_type, headers)
    return M.encode(data, armor_type, headers)
end

-- 导出
M.ArmorBlock = ArmorBlock
M.ARMOR_TYPE = ARMOR_TYPE

return M
