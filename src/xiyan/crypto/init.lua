-- xiyan/crypto/init.lua — 密码学模块聚合垫片
local crypto = {}

local encoding = require("ext.bindings.encoding")
local hash = require("ext.bindings.hash")

crypto.Base64 = {
    encode = encoding.base64_encode,
    decode = encoding.base64_decode,
    url_encode = encoding.base64url_encode,
    url_decode = encoding.base64url_decode,
}
crypto.CryptoUtils = {
    sha256 = function(s) return hash.digest("sha256", s) end,
    sha512 = function(s) return hash.digest("sha512", s) end,
    md5 = function(s) return hash.digest("md5", s) end,
    hmac_sha256 = function(data, key) return hash.hmac("sha256", data, key) end,
    base64_encode = encoding.base64_encode,
    base64_decode = encoding.base64_decode,
    hex_encode = encoding.hex_encode,
    hex_decode = encoding.hex_decode,
}
crypto.OAuth = require("ext.bindings.mail")
crypto.TLS = require("ext.bindings.tls")

package.loaded["xiyan.crypto"] = crypto

return crypto
