--[[
XiYuanIMAPCommand.lua - IMAP 命令模块

汐源邮箱 - 潮汐之源，连接无限

处理 IMAP 命令的发送和基本响应处理。
]]

local table = table
local string = string
local ipairs = ipairs
local pcall = pcall

local XiYuanIMAPCommand = {}
XiYuanIMAPCommand.__index = XiYuanIMAPCommand

--- 创建命令模块 @en Create new instance
-- @tparam XiYuanIMAP imap IMAP 客户端实例 @en Create new instance
-- @treturn XiYuanIMAPCommand 命令模块实例 @en Create new instance
function XiYuanIMAPCommand.new(imap)
    local self = setmetatable({}, XiYuanIMAPCommand)
    self._imap = imap
    return self
end

------------------------------------------------------------------------------
-- 连接管理
------------------------------------------------------------------------------

--- 连接服务器 @en Connect
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
function XiYuanIMAPCommand:connect(callback)
    local imap = self._imap
    if imap._state ~= XiYuanIMAP.STATE.DISCONNECTED then
        return false, "Already connected"
    end

    local socket_impl = self:_create_socket()
    if not socket_impl then
        return false, "Failed to create socket"
    end

    imap._socket = socket_impl
    imap._state = XiYuanIMAP.STATE.CONNECTED

    local ok, err = imap:_send_command("CAPABILITY")
    if ok then
        self:_parse_capabilities()
    end

    if imap._on_connect then
        imap._on_connect(imap)
    end

    return true, nil
end

--- 创建 socket（ext.bindings 真实 TCP 连接）
function XiYuanIMAPCommand:_create_socket()
    local ext_ok, ext = pcall(require, "ext.bindings")
    if not ext_ok or not ext or not ext.is_available("socket") then
        return nil, "Socket extension not available"
    end
    local imap = self._imap
    local sock, err = ext.socket_create("tcp")
    if not sock then return nil, err end
    sock:setopt("timeout", (imap._options.timeout or 30) * 1000)
    local ok, connect_err = pcall(sock.connect, sock, imap._options.host, imap._options.port)
    if not ok then
        pcall(sock.close, sock)
        return nil, connect_err
    end
    return sock
end

--- 解析能力
function XiYuanIMAPCommand:_parse_capabilities()
    local imap = self._imap
    local response = imap:_read_response()
    if response and response.untagged then
        for _, resp in ipairs(response.untagged) do
            if resp.command == "OK" and resp.info then
                local caps = resp.info:match("CAPABILITY%s+(.+)")
                if caps then
                    for cap in caps:gmatch("%S+") do
                        imap._capabilities[cap:upper()] = true
                    end
                end
            end
        end
    end
end

--- 断开连接 @en Disconnect
function XiYuanIMAPCommand:disconnect()
    local imap = self._imap
    if imap._state == XiYuanIMAP.STATE.DISCONNECTED then
        return true
    end

    if imap._socket then
        imap:_send_command("LOGOUT")
        imap._socket:close()
        imap._socket = nil
    end

    imap._state = XiYuanIMAP.STATE.DISCONNECTED
    imap._selected_mailbox = nil

    return true
end

------------------------------------------------------------------------------
-- 认证
------------------------------------------------------------------------------ @en Login

--- 登录
function XiYuanIMAPCommand:login(username, password, callback)
    local imap = self._imap
    if not imap:is_connected() then
        return false, "Not connected"
    end

    if imap:is_authenticated() then
        return false, "Already authenticated"
    end

    username = username or imap._options.username
    password = password or imap._options.password

    local tag = imap:_next_tag()
    local command = string.format('%s LOGIN "%s" "%s"', tag, imap:_escape_string(username), imap:_escape_string(password))

    local ok, err = imap:_send_command(command)
    if not ok then
        return false, err
    end

    local response = imap:_read_response()
    if response then
        if response.tagged and response.tagged.tag == tag then
            if response.tagged.response == XiYuanIMAP.RESPONSE.OK then
                imap._state = XiYuanIMAP.STATE.AUTHENTICATED
                imap._options.username = username
                return true, nil
            else
                return false, response.tagged.info or "Login failed"
            end
        end
    end

    return false, "No response"
end

