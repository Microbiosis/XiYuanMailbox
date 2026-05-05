--[[
mail.lua - XiYuan Mailbox 邮件 API 接口

汐源邮箱 - 潮汐之源，连接无限

定义插件可用的邮件操作 API。
]]

local XiYuanMailAPI = {}
XiYuanMailAPI.__index = XiYuanMailAPI

--- 创建邮件 API 实例 (绑定到特定插件)
-- @tparam string plugin_id 插件 ID
-- @tparam table sandbox 插件沙箱
-- @treturn XiYuanMailAPI
function XiYuanMailAPI.new(plugin_id, sandbox)
    local self = setmetatable({}, XiYuanMailAPI)
    self._plugin_id = plugin_id
    self._sandbox = sandbox
    return self
end

------------------------------------------------------------------------------
-- 邮件 API
------------------------------------------------------------------------------

--- 获取邮件
-- @tparam string mail_id 邮件 ID
-- @treturn table|nil 邮件对象
function XiYuanMailAPI:get(mail_id)
    -- 由实现类提供
    return nil
end

--- 列出邮件
-- @tparam table query 查询条件
-- @tparam number offset 偏移
-- @tparam number limit 限制
-- @treturn table 邮件列表
function XiYuanMailAPI:list(query, offset, limit)
    query = query or {}
    offset = offset or 0
    limit = limit or 50

    -- 由实现类提供
    return {}
end

--- 获取邮件数量
-- @tparam table query 查询条件
-- @treturn number 数量
function XiYuanMailAPI:count(query)
    query = query or {}
    return 0
end

--- 发送邮件
-- @tparam table mail 邮件对象
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanMailAPI:send(mail)
    return false, "Not implemented"
end

--- 标记邮件
-- @tparam string mail_id 邮件 ID
-- @tparam table flags 标志
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanMailAPI:flag(mail_id, flags)
    return false, "Not implemented"
end

--- 删除邮件
-- @tparam string mail_id 邮件 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanMailAPI:delete(mail_id)
    return false, "Not implemented"
end

--- 移动邮件
-- @tparam string mail_id 邮件 ID
-- @tparam string folder 目标文件夹
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanMailAPI:move(mail_id, folder)
    return false, "Not implemented"
end

--- 复制邮件
-- @tparam string mail_id 邮件 ID
-- @tparam string folder 目标文件夹
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanMailAPI:copy(mail_id, folder)
    return false, "Not implemented"
end

--- 标记为已读
-- @tparam string mail_id 邮件 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanMailAPI:mark_read(mail_id)
    return self:flag(mail_id, { seen = true })
end

--- 标记为未读
-- @tparam string mail_id 邮件 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanMailAPI:mark_unread(mail_id)
    return self:flag(mail_id, { seen = false })
end

--- 添加星标
-- @tparam string mail_id 邮件 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanMailAPI:add_star(mail_id)
    return self:flag(mail_id, { flagged = true })
end

--- 移除星标
-- @tparam string mail_id 邮件 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanMailAPI:remove_star(mail_id)
    return self:flag(mail_id, { flagged = false })
end

return XiYuanMailAPI
