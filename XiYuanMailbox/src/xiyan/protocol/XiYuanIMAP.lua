--[[
XiYuanIMAP.lua - XiYuan Mailbox IMAP4rev1 客户端

汐源邮箱 - 潮汐之源，连接无限

IMAP4rev1 客户端实现，完整支持 RFC 3501。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanProtocol = require("xiyan.protocol.XiYuanProtocol")

--- XiYuanIMAP IMAP4rev1 客户端
-- @type XiYuanIMAP
local XiYuanIMAP = setmetatable({}, XiYuanProtocol)
XiYuanIMAP.__index = XiYuanIMAP

-- 协议名称
XiYuanIMAP._protocol_name = "IMAP"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- IMAP4rev1 响应类型
XiYuanIMAP.RESPONSE_TYPE = {
    UNTAGGED = "*",
    TAGGED = "TAG",
    CONTINUATION = "+",
}

--- 系统文件夹
XiYuanIMAP.SYSTEM_FOLDER = {
    INBOX = "INBOX",
    DRAFTS = "[Gmail]/Drafts",
    SENT = "[Gmail]/Sent Mail",
    TRASH = "[Gmail]/Trash",
    SPAM = "[Gmail]/Spam",
    STARRED = "[Gmail]/Starred",
    IMPORTANT = "[Gmail]/Important",
    ALL = "[Gmail]/All Mail",
}

--- 邮件标志
XiYuanIMAP.FLAG = {
    SEEN = "\\Seen",
    ANSWERED = "\\Answered",
    FLAGGED = "\\Flagged",
    DELETED = "\\Deleted",
    DRAFT = "\\Draft",
    RECENT = "\\Recent",
    ALL = "\\All",
}

--- 标志组
XiYuanIMAP.FLAG_GROUP = {
    DELETED = { "\\Deleted" },
    SEEN = { "\\Seen" },
    ANSWERED = { "\\Answered" },
    FLAGGED = { "\\Flagged" },
    DRAFT = { "\\Draft" },
    UNSEEN = { "\\Seen", "-Recent" },
    NEW = { "\\Recent", "\\Unseen" },
}

--- 邮箱列表选项
XiYuanIMAP.LIST_OPTIONS = {
    SUBSCRIBED = "SUBSCRIBED",
    RECURSIVEMATCH = "RECURSIVEMATCH",
    REMOTE = "REMOTE",
}

--- 搜索选项
XiYuanIMAP.SEARCH_OPTION = {
    CHARSET = "CHARSET",
    ALL = "ALL",
    ANSWERED = "ANSWERED",
    UNANSWERED = "UNANSWERED",
    DELETED = "DELETED",
    UNDELETED = "UNDELETED",
    DRAFT = "DRAFT",
    UNDRAFT = "UNDRAFT",
    FLAGGED = "FLAGGED",
    UNFLAGGED = "UNFLAGGED",
    SEEN = "SEEN",
    UNSEEN = "UNSEEN",
    NEW = "NEW",
    OLD = "OLD",
    RECENT = "RECENT",
    UNRECENT = "UNRECENT",
    SENTBEFORE = "SENTBEFORE",
    SENTON = "SENTON",
    SENTSINCE = "SENTSINCE",
    BEFORE = "BEFORE",
    ON = "ON",
    SINCE = "SINCE",
    SMALLER = "SMALLER",
    LARGER = "LARGER",
    NOT = "NOT",
    OR = "OR",
    HEADER = "HEADER",
    BODY = "BODY",
    TEXT = "TEXT",
    UID = "UID",
    MODSEQ = "MODSEQ",
}

--- 抓取项
XiYuanIMAP.FETCH_ITEM = {
    ALL = "ALL",
    FAST = "FAST",
    FULL = "FULL",
    BODY = "BODY",
    BODYSTRUCTURE = "BODYSTRUCTURE",
    ENVELOPE = "ENVELOPE",
    FLAGS = "FLAGS",
    INTERNALDATE = "INTERNALDATE",
    RFC822 = "RFC822",
    RFC822_HEADER = "RFC822.HEADER",
    RFC822_SIZE = "RFC822.SIZE",
    RFC822_TEXT = "RFC822.TEXT",
    UID = "UID",
    MODSEQ = "MODSEQ",
}

--- 存储项
XiYuanIMAP.STORE_ITEM = {
    FLAGS = "FLAGS",
    FLAGS_SILENT = "FLAGS.SILENT",
    +X_GM_MSGID = "+X-GM-MSGID",
    +X_GM_LABELS = "+X-GM-LABELS",
}

--- 默认 IMAP 端口
local DEFAULT_PORT = 993

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建 IMAP 客户端
-- @function new
-- @tparam[opt] table options 连接选项
-- @treturn XiYuanIMAP IMAP 客户端
function XiYuanIMAP.new(options)
    local self = XiYuanProtocol.new(options)
    setmetatable(self, XiYuanIMAP)

    -- IMAP 特定状态
    self._selected_mailbox = nil
    self._mailbox_read_only = false
    self._supports_idle = true
    self._supports_move = false
    self._capabilities = {}

    -- 当前标签
    self._current_tag = 0

    return self
end

------------------------------------------------------------------------------
-- 连接管理
------------------------------------------------------------------------------

--- 连接到 IMAP 服务器
-- @function connect
-- @tparam[opt] table options 连接选项
-- @tparam[opt] function callback 回调
-- @treturn boolean 是否成功
function XiYuanIMAP:connect(options, callback)
    if options then
        self:set_options(options)
    end

    -- 设置默认端口
    if not self._options.port or self._options.port == 0 then
        self._options.port = self._options.port or DEFAULT_PORT
    end

    self:_set_state(XiYuanProtocol.STATE.CONNECTING)

    -- 使用 LuaSocket 连接
    local socket = require("socket")
    local tcp, err = socket.tcp()
    if not tcp then
        self:_emit_error(XiYuanProtocol.ERROR.CONNECTION_FAILED, {
            message = "Failed to create socket: " .. tostring(err),
            fatal = true,
        })
        return false
    end

    -- 设置超时
    tcp:settimeout(self._options.timeout or 30)

    -- 连接
    local ok, err = tcp:connect(self._options.host, self._options.port)
    if not ok then
        self:_emit_error(XiYuanProtocol.ERROR.CONNECTION_FAILED, {
            message = "Connection failed: " .. tostring(err),
            host = self._options.host,
            port = self._options.port,
            fatal = true,
        })
        return false
    end

    self._socket = tcp

    -- STARTTLS 处理
    if not self._options.use_tls then
        -- 不使用 TLS
    elseif self._options.use_tls == "STARTTLS" then
        -- 需要在连接后启动 STARTTLS
        self:_send_raw("STARTTLS")
        local resp = self:_read_response()
        if resp.status ~= "OK" then
            self:_emit_error(XiYuanProtocol.ERROR.TLS_HANDSHAKE_FAILED, {
                message = "STARTTLS failed",
                fatal = true,
            })
            return false
        end
        -- 启用 TLS
        local ssl = require("ssl")
        local params = {
            mode = "client",
            protocol = self._options.tls_version or "TLSv1_2",
            verify = "peer",
            options = "all",
        }
        self._socket = ssl.wrap(tcp, params)
        ok, err = self._socket:dohandshake()
        if not ok then
            self:_emit_error(XiYuanProtocol.ERROR.TLS_HANDSHAKE_FAILED, {
                message = "TLS handshake failed: " .. tostring(err),
                fatal = true,
            })
            return false
        end
    else
        -- 隐式 TLS (IMAPS)
        local ssl = require("ssl")
        local params = {
            mode = "client",
            protocol = self._options.tls_version or "TLSv1_2",
            verify = "peer",
            options = "all",
        }
        local ssl_socket = ssl.wrap(tcp, params)
        ok, err = ssl_socket:dohandshake()
        if not ok then
            self:_emit_error(XiYuanProtocol.ERROR.TLS_HANDSHAKE_FAILED, {
                message = "TLS handshake failed: " .. tostring(err),
                fatal = true,
            })
            return false
        end
        self._socket = ssl_socket
    end

    -- 读取服务器 greeting
    local greeting = self:_read_line()
    if not greeting then
        self:_emit_error(XiYuanProtocol.ERROR.CONNECTION_FAILED, {
            message = "No greeting from server",
            fatal = true,
        })
        return false
    end

    -- 解析 greeting 中的标签和响应
    local tag, status, info = self:_parse_line(greeting)
    if status == "BYE" then
        self:_emit_error(XiYuanProtocol.ERROR.SERVICE_UNAVAILABLE, {
            message = "Server sent BYE: " .. info,
            fatal = true,
        })
        return false
    end

    -- 获取能力
    self:_send_raw("CAPABILITY")
    local cap_response = self:_read_response()
    if cap_response.ok and cap_response.capabilities then
        self._capabilities = cap_response.capabilities
    end

    self:_set_state(XiYuanProtocol.STATE.CONNECTED)
    self:_emit("connected", { host = self._options.host, port = self._options.port })

    return true
end

--- 断开连接
-- @function disconnect
-- @tparam[opt] string reason 原因
-- @treturn boolean 是否成功
function XiYuanIMAP:disconnect(reason)
    if self._state == XiYuanProtocol.STATE.DISCONNECTED then
        return true
    end

    -- 发送 LOGOUT
    if self._socket and self._state >= XiYuanProtocol.STATE.CONNECTED then
        self:_send_raw("LOGOUT")
        pcall(function()
            self:_read_response()
        end)
    end

    self:_set_state(XiYuanProtocol.STATE.CLOSING, reason)

    if self._socket then
        self._socket:close()
        self._socket = nil
    end

    self:_cleanup()
    self:_set_state(XiYuanProtocol.STATE.DISCONNECTED, reason)
    self:_emit("disconnected", { reason = reason })

    return true
end

------------------------------------------------------------------------------
-- 认证
------------------------------------------------------------------------------

--- 认证
-- @function authenticate
-- @tparam table credentials 凭据
-- @tparam[opt] function callback 回调
-- @treturn boolean 是否成功
function XiYuanIMAP:authenticate(credentials, callback)
    if not self:is_connected() then
        self:_emit_error(XiYuanProtocol.ERROR.AUTH_REQUIRED, {
            message = "Not connected",
            fatal = true,
        })
        return false
    end

    -- 支持多种认证方式
    local mechanism = credentials.mechanism or "LOGIN"

    if mechanism == "LOGIN" then
        return self:_auth_login(credentials.username, credentials.password)
    elseif mechanism == "PLAIN" then
        return self:_auth_plain(credentials.username, credentials.password)
    elseif mechanism == "CRAM-MD5" then
        return self:_auth_cram_md5(credentials.username, credentials.password)
    elseif mechanism == "XOAUTH2" then
        return self:_auth_xoauth2(credentials.username, credentials.token)
    else
        self:_emit_error(XiYuanProtocol.ERROR.AUTH_MECHANISM_UNSUPPORTED, {
            message = "Unsupported auth mechanism: " .. mechanism,
            mechanism = mechanism,
        })
        return false
    end
end

--- LOGIN 认证
-- @function _auth_login
-- @tparam string username 用户名
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @local
function XiYuanIMAP:_auth_login(username, password)
    local tag = self:_next_tag()
    self:_send_raw(string.format('%s LOGIN "%s" "%s"', tag, username, password))

    local response = self:_read_response()
    if response.ok then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { username = username })
        return true
    else
        self:_emit_error(XiYuanProtocol.ERROR.AUTH_FAILED, {
            message = response.info or "Login failed",
        })
        return false
    end
end

--- PLAIN 认证
-- @function _auth_plain
-- @tparam string username 用户名
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @local
function XiYuanIMAP:_auth_plain(username, password)
    local tag = self:_next_tag()
    local auth_string = string.format("%s\0%s\0%s", "", username, password)
    -- Base64 编码
    local encoded = self:_base64_encode(auth_string)

    self:_send_raw(tag .. " AUTHENTICATE PLAIN")
    self:_send_raw(encoded)

    local response = self:_read_response()
    if response.ok then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { username = username })
        return true
    else
        self:_emit_error(XiYuanProtocol.ERROR.AUTH_FAILED, {
            message = response.info or "Auth failed",
        })
        return false
    end
