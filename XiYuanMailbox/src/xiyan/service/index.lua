--[[
service/index.lua - XiYuan Mailbox 服务层索引

汐源邮箱 - 潮汐之源，连接无限

所有服务层模块的统一导出点。
]]

------------------------------------------------------------------------------
-- 模块索引
------------------------------------------------------------------------------

--- 服务层模块表
-- @table xiyan.service
local M = {
    Account = nil,   -- XiYuanAccount (延迟加载)
    Sync = nil,      -- XiYuanSync (延迟加载)
    Search = nil,    -- XiYuanSearch (延迟加载)
    Mail = nil,      -- XiYuanMail (延迟加载)
    Filter = nil,    -- XiYuanFilter (延迟加载)
    Thread = nil,    -- XiYuanThread (延迟加载)
    Contact = nil,   -- XiYuanContact (延迟加载)
}

--- 加载模块
-- @local
-- @tparam string name 模块名
-- @treturn table|nil 模块
local function load_module(name)
    local ok, module = pcall(require, "xiyan.service." .. name)
    if ok then
        return module
    else
        return nil
    end
end

--- 获取账户模块
-- @function get_account
-- @treturn XiYuanAccount 账户管理
function M.get_account()
    if not M.Account then
        M.Account = load_module("XiYuanAccount")
    end
    return M.Account
end

--- 获取同步模块
-- @function get_sync
-- @treturn XiYuanSync 同步服务
function M.get_sync()
    if not M.Sync then
        M.Sync = load_module("XiYuanSync")
    end
    return M.Sync
end

--- 获取搜索模块
-- @function get_search
-- @treturn XiYuanSearch 搜索服务
function M.get_search()
    if not M.Search then
        M.Search = load_module("XiYuanSearch")
    end
    return M.Search
end

--- 获取邮件模块
-- @function get_mail
-- @treturn XiYuanMail 邮件操作
function M.get_mail()
    if not M.Mail then
        M.Mail = load_module("XiYuanMail")
    end
    return M.Mail
end

--- 获取过滤器模块
-- @function get_filter
-- @treturn XiYuanFilter 过滤器
function M.get_filter()
    if not M.Filter then
        M.Filter = load_module("XiYuanFilter")
    end
    return M.Filter
end

--- 获取线程模块
-- @function get_thread
-- @treturn XiYuanThread 线程管理
function M.get_thread()
    if not M.Thread then
        M.Thread = load_module("XiYuanThread")
    end
    return M.Thread
end

--- 获取联系人模块
-- @function get_contact
-- @treturn XiYuanContact 联系人
function M.get_contact()
    if not M.Contact then
        M.Contact = load_module("XiYuanContact")
    end
    return M.Contact
end

------------------------------------------------------------------------------
-- 便捷访问
------------------------------------------------------------------------------

--- 服务层便捷访问
setmetatable(M, {
    __index = function(self, key)
        if key == "Account" then
            self.Account = load_module("XiYuanAccount")
            return self.Account
        elseif key == "Sync" then
            self.Sync = load_module("XiYuanSync")
            return self.Sync
        elseif key == "Search" then
            self.Search = load_module("XiYuanSearch")
            return self.Search
        elseif key == "Mail" then
            self.Mail = load_module("XiYuanMail")
            return self.Mail
        elseif key == "Filter" then
            self.Filter = load_module("XiYuanFilter")
            return self.Filter
        elseif key == "Thread" then
            self.Thread = load_module("XiYuanThread")
            return self.Thread
        elseif key == "Contact" then
            self.Contact = load_module("XiYuanContact")
            return self.Contact
        end
    end,
})

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return M
