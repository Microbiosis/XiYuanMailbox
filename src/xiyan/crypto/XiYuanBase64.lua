-- XiYuanBase64.lua — 垫片 → ext.encoding
if ext and ext.encoding then
    return {
        encode = ext.encoding.base64_encode,
        decode = ext.encoding.base64_decode,
        url_encode = ext.encoding.base64url_encode,
        url_decode = ext.encoding.base64url_decode,
    }
end
return {
    encode = function(s) return s end,
    decode = function(s) return s end,
}