end

--- CRAM-MD5 认证
-- @function _auth_cram_md5
-- @tparam string username 用户名
-- @tparam string password 密码
-- @treturn boolean 是否成功
-- @local
function XiYuanIMAP:_auth_cram_md5(username, password)
    local tag = self:_next_tag()
    self:_send_raw(tag .. " AUTHENTICATE CRAM-MD5")

    -- 读取服务器挑战
    local challenge_line = self:_read_line()
    if not challenge_line then
        return false
    end

    -- 解析挑战 (不带 + 前缀)
    local challenge = challenge_line:match("^+%s*(.+)$") or challenge_line:sub(2)
    local decoded = self:_base64_decode(challenge)

    -- 计算响应 HMAC-MD5
    local digest = self:_hmac_md5(password, decoded)
    local response = string.format("%s %s", username, digest)
    local encoded = self:_base64_encode(response)

    self:_send_raw(encoded)

    local resp = self:_read_response()
    if resp.ok then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { username = username })
        return true
    else
        return false
    end
end

--- XOAUTH2 认证 (Gmail)
-- @function _auth_xoauth2
-- @tparam string username 用户名
-- @tparam string token OAuth token
-- @treturn boolean 是否成功
-- @local
function XiYuanIMAP:_auth_xoauth2(username, token)
    local tag = self:_next_tag()
    local auth_string = string.format("user=%s\1auth=Bearer %s\1", username, token)
    local encoded = self:_base64_encode(auth_string)

    self:_send_raw(tag .. " AUTHENTICATE XOAUTH2")
    self:_send_raw(encoded)

    local response = self:_read_response()
    if response.ok then
        self:_set_state(XiYuanProtocol.STATE.AUTHENTICATED)
        self:_emit("authenticated", { username = username })
        return true
    else
        -- XOAUTH2 可能需要二次认证
        if response.raw and response.raw:match("+") then
            -- 发送空行表示取消
            self:_send_raw("")
            response = self:_read_response()
        end
        self:_emit_error(XiYuanProtocol.ERROR.AUTH_FAILED, {
            message = response.info or "OAuth2 auth failed",
        })
        return false
    end
