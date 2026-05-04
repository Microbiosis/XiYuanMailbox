--[[
crypto/index.lua - XiYuan Mailbox 加密层索引

汐源邮箱 - 潮汐之源，连接无限

所有加密层模块的统一导出点。
]]

------------------------------------------------------------------------------
-- 模块索引
------------------------------------------------------------------------------

--- 加密层模块表
-- @table xiyan.crypto
local M = {
    Base64 = nil,       -- XiYuanBase64 (延迟加载)
    TLS = nil,          -- XiYuanTLS (延迟加载)
    Key = nil,          -- XiYuanKeyManager (延迟加载)
    KeyGenerator = nil, -- XiYuanKeyGenerator (延迟加载)
    PGP = nil,          -- XiYuanPGP (延迟加载)
    E2EE = nil,         -- XiYuanE2EE (延迟加载)
    OAuth = nil,        -- XiYuanOAuth (延迟加载)
}

--- 加载模块
-- @local
-- @tparam string name 模块名
-- @treturn table|nil 模块
local function load_module(name)
    local ok, module = pcall(require, "xiyan.crypto." .. name)
    if ok then
        return module
    else
        return nil
    end
end

--- 获取 Base64 模块
-- @function get_base64
-- @treturn XiYuanBase64 Base64 编解码
function M.get_base64()
    if not M.Base64 then
        M.Base64 = load_module("XiYuanBase64")
    end
    return M.Base64
end

--- 获取 TLS 模块
-- @function get_tls
-- @treturn XiYuanTLS TLS 封装
function M.get_tls()
    if not M.TLS then
        M.TLS = load_module("XiYuanTLS")
    end
    return M.TLS
end

--- 获取密钥管理模块
-- @function get_key
-- @treturn XiYuanKeyManager 密钥管理
function M.get_key()
    if not M.Key then
        M.Key = load_module("XiYuanKeyManager")
    end
    return M.Key
end

--- 获取密钥生成器
-- @function get_key_generator
-- @treturn XiYuanKeyGenerator 密钥生成器
function M.get_key_generator()
    if not M.KeyGenerator then
        M.KeyGenerator = load_module("XiYuanKeyGenerator")
    end
    return M.KeyGenerator
end

--- 获取 PGP 模块
-- @function get_pgp
-- @treturn XiYuanPGP OpenPGP
function M.get_pgp()
    if not M.PGP then
        M.PGP = load_module("XiYuanPGP")
    end
    return M.PGP
end

--- 获取 E2EE 模块
-- @function get_e2ee
-- @treturn XiYuanE2EE 端到端加密
function M.get_e2ee()
    if not M.E2EE then
        M.E2EE = load_module("XiYuanE2EE")
    end
    return M.E2EE
end

--- 获取 OAuth 模块
-- @function get_oauth
-- @treturn XiYuanOAuth OAuth 加密
function M.get_oauth()
    if not M.OAuth then
        M.OAuth = load_module("XiYuanOAuth")
    end
    return M.OAuth
end

------------------------------------------------------------------------------
-- 便捷访问
------------------------------------------------------------------------------

--- 加密层便捷访问
setmetatable(M, {
    __index = function(self, key)
        if key == "Base64" then
            self.Base64 = load_module("XiYuanBase64")
            return self.Base64
        elseif key == "TLS" then
            self.TLS = load_module("XiYuanTLS")
            return self.TLS
        elseif key == "Key" then
            self.Key = load_module("XiYuanKeyManager")
            return self.Key
        elseif key == "KeyGenerator" then
            self.KeyGenerator = load_module("XiYuanKeyGenerator")
            return self.KeyGenerator
        elseif key == "PGP" then
            self.PGP = load_module("XiYuanPGP")
            return self.PGP
        elseif key == "E2EE" then
            self.E2EE = load_module("XiYuanE2EE")
            return self.E2EE
        elseif key == "OAuth" then
            self.OAuth = load_module("XiYuanOAuth")
            return self.OAuth
        end
    end,
})

--- 列出所有已注册模块名
-- @function list_modules
-- @treturn table 模块名数组
function M.list_modules()
    local modules = {}
    for k in pairs(M) do
        if type(M[k]) == "table" then modules[#modules + 1] = k end
    end
    return modules
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return M
