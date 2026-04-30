--[[
    Crypto Module - Unified Entry Point
    加密模块 - 统一入口

    新架构: 所有子模块通过此入口导出，不再引用旧 API。

    Usage:
        local crypto = require("xiyuan.lib.crypto")
        local hash = crypto.hash
        local cipher = crypto.cipher
        local kdf = crypto.kdf
        local random = crypto.random
        local signature = crypto.signature
]]
local _M = {}
-- 懒加载子模块
local _hash = nil
local _cipher = nil
local _kdf = nil
local _random = nil
local _signature = nil
--- 获取 hash 模块
---@return table hash 模块
function _M.hash()
    if not _hash then
        _hash = require("xiyuan.lib.crypto.hash")
    end
    return _hash
end
--- 获取 cipher 模块
---@return table cipher 模块
function _M.cipher()
    if not _cipher then
        _cipher = require("xiyuan.lib.crypto.cipher")
    end
    return _cipher
end
--- 获取 kdf 模块
---@return table kdf 模块
function _M.kdf()
    if not _kdf then
        _kdf = require("xiyuan.lib.crypto.kdf")
    end
    return _kdf
end
--- 获取 random 模块
---@return table random 模块
function _M.random()
    if not _random then
        _random = require("xiyuan.lib.crypto.random")
    end
    return _random
end
--- 获取 signature 模块
---@return table signature 模块
function _M.signature()
    if not _signature then
        _signature = require("xiyuan.lib.crypto.signature")
    end
    return _signature
end
-- 预加载模块（可选的预加载以提高首次调用性能）
local _crypto_modules = {
    hash = require("xiyuan.lib.crypto.hash"),
    cipher = require("xiyuan.lib.crypto.cipher"),
    kdf = require("xiyuan.lib.crypto.kdf"),
    random = require("xiyuan.lib.crypto.random"),
    signature = require("xiyuan.lib.crypto.signature"),
}
-- 合并到 M
_M.hash = _crypto_modules.hash
_M.cipher = _crypto_modules.cipher
_M.kdf = _crypto_modules.kdf
_M.random = _crypto_modules.random
_M.signature = _crypto_modules.signature
-- 快捷方法
_M.sha256 = _crypto_modules.hash.sha256
_M.sha512 = _crypto_modules.hash.sha512
_M.md5 = _crypto_modules.hash.md5
_M.hmac = _crypto_modules.hash.hmac
-- 常量
_M.KeyState = {
    ACTIVE = "active",
    RETIRED = "retired",
    DESTROYED = "destroyed"
}
_M.DEFAULT_KDF_ITERATIONS = 1000
_M.DEFAULT_KEY_SIZE = 32
_M.DEFAULT_IV_SIZE = 16
_M.SALT_SIZE = 16
-- 版本信息
_M._VERSION = "v1.0.0"
return _M