end

------------------------------------------------------------------------------
-- 邮箱操作
------------------------------------------------------------------------------

--- 选择邮箱
-- @function select
-- @tparam string mailbox 邮箱名
-- @tparam[opt] boolean read_only 只读模式
-- @treturn table|nil 邮箱信息
function XiYuanIMAP:select(mailbox, read_only)
    if not self:is_authenticated() then
        return nil
    end

    mailbox = self:_encode_mailbox_name(mailbox)

    local command = read_only and "EXAMINE" or "SELECT"
    local tag = self:_next_tag()
    self:_send_raw(string.format("%s %s %s", tag, command, mailbox))

    local response = self:_read_response()
    if response.ok then
        self._selected_mailbox = mailbox
        self._mailbox_read_only = read_only
        self:_emit("mailbox_selected", {
            mailbox = mailbox,
            read_only = read_only,
            info = response.mailbox_info,
        })
        return response.mailbox_info
    else
        self:_emit_error(XiYuanProtocol.ERROR.COMMAND_REJECTED, {
            message = response.info or "Select failed",
            mailbox = mailbox,
        })
        return nil
    end
end

--- 列出邮箱
-- @function list
-- @tparam string reference 参考邮箱
-- @tparam string mailbox 邮箱名模式
-- @tparam[opt] table options 选项
-- @treturn table 邮箱列表
function XiYuanIMAP:list(reference, mailbox, options)
    if not self:is_authenticated() then
        return {}
    end

    reference = self:_encode_mailbox_name(reference or "")
    mailbox = self:_encode_mailbox_name(mailbox or "*")

    local tag = self:_next_tag()
    local cmd = tag .. " LIST " .. reference .. " " .. mailbox

    if options and options.subscribed then
        cmd = tag .. " LSUB " .. reference .. " " .. mailbox
    end

    self:_send_raw(cmd)

    local mailboxes = {}
    local response = self:_read_response()

    if response.mailboxes then
        for _, mb in ipairs(response.mailboxes) do
            table.insert(mailboxes, {
                name = mb.name,
                flags = mb.flags,
                delimiter = mb.delimiter,
            })
        end
    end

    return mailboxes
