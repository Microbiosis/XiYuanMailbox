--[[
  xiyuan_crypto/random.lua - 密码学安全随机数

  提供安全的随机数生成
]]

local Random = {}
Random.__index = Random

-- 随机数来源优先级
local SOURCE_PRIORITY = {
    "openssl",      -- OpenSSL RAND_bytes
    "/dev/urandom", -- Unix 系统随机
    "/dev/random",   -- Unix 阻塞随机
    "math",         -- Lua 数学库 (非安全)
}

-- 创建随机数生成器
function Random.new(source)
    local self = setmetatable({}, Random)

    self.source = source or Random.pick_source()
    self._state = {}

    return self
end

-- 选择可用的随机源
function Random.pick_source()
    for _, source in ipairs(SOURCE_PRIORITY) do
        if source == "math" then
            return source  -- math 始终可用
        elseif source == "/dev/urandom" then
            local f = io.open("/dev/urandom", "rb")
            if f then
                f:close()
                return source
            end
        elseif source == "/dev/random" then
            local f = io.open("/dev/random", "rb")
            if f then
                f:close()
                return source
            end
        elseif source == "openssl" then
            -- 检查 OpenSSL 是否可用
            local ok = os.execute("openssl rand -base64 1 > /dev/null 2>&1")
            if ok == 0 or ok == true then
                return source
            end
        end
    end

    return "math"  -- 最后回退
end

-- 生成随机字节
function Random.bytes(n)
    local n = n or 16

    if Random._source == "/dev/urandom" or Random._source == "/dev/random" then
        local f = io.open(Random._source, "rb")
        if f then
            local data = f:read(n)
            f:close()
            return data
        end
    elseif Random._source == "openssl" then
        local handle = io.popen("openssl rand -base64 " .. tostring(n), "r")
        if handle then
            local data = handle:read("*all")
            handle:close()
            -- Base64 解码
            return Random.from_base64(data)
        end
    end

    -- 回退到 Lua math.random
    return Random._math_random_bytes(n)
end

-- 数学随机字节
function Random._math_random_bytes(n)
    math.randomseed(os.time() + math.random(1, 1000000))

    local bytes = {}
    for i = 1, n do
        -- 生成 0-255 的随机数
        local rand = math.random(0, 255)
        table.insert(bytes, string.char(rand))
    end

    return table.concat(bytes)
end

-- 生成随机整数
function Random.int(min, max)
    min = min or 0
    max = max or 2147483647  -- 2^31 - 1

    local range = max - min + 1
    local bytes = Random.bytes(4)
    local num = 0

    for i = 1, 4 do
        num = num * 256 + bytes:byte(i)
    end

    return min + (num % range)
end

-- 生成随机浮点数 (0-1)
function Random.float()
    local bytes = Random.bytes(8)
    local num = 0

    for i = 1, 8 do
        num = num * 256 + bytes:byte(i)
    end

    -- 转换为 0-1
    return num / (2^64)
end

-- 生成随机十六进制字符串
function Random.hex(n)
    n = n or 32
    local bytes = Random.bytes(math.ceil(n / 2))
    local hex = {}

    for i = 1, #bytes do
        table.insert(hex, string.format("%02x", bytes:byte(i)))
    end

    local result = table.concat(hex)
    return result:sub(1, n)
end

-- 生成随机 Base64 字符串
function Random.base64(n)
    n = n or 24
    local bytes = Random.bytes(n)
    return Random.to_base64(bytes)
end

-- Base64 编码
function Random.to_base64(data)
    local b64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    local bytes = {}
    for i = 1, #data do
        table.insert(bytes, data:byte(i))
    end

    local result = {}
    local i = 1

    while i <= #bytes do
        local b1 = bytes[i]
        local b2 = bytes[i + 1] or 0
        local b3 = bytes[i + 2] or 0

        local c1 = math.floor(b1 / 4) + 1
        local c2 = ((b1 % 4) * 16) + math.floor(b2 / 16) + 1
        local c3 = ((b2 % 16) * 4) + math.floor(b3 / 64) + 1
        local c4 = (b3 % 64) + 1

        table.insert(result, b64:sub(c1, c1))
        table.insert(result, b64:sub(c2, c2))

        if i + 1 <= #bytes then
            table.insert(result, b64:sub(c3, c3))
        else
            table.insert(result, "=")
        end

        if i + 2 <= #bytes then
            table.insert(result, b64:sub(c4, c4))
        else
            table.insert(result, "=")
        end

        i = i + 3
    end

    return table.concat(result)
end

-- Base64 解码
function Random.from_base64(data)
    -- 移除空白和填充
    data = data:gsub("%s+", ""):gsub("=+$", "")

    local b64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local bytes = {}

    local i = 1
    while i <= #data do
        local c1 = b64:find(data:sub(i, i), 1, true) - 1
        local c2 = b64:find(data:sub(i + 1, i + 1), 1, true) - 1
        local c3 = b64:find(data:sub(i + 2, i + 2), 1, true) - 1
        local c4 = b64:find(data:sub(i + 3, i + 3), 1, true) - 1

        local b1 = (c1 * 4) + math.floor(c2 / 16)
        local b2 = ((c2 % 16) * 16) + math.floor(c3 / 4)
        local b3 = ((c3 % 4) * 64) + c4

        table.insert(bytes, string.char(b1))

        if data:sub(i + 2, i + 2) ~= "=" then
            table.insert(bytes, string.char(b2))
        end

        if data:sub(i + 3, i + 3) ~= "=" then
            table.insert(bytes, string.char(b3))
        end

        i = i + 4
    end

    return table.concat(bytes)
end

-- 生成 UUID v4
function Random.uuid()
    local bytes = Random.bytes(16)

    -- 设置版本 (4) 和变体 (8, 9, A, B)
    local byte6 = (bytes:byte(7) % 16) + 64  -- 版本 4
    local byte8 = (bytes:byte(9) % 64) + 128 -- 变体 10

    local uuid = string.format(
        "%02x%02x%02x%02x-%02x%02x-%02x%02x-%02x%02x-%02x%02x%02x%02x%02x%02x",
        bytes:byte(1), bytes:byte(2), bytes:byte(3), bytes:byte(4),
        bytes:byte(5), bytes:byte(6),
        byte6, bytes:byte(8),
        byte8, bytes:byte(10),
        bytes:byte(11), bytes:byte(12), bytes:byte(13), bytes:byte(14), bytes:byte(15), bytes:byte(16)
    )

    return uuid
end

-- 生成安全令牌
function Random.token(length)
    length = length or 32
    return Random.hex(length)
end

-- 生成安全密钥
function Random.secret_key(length)
    length = length or 32
    return Random.bytes(length)
end

-- 洗牌数组
function Random.shuffle(t)
    local n = #t

    for i = n, 2, -1 do
        local j = Random.int(1, i)
        t[i], t[j] = t[j], t[i]
    end

    return t
end

-- 从数组中随机选择
function Random.choice(t)
    if #t == 0 then
        return nil
    end
    return t[Random.int(1, #t)]
end

-- 从数组中随机选择多个
function Random.choices(t, n)
    n = n or 1
    local results = {}

    for i = 1, n do
        table.insert(results, Random.choice(t))
    end

    return results
end

-- 初始化全局随机源
Random._source = Random.pick_source()

return Random
