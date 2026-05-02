--[[
XiYuanIMAP.lua - IMAP4rev1 协议实现主入口

汐源邮箱 - 潮汐之源，连接无限

IMAP4rev1 协议客户端实现，支持邮件收发、文件夹管理。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local ipairs = ipairs
local table = table

-- 子模块
local XiYuanIMAPCommand = require("xiyan.protocol.XiYuanIMAPCommand")
local XiYuanIMAPResponse = require("xiyan.protocol.XiYuanIMAPResponse")
local XiYuanIMAPUtils = require("xiyan.protocol.XiYuanIMAPUtils")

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
------------------------------------------------------------------------------ @en Create new instance

--- 创建 IMAP 客户端 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanIMAP IMAP 客户端实例 @en Create new instance
--- 初始化 IMAP 客户端 @en Initialize IMAP client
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

    -- 子模块
    self._command = XiYuanIMAPCommand.new(self)
    self._response = XiYuanIMAPResponse.new(self)
    self._utils = XiYuanIMAPUtils.new(self)

    return self
end

------------------------------------------------------------------------------
-- 连接状态查询
------------------------------------------------------------------------------

--- 检查连接状态
-- @treturn boolean 是否已连接
--- 检查是否已连接 @en Check if connected
function XiYuanIMAP:is_connected()
    return self._state ~= XiYuanIMAP.STATE.DISCONNECTED
end

--- 检查是否已认证
-- @treturn boolean 是否已认证
--- 检查是否已认证 @en Check if authenticated
function XiYuanIMAP:is_authenticated()
    return self._state == XiYuanIMAP.STATE.AUTHENTICATED or
           self._state == XiYuanIMAP.STATE.SELECTED
end

--- 检查是否已选择邮箱
-- @treturn boolean 是否已选择邮箱
--- 检查是否已选择邮箱 @en Check if mailbox selected
function XiYuanIMAP:is_selected()
    return self._state == XiYuanIMAP.STATE.SELECTED
end

--- 获取当前状态
-- @treturn string 当前状态
--- 获取连接状态 @en Get connection state
function XiYuanIMAP:get_state()
    return self._state
end

--- 获取当前邮箱
-- @treturn string 当前邮箱
--- 获取当前邮箱 @en Get selected mailbox
function XiYuanIMAP:get_selected_mailbox()
    return self._selected_mailbox
end

--- 获取能力列表
-- @treturn table 能力列表
--- 获取服务器能力 @en Get server capabilities
function XiYuanIMAP:get_capabilities()
    return self._capabilities
end

------------------------------------------------------------------------------
-- 连接管理（代理到子模块）
------------------------------------------------------------------------------

--- 连接服务器 @en Establish connection
-- @tparam function callback 回调函数
-- @treturn boolean, string 是否成功和错误信息
--- 连接到服务器 @en Connect to server
function XiYuanIMAP:connect(callback)
    return self._command:connect(callback)
end

--- 断开连接 @en Disconnect
--- 断开连接 @en Disconnect
function XiYuanIMAP:disconnect()
    return self._command:disconnect()
end

------------------------------------------------------------------------------
-- 认证（代理到子模块）
------------------------------------------------------------------------------ @en Login

--- 登录
--- 登录认证 @en Login authentication
function XiYuanIMAP:login(username, password, callback)
    return self._command:login(username, password, callback)
end

--- 认证（使用 AUTHENTICATE） @en Authenticate
--- 认证登录 @en Authenticate login
function XiYuanIMAP:authenticate(mechanism, auth_func, callback)
    return self._command:authenticate(mechanism, auth_func, callback)
end

------------------------------------------------------------------------------
-- 邮箱操作（代理到子模块）
------------------------------------------------------------------------------ @en List mailboxes

--- 列出邮箱
--- 列出邮箱 @en List mailboxes
function XiYuanIMAP:list_mailboxes(reference, mailbox, callback)
    return self._command:list_mailboxes(reference, mailbox, callback)
end

--- 选择邮箱
--- 选择邮箱 @en Select mailbox
function XiYuanIMAP:select_mailbox(mailbox, callback)
    return self._command:select_mailbox(mailbox, callback)
end

--- 获取邮箱状态 @en Get mailbox status
--- 获取邮箱状态 @en Get mailbox status
function XiYuanIMAP:status(mailbox, items, callback)
    return self._command:status(mailbox, items, callback)
end

--- 创建邮箱
--- 创建邮箱 @en Create mailbox
function XiYuanIMAP:create_mailbox(mailbox, callback)
    return self._command:create_mailbox(mailbox, callback)
end

--- 删除邮箱
function XiYuanIMAP:delete_mailbox(mailbox, callback)
    return self._command:delete_mailbox(mailbox, callback)
end

--- 重命名邮箱
function XiYuanIMAP:rename_mailbox(old_name, new_name, callback)
    return self._command:rename_mailbox(old_name, new_name, callback)
end

--- 关闭邮箱 @en Close
--- 关闭邮箱 @en Close mailbox
function XiYuanIMAP:close()
    return self._command:close()
end

------------------------------------------------------------------------------
-- 邮件操作（代理到子模块）
------------------------------------------------------------------------------ @en Search messages

--- 搜索邮件
function XiYuanIMAP:search(criteria, charset, callback)
    return self._command:search(criteria, charset, callback)
end

--- 获取邮件 @en Fetch messages
function XiYuanIMAP:fetch(ids, attributes, use_uid, callback)
    return self._command:fetch(ids, attributes, use_uid, callback)
end

--- 存储邮件标志 @en Store message flags
function XiYuanIMAP:store(ids, flags, action, use_uid, callback)
    return self._command:store(ids, flags, action, use_uid, callback)
end

--- 复制邮件 @en Copy messages
function XiYuanIMAP:copy(ids, mailbox, use_uid, callback)
    return self._command:copy(ids, mailbox, use_uid, callback)
end

--- 标记删除邮件
function XiYuanIMAP:delete_messages(ids, use_uid, callback)
    return self._command:delete_messages(ids, use_uid, callback)
end

--- 彻底删除标记的邮件 @en Expunge deleted messages
function XiYuanIMAP:expunge(callback)
    return self._command:expunge(callback)
end

------------------------------------------------------------------------------
-- 工具方法（代理到子模块）
------------------------------------------------------------------------------

--- 生成下一个标签
--- 生成下一个标签 @en Generate next tag
function XiYuanIMAP:_next_tag()
    return self._utils:_next_tag()
end

--- 发送命令
--- 发送命令 @en Send command
function XiYuanIMAP:_send_command(command)
    return self._utils:_send_command(command)
end

--- 发送原始数据
--- 发送原始数据 @en Send raw data
function XiYuanIMAP:_send_raw(data)
    return self._utils:_send_raw(data)
end

--- 读取一行
--- 读取一行 @en Read line
function XiYuanIMAP:_read_line()
    return self._utils:_read_line()
end

--- 读取响应
--- 读取响应 @en Read response
function XiYuanIMAP:_read_response()
    return self._response:_read_response()
end

--- 解析一行
--- 解析行 @en Parse line
function XiYuanIMAP:_parse_line(line)
    return self._response:_parse_line(line)
end

--- 解析 FETCH 数据
--- 解析 Fetch 数据 @en Parse fetch data
function XiYuanIMAP:_parse_fetch_data(data)
    return self._response:_parse_fetch_data(data)
end

--- 转义字符串
--- 转义字符串 @en Escape string
function XiYuanIMAP:_escape_string(str)
    return self._utils:_escape_string(str)
end

--- 转义引用字符串
--- 转义引号字符串 @en Escape quoted string
function XiYuanIMAP:_escape_quoted(str)
    return self._utils:_escape_quoted(str)
end

------------------------------------------------------------------------------
-- 别名方法（代理到子模块）
------------------------------------------------------------------------------

--- 搜索全部邮件 @en Search all messages
function XiYuanIMAP:search_all(callback)
    return self._utils:search_all(callback)
end

--- 搜索未读邮件 @en Search unseen messages
function XiYuanIMAP:search_unseen(callback)
    return self._utils:search_unseen(callback)
end

--- 按发件人搜索 @en Search by from address
function XiYuanIMAP:search_from(address, callback)
    return self._utils:search_from(address, callback)
end

--- 按收件人搜索 @en Search by to address
function XiYuanIMAP:search_to(address, callback)
    return self._utils:search_to(address, callback)
end

--- 按主题搜索 @en Search by subject
function XiYuanIMAP:search_subject(text, callback)
    return self._utils:search_subject(text, callback)
end

--- 搜索已标记邮件 @en Search flagged messages
function XiYuanIMAP:search_flagged(callback)
    return self._utils:search_flagged(callback)
end

--- 搜索已删除邮件 @en Search deleted messages
function XiYuanIMAP:search_deleted(callback)
    return self._utils:search_deleted(callback)
end

--- 搜索指定日期后邮件 @en Search messages since date
function XiYuanIMAP:search_since(date, callback)
    return self._utils:search_since(date, callback)
end

--- 搜索指定日期前邮件 @en Search messages before date
function XiYuanIMAP:search_before(date, callback)
    return self._utils:search_before(date, callback)
end

--- 标记为已读 @en Mark as read
function XiYuanIMAP:mark_read(ids, use_uid, callback)
    return self._utils:mark_read(ids, use_uid, callback)
end

--- 标记为未读 @en Mark as unread
function XiYuanIMAP:mark_unread(ids, use_uid, callback)
    return self._utils:mark_unread(ids, use_uid, callback)
end

--- 标记为已回复 @en Mark as answered
function XiYuanIMAP:mark_answered(ids, use_uid, callback)
    return self._utils:mark_answered(ids, use_uid, callback)
end

--- 获取邮件 @en Get message
function XiYuanIMAP:get_message(id, use_uid, callback)
    return self._utils:get_message(id, use_uid, callback)
end

--- 获取邮件头部 @en Get message headers
function XiYuanIMAP:get_headers(id, use_uid, callback)
    return self._utils:get_headers(id, use_uid, callback)
end

--- 获取邮件正文 @en Get message body
function XiYuanIMAP:get_body(id, use_uid, callback)
    return self._utils:get_body(id, use_uid, callback)
end

--- 获取邮件结构 @en Get message structure
function XiYuanIMAP:get_structure(id, use_uid, callback)
    return self._utils:get_structure(id, use_uid, callback)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanIMAP
