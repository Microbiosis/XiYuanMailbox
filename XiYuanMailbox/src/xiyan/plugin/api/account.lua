--[[
account.lua - XiYuan Mailbox 账户 API 接口

汐源邮箱 - 潮汐之源，连接无限

定义插件可用的账户操作 API。
]]

local XiYuanAccountAPI = {}
XiYuanAccountAPI.__index = XiYuanAccountAPI

--- 创建账户 API 实例 (绑定到特定插件)
-- @tparam string plugin_id 插件 ID
-- @tparam table sandbox 插件沙箱
-- @treturn XiYuanAccountAPI
function XiYuanAccountAPI.new(plugin_id, sandbox)
    local self = setmetatable({}, XiYuanAccountAPI)
    self._plugin_id = plugin_id
    self._sandbox = sandbox
    return self
end

------------------------------------------------------------------------------
-- 账户 API
------------------------------------------------------------------------------

--- 获取所有账户
-- @treturn table 账户列表
function XiYuanAccountAPI:list()
    return {}
end

--- 获取账户
-- @tparam string account_id 账户 ID
-- @treturn table|nil 账户对象
function XiYuanAccountAPI:get(account_id)
    return nil
end

--- 获取默认账户
-- @treturn table|nil 默认账户
function XiYuanAccountAPI:get_default()
    local accounts = self:list()
    for _, account in ipairs(accounts) do
        if account.is_default then
            return account
        end
    end
    return accounts[1]
end

--- 创建账户
-- @tparam table config 账户配置
-- @treturn table|nil, string 成功返回账户，否则返回错误信息
function XiYuanAccountAPI:create(config)
    return nil, "Not implemented"
end

--- 更新账户
-- @tparam string account_id 账户 ID
-- @tparam table config 账户配置
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanAccountAPI:update(account_id, config)
    return false, "Not implemented"
end

--- 删除账户
-- @tparam string account_id 账户 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanAccountAPI:delete(account_id)
    return false, "Not implemented"
end

--- 验证账户
-- @tparam string account_id 账户 ID
-- @tparam string password 密码
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanAccountAPI:verify(account_id, password)
    return false, "Not implemented"
end

--- 测试连接
-- @tparam string account_id 账户 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanAccountAPI:test_connection(account_id)
    return false, "Not implemented"
end

--- 同步账户
-- @tparam string account_id 账户 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanAccountAPI:sync(account_id)
    return false, "Not implemented"
end

--- 获取账户状态
-- @tparam string account_id 账户 ID
-- @treturn table 状态信息
function XiYuanAccountAPI:get_status(account_id)
    return {
        connected = false,
        last_sync = nil,
        error = nil,
    }
end

return XiYuanAccountAPI