--- 认证（使用 AUTHENTICATE） @en Authenticate
function XiYuanIMAPCommand:authenticate(mechanism, auth_func, callback)
    local imap = self._imap
    if not imap:is_connected() then
        return false, "Not connected"
    end

    if imap:is_authenticated() then
        return false, "Already authenticated"
    end

    if not imap._capabilities[mechanism] and not imap._capabilities["AUTH=" .. mechanism] then
        return false, "Authentication mechanism not supported"
    end

    local tag = imap:_next_tag()
    local command = string.format('%s AUTHENTICATE %s', tag, mechanism)

    local ok, err = imap:_send_command(command)
    if not ok then
        return false, err
    end

    local challenge = imap:_read_line()
    if not challenge or challenge:sub(1, 1) ~= "+" then
        return false, "Invalid challenge"
    end

    local response_data = auth_func(challenge:sub(3):gsub("%s+", ""))
    local response = "+ " .. response_data .. "\r\n"

    imap:_send_raw(response)

    local response_obj = imap:_read_response()
    if response_obj and response_obj.tagged then
        if response_obj.tagged.response == XiYuanIMAP.RESPONSE.OK then
            imap._state = XiYuanIMAP.STATE.AUTHENTICATED
            return true, nil
        else
            return false, response_obj.tagged.info or "Authentication failed"
        end
    end

    return false, "Authentication failed"
end

------------------------------------------------------------------------------
-- 邮箱操作
------------------------------------------------------------------------------

--- 列出邮箱
function XiYuanIMAPCommand:list_mailboxes(reference, mailbox, callback)
    local imap = self._imap
    if not imap:is_authenticated() then
        return {}, "Not authenticated"
    end

    reference = reference or ""
    mailbox = mailbox or "*"

    local tag = imap:_next_tag()
    local command = string.format('%s LIST "%s" "%s"', tag, imap:_escape_string(reference), imap:_escape_string(mailbox))

    local ok, err = imap:_send_command(command)
    if not ok then
        return {}, err
    end

    local mailboxes = {}
    local response = imap:_read_response()

    if response and response.untagged then
        for _, resp in ipairs(response.untagged) do
            if resp.command == "LIST" then
                table.insert(mailboxes, {
                    name = resp.mailbox,
                    attributes = resp.attributes or {},
                    delimiter = resp.delimiter or "/",
                })
            end
        end
    end

    imap._mailboxes = mailboxes
    return mailboxes, nil
end

--- 选择邮箱
function XiYuanIMAPCommand:select_mailbox(mailbox, callback)
    local imap = self._imap
    if not imap:is_authenticated() then
        return nil, "Not authenticated"
    end

    local tag = imap:_next_tag()
    local command = string.format('%s SELECT "%s"', tag, imap:_escape_string(mailbox))

    local ok, err = imap:_send_command(command)
    if not ok then
        return nil, err
    end

    local response = imap:_read_response()
    local mailbox_info = nil

    if response and response.untagged then
        mailbox_info = {
            name = mailbox,
            exists = 0,
            recent = 0,
            unseen = 0,
            uidvalidity = 0,
            uidnext = 0,
            flags = {},
        }

        for _, resp in ipairs(response.untagged) do
            if resp.command == "EXISTS" then
                mailbox_info.exists = resp.count
            elseif resp.command == "RECENT" then
                mailbox_info.recent = resp.count
            elseif resp.command == "FLAGS" then
                mailbox_info.flags = resp.flags or {}
            elseif resp.command == "OK" then
                if resp.info then
                    if resp.info:find("UIDVALIDITY") then
                        mailbox_info.uidvalidity = tonumber(resp.info:match("UIDVALIDITY (%d+)")) or 0
                    elseif resp.info:find("UIDNEXT") then
                        mailbox_info.uidnext = tonumber(resp.info:match("UIDNEXT (%d+)")) or 0
                    elseif resp.info:find("UNSEEN") then
                        mailbox_info.unseen = tonumber(resp.info:match("UNSEEN (%d+)")) or 0
                    end
                end
            end
        end
    end

    if response and response.tagged and response.tagged.response == XiYuanIMAP.RESPONSE.OK then
        imap._state = XiYuanIMAP.STATE.SELECTED
        imap._selected_mailbox = mailbox
        return mailbox_info, nil
    end

    return nil, response and response.tagged and response.tagged.info or "Select failed"
end

