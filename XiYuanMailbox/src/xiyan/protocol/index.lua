--[[
protocol/index.lua - XiYuan Mailbox 协议层索引

汐源邮箱 - 潮汐之源，连接无限

所有协议模块的统一导出点。
]]

------------------------------------------------------------------------------
-- 模块索引
------------------------------------------------------------------------------

--- 协议层模块表
-- @table xiyan.protocol
local M = {
    Protocol = nil,   -- XiYuanProtocol (延迟加载)
    IMAP = nil,       -- XiYuanIMAP (延迟加载)
    SMTP = nil,       -- XiYuanSMTP (延迟加载)
    MIME = nil,       -- XiYuanMIME (延迟加载)
    OAuth2 = nil,     -- XiYuanOAuth2 (延迟加载)
}

--- 加载模块
-- @local
-- @tparam string name 模块名
-- @treturn table|nil 模块
local function load_module(name)
    local ok, module = pcall(require, "xiyan.protocol." .. name)
    if ok then
        return module
    else
        return nil
    end
end

--- 获取协议基类
-- @function get_protocol
-- @treturn XiYuanProtocol 协议基类
function M.get_protocol()
    if not M.Protocol then
        M.Protocol = load_module("XiYuanProtocol")
    end
    return M.Protocol
end

--- 获取 IMAP 模块
-- @function get_imap
-- @treturn XiYuanIMAP IMAP 客户端
function M.get_imap()
    if not M.IMAP then
        M.IMAP = load_module("XiYuanIMAP")
    end
    return M.IMAP
end

--- 获取 SMTP 模块
-- @function get_smtp
-- @treturn XiYuanSMTP SMTP 客户端
function M.get_smtp()
    if not M.SMTP then
        M.SMTP = load_module("XiYuanSMTP")
    end
    return M.SMTP
end

--- 获取 MIME 模块
-- @function get_mime
-- @treturn XiYuanMIME MIME 编解码
function M.get_mime()
    if not M.MIME then
        M.MIME = load_module("XiYuanMIME")
    end
    return M.MIME
end

--- 获取 OAuth2 模块
-- @function get_oauth2
-- @treturn XiYuanOAuth2 OAuth2 认证
function M.get_oauth2()
    if not M.OAuth2 then
        M.OAuth2 = load_module("XiYuanOAuth2")
    end
    return M.OAuth2
end

------------------------------------------------------------------------------
-- 便捷访问
------------------------------------------------------------------------------

--- 协议层便捷访问
setmetatable(M, {
    __index = function(self, key)
        if key == "Protocol" then
            self.Protocol = load_module("XiYuanProtocol")
            return self.Protocol
        elseif key == "IMAP" then
            self.IMAP = load_module("XiYuanIMAP")
            return self.IMAP
        elseif key == "SMTP" then
            self.SMTP = load_module("XiYuanSMTP")
            return self.SMTP
        elseif key == "MIME" then
            self.MIME = load_module("XiYuanMIME")
            return self.MIME
        elseif key == "OAuth2" then
            self.OAuth2 = load_module("XiYuanOAuth2")
            return self.OAuth2
        end
    end,
})

--- 列出所有已注册模块名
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
