--[[
    MIME module - Pure Lua implementation
    Based on LuaSocket mime.lua
]]

local _M = {}

-- Base64 encoding table
local base64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

-- Build decode table
local base64_decode = setmetatable({}, {
    __index = function(t, k)
        local v = string.byte(k)
        if v >= 65 and v <= 90 then return v - 65
        elseif v >= 97 and v <= 122 then return v - 71
        elseif v >= 48 and v <= 57 then return v + 4
        elseif k == "+" then return 62
        elseif k == "/" then return 63
        else return 0 end
    end
})

-- Base64 encode
function _M.b64(src)
    local dst = {}
    local i = 1
    local len = #src
    while i <= len do
        local b1 = string.byte(src, i)
        local b2 = i + 1 <= len and string.byte(src, i + 1) or 0
        local b3 = i + 2 <= len and string.byte(src, i + 2) or 0
        
        table.insert(dst, string.sub(base64_chars, (b1 >> 2) + 1, (b1 >> 2) + 1))
        table.insert(dst, string.sub(base64_chars, ((b1 & 3) << 4) | (b2 >> 4) + 1, ((b1 & 3) << 4) | (b2 >> 4) + 1))
        table.insert(dst, i + 1 <= len and string.sub(base64_chars, ((b2 & 15) << 2) | (b3 >> 6) + 1, ((b2 & 15) << 2) | (b3 >> 6) + 1) or "=")
        table.insert(dst, i + 2 <= len and string.sub(base64_chars, (b3 & 63) + 1, (b3 & 63) + 1) or "=")
        
        i = i + 3
    end
    
    return table.concat(dst)
end

-- Base64 decode
function _M.unb64(src)
    local dst = {}
    local i = 1
    local len = #src
    
    -- Clean and validate input
    local clean = {}
    for j = 1, len do
        local c = string.sub(src, j, j)
        if c ~= " " and c ~= "\t" and c ~= "\n" and c ~= "\r" then
            table.insert(clean, c)
        end
    end
    src = table.concat(clean)
    len = #src
    
    -- Pad to multiple of 4
    while #src % 4 ~= 0 do
        src = src .. "="
    end
    
    i = 1
    while i <= len do
        local c1 = base64_decode[string.sub(src, i, i)] or 0
        local c2 = i + 1 <= len and base64_decode[string.sub(src, i + 1, i + 1)] or 0
        local c3 = i + 2 <= len and base64_decode[string.sub(src, i + 2, i + 2)] or 0
        local c4 = i + 3 <= len and base64_decode[string.sub(src, i + 3, i + 3)] or 0
        
        local b1 = (c1 << 2) | (c2 >> 4)
        local b2 = ((c2 & 15) << 4) | (c3 >> 2)
        local b3 = ((c3 & 3) << 6) | c4
        
        table.insert(dst, string.char(b1))
        if string.sub(src, i + 2, i + 2) ~= "=" then
            table.insert(dst, string.char(b2))
        end
        if string.sub(src, i + 3, i + 3) ~= "=" then
            table.insert(dst, string.char(b3))
        end
        
        i = i + 4
    end
    
    return table.concat(dst)
end

-- Simple QP encoding (quoted-printable)
function _M.qp(src)
    local dst = {}
    for i = 1, #src do
        local c = string.sub(src, i, i)
        local b = string.byte(c)
        if b >= 33 and b <= 126 and c ~= "=" then
            table.insert(dst, c)
        else
            table.insert(dst, string.format("=%02X", b))
        end
    end
    return table.concat(dst)
end

-- Simple QP decoding
function _M.unqp(src)
    local dst = {}
    local i = 1
    while i <= #src do
        local c = string.sub(src, i, i)
        if c == "=" and i + 1 <= #src then
            local hex = string.sub(src, i + 1, i + 2)
            if string.match(hex, "^[0-9A-Fa-f][0-9A-Fa-f]$") then
                table.insert(dst, string.char(tonumber(hex, 16)))
                i = i + 3
            else
                table.insert(dst, c)
                i = i + 1
            end
        else
            table.insert(dst, c)
            i = i + 1
        end
    end
    return table.concat(dst)
end

return _M