--- 获取邮箱状态
function XiYuanIMAPCommand:status(mailbox, items, callback)
    local imap = self._imap
    if not imap:is_authenticated() then
        return nil, "Not authenticated"
    end

    local items_str = table.concat(items, " ")

    local tag = imap:_next_tag()
    local command = string.format('%s STATUS "%s" (%s)', tag, imap:_escape_string(mailbox), items_str)

    local ok, err = imap:_send_command(command)
    if not ok then
        return nil, err
    end

    local response = imap:_read_response()
    local status_info = nil

    if response and response.untagged then
        for _, resp in ipairs(response.untagged) do
            if resp.command == "STATUS" then
                status_info = {
                    mailbox = resp.mailbox,
                    messages = resp.items and resp.items.MESSAGES,
                    recent = resp.items and resp.items.RECENT,
                    uidnext = resp.items and resp.items.UIDNEXT,
                    uidvalidity = resp.items and resp.items.UIDVALIDITY,
                    unseen = resp.items and resp.items.UNSEEN,
                }
            end
        end
    end

    return status_info, nil
end

--- 创建邮箱
function XiYuanIMAPCommand:create_mailbox(mailbox, callback)
    local imap = self._imap
    if not imap:is_authenticated() then
        return false, "Not authenticated"
    end

    local tag = imap:_next_tag()
    local command = string.format('%s CREATE "%s"', tag, imap:_escape_string(mailbox))

    local ok, err = imap:_send_command(command)
    if not ok then
        return false, err
    end

    local response = imap:_read_response()
    if response and response.tagged then
        if response.tagged.response == XiYuanIMAP.RESPONSE.OK then
            return true, nil
        else
            return false, response.tagged.info or "Create failed"
        end
    end

    return false, "No response"
end

--- 删除邮箱
function XiYuanIMAPCommand:delete_mailbox(mailbox, callback)
    local imap = self._imap
    if not imap:is_authenticated() then
        return false, "Not authenticated"
    end

    local tag = imap:_next_tag()
    local command = string.format('%s DELETE "%s"', tag, imap:_escape_string(mailbox))

    local ok, err = imap:_send_command(command)
    if not ok then
        return false, err
    end

    local response = imap:_read_response()
    if response and response.tagged then
        if response.tagged.response == XiYuanIMAP.RESPONSE.OK then
            return true, nil
        else
            return false, response.tagged.info or "Delete failed"
        end
    end

    return false, "No response"
end

--- 重命名邮箱
function XiYuanIMAPCommand:rename_mailbox(old_name, new_name, callback)
    local imap = self._imap
    if not imap:is_authenticated() then
        return false, "Not authenticated"
    end

    local tag = imap:_next_tag()
    local command = string.format('%s RENAME "%s" "%s"', tag, imap:_escape_string(old_name), imap:_escape_string(new_name))

    local ok, err = imap:_send_command(command)
    if not ok then
        return false, err
    end

    local response = imap:_read_response()
    if response and response.tagged then
        if response.tagged.response == XiYuanIMAP.RESPONSE.OK then
            return true, nil
        else
            return false, response.tagged.info or "Rename failed"
        end
    end

    return false, "No response"
end

--- 关闭邮箱 @en Close
function XiYuanIMAPCommand:close()
    local imap = self._imap
    if not imap:is_selected() then
        return false, "No mailbox selected"
    end

    local tag = imap:_next_tag()
    local command = string.format('%s CLOSE', tag)

    local ok, err = imap:_send_command(command)
    if not ok then
        return false, err
    end

    local response = imap:_read_response()
    if response and response.tagged and response.tagged.response == XiYuanIMAP.RESPONSE.OK then
        imap._state = XiYuanIMAP.STATE.AUTHENTICATED
        imap._selected_mailbox = nil
        return true, nil
    end

    return false, "Close failed"
end

------------------------------------------------------------------------------
-- 邮件操作
------------------------------------------------------------------------------

--- 搜索邮件
function XiYuanIMAPCommand:search(criteria, charset, callback)
    local imap = self._imap
    if not imap:is_selected() then
        return {}, "No mailbox selected"
    end

    local criteria_str
    if type(criteria) == "table" then
        criteria_str = table.concat(criteria, " ")
    else
        criteria_str = tostring(criteria)
    end

    local tag = imap:_next_tag()
    local command
    if charset then
        command = string.format('%s SEARCH CHARSET %s %s', tag, charset, criteria_str)
    else
        command = string.format('%s SEARCH %s', tag, criteria_str)
    end

    local ok, err = imap:_send_command(command)
    if not ok then
        return {}, err
    end

    local response = imap:_read_response()
    local ids = {}

    if response and response.untagged then
        for _, resp in ipairs(response.untagged) do
            if resp.command == "SEARCH" then
                ids = resp.ids or {}
            end
        end
    end

    return ids, nil
