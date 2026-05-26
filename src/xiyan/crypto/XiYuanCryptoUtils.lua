-- XiYuanCryptoUtils.lua — 垫片 → ext.bindings.hash + ext.bindings.encoding
local hash = require("ext.bindings.hash")
local encoding = require("ext.bindings.encoding")
return {
    sha256 = function(s) return hash.digest("sha256", s) end,
    sha512 = function(s) return hash.digest("sha512", s) end,
    md5 = function(s) return hash.digest("md5", s) end,
    hmac_sha256 = function(data, key) return hash.hmac("sha256", data, key) end,
    base64_encode = encoding.base64_encode,
    base64_decode = encoding.base64_decode,
    hex_encode = encoding.hex_encode,
    hex_decode = encoding.hex_decode,
}
