--[[
    Password Processing Module
    密码处理模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides password hashing and verification functionality
    提供密码哈希和验证功能
]]
local _M = {}
--[[
    生成随机盐值
    @param length number 盐值长度
    @return string 盐值
]]
function _M.generate_salt(length)
    length = length or 16
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789./"
    local salt = {}

    for _ = 1, length do
        local idx = math.random(1, #chars)
        table.insert(salt, chars:sub(idx, idx))
    end

    return table.concat(salt)
end
--[[
    简单哈希 (仅用于演示，请使用 crypto 模块的安全函数)
    @param password string 密码
    @param salt string 盐值
    @return string 哈希值
]]
function _M.simple_hash(password, salt)
    -- 这是一个简化的哈希实现
    -- 实际生产环境应使用 crypto 模块的 SHA256/BCRYPT
    local crypto = require("xiyuan.lib.crypto")
    local combined = password .. (salt or "")
    return crypto.hash.sha256(combined)
end
--[[
    哈希密码
    @param password string 密码
    @return string 哈希值 (包含盐值)
]]
function _M.hash(password)
    local salt = _M.generate_salt()
    local hash = _M.simple_hash(password, salt)
    return salt .. "$" .. hash
end
--[[
    验证密码
    @param password string 密码
    @param stored_hash string 存储的哈希值
    @return boolean 是否匹配
]]
function _M.verify(password, stored_hash)
    if not stored_hash or not password then
        return false
    end

    local salt = stored_hash:match("^([^$]+)")
    if not salt then
        -- 没有盐值格式，使用简单比较
        return password == stored_hash
    end

    local hash = _M.simple_hash(password, salt)
    local expected = salt .. "$" .. hash

    return expected == stored_hash
end
--[[
    生成随机密码
    @param length number 长度
    @param options table 选项
        - lowercase: 包含小写字母
        - uppercase: 包含大写字母
        - numbers: 包含数字
        - special: 包含特殊字符
    @return string 随机密码
]]
function _M.generate_password(length, options)
    length = length or 16
    options = options or {
        lowercase = true,
        uppercase = true,
        numbers = true,
        special = false
    }

    local chars = ""

    if options.lowercase then
        chars = chars .. "abcdefghijklmnopqrstuvwxyz"
    end

    if options.uppercase then
        chars = chars .. "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    end

    if options.numbers then
        chars = chars .. "0123456789"
    end

    if options.special then
        chars = chars .. "!@#$%^&*()_+-=[]{}|;:,.<>?"
    end

    if chars == "" then
        chars = "abcdefghijklmnopqrstuvwxyz"
    end

    local password = {}
    for _ = 1, length do
        local idx = math.random(1, #chars)
        table.insert(password, chars:sub(idx, idx))
    end

    return table.concat(password)
end
--[[
    检查密码强度
    @param password string 密码
    @return number 强度分数 (0-100)
    @return string 强度描述
]]
function _M.check_strength(password)
    local score = 0
    local reasons = {}

    -- 长度检查
    if #password >= 8 then
        score = score + 20
    elseif #password >= 6 then
        score = score + 10
    end

    if #password >= 12 then
        score = score + 10
    end

    -- 字符类型检查
    if password:match("%[a-z%]") then
        score = score + 15
    else
        table.insert(reasons, "需要小写字母")
    end

    if password:match("%[A-Z%]") then
        score = score + 15
    else
        table.insert(reasons, "需要大写字母")
    end

    if password:match("%d") then
        score = score + 15
    else
        table.insert(reasons, "需要数字")
    end

    if password:match("[^a-zA-Z0-9]") then
        score = score + 25
    else
        table.insert(reasons, "需要特殊字符")
    end

    -- 描述
    local strength
    if score >= 80 then
        strength = "非常强"
    elseif score >= 60 then
        strength = "强"
    elseif score >= 40 then
        strength = "中等"
    elseif score >= 20 then
        strength = "弱"
    else
        strength = "非常弱"
    end

    return score, strength
end
--[[
    掩码密码 (用于日志显示)
    @param password string 密码
    @param visible number 可见字符数
    @return string 掩码后的密码
]]
function _M.mask(password, visible)
    visible = visible or 0
    if #password <= visible then
        return string.rep("*", #password)
    end
    return password:sub(1, visible) .. string.rep("*", #password - visible)
end
--[[
    Base64 编码密码 (用于 HTTP Basic Auth)
    @param username string 用户名
    @param password string 密码
    @return string Base64 编码的凭据
]]
function _M.basic_auth(username, password)
    local credentials = username .. ":" .. password
    return _M.base64_encode(credentials)
end
--[[
    Base64 编码
    @param str string 字符串
    @return string Base64 编码
]]
function _M.base64_encode(str)
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    local result = {}
    local i = 1

    while i <= #str do
        local a = string.byte(str, i)
        local b = i + 1 <= #str and string.byte(str, i + 1) or 0
        local c = i + 2 <= #str and string.byte(str, i + 2) or 0

        local triple = (a * 256 + b) * 256 + c

        table.insert(result, chars:sub((triple / 64) % 64 + 1, (triple / 64) % 64 + 1))
        table.insert(result, chars:sub((triple / 1) % 64 + 1, (triple / 1) % 64 + 1))

        if i + 1 < #str then
            table.insert(result, chars:sub((triple / 4) % 64 + 1, (triple / 4) % 64 + 1))
        else
            table.insert(result, "=")
        end

        if i + 2 < #str then
            table.insert(result, chars:sub(triple % 64 + 1, triple % 64 + 1))
        else
            table.insert(result, "=")
        end

        i = i + 3
    end

    return table.concat(result)
end
return _M
