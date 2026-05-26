-- XiYuanBase64.lua — 垫片 → ext.bindings.encoding (字段映射)
local encoding = require("ext.bindings.encoding")
return {
    encode = encoding.base64_encode,
    decode = encoding.base64_decode,
    url_encode = encoding.base64url_encode,
    url_decode = encoding.base64url_decode,
}
