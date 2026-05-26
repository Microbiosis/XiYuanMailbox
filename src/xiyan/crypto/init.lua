-- xiyan/crypto/init.lua — 密码学模块聚合垫片
local crypto = {}

crypto.Base64 = require("xiyan.crypto.XiYuanBase64")
crypto.CryptoUtils = require("xiyan.crypto.XiYuanCryptoUtils")
crypto.OAuth = require("xiyan.crypto.XiYuanOAuth")
crypto.TLS = require("xiyan.crypto.XiYuanTLS")

package.loaded["xiyan.crypto"] = crypto

return crypto