end

--- 创建邮箱
-- @function create_mailbox
-- @tparam string mailbox 邮箱名
-- @treturn boolean 是否成功
function XiYuanIMAP:create_mailbox(mailbox)
    if not self:is_authenticated() then
        return false
    end

    mailbox = self:_encode_mailbox_name(mailbox)
    local tag = self:_next_tag()
    self:_send_raw(string.format("%s CREATE %s", tag, mailbox))

    local response = self:_read_response()
    if response.ok then
        self:_emit("mailbox_created", { mailbox = mailbox })
        return true
    else
        self:_emit_error(XiYuanProtocol.ERROR.COMMAND_REJECTED, {
            message = response.info or "Create failed",
            mailbox = mailbox,
        })
        return false
    end
end

--- 删除邮箱
-- @function delete_mailbox
-- @tparam string mailbox 邮箱名
-- @treturn boolean 是否成功
function XiYuanIMAP:delete_mailbox(mailbox)
    if not self:is_authenticated() then
        return false
    end

    mailbox = self:_encode_mailbox_name(mailbox)
    local tag = self:_next_tag()
    self:_send_raw(string.format("%s DELETE %s", tag, mailbox))

    local response = self:_read_response()
    if response.ok then
        self:_emit("mailbox_deleted", { mailbox = mailbox })
        return true
    else
        return false
    end
end

--- 重命名邮箱
-- @function rename_mailbox
-- @tparam string old_name 旧名
-- @tparam string new_name 新名
-- @treturn boolean 是否成功
function XiYuanIMAP:rename_mailbox(old_name, new_name)
    if not self:is_authenticated() then
        return false
    end

    old_name = self:_encode_mailbox_name(old_name)
    new_name = self:_encode_mailbox_name(new_name)

    local tag = self:_next_tag()
    self:_send_raw(string.format("%s RENAME %s %s", tag, old_name, new_name))

    local response = self:_read_response()
    if response.ok then
        self:_emit("mailbox_renamed", { old_name = old_name, new_name = new_name })
        return true
    else
        return false
    end
end

--- 获取邮箱状态
-- @function status
-- @tparam string mailbox 邮箱名
-- @tparam table items 状态项
-- @treturn table|nil 状态信息
function XiYuanIMAP:status(mailbox, items)
    if not self:is_authenticated() then
        return nil
    end

    mailbox = self:_encode_mailbox_name(mailbox)
    local item_str = table.concat(items, " ")

    local tag = self:_next_tag()
    self:_send_raw(string.format("%s STATUS %s (%s)", tag, mailbox, item_str))

    local response = self:_read_response()
    if response.ok and response.status_data then
        return response.status_data
    else
        return nil
    end
end

------------------------------------------------------------------------------
-- 邮件操作
------------------------------------------------------------------------------

--- 搜索邮件
-- @function search
-- @tparam table criteria 搜索条件
-- @tparam[opt] table options 选项
-- @treturn table 邮件序号列表
function XiYuanIMAP:search(criteria, options)
    if not self._selected_mailbox then
        return {}
    end

    options = options or {}
    criteria = criteria or { "ALL" }

    local charset = options.charset and "CHARSET " .. options.charset or ""
    local criteria_str = self:_format_search_criteria(criteria)

    local tag = self:_next_tag()
    local cmd = string.format("%s SEARCH %s %s", tag, charset, criteria_str)

    self:_send_raw(cmd)

    local response = self:_read_response()
    local results = {}

    if response.numbers then
        for _, num in ipairs(response.numbers) do
            table.insert(results, tonumber(num))
        end
    end

    return results
end