end

--- 获取邮件 @en Fetch
function XiYuanIMAPCommand:fetch(ids, attributes, use_uid, callback)
    local imap = self._imap
    if not imap:is_selected() then
        return {}, "No mailbox selected"
    end

    use_uid = use_uid or false
    attributes = attributes or "FULL"

    local id_str
    if type(ids) == "number" then
        id_str = tostring(ids)
    elseif type(ids) == "table" then
        id_str = table.concat(ids, ",")
    else
        id_str = tostring(ids)
    end

    local command_type = use_uid and "UID FETCH" or "FETCH"
    local tag = imap:_next_tag()
    local command = string.format('%s %s %s (%s)', tag, command_type, id_str, attributes)

    local ok, err = imap:_send_command(command)
    if not ok then
        return {}, err
    end

    local response = imap:_read_response()
    local messages = {}

    if response and response.untagged then
        for _, resp in ipairs(response.untagged) do
            if resp.command == "FETCH" then
                table.insert(messages, resp.data)
            end
        end
    end

    return messages, nil
end

--- 存储邮件标志 @en Store
function XiYuanIMAPCommand:store(ids, flags, action, use_uid, callback)
    local imap = self._imap
    if not imap:is_selected() then
        return {}, "No mailbox selected"
    end

    use_uid = use_uid or false
    action = action or "SET"

    local id_str
    if type(ids) == "number" then
        id_str = tostring(ids)
    elseif type(ids) == "table" then
        id_str = table.concat(ids, ",")
    else
        id_str = tostring(ids)
    end

    local flags_str
    if type(flags) == "table" then
        flags_str = "(" .. table.concat(flags, " ") .. ")"
    else
        flags_str = flags
    end

    local command_type = use_uid and "UID STORE" or "STORE"
    local tag = imap:_next_tag()
    local command = string.format('%s %s %s %s %s', tag, command_type, id_str, action, flags_str)

    local ok, err = imap:_send_command(command)
    if not ok then
        return {}, err
    end

    local response = imap:_read_response()
    local results = {}

    if response and response.untagged then
        for _, resp in ipairs(response.untagged) do
            if resp.command == "FETCH" then
                table.insert(results, resp.data)
            end
        end
    end

    return results, nil
end

--- 复制邮件
function XiYuanIMAPCommand:copy(ids, mailbox, use_uid, callback)
    local imap = self._imap
    if not imap:is_selected() then
        return false, "No mailbox selected"
    end

    use_uid = use_uid or false

    local id_str
    if type(ids) == "number" then
        id_str = tostring(ids)
    elseif type(ids) == "table" then
        id_str = table.concat(ids, ",")
    else
        id_str = tostring(ids)
    end

    local command_type = use_uid and "UID COPY" or "COPY"
    local tag = imap:_next_tag()
    local command = string.format('%s %s %s "%s"', tag, command_type, id_str, imap:_escape_string(mailbox))

    local ok, err = imap:_send_command(command)
    if not ok then
        return false, err
    end

    local response = imap:_read_response()
    if response and response.tagged then
        if response.tagged.response == XiYuanIMAP.RESPONSE.OK then
            return true, nil
        else
            return false, response.tagged.info or "Copy failed"
        end
    end

    return false, "Copy failed"
end

--- 标记删除邮件
function XiYuanIMAPCommand:delete_messages(ids, use_uid, callback)
    return self:store(ids, XiYuanIMAP.SYSTEM_FLAG.DELETED, "ADD", use_uid, callback)
end

--- 彻底删除标记的邮件
function XiYuanIMAPCommand:expunge(callback)
    local imap = self._imap
    if not imap:is_selected() then
        return false, "No mailbox selected"
    end

    local tag = imap:_next_tag()
    local command = string.format('%s EXPUNGE', tag)

    local ok, err = imap:_send_command(command)
    if not ok then
        return false, err
    end

    local response = imap:_read_response()
    if response and response.tagged then
        if response.tagged.response == XiYuanIMAP.RESPONSE.OK then
            return true, nil
        else
            return false, response.tagged.info or "Expunge failed"
        end
    end

    return false, "Expunge failed"
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanIMAPCommand
