--[[
folder.lua - XiYuan Mailbox 文件夹 API 接口

汐源邮箱 - 潮汐之源，连接无限

定义插件可用的文件夹操作 API。
]]

local XiYuanFolderAPI = {}
XiYuanFolderAPI.__index = XiYuanFolderAPI

--- 创建文件夹 API 实例 (绑定到特定插件)
-- @tparam string plugin_id 插件 ID
-- @tparam table sandbox 插件沙箱
-- @treturn XiYuanFolderAPI
function XiYuanFolderAPI.new(plugin_id, sandbox)
    local self = setmetatable({}, XiYuanFolderAPI)
    self._plugin_id = plugin_id
    self._sandbox = sandbox
    return self
end

------------------------------------------------------------------------------
-- 文件夹 API
------------------------------------------------------------------------------

--- 获取所有文件夹
-- @tparam string account_id 账户 ID
-- @treturn table 文件夹列表
function XiYuanFolderAPI:list(account_id)
    local acct = self:_get_account(account_id)
    if not acct then return {} end
    local ok, folders = pcall(function()
        return acct:list_folders()
    end)
    if not ok then return {} end
    return folders or {}
end

--- 获取文件夹
-- @tparam string account_id 账户 ID
-- @tparam string folder_id 文件夹 ID
-- @treturn table|nil 文件夹对象
function XiYuanFolderAPI:get(account_id, folder_id)
    local acct = self:_get_account(account_id)
    if not acct then return nil end
    local ok, folder = pcall(function()
        return acct:get_folder(folder_id)
    end)
    if not ok then return nil end
    return folder
end

--- 创建文件夹
-- @tparam string account_id 账户 ID
-- @tparam string name 文件夹名称
-- @tparam string parent_id 父文件夹 ID
-- @treturn table|nil, string 成功返回文件夹，否则返回错误信息
function XiYuanFolderAPI:create(account_id, name, parent_id)
    local acct = self:_get_account(account_id)
    if not acct then
        return nil, "account not found: " .. (account_id or "nil")
    end
    local ok, err = pcall(function()
        return acct:create_folder(name, parent_id)
    end)
    if not ok then
        return nil, tostring(err)
    end
    return err
end

--- 重命名文件夹
-- @tparam string account_id 账户 ID
-- @tparam string folder_id 文件夹 ID
-- @tparam string new_name 新名称
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanFolderAPI:rename(account_id, folder_id, new_name)
    local acct = self:_get_account(account_id)
    if not acct then
        return false, "account not found: " .. (account_id or "nil")
    end
    local ok, err = pcall(function()
        return acct:rename_folder(folder_id, new_name)
    end)
    if not ok then
        return false, tostring(err)
    end
    return err ~= false, nil
end

--- 删除文件夹
-- @tparam string account_id 账户 ID
-- @tparam string folder_id 文件夹 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanFolderAPI:delete(account_id, folder_id)
    local acct = self:_get_account(account_id)
    if not acct then
        return false, "account not found: " .. (account_id or "nil")
    end
    local ok, err = pcall(function()
        return acct:delete_folder(folder_id)
    end)
    if not ok then
        return false, tostring(err)
    end
    return err ~= false, nil
end

--- 获取文件夹未读数
-- @tparam string account_id 账户 ID
-- @tparam string folder_id 文件夹 ID
-- @treturn number 未读数
function XiYuanFolderAPI:get_unread_count(account_id, folder_id)
    return 0
end

--- 获取文件夹邮件数
-- @tparam string account_id 账户 ID
-- @tparam string folder_id 文件夹 ID
-- @treturn number 邮件数
function XiYuanFolderAPI:get_message_count(account_id, folder_id)
    return 0
end

--- 获取特殊文件夹
-- @tparam string account_id 账户 ID
-- @treturn table 特殊文件夹映射
function XiYuanFolderAPI:get_special_folders(account_id)
    return {
        inbox = nil,
        sent = nil,
        drafts = nil,
        trash = nil,
        archive = nil,
    }
end

return XiYuanFolderAPI