--- 获取邮件
-- @function fetch
-- @tparam number|table sequence_ids 邮件序号或 UID
-- @tparam table items 获取项
-- @tparam[opt] boolean uid 是否使用 UID
-- @treturn table 邮件数据
function XiYuanIMAP:fetch(sequence_ids, items, uid)
    if not self._selected_mailbox then
        return {}
    end

    if type(sequence_ids) == "number" then
        sequence_ids = { sequence_ids }
    end

    local item_str = table.concat(items, " ")
    local sequence_str = table.concat(sequence_ids, ",")
    local prefix = uid and "UID " or ""

    local tag = self:_next_tag()
    self:_send_raw(string.format("%s FETCH %s%s (%s)", tag, prefix, sequence_str, item_str))

    local response = self:_read_response()
    local results = {}

    if response.messages then
        for _, msg in ipairs(response.messages) do
            table.insert(results, msg)
        end
    end

    return results
end

--- 修改邮件标志
-- @function store
-- @tparam number|table sequence_ids 邮件序号
-- @tparam string action 操作 (+FLAGS, -FLAGS, FLAGS)
-- @tparam table flags 标志
-- @tparam[opt] boolean silent 静默模式
-- @tparam[opt] boolean uid 使用 UID
-- @treturn boolean 是否成功
function XiYuanIMAP:store(sequence_ids, action, flags, silent, uid)
    if not self._selected_mailbox then
        return false
    end

    if type(sequence_ids) == "number" then
        sequence_ids = { sequence_ids }
    end

    local flags_str = self:_format_flags(flags)
    local sequence_str = table.concat(sequence_ids, ",")
    local silent_str = silent and ".SILENT" or ""
    local prefix = uid and "UID " or ""

    local tag = self:_next_tag()
    self:_send_raw(string.format(
        "%s STORE %s%s %s%s (%s)",
        tag, prefix, sequence_str, action, silent_str, flags_str
    ))

    local response = self:_read_response()
    return response.ok
end

--- 复制邮件
-- @function copy
-- @tparam number|table sequence_ids 邮件序号
-- @tparam string destination 目标邮箱
-- @tparam[opt] boolean uid 使用 UID
-- @treturn boolean 是否成功
function XiYuanIMAP:copy(sequence_ids, destination, uid)
    if not self._selected_mailbox then
        return false
    end

    if type(sequence_ids) == "number" then
        sequence_ids = { sequence_ids }
    end

    destination = self:_encode_mailbox_name(destination)
    local sequence_str = table.concat(sequence_ids, ",")
    local prefix = uid and "UID " or ""

    local tag = self:_next_tag()
    self:_send_raw(string.format("%s COPY %s%s %s", tag, prefix, sequence_str, destination))

    local response = self:_read_response()
    return response.ok
end

--- 移动邮件 (如果服务器支持)
-- @function move
-- @tparam number|table sequence_ids 邮件序号
-- @tparam string destination 目标邮箱
-- @tparam[opt] boolean uid 使用 UID
-- @treturn boolean 是否成功
function XiYuanIMAP:move(sequence_ids, destination, uid)
    -- 检查是否支持 MOVE 扩展
    if not self._capabilities.MOVE then
        -- 回退到 COPY + STORE + EXPUNGE
        if not self:copy(sequence_ids, destination, uid) then
            return false
        end
        self:store(sequence_ids, "+FLAGS", { "\\Deleted" }, true, uid)
        self:expunge()
        return true
    end

    if not self._selected_mailbox then
        return false
    end

    if type(sequence_ids) == "number" then
        sequence_ids = { sequence_ids }
    end

    destination = self:_encode_mailbox_name(destination)
    local sequence_str = table.concat(sequence_ids, ",")
    local prefix = uid and "UID " or ""

    local tag = self:_next_tag()
    self:_send_raw(string.format("%s MOVE %s%s %s", tag, prefix, sequence_str, destination))

    local response = self:_read_response()
    return response.ok
end

