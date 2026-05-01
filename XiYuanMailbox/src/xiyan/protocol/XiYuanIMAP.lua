--[[
XiYuanIMAP.lua - IMAP4rev1 协议实现

汐源邮箱 - 潮汐之源，连接无限

IMAP4rev1 协议客户端实现，支持邮件收发、文件夹管理。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local ipairs = ipairs
local table = table
local string = string
local os = os
local io = io
local pcall = pcall

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanIMAP - IMAP4rev1 协议客户端
-- @type XiYuanIMAP
local XiYuanIMAP = {}
XiYuanIMAP.__index = XiYuanIMAP
XiYuanIMAP.__name = "XiYuanIMAP"

------------------------------------------------------------------------------
-- IMAP 状态
------------------------------------------------------------------------------

XiYuanIMAP.STATE = {
    DISCONNECTED = "disconnected",
    CONNECTED = "connected",
    AUTHENTICATED = "authenticated",
    SELECTED = "selected",
}

XiYuanIMAP.COMMAND = {
    -- 连接相关
    CAPABILITY = "CAPABILITY",
    NOOP = "NOOP",
    LOGOUT = "LOGOUT",

    -- 认证相关
    LOGIN = "LOGIN",
    AUTHENTICATE = "AUTHENTICATE",

    -- 邮箱操作
    SELECT = "SELECT",
    EXAMINE = "EXAMINE",
    CREATE = "CREATE",
    DELETE = "DELETE",
    RENAME = "RENAME",
    SUBSCRIBE = "SUBSCRIBE",
    UNSUBSCRIBE = "UNSUBSCRIBE",
    LIST = "LIST",
    LSUB = "LSUB",
    STATUS = "STATUS",

    -- 邮件操作
    CHECK = "CHECK",
    CLOSE = "CLOSE",
    EXPUNGE = "EXPUNGE",
    SEARCH = "SEARCH",
    FETCH = "FETCH",
    STORE = "STORE",
    COPY = "COPY",
    MOVE = "MOVE",

    -- 扩展
    ID = "ID",
}

------------------------------------------------------------------------------
-- 响应标签
------------------------------------------------------------------------------

XiYuanIMAP.RESPONSE = {
    OK = "OK",
    NO = "NO",
    BAD = "BAD",
    UNTAGGED = "*",
    TAGGED = "+",
}

------------------------------------------------------------------------------
-- 邮件属性
------------------------------------------------------------------------------

XiYuanIMAP.ATTR = {
    -- 基本属性
    ALL = "ALL",
    FAST = "FAST",
    FULL = "FULL",

    -- 邮件属性
    ENVELOPE = "ENVELOPE",
    FLAGS = "FLAGS",
    INTERNALDATE = "INTERNALDATE",
    RFC822 = "RFC822",
    RFC822_HEADER = "RFC822.HEADER",
    RFC822_TEXT = "RFC822.TEXT",
    RFC822_SIZE = "RFC822.SIZE",
    BODY = "BODY",
    BODYSTRUCTURE = "BODYSTRUCTURE",
    UID = "UID",
    MODSEQ = "MODSEQ",

    -- 邮箱状态
    MESSAGES = "MESSAGES",
    RECENT = "RECENT",
    UIDNEXT = "UIDNEXT",
    UIDVALIDITY = "UIDVALIDITY",
    UNSEEN = "UNSEEN",
}

------------------------------------------------------------------------------
-- 系统标志
------------------------------------------------------------------------------

XiYuanIMAP.SYSTEM_FLAG = {
    SEEN = "\\Seen",
    ANSWERED = "\\Answered",
    FLAGGED = "\\Flagged",
    DELETED = "\\Deleted",
    DRAFT = "\\Draft",
    RECENT = "\\Recent",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建 IMAP 客户端
-- @tparam table options 配置选项
-- @treturn XiYuanIMAP IMAP 客户端实例
function XiYuanIMAP.new(options)
    local self = setmetatable({}, XiYuanIMAP)

    -- 配置
    self._options = {
        host = options.host or "localhost",
        port = options.port or 993,
        ssl = options.ssl ~= false,  -- 默认使用 SSL
        timeout = options.timeout or 30,
        username = options.username or "",
        password = options.password or "",
    }

    -- 状态
    self._state = XiYuanIMAP.STATE.DISCONNECTED
    self._tag_counter = 0
    self._selected_mailbox = nil
    self._capabilities = {}
    self._mailboxes = {}

    -- 连接
    self._socket = nil
    self._buffer = ""

    -- 回调
    self._on_connect = options.on_connect
    self._on_error = options.on_error
    self._on_response = options.on_response

    return self
end

------------------------------------------------------------------------------
-- 连接管理
------------------------------------------------------------------------------

--- 连接服务器
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
function XiYuanIMAP:connect(callback)
    if self._state ~= XiYuanIMAP.STATE.DISCONNECTED then
        return false, "Already connected"
    end

    -- 模拟连接（在实际环境中使用 socket）
    local socket_impl = self:_create_socket()
    if not socket_impl then
        return false, "Failed to create socket"
    end

    self._socket = socket_impl
    self._state = XiYuanIMAP.STATE.CONNECTED

    -- 获取能力
    local ok, err = self:_send_command("CAPABILITY")
    if ok then
        self:_parse_capabilities()
    end

    -- 触发回调
    if self._on_connect then
        self._on_connect(self)
    end

    return true, nil
end

--- 创建 socket（模拟实现）
function XiYuanIMAP:_create_socket()
    -- 在实际实现中，这里会创建真实的 TCP socket
    -- 目前返回模拟 socket
    return {
        _connected = true,
        send = function(_, data) return true end,
        receive = function(_, size) return "" end,
        close = function(_) end,
    }
end

--- 断开连接
function XiYuanIMAP:disconnect()
    if self._state == XiYuanIMAP.STATE.DISCONNECTED then
        return true
    end

    -- 发送 LOGOUT
    if self._socket then
        self:_send_command("LOGOUT")
        self._socket:close()
        self._socket = nil
    end

    self._state = XiYuanIMAP.STATE.DISCONNECTED
    self._selected_mailbox = nil

    return true
end

--- 检查连接状态
-- @treturn boolean 是否已连接
function XiYuanIMAP:is_connected()
    return self._state ~= XiYuanIMAP.STATE.DISCONNECTED
end

--- 检查是否已认证
-- @treturn boolean 是否已认证
function XiYuanIMAP:is_authenticated()
    return self._state == XiYuanIMAP.STATE.AUTHENTICATED or
           self._state == XiYuanIMAP.STATE.SELECTED
end

--- 检查是否已选择邮箱
-- @treturn boolean 是否已选择邮箱
function XiYuanIMAP:is_selected()
    return self._state == XiYuanIMAP.STATE.SELECTED
end

--- 获取当前状态
-- @treturn string 当前状态
function XiYuanIMAP:get_state()
    return self._state
end

--- 获取当前邮箱
-- @treturn string 当前邮箱
function XiYuanIMAP:get_selected_mailbox()
    return self._selected_mailbox
end

------------------------------------------------------------------------------
-- 认证
------------------------------------------------------------------------------

--- 登录
-- @tparam string username 用户名
-- @tparam string password 密码
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
function XiYuanIMAP:login(username, password, callback)
    if not self:is_connected() then
        return false, "Not connected"
    end

    if self:is_authenticated() then
        return false, "Already authenticated"
    end

    username = username or self._options.username
    password = password or self._options.password

    -- 发送 LOGIN 命令
    local tag = self:_next_tag()
    local command = string.format('%s LOGIN "%s" "%s"', tag, self:_escape_string(username), self:_escape_string(password))

    local ok, err = self:_send_command(command)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if response then
        if response.tagged and response.tagged.tag == tag then
            if response.tagged.response == XiYuanIMAP.RESPONSE.OK then
                self._state = XiYuanIMAP.STATE.AUTHENTICATED
                self._options.username = username
                return true, nil
            else
                return false, response.tagged.info or "Login failed"
            end
        end
    end

    return false, "No response"
end

--- 认证（使用 AUTHENTICATE）
-- @tparam string mechanism 认证机制 (PLAIN, LOGIN, CRAM-MD5 等)
-- @tparam function auth_func 认证函数
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
function XiYuanIMAP:authenticate(mechanism, auth_func, callback)
    if not self:is_connected() then
        return false, "Not connected"
    end

    if self:is_authenticated() then
        return false, "Already authenticated"
    end

    -- 检查服务器是否支持该机制
    if not self._capabilities[mechanism] and not self._capabilities["AUTH=" .. mechanism] then
        return false, "Authentication mechanism not supported"
    end

    local tag = self:_next_tag()
    local command = string.format('%s AUTHENTICATE %s', tag, mechanism)

    local ok, err = self:_send_command(command)
    if not ok then
        return false, err
    end

    -- 获取服务器挑战
    local challenge = self:_read_line()
    if not challenge or challenge:sub(1, 1) ~= "+" then
        return false, "Invalid challenge"
    end

    -- 生成响应
    local response_data = auth_func(challenge:sub(3):gsub("%s+", ""))
    local response = "+ " .. response_data .. "\r\n"

    self:_send_raw(response)

    -- 读取最终响应
    local response_obj = self:_read_response()
    if response_obj and response_obj.tagged then
        if response_obj.tagged.response == XiYuanIMAP.RESPONSE.OK then
            self._state = XiYuanIMAP.STATE.AUTHENTICATED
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
-- @tparam string reference 引用
-- @tparam string mailbox 邮箱名称（支持通配符）
-- @tparam function callback 回调函数
-- @treturn table, string 邮箱列表和错误信息
function XiYuanIMAP:list_mailboxes(reference, mailbox, callback)
    if not self:is_authenticated() then
        return {}, "Not authenticated"
    end

    reference = reference or ""
    mailbox = mailbox or "*"

    local tag = self:_next_tag()
    local command = string.format('%s LIST "%s" "%s"', tag, self:_escape_string(reference), self:_escape_string(mailbox))

    local ok, err = self:_send_command(command)
    if not ok then
        return {}, err
    end

    local mailboxes = {}
    local response = self:_read_response()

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

    self._mailboxes = mailboxes
    return mailboxes, nil
end

--- 选择邮箱
-- @tparam string mailbox 邮箱名称
-- @tparam function callback 回调函数
-- @treturn table, string 邮箱信息和错误信息
function XiYuanIMAP:select_mailbox(mailbox, callback)
    if not self:is_authenticated() then
        return nil, "Not authenticated"
    end

    local tag = self:_next_tag()
    local command = string.format('%s SELECT "%s"', tag, self:_escape_string(mailbox))

    local ok, err = self:_send_command(command)
    if not ok then
        return nil, err
    end

    local response = self:_read_response()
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
        self._state = XiYuanIMAP.STATE.SELECTED
        self._selected_mailbox = mailbox
        return mailbox_info, nil
    end

    return nil, response and response.tagged and response.tagged.info or "Select failed"
end

--- 获取邮箱状态
-- @tparam string mailbox 邮箱名称
-- @tparam table items 要查询的项目
-- @tparam function callback 回调函数
-- @treturn table, string 状态信息和错误信息
function XiYuanIMAP:status(mailbox, items, callback)
    if not self:is_authenticated() then
        return nil, "Not authenticated"
    end

    local items_str = table.concat(items, " ")

    local tag = self:_next_tag()
    local command = string.format('%s STATUS "%s" (%s)', tag, self:_escape_string(mailbox), items_str)

    local ok, err = self:_send_command(command)
    if not ok then
        return nil, err
    end

    local response = self:_read_response()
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
-- @tparam string mailbox 邮箱名称
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
function XiYuanIMAP:create_mailbox(mailbox, callback)
    if not self:is_authenticated() then
        return false, "Not authenticated"
    end

    local tag = self:_next_tag()
    local command = string.format('%s CREATE "%s"', tag, self:_escape_string(mailbox))

    local ok, err = self:_send_command(command)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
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
-- @tparam string mailbox 邮箱名称
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
function XiYuanIMAP:delete_mailbox(mailbox, callback)
    if not self:is_authenticated() then
        return false, "Not authenticated"
    end

    local tag = self:_next_tag()
    local command = string.format('%s DELETE "%s"', tag, self:_escape_string(mailbox))

    local ok, err = self:_send_command(command)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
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
-- @tparam string old_name 旧名称
-- @tparam string new_name 新名称
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
function XiYuanIMAP:rename_mailbox(old_name, new_name, callback)
    if not self:is_authenticated() then
        return false, "Not authenticated"
    end

    local tag = self:_next_tag()
    local command = string.format('%s RENAME "%s" "%s"', tag, self:_escape_string(old_name), self:_escape_string(new_name))

    local ok, err = self:_send_command(command)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if response and response.tagged then
        if response.tagged.response == XiYuanIMAP.RESPONSE.OK then
            return true, nil
        else
            return false, response.tagged.info or "Rename failed"
        end
    end

    return false, "No response"
end

--- 关闭邮箱
function XiYuanIMAP:close()
    if not self:is_selected() then
        return false, "No mailbox selected"
    end

    local tag = self:_next_tag()
    local command = string.format('%s CLOSE', tag)

    local ok, err = self:_send_command(command)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
    if response and response.tagged and response.tagged.response == XiYuanIMAP.RESPONSE.OK then
        self._state = XiYuanIMAP.STATE.AUTHENTICATED
        self._selected_mailbox = nil
        return true, nil
    end

    return false, "Close failed"
end

------------------------------------------------------------------------------
-- 邮件操作
------------------------------------------------------------------------------

--- 搜索邮件
-- @tparam table criteria 搜索条件
-- @tparam string charset 字符集（可选）
-- @tparam function callback 回调函数
-- @treturn table, string 邮件 ID 列表和错误信息
function XiYuanIMAP:search(criteria, charset, callback)
    if not self:is_selected() then
        return {}, "No mailbox selected"
    end

    -- 构建搜索条件
    local criteria_str
    if type(criteria) == "table" then
        criteria_str = table.concat(criteria, " ")
    else
        criteria_str = tostring(criteria)
    end

    local tag = self:_next_tag()
    local command
    if charset then
        command = string.format('%s SEARCH CHARSET %s %s', tag, charset, criteria_str)
    else
        command = string.format('%s SEARCH %s', tag, criteria_str)
    end

    local ok, err = self:_send_command(command)
    if not ok then
        return {}, err
    end

    local response = self:_read_response()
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

--- 获取邮件
-- @tparam table|number ids 邮件 ID 或 UID 列表（或者单个 ID）
-- @tparam string attributes 要获取的属性
-- @tparam boolean use_uid 是否使用 UID
-- @tparam function callback 回调函数
-- @treturn table, string 邮件数据和错误信息
function XiYuanIMAP:fetch(ids, attributes, use_uid, callback)
    if not self:is_selected() then
        return {}, "No mailbox selected"
    end

    use_uid = use_uid or false
    attributes = attributes or "FULL"

    -- 处理 ID
    local id_str
    if type(ids) == "number" then
        id_str = tostring(ids)
    elseif type(ids) == "table" then
        id_str = table.concat(ids, ",")
    else
        id_str = tostring(ids)
    end

    local command_type = use_uid and "UID FETCH" or "FETCH"
    local tag = self:_next_tag()
    local command = string.format('%s %s %s (%s)', tag, command_type, id_str, attributes)

    local ok, err = self:_send_command(command)
    if not ok then
        return {}, err
    end

    local response = self:_read_response()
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

--- 存储邮件标志
-- @tparam table|number ids 邮件 ID
-- @tparam string flags 标志
-- @tparam string action 操作（SET/ADD/REMOVE）
-- @tparam boolean use_uid 是否使用 UID
-- @tparam function callback 回调函数
-- @treturn table, string 结果和错误信息
function XiYuanIMAP:store(ids, flags, action, use_uid, callback)
    if not self:is_selected() then
        return {}, "No mailbox selected"
    end

    use_uid = use_uid or false
    action = action or "SET"

    -- 处理 ID
    local id_str
    if type(ids) == "number" then
        id_str = tostring(ids)
    elseif type(ids) == "table" then
        id_str = table.concat(ids, ",")
    else
        id_str = tostring(ids)
    end

    -- 构建 flags
    local flags_str
    if type(flags) == "table" then
        flags_str = "(" .. table.concat(flags, " ") .. ")"
    else
        flags_str = flags
    end

    local command_type = use_uid and "UID STORE" or "STORE"
    local tag = self:_next_tag()
    local command = string.format('%s %s %s %s %s', tag, command_type, id_str, action, flags_str)

    local ok, err = self:_send_command(command)
    if not ok then
        return {}, err
    end

    local response = self:_read_response()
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
-- @tparam table|number ids 邮件 ID
-- @tparam string mailbox 目标邮箱
-- @tparam boolean use_uid 是否使用 UID
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
function XiYuanIMAP:copy(ids, mailbox, use_uid, callback)
    if not self:is_selected() then
        return false, "No mailbox selected"
    end

    use_uid = use_uid or false

    -- 处理 ID
    local id_str
    if type(ids) == "number" then
        id_str = tostring(ids)
    elseif type(ids) == "table" then
        id_str = table.concat(ids, ",")
    else
        id_str = tostring(ids)
    end

    local command_type = use_uid and "UID COPY" or "COPY"
    local tag = self:_next_tag()
    local command = string.format('%s %s %s "%s"', tag, command_type, id_str, self:_escape_string(mailbox))

    local ok, err = self:_send_command(command)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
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
-- @tparam table|number ids 邮件 ID
-- @tparam boolean use_uid 是否使用 UID
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
function XiYuanIMAP:delete_messages(ids, use_uid, callback)
    return self:store(ids, XiYuanIMAP.SYSTEM_FLAG.DELETED, "ADD", use_uid, callback)
end

--- 彻底删除标记的邮件
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
function XiYuanIMAP:expunge(callback)
    if not self:is_selected() then
        return false, "No mailbox selected"
    end

    local tag = self:_next_tag()
    local command = string.format('%s EXPUNGE', tag)

    local ok, err = self:_send_command(command)
    if not ok then
        return false, err
    end

    local response = self:_read_response()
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
-- 工具方法
------------------------------------------------------------------------------

--- 生成下一个标签
-- @treturn string 标签
function XiYuanIMAP:_next_tag()
    self._tag_counter = self._tag_counter + 1
    return string.format("X%04d", self._tag_counter)
end

--- 发送命令
function XiYuanIMAP:_send_command(command)
    if not self._socket then
        return false, "Not connected"
    end

    local data = command .. "\r\n"
    return self._socket:send(data)
end

--- 发送原始数据
function XiYuanIMAP:_send_raw(data)
    if not self._socket then
        return false
    end
    return self._socket:send(data)
end

--- 读取一行
function XiYuanIMAP:_read_line()
    if not self._socket then
        return nil
    end

    local line = self._socket:receive("*l")
    if line then
        return line .. "\r\n"
    end
    return nil
end

--- 读取响应
function XiYuanIMAP:_read_response()
    local response = {
        tagged = nil,
        untagged = {},
    }

    local lines = {}
    local in_literal = false
    local literal_size = 0
    local literal_data = ""

    while true do
        local line = self:_read_line()
        if not line then
            break
        end

        -- 去除 CRLF
        line = line:gsub("\r\n$", "")

        -- 处理字面量
        if in_literal then
            literal_data = literal_data .. line
            if #literal_data >= literal_size then
                in_literal = false
                literal_size = 0
                line = literal_data
                literal_data = ""
            else
                goto continue
            end
        end

        -- 检查字面量
        if line:match("%{%d+%}$") or line:match("%{%d%+%}$") then
            literal_size = tonumber(line:match("{%d+}"))
            in_literal = true
            goto continue
        end

        table.insert(lines, line)

        -- 检查是否完成
        if line:match("^%*%s+") or line:match("^[A-Z0-9]+%s+") then
            if line:find("OK") or line:find("NO") or line:find("BAD") then
                break
            end
        end

        ::continue::
    end

    -- 解析响应
    for _, line in ipairs(lines) do
        local parsed = self:_parse_line(line)
        if parsed then
            if parsed.tagged then
                response.tagged = parsed.tagged
            elseif parsed.untagged then
                table.insert(response.untagged, parsed.untagged)
            end
        end
    end

    return response
end

--- 解析一行
function XiYuanIMAP:_parse_line(line)
    -- 解析 tagged 响应
    local tag, response, info = line:match("^([A-Z0-9]+)%s+(OK|NO|BAD)%s*(.*)")
    if tag then
        return { tagged = { tag = tag, response = response, info = info } }
    end

    -- 解析 untagged 响应
    if line:sub(1, 2) == "* " then
        local rest = line:sub(3)

        -- EXISTS
        local count = rest:match("^([%d]+)%s+EXISTS")
        if count then
            return { untagged = { command = "EXISTS", count = tonumber(count) } }
        end

        -- RECENT
        count = rest:match("^([%d]+)%s+RECENT")
        if count then
            return { untagged = { command = "RECENT", count = tonumber(count) } }
        end

        -- FLAGS
        local flags_str = rest:match("^FLAGS%s+(%b())")
        if flags_str then
            local flags = {}
            for flag in flags_str:gmatch("%S+") do
                table.insert(flags, flag)
            end
            return { untagged = { command = "FLAGS", flags = flags } }
        end

        -- OK
        local info = rest:match("^OK%s*[%[%]]*(.*)")
        if info then
            return { untagged = { command = "OK", info = info } }
        end

        -- NO
        info = rest:match("^NO%s*(.*)")
        if info then
            return { untagged = { command = "NO", info = info } }
        end

        -- BAD
        info = rest:match("^BAD%s*(.*)")
        if info then
            return { untagged = { command = "BAD", info = info } }
        end

        -- LIST
        local attrs_str, delimiter, mailbox = rest:match('^LIST%s+(%b())%s+(".-")%s+(".-")')
        if attrs_str and delimiter and mailbox then
            local attributes = {}
            for attr in attrs_str:gmatch("%S+") do
                table.insert(attributes, attr)
            end
            return { untagged = { command = "LIST", attributes = attributes, delimiter = delimiter, mailbox = mailbox } }
        end

        -- SEARCH
        local ids_str = rest:match("^SEARCH%s+(.+)")
        if ids_str then
            local ids = {}
            for id in ids_str:gmatch("%d+") do
                table.insert(ids, tonumber(id))
            end
            return { untagged = { command = "SEARCH", ids = ids } }
        end

        -- FETCH
        local id, fetch_data = rest:match("^([%d]+)%s+FETCH%s+(.+)")
        if id then
            return { untagged = { command = "FETCH", id = tonumber(id), data = self:_parse_fetch_data(fetch_data) } }
        end

        return { untagged = { command = "UNKNOWN", raw = rest } }
    end

    -- 继续 (continuation)
    if line:sub(1, 2) == "+ " then
        return { continuation = true, data = line:sub(3) }
    end

    return nil
end

--- 解析 FETCH 数据
function XiYuanIMAP:_parse_fetch_data(data)
    local result = {}

    -- 解析简单的 key value
    for key, value in data:gmatch("(%w+)%s+(.-)%s*") do
        if key == "UID" then
            result.uid = tonumber(value)
        elseif key == "SEQ" then
            result.seq = tonumber(value)
        elseif key:find("BODY") then
            result.body = value
        elseif key:find("FLAGS") then
            local flags = {}
            for flag in value:gmatch("%S+") do
                table.insert(flags, flag)
            end
            result.flags = flags
        end
    end

    return result
end

--- 解析能力
function XiYuanIMAP:_parse_capabilities()
    local response = self:_read_response()
    if response and response.untagged then
        for _, resp in ipairs(response.untagged) do
            if resp.command == "OK" and resp.info then
                local caps = resp.info:match("CAPABILITY%s+(.+)")
                if caps then
                    for cap in caps:gmatch("%S+") do
                        self._capabilities[cap:upper()] = true
                    end
                end
            end
        end
    end
end

--- 转义字符串
function XiYuanIMAP:_escape_string(str)
    -- 转义双引号和反斜杠
    return str:gsub('[\\"]', "\\%1")
end

------------------------------------------------------------------------------
-- 别名方法
------------------------------------------------------------------------------

--- 简化搜索
function XiYuanIMAP:search_all(callback)
    return self:search({"ALL"}, nil, callback)
end

function XiYuanIMAP:search_unseen(callback)
    return self:search({"UNSEEN"}, nil, callback)
end

function XiYuanIMAP:search_from(address, callback)
    return self:search({"FROM", self:_escape_quoted(address)}, nil, callback)
end

function XiYuanIMAP:search_to(address, callback)
    return self:search({"TO", self:_escape_quoted(address)}, nil, callback)
end

function XiYuanIMAP:search_subject(text, callback)
    return self:search({"SUBJECT", self:_escape_quoted(text)}, nil, callback)
end

function XiYuanIMAP:search_flagged(callback)
    return self:search({"FLAGGED"}, nil, callback)
end

function XiYuanIMAP:search_deleted(callback)
    return self:search({"DELETED"}, nil, callback)
end

function XiYuanIMAP:search_since(date, callback)
    return self:search({"SINCE", date}, nil, callback)
end

function XiYuanIMAP:search_before(date, callback)
    return self:search({"BEFORE", date}, nil, callback)
end

--- 转义引用字符串
function XiYuanIMAP:_escape_quoted(str)
    return '"' .. self:_escape_string(str) .. '"'
end

--- 标记为已读
function XiYuanIMAP:mark_read(ids, use_uid, callback)
    return self:store(ids, XiYuanIMAP.SYSTEM_FLAG.SEEN, "ADD", use_uid, callback)
end

--- 标记为未读
function XiYuanIMAP:mark_unread(ids, use_uid, callback)
    return self:store(ids, XiYuanIMAP.SYSTEM_FLAG.SEEN, "REMOVE", use_uid, callback)
end

--- 标记为已回复
function XiYuanIMAP:mark_answered(ids, use_uid, callback)
    return self:store(ids, XiYuanIMAP.SYSTEM_FLAG.ANSWERED, "ADD", use_uid, callback)
end

--- 获取邮件完整内容
function XiYuanIMAP:get_message(id, use_uid, callback)
    return self:fetch(id, "RFC822", use_uid, callback)
end

--- 获取邮件头部
function XiYuanIMAP:get_headers(id, use_uid, callback)
    return self:fetch(id, "RFC822.HEADER", use_uid, callback)
end

--- 获取邮件文本
function XiYuanIMAP:get_body(id, use_uid, callback)
    return self:fetch(id, "RFC822.TEXT", use_uid, callback)
end

--- 获取邮件结构
function XiYuanIMAP:get_structure(id, use_uid, callback)
    return self:fetch(id, "BODYSTRUCTURE", use_uid, callback)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanIMAP
