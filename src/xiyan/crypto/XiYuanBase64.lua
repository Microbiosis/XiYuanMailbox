--[[
XiYuanBase64.lua — Base64/32/16 编解码薄封装 (V3.5.1: 委托 Rust ext.{mime,encoding})
]]
local XiYuanBase64 = {}

-- 标准 Base64 (委托 Rust ext.mime)
function XiYuanBase64.base64_encode(str)
    if not str or str == "" then return "" end
    return ext.mime.base64_encode(str, 0)
end

function XiYuanBase64.base64_decode(str)
    if not str or str == "" then return "" end
    return ext.mime.base64_decode(str)
end

-- Base64URL (委托 Rust ext.encoding)
function XiYuanBase64.base64url_encode(str)
    if not str or str == "" then return "" end
    return ext.encoding.base64url_encode(str)
end

function XiYuanBase64.base64url_decode(str)
    if not str or str == "" then return "" end
    return ext.encoding.base64url_decode(str)
end

-- Base32 (委托 Rust ext.encoding)
function XiYuanBase64.base32_encode(str)
    if not str or str == "" then return "" end
    return ext.encoding.base32_encode(str)
end

function XiYuanBase64.base32_decode(str)
    if not str or str == "" then return "" end
    return ext.encoding.base32_decode(str)
end

-- Base16 / Hex (委托 Rust ext.encoding)
function XiYuanBase64.base16_encode(str)
    if not str or str == "" then return "" end
    return ext.encoding.base16_encode(str)
end

function XiYuanBase64.base16_decode(str)
    if not str or str == "" then return "" end
    return ext.encoding.base16_decode(str)
end

-- 工具函数 (委托 Rust ext.encoding)
function XiYuanBase64.is_valid_b64(str)
    return ext.encoding.is_valid_b64(str)
end

function XiYuanBase64.detect(str)
    return ext.encoding.detect(str)
end

function XiYuanBase64.encoded_size(len)
    return ext.encoding.encoded_size(len)
end

function XiYuanBase64.decoded_size(len)
    return ext.encoding.decoded_size(len)
end

return XiYuanBase64