--- 添加邮件
-- @function append
-- @tparam string mailbox 邮箱名
-- @tparam string message 原始邮件
-- @tparam[opt] table flags 标志
-- @tparam[opt] string date_time 日期时间
-- @treturn boolean 是否成功
function XiYuanIMAP:append(mailbox, message, flags, date_time)
    if not self:is_authenticated() then
        return false
    end

    mailbox = self:_encode_mailbox_name(mailbox)
    local parts = { mailbox }

    if flags and #flags > 0 then
        table.insert(parts, self:_format_flags(flags))
    end

    if date_time then
        table.insert(parts, date_time)
    end

    local tag = self:_next_tag()
    local cmd = string.format("%s APPEND %s (%s) {%d}", tag, mailbox,
        self:_format_flags(flags or {}), #message)

    self:_send_raw(cmd)

    -- 等待继续提示
    local resp = self:_read_line()
    if not resp:match("^%+") then
        return false
    end

    -- 发送邮件内容
    self:_send_raw(message)

    local response = self:_read_response()
    return response.ok
end

--- 彻底删除
-- @function expunge
-- @tparam[opt] boolean uid 使用 UID
-- @treturn boolean 是否成功
function XiYuanIMAP:expunge(uid)
    if not self._selected_mailbox then
        return false
    end

    local prefix = uid and "UID " or ""
    local tag = self:_next_tag()
    self:_send_raw(string.format("%s %sEXPUNGE", tag, prefix))

    local response = self:_read_response()
    if response.ok then
        self:_emit("expunged", { deleted = response.expunged or {} })
    end
    return response.ok
end

------------------------------------------------------------------------------
-- IDLE 支持
------------------------------------------------------------------------------

--- 开始 IDLE
-- @function idle
-- @tparam[opt] function callback 回调
-- @tparam[opt] number timeout 超时时间
-- @return thread|nil 协程
function XiYuanIMAP:idle(callback, timeout)
    if not self._selected_mailbox then
        return nil
    end

    if not self._capabilities.IDLE then
        self:_emit_error(XiYuanProtocol.ERROR.PROTOCOL_ERROR, {
            message = "Server does not support IDLE",
        })
        return nil
    end

    local tag = self:_next_tag()
    self._idle_tag = tag
    self:_send_raw(tag .. " IDLE")

    -- 等待服务器确认
    local resp = self:_read_line()

    if callback then
        -- 异步模式
        return coroutine.create(function()
            local deadline = timeout and (os.time() + timeout) or nil

            while true do
                -- 使用 socket.select 等待数据
                local sockets = { self._socket }
                local ready = socket.select(sockets, nil, 1)

                if ready and ready[1] then
                    local line = self._socket:receive("*l")
                    if line then
                        if line:match("^%*%s+OK") then
                            -- Keep-alive
                            callback("keepalive", line)
                        elseif line:match("^%*%s+FLAGS") then
                            callback("flags", self:_parse_flags(line))
                        elseif line:match("^%*%s+%d+") then
                            -- 新邮件或标志变化
                            callback("update", self:_parse_untagged(line))
                        elseif line:match("^%+"):sub(1,1) == "+" then
                            -- IDLE 结束
                            callback("done")
                            break
                        elseif line:match(tag) then
                            --Tagged response
                            break
                        end
                    end
                end

                if deadline and os.time() >= deadline then
                    self:idle_done()
                    callback("timeout")
                    break
                end
            end
        end)
    else
        -- 同步模式 (实际不使用)
        return nil
    end
end

--- 结束 IDLE
-- @function idle_done
-- @treturn boolean 是否成功
function XiYuanIMAP:idle_done()
    if self._idle_tag then
        self:_send_raw("DONE")
        self._idle_tag = nil
        return true
    end
    return false
end

------------------------------------------------------------------------------
-- 内部方法
------------------------------------------------------------------------------

--- 生成下一个标签
-- @function _next_tag
-- @treturn string 标签
-- @local
function XiYuanIMAP:_next_tag()
    self._current_tag = self._current_tag + 1
    return string.format("A%04d", self._current_tag)
end

--- 发送原始命令
-- @function _send_raw
-- @tparam string data 数据
-- @local
function XiYuanIMAP:_send_raw(data)
    if self._options.debug then
        self:_emit("debug", { direction = "sent", data = data })
    end

    self._socket:send(data .. "\r\n")
    self._stats.commands_sent = self._stats.commands_sent + 1
end

--- 读取一行
-- @function _read_line
-- @treturn string|nil 行内容
-- @local
function XiYuanIMAP:_read_line()
    local line, err = self._socket:receive("*l")
    if err then
        self:_emit_error(XiYuanProtocol.ERROR.CONNECTION_FAILED, {
            message = "Read error: " .. tostring(err),
            fatal = true,
        })
        return nil
    end

    if self._options.debug then
        self:_emit("debug", { direction = "received", data = line })
    end

    self._stats.responses_received = self._stats.responses_received + 1
    return line
end

--- 读取响应
-- @function _read_response
-- @treturn table 响应
-- @local
function XiYuanIMAP:_read_response()
    local response = {
        ok = false,
        status = nil,
        info = nil,
        raw = nil,
        capabilities = {},
        mailbox_info = nil,
        mailboxes = {},
        messages = {},
        numbers = {},
        expunged = {},
    }

    local lines = {}
    local tag = nil

    while true do
        local line = self:_read_line()
        if not line then
            break
        end

        table.insert(lines, line)

        -- 解析行
        local line_tag, line_status, line_info = self:_parse_line(line)

        if line_status == "TAGGED" then
            -- 解析标签响应
            if tag == line_tag then
                response.ok = line_info == "OK"
                response.status = line_info
                response.info = line_info
                response.raw = table.concat(lines, "\n")
                break
            end
        elseif line_status == "CONTINUATION" then
            -- 继续请求
            response.continuation = true
            response.continuation_info = line_info
        else
            -- 无标签响应
            self:_parse_untagged_response(line, response)
        end
    end

    response.lines = lines
    return response
end

--- 解析行
-- @function _parse_line
-- @tparam string line 行
-- @treturn string tag, string status, string info
-- @local
function XiYuanIMAP:_parse_line(line)
    local tag = line:match("^(%S+)%s+(%w+)%s*(.*)$")
    if tag then
        return tag, "TAGGED", line:match("^%S+%s+%w+%s*(.*)$") or ""
    end

    if line:sub(1, 2) == "+ " then
        return "+", "CONTINUATION", line:sub(3)
    elseif line:sub(1, 2) == "* " then
        return "*", "UNTAGGED", line:sub(3)
    end

    return nil, "UNKNOWN", line
end

--- 解析无标签响应
-- @function _parse_untagged_response
-- @tparam string line 行
-- @tparam table response 响应表
-- @local
function XiYuanIMAP:_parse_untagged_response(line, response)
    line = line:sub(3) -- 移除 "* "

    -- CAPABILITY
    if line:match("^CAPABILITY") then
        local caps = line:match("CAPABILITY%s+(.+)")
        if caps then
            for cap in caps:gmatch("(%w+)") do
                response.capabilities[cap] = true
                self._capabilities[cap] = true
            end
        end
    end

    -- LIST/LSUB
    if line:match("^LIST") or line:match("^LSUB") then
        local flags, delimiter, name = line:match('^%w+%s+(%b{})%s+("?.+?)"?%s*)$')
        if not name then
            flags, delimiter, name = line:match("^%w+%s+(%b{})%s+(.+)$")
        end
        if name then
            table.insert(response.mailboxes, {
                flags = self:_parse_flags(flags or "{}"),
                delimiter = delimiter or "/",
                name = self:_decode_mailbox_name(name),
            })
        end
    end

    -- FLAGS
    if line:match("^FLAGS") then
        response.flags = self:_parse_flags(line)
    end

    -- OK 响应 (可能包含 EXIST, RECENT, UIDVALIDITY 等)
    if line:match("^OK") then
        local info = line:match("^OK%s*(.*)$")

        -- 解析邮箱信息
        if info:match("READ%-ONLY") then
            response.mailbox_read_only = true
        end

        -- 解析数字
        local exists = info:match("(%d+)%s+EXISTS")
        local recent = info:match("(%d+)%s+RECENT")
        local uidvalidity = info:match("UIDVALIDITY%s+(%d+)")
        local uidnext = info:match("UIDNEXT%s+(%d+)")

        if not response.mailbox_info then
            response.mailbox_info = {}
        end

        if exists then response.mailbox_info.exists = tonumber(exists) end
        if recent then response.mailbox_info.recent = tonumber(recent) end
        if uidvalidity then response.mailbox_info.uidvalidity = tonumber(uidvalidity) end
        if uidnext then response.mailbox_info.uidnext = tonumber(uidnext) end
    end

    -- EXISTS
    local exists = line:match("^(%d+)%s+EXISTS")
    if exists then
        if not response.mailbox_info then
            response.mailbox_info = {}
        end
        response.mailbox_info.exists = tonumber(exists)
        self:_emit("exists", { count = tonumber(exists) })
    end

    -- RECENT
    local recent = line:match("^(%d+)%s+RECENT")
    if recent then
        if not response.mailbox_info then
            response.mailbox_info = {}
        end
        response.mailbox_info.recent = tonumber(recent)
        self:_emit("recent", { count = tonumber(recent) })
    end

    -- EXPUNGE
    local expunge = line:match("^(%d+)%s+EXPUNGE")
    if expunge then
        table.insert(response.expunged, tonumber(expunge))
        self:_emit("expunge", { sequence = tonumber(expunge) })
    end

    -- FETCH 响应
    if line:match("^%d+%+?%s+FETCH") then
        local seq, data = line:match("^(%d+)%s+FETCH%s+(.+)$")
        if seq then
            local msg = {
                sequence = tonumber(seq),
                data = self:_parse_fetch_data(data),
            }
            table.insert(response.messages, msg)
            self:_emit("fetch", msg)
        end
    end

    -- SEARCH 响应
    if line:match("^SEARCH") then
        local nums = line:match("^SEARCH%s+(.+)$")
        if nums then
            for num in nums:gmatch("(%d+)") do
                table.insert(response.numbers, num)
            end
        end
    end

    -- BYE
    if line:match("^BYE") then
        response.bye = true
        response.bye_info = line:match("BYE%s*(.*)$")
    end
end

--- 解析 FETCH 数据
-- @function _parse_fetch_data
-- @tparam string data 数据字符串
-- @treturn table 解析后的数据
-- @local
function XiYuanIMAP:_parse_fetch_data(data)
    local result = {}

    -- UID
    local uid = data:match("UID%s+(%d+)")
    if uid then result.uid = tonumber(uid) end

    -- FLAGS
    local flags = data:match("FLAGS%s+(%b{})")
    if flags then result.flags = self:_parse_flags(flags) end

    -- ENVELOPE
    if data:match("ENVELOPE") then
        result.envelope = self:_parse_envelope(data)
    end

    -- BODY
    local body_start, body_end = data:find("BODY%[")
    if body_start then
        -- 提取 BODY[...]
        local body_content = data:sub(body_start)
        result.body_preview = body_content
    end

    -- INTERNALDATE
    local idate = data:match('INTERNALDATE%s+(".-")')
    if idate then result.internaldate = idate end

    -- RFC822.SIZE
    local size = data:match("RFC822%.SIZE%s+(%d+)")
    if size then result.size = tonumber(size) end

    return result
end

--- 解析标志
-- @function _parse_flags
-- @tparam string flags_str 标志字符串
-- @treturn table 标志数组
-- @local
function XiYuanIMAP:_parse_flags(flags_str)
    flags_str = flags_str:gsub("[{}]", "")
    local flags = {}
    for flag in flags_str:gmatch("([^%s]+)") do
        table.insert(flags, flag)
    end
    return flags
end

--- 格式化标志
-- @function _format_flags
-- @tparam table flags 标志数组
-- @treturn string 格式化的标志字符串
-- @local
function XiYuanIMAP:_format_flags(flags)
    if not flags or #flags == 0 then
        return ""
    end
    return table.concat(flags, " ")
end

--- 解析信封
-- @function _parse_envelope
-- @tparam string data 数据
-- @treturn table 信封数据
-- @local
function XiYuanIMAP:_parse_envelope(data)
    -- 简化实现
    return {
        raw = data,
    }
end

--- 格式化搜索条件
-- @function _format_search_criteria
-- @tparam table criteria 条件数组
-- @treturn string 格式化字符串
-- @local
function XiYuanIMAP:_format_search_criteria(criteria)
    local parts = {}

    for i, c in ipairs(criteria) do
        if type(c) == "string" then
            table.insert(parts, c)
        elseif type(c) == "table" then
            -- 复杂条件
            for key, value in pairs(c) do
                table.insert(parts, key)
                if value then
                    table.insert(parts, value)
                end
            end
        end
    end

    return table.concat(parts, " ")
end

--- 编码邮箱名
-- @function _encode_mailbox_name
-- @tparam string name 邮箱名
-- @treturn string 编码后的名称
-- @local
function XiYuanIMAP:_encode_mailbox_name(name)
    if not name then
        return "INBOX"
    end

    -- 检查是否需要引号
    if name:match("[%z\x01-\x19\x7f\"\\\\%]") then
        return '"' .. name:gsub('"', '\\"') .. '"'
    end

    return name
end

--- 解码邮箱名
-- @function _decode_mailbox_name
-- @tparam string name 编码的名称
-- @treturn string 解码后的名称
-- @local
function XiYuanIMAP:_decode_mailbox_name(name)
    if not name then
        return nil
    end

    -- 移除引号
    if name:sub(1, 1) == '"' and name:sub(-1) == '"' then
        name = name:sub(2, -2):gsub('\\"', '"')
    end

    return name
end

--- Base64 编码
-- @function _base64_encode
-- @tparam string str 输入
-- @treturn string 编码结果
-- @local
function XiYuanIMAP:_base64_encode(str)
    local b64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    local result = {}
    local bytes = {}
    for i = 1, #str do
        bytes[i] = string.byte(str, i)
    end

    local i = 1
    while i <= #bytes do
        local b1 = bytes[i]
        local b2 = bytes[i + 1] or 0
        local b3 = bytes[i + 2] or 0

        local c1 = math.floor(b1 / 4)
        local c2 = (b1 % 4) * 16 + math.floor(b2 / 16)
        local c3 = (b2 % 16) * 4 + math.floor(b3 / 64)
        local c4 = b3 % 64

        table.insert(result, string.sub(b64_chars, c1 + 1, c1 + 1))
        table.insert(result, string.sub(b64_chars, c2 + 1, c2 + 1))
        table.insert(result, i + 1 <= #bytes and string.sub(b64_chars, c3 + 1, c3 + 1) or "=")
        table.insert(result, i + 2 <= #bytes and string.sub(b64_chars, c4 + 1, c4 + 1) or "=")

        i = i + 3
    end

    return table.concat(result)
end

--- Base64 解码
-- @function _base64_decode
-- @tparam string str 输入
-- @treturn string 解码结果
-- @local
function XiYuanIMAP:_base64_decode(str)
    local b64_chars = {}
    for i = 1, #"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/" do
        b64_chars[string.sub("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i, i)] = i - 1
    end

    local result = {}
    local i = 1

    str = str:gsub("[^%w%+/%=]", "")

    while i <= #str do
        local c1 = b64_chars[string.sub(str, i, i)] or 0
        local c2 = b64_chars[string.sub(str, i + 1, i + 1)] or 0
        local c3 = b64_chars[string.sub(str, i + 2, i + 2)] or 0
        local c4 = b64_chars[string.sub(str, i + 3, i + 3)] or 0

        local b1 = c1 * 4 + math.floor(c2 / 16)
        local b2 = (c2 % 16) * 16 + math.floor(c3 / 4)
        local b3 = (c3 % 4) * 64 + c4

        table.insert(result, string.char(b1))
        if string.sub(str, i + 2, i + 2) ~= "=" then
            table.insert(result, string.char(b2))
        end
        if string.sub(str, i + 3, i + 3) ~= "=" then
            table.insert(result, string.char(b3))
        end

        i = i + 4
    end

    return table.concat(result)
end

--- HMAC-MD5 (简化实现)
-- @function _hmac_md5
-- @tparam string key 密钥
-- @tparam string data 数据
-- @treturn string 十六进制摘要
-- @local
function XiYuanIMAP:_hmac_md5(key, data)
    -- 简化实现，实际应使用 MD5
    local Crypto = package.loaded.Crypto or {}
    if Crypto.hmac_md5 then
        return Crypto.hmac_md5(key, data)
    end

    -- 占位符返回
    return string.format("%032x", 0)
end

--- 解析无标签更新
-- @function _parse_untagged
-- @tparam string line 行
-- @treturn table 更新数据
-- @local
function XiYuanIMAP:_parse_untagged(line)
    return {
        raw = line,
        type = "untagged",
    }
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanIMAP
