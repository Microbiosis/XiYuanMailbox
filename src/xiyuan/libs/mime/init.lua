--[[
    MIME module - Pure Lua implementation
    Based on LuaSocket mime.lua
    Compatible with LuaSocket 3.x API
]]

local _M = {}

--------------------------------------------------------------------------------
-- Constants
--------------------------------------------------------------------------------
local QP_HEX = "0123456789ABCDEF"

--------------------------------------------------------------------------------
-- Base64 tables
--------------------------------------------------------------------------------
local base64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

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

--------------------------------------------------------------------------------
-- Low-level filters
--------------------------------------------------------------------------------

-- mime.b64(src [, prev]) -> encoded, rest
function _M.b64(src, prev)
    local dst = {}
    local i = 1
    local len = #src
    
    -- Combine with previous incomplete input
    if prev and prev ~= "" then
        src = prev .. src
        len = #src
    end
    
    -- Process in chunks of 3
    local remainder = len % 3
    local process_len = len - remainder
    
    while i <= process_len do
        local b1, b2, b3 = string.byte(src, i, i + 2)
        
        table.insert(dst, string.sub(base64_chars, (b1 >> 2) + 1, (b1 >> 2) + 1))
        table.insert(dst, string.sub(base64_chars, ((b1 & 3) << 4) | (b2 >> 4) + 1, ((b1 & 3) << 4) | (b2 >> 4) + 1))
        table.insert(dst, string.sub(base64_chars, ((b2 & 15) << 2) | (b3 >> 6) + 1, ((b2 & 15) << 2) | (b3 >> 6) + 1))
        table.insert(dst, string.sub(base64_chars, (b3 & 63) + 1, (b3 & 63) + 1))
        
        i = i + 3
    end
    
    -- Handle remainder
    local rest = ""
    if remainder == 1 then
        local b1 = string.byte(src, i)
        table.insert(dst, string.sub(base64_chars, (b1 >> 2) + 1, (b1 >> 2) + 1))
        table.insert(dst, string.sub(base64_chars, ((b1 & 3) << 4) + 1, ((b1 & 3) << 4) + 1))
        table.insert(dst, "=")
        table.insert(dst, "=")
    elseif remainder == 2 then
        local b1, b2 = string.byte(src, i, i + 1)
        table.insert(dst, string.sub(base64_chars, (b1 >> 2) + 1, (b1 >> 2) + 1))
        table.insert(dst, string.sub(base64_chars, ((b1 & 3) << 4) | (b2 >> 4) + 1, ((b1 & 3) << 4) | (b2 >> 4) + 1))
        table.insert(dst, string.sub(base64_chars, ((b2 & 15) << 2) + 1, ((b2 & 15) << 2) + 1))
        table.insert(dst, "=")
        rest = ""
    end
    
    return table.concat(dst), remainder > 0 and string.sub(src, i + remainder - 1) or ""
end

-- mime.unb64(src [, prev]) -> decoded, rest
function _M.unb64(src, prev)
    local dst = {}
    local i = 1
    
    -- Combine with previous
    if prev and prev ~= "" then
        src = prev .. src
    end
    
    -- Clean input
    local clean = {}
    for j = 1, #src do
        local c = string.sub(src, j, j)
        if c ~= " " and c ~= "\t" and c ~= "\n" and c ~= "\r" then
            table.insert(clean, c)
        end
    end
    src = table.concat(clean)
    local len = #src
    
    -- Process in chunks of 4
    local remainder = len % 4
    local process_len = len - remainder
    
    i = 1
    while i <= process_len do
        local c1, c2, c3, c4 = string.byte(src, i, i + 3)
        c1 = base64_decode[string.char(c1)] or 0
        c2 = base64_decode[string.char(c2)] or 0
        c3 = base64_decode[string.char(c3)] or 0
        c4 = base64_decode[string.char(c4)] or 0
        
        local b1 = (c1 << 2) | (c2 >> 4)
        local b2 = ((c2 & 15) << 4) | (c3 >> 2)
        local b3 = ((c3 & 3) << 6) | c4
        
        table.insert(dst, string.char(b1))
        if c3 ~= 0 then table.insert(dst, string.char(b2)) end
        if c4 ~= 0 then table.insert(dst, string.char(b3)) end
        
        i = i + 4
    end
    
    -- Handle incomplete chunk
    local rest = ""
    if remainder > 0 then
        local chunk = string.sub(src, i)
        rest = chunk
    end
    
    return table.concat(dst), rest
end

-- mime.qp(src [, prev, marker]) -> encoded, rest
function _M.qp(src, prev, marker)
    local dst = {}
    marker = marker or "\r\n"
    
    if prev and prev ~= "" then
        src = prev .. src
    end
    
    for i = 1, #src do
        local c = string.sub(src, i, i)
        local b = string.byte(c)
        
        -- Safe characters: 33-126 except =
        if (b >= 33 and b <= 126 and b ~= 61) then
            table.insert(dst, c)
        elseif c == marker then
            table.insert(dst, "=\r\n")  -- Soft line break
        else
            table.insert(dst, "=" .. string.format("%02X", b))
        end
    end
    
    return table.concat(dst), ""
end

-- mime.unqp(src [, prev]) -> decoded, rest
function _M.unqp(src, prev)
    local dst = {}
    local i = 1
    
    if prev and prev ~= "" then
        src = prev .. src
    end
    
    while i <= #src do
        local c = string.sub(src, i, i)
        if c == "=" then
            local hex = string.sub(src, i + 1, i + 2)
            if hex == "\r\n" or hex == "\n" then
                -- Soft line break
                i = i + 1
                while i <= #src and string.sub(src, i, i) == "\n" do
                    i = i + 1
                end
            elseif string.match(hex, "^[0-9A-Fa-f][0-9A-Fa-f]$") then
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
    
    return table.concat(dst), ""
end

-- mime.wrp(n [, src, length]) -> wrapped, left
function _M.wrp(n, src, length)
    length = length or 76
    if not src then return "", n end
    
    local dst = {}
    local pos = 1
    
    -- Handle first line with remaining space from previous
    if n > 0 then
        local available = n
        while pos <= #src and available > 0 do
            table.insert(dst, string.sub(src, pos, pos))
            pos = pos + 1
            available = available - 1
        end
        if available > 0 then
            n = available
        else
            table.insert(dst, "\r\n")
            n = length
        end
    end
    
    -- Wrap remaining text
    while pos <= #src do
        local chunk = string.sub(src, pos, pos + length - 1)
        table.insert(dst, chunk)
        pos = pos + length
        
        if pos <= #src then
            table.insert(dst, "\r\n")
        end
    end
    
    return table.concat(dst), (length - (#src % length)) % length
end

-- mime.qpwrp(n [, src, length]) -> wrapped, left
function _M.qpwrp(n, src, length)
    length = length or 76
    if not src then return "", n end
    
    local dst = {}
    local pos = 1
    local line_len = 0
    
    while pos <= #src do
        local c = string.sub(src, pos, pos)
        local b = string.byte(c)
        
        -- Check if we need a line break
        if line_len >= length then
            table.insert(dst, "=\r\n")
            line_len = 0
        end
        
        -- Encode special characters
        if c == "\r" then
            -- Skip CR, handle LF separately
            pos = pos + 1
        elseif c == "\n" then
            table.insert(dst, "\r\n")
            line_len = 0
            pos = pos + 1
        elseif (b < 33 or b > 126 or c == "=") then
            table.insert(dst, "=" .. string.format("%02X", b))
            line_len = line_len + 3
            if line_len > length then
                table.insert(dst, "=\r\n")
                line_len = 3
            end
            pos = pos + 1
        else
            table.insert(dst, c)
            line_len = line_len + 1
            pos = pos + 1
        end
    end
    
    return table.concat(dst), length - line_len
end

-- mime.eol(n, src [, marker]) -> converted, last
function _M.eol(n, src, marker)
    marker = marker or "\r\n"
    if not src then return "", 0 end
    
    local dst = {}
    local last = 0
    local i = 1
    
    -- Handle first char state
    if n > 0 then
        local prev = string.sub(src, 1, 1)
        if prev == "\r" then
            last = 13
        elseif prev == "\n" then
            last = 10
        end
        i = 2
    end
    
    while i <= #src do
        local c = string.sub(src, i, i)
        local b = string.byte(c)
        
        if c == "\r" then
            last = 13
            table.insert(dst, marker)
        elseif c == "\n" then
            if last == 0 then
                -- LF without preceding CR
                table.insert(dst, marker)
            end
            last = 10
        else
            if last ~= 0 then
                -- EOL was already output
            end
            last = 0
            table.insert(dst, c)
        end
        
        i = i + 1
    end
    
    return table.concat(dst), last
end

-- mime.dot(m, src) -> stuffed, n
function _M.dot(m, src)
    if not src then return "", 2 end
    
    local dst = {}
    local last = m or 2
    local i = 1
    
    while i <= #src do
        local c = string.sub(src, i, i)
        
        if c == "\r" then
            last = 13
            table.insert(dst, c)
        elseif c == "\n" then
            if last == 10 then
                table.insert(dst, ".")
            end
            table.insert(dst, c)
            last = 10
        else
            last = 0
            table.insert(dst, c)
        end
        
        i = i + 1
    end
    
    return table.concat(dst), last
end

--------------------------------------------------------------------------------
-- High-level filters (encode/decode)
--------------------------------------------------------------------------------

local function make_b64_encode()
    return function(src)
        if not src then return nil end
        return _M.b64(src, "")
    end
end

local function make_b64_decode()
    return function(src)
        if not src then return nil end
        return _M.unb64(src, "")
    end
end

local function make_qp_encode(mode)
    return function(src)
        if not src then return nil end
        return _M.qp(src, "", mode == "binary" and "\r\n" or "\n")
    end
end

local function make_qp_decode()
    return function(src)
        if not src then return nil end
        return _M.unqp(src, "")
    end
end

-- mime.encode(encoding) -> filter
function _M.encode(encoding)
    if encoding == "base64" then
        return make_b64_encode()
    elseif encoding == "quoted-printable" then
        return make_qp_encode()
    else
        error("unknown encoding: " .. tostring(encoding), 2)
    end
end

-- mime.decode(encoding) -> filter
function _M.decode(encoding)
    if encoding == "base64" then
        return make_b64_decode()
    elseif encoding == "quoted-printable" then
        return make_qp_decode()
    else
        error("unknown encoding: " .. tostring(encoding), 2)
    end
end

--------------------------------------------------------------------------------
-- High-level functions (wrap, normalize, stuff)
--------------------------------------------------------------------------------

-- mime.wrap(encoding [, length]) -> filter
function _M.wrap(encoding, length)
    length = length or 76
    if encoding == "text" then
        return function(src)
            if not src then return nil end
            local wrapped, _ = _M.wrp(0, src, length)
            return wrapped
        end
    elseif encoding == "base64" then
        return function(src)
            if not src then return nil end
            local wrapped, _ = _M.wrp(0, src, 76)
            return wrapped
        end
    elseif encoding == "quoted-printable" then
        return function(src)
            if not src then return nil end
            local wrapped, _ = _M.qpwrp(0, src, 76)
            return wrapped
        end
    else
        error("unknown encoding: " .. tostring(encoding), 2)
    end
end

-- mime.normalize([marker]) -> filter
function _M.normalize(marker)
    marker = marker or "\r\n"
    return function(src)
        if not src then return nil end
        local converted, _ = _M.eol(0, src, marker)
        return converted
    end
end

-- mime.stuff() -> filter
function _M.stuff()
    return function(src)
        if not src then return nil end
        local stuffed, _ = _M.dot(2, src)
        return stuffed
    end
end

return _M
