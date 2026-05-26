-- XiYuanCryptoUtils.lua — 垫片 → ext.hash + ext.encoding
if ext then
    return {
        sha256 = ext.hash and ext.hash.digest and function(s) return ext.hash.digest("sha256", s) end,
        sha512 = ext.hash and ext.hash.digest and function(s) return ext.hash.digest("sha512", s) end,
        md5 = ext.hash and ext.hash.digest and function(s) return ext.hash.digest("md5", s) end,
        hmac_sha256 = ext.hash and ext.hash.hmac and function(data, key) return ext.hash.hmac("sha256", data, key) end,
        base64_encode = ext.encoding and ext.encoding.base64_encode,
        base64_decode = ext.encoding and ext.encoding.base64_decode,
        hex_encode = ext.encoding and ext.encoding.hex_encode,
        hex_decode = ext.encoding and ext.encoding.hex_decode,
    }
end
return {}
