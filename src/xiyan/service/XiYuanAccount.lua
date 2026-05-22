--[[
XiYuanAccount - XiYuan Mailbox 账户管理

汐源邮箱 - 潮汐之源，连接无限

提供邮箱账户的创建、配置、认证和生命周期管理。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanAccount = {}
XiYuanAccount.__index = XiYuanAccount

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 账户类型
local ACCOUNT_TYPE = {
    IMAP = "imap",           -- IMAP 账户
    POP3 = "pop3",          -- POP3 账户
    EXCHANGE = "exchange",   -- Exchange 账户
    GMAIL = "gmail",        -- Gmail 账户
    OUTLOOK = "outlook",     -- Outlook 账户
}

--- 账户状态
local ACCOUNT_STATE = {
    NEW = "new",            -- 新建
    CONFIGURING = "configuring",  -- 配置中
    CONNECTING = "connecting",     -- 连接中
    SYNCING = "syncing",          -- 同步中
    ACTIVE = "active",            -- 活跃
    PAUSED = "paused",            -- 暂停
    ERROR = "error",              -- 错误
    DISABLED = "disabled",        -- 禁用
}

--- 认证类型
local AUTH_TYPE = {
    PLAIN = "plain",           -- 明文密码
    CRAM_MD5 = "cram_md5",     -- CRAM-MD5
    DIGEST_MD5 = "digest_md5", -- DIGEST-MD5
    LOGIN = "login",           -- LOGIN
    XOAUTH2 = "xoauth2",       -- OAuth 2.0
    OAUTHBEARER = "oauthbearer", -- OAUTHBEARER
}

--- 服务器配置模板
local SERVER_TEMPLATES = {
    gmail = {
        imap_host = "imap.gmail.com",
        imap_port = 993,
        smtp_host = "smtp.gmail.com",
        smtp_port = 465,
        oauth2_auth_url = "https://accounts.google.com/o/oauth2/auth",
        oauth2_token_url = "https://oauth2.googleapis.com/token",
        oauth2_scope = "https://mail.google.com/",
    },
    outlook = {
        imap_host = "outlook.office365.com",
        imap_port = 993,
        smtp_host = "smtp.office365.com",
        smtp_port = 587,
        oauth2_auth_url = "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",
        oauth2_token_url = "https://login.microsoftonline.com/common/oauth2/v2.0/token",
        oauth2_scope = "https://outlook.office.com/.default",
    },
    yahoo = {
        imap_host = "imap.mail.yahoo.com",
        imap_port = 993,
        smtp_host = "smtp.mail.yahoo.com",
        smtp_port = 465,
    },
    custom = {},
}

--- 默认配置
local DEFAULTS = {
    type = ACCOUNT_TYPE.IMAP,
    name = nil,               -- 账户显示名称
    email = nil,              -- 邮箱地址
    identity_name = nil,      -- 发件人显示名
    identity_email = nil,     -- 发件人邮箱

    -- IMAP 设置
    imap_host = nil,
    imap_port = 993,
    imap_security = "ssl",     -- "ssl", "tls", "starttls", "none"
    imap_auth = AUTH_TYPE.PLAIN,
    imap_username = nil,
    imap_password = nil,       -- 或使用密钥管理
    imap_oauth2_token = nil,

    -- SMTP 设置
    smtp_host = nil,
    smtp_port = 465,
    smtp_security = "ssl",
    smtp_auth = AUTH_TYPE.PLAIN,
    smtp_username = nil,
    smtp_password = nil,
    smtp_oauth2_token = nil,

    -- 同步设置
    sync_folders = {"INBOX", "Sent", "Drafts", "Trash"},
    sync_interval = 300,       -- 同步间隔 (秒)
    sync_messages_limit = 100, -- 每次同步最大消息数
    sync_starttls = false,

    -- 默认文件夹
    folders = {
        inbox = "INBOX",
        sent = "Sent",
        drafts = "Drafts",
        trash = "Trash",
        spam = "Spam",
        archive = "Archive",
    },

    -- 签名
    signature = nil,
    signature_html = nil,

    -- 状态
    state = ACCOUNT_STATE.NEW,
}

------------------------------------------------------------------------------
-- 账户对象
------------------------------------------------------------------------------

---@class XiYuanAccount
---@field id string 账户 ID
---@field type string 账户类型
---@field state string 状态
---@field config table 配置
---@field _imap XiYuanIMAP|nil IMAP 客户端
---@field _smtp XiYuanSMTP|nil SMTP 客户端
---@field _oauth2 XiYuanOAuth2|nil OAuth2
---@field _last_sync number 最后同步时间
---@field _sync_error string|nil 同步错误

------------------------------------------------------------------------------
-- XiYuanAccount 实现
------------------------------------------------------------------------------

--- 创建账户实例 @en Create new instance
-- @function new @en Create new instance
-- @tparam table config 账户配置 @en Create new instance
-- @treturn XiYuanAccount 账户实例 @en Create new instance
--- 初始化账户 @en Initialize account
function XiYuanAccount.new(config)
    local self = setmetatable({}, XiYuanAccount)

    self._config = {}
    for k, v in pairs(DEFAULTS) do
        self._config[k] = config and config[k] or v
    end
    -- email/name 在 DEFAULTS 中值为 nil（pairs 不迭代），需显式设置
    self._config.email = config and config.email or DEFAULTS.email
    self._config.name = config and config.name or DEFAULTS.name

    self.id = config and config.id or self:_generate_id()
    self.type = self._config.type
    self.state = self._config.state

    -- 兼容测试的直接字段访问
    self._email = self._config.email
    self._name = self._config.name

    -- 客户端实例
    self._imap = nil
    self._smtp = nil
    self._oauth2 = nil

    -- 同步状态
    self._last_sync = 0
    self._sync_error = nil

    -- 事件处理器
    self._handlers = {}

    return self
end

------------------------------------------------------------------------------
-- 基础配置
------------------------------------------------------------------------------

--- 获取配置
-- @function get_config
-- @treturn table 配置
--- 获取配置 @en Get config
--- 获取配置 @en Get account configuration
-- @treturn table 配置信息 @en Configuration
function XiYuanAccount:get_config()
    return self._config
end

--- 更新配置
-- @function set_config
-- @tparam table updates 配置更新
-- @treturn boolean 是否成功
--- 设置配置 @en Set config
--- 设置配置 @en Update configuration
-- @tparam table updates 更新内容 @en Update data
function XiYuanAccount:set_config(updates)
    for k, v in pairs(updates) do
        self._config[k] = v
    end
    self:_emit("config_updated", self)
    return true
end

--- 获取账户名称
-- @function get_name
-- @treturn string 名称
--- 获取账户名称 @en Get account name
--- 获取账户名 @en Get account name
-- @treturn string 账户名 @en Account name
function XiYuanAccount:get_name()
    return self._config.name or self._config.email or self.id
end

--- 获取邮箱地址
-- @function get_email
-- @treturn string|nil 邮箱
--- 获取邮箱 @en Get email
--- 获取邮箱地址 @en Get email address
-- @treturn string 邮箱 @en Email address
function XiYuanAccount:get_email()
    return self._config.email
end

--- 获取状态
-- @function get_state
-- @treturn string 状态
--- 获取状态 @en Get state
--- 获取状态 @en Get account state
-- @treturn string 状态 @en Account state
function XiYuanAccount:get_state()
    return self.state
end

--- 设置状态
-- @function set_state
-- @tparam string state 状态
-- @tparam[opt] string error 错误信息
--- 设置状态 @en Set state
--- 设置状态 @en Set account state
-- @tparam string state 状态 @en Account state
-- @tparam[opt] string error 错误信息 @en Error message
function XiYuanAccount:set_state(state, error)
    local old_state = self.state
    self.state = state
    if error then
        self._sync_error = error
    end
    self:_emit("state_changed", self, old_state, state)
end

------------------------------------------------------------------------------
-- 事件处理
------------------------------------------------------------------------------

--- 注册事件处理器 @en Register listener
-- @function on @en Register listener
-- @tparam string event 事件名 @en Register listener
-- @tparam function handler 处理函数 @en Register listener
--- 注册事件 @en Register event
--- 监听事件 @en Register event handler
-- @tparam string event 事件名 @en Event name
-- @tparam function handler 处理函数 @en Handler function
function XiYuanAccount:on(event, handler)
    if not self._handlers[event] then
        self._handlers[event] = {}
    end
    table.insert(self._handlers[event], handler)
end

--- 注销事件处理器 @en Remove listener
-- @function off @en Remove listener
-- @tparam string event 事件名 @en Remove listener
-- @tparam[opt] function handler 处理函数 @en Remove listener
--- 取消注册事件 @en Unregister event
--- 取消监听 @en Remove event handler
-- @tparam string event 事件名 @en Event name
-- @tparam function handler 处理函数 @en Handler function
function XiYuanAccount:off(event, handler)
    if not self._handlers[event] then
        return
    end

    if handler then
        for i = #self._handlers[event], 1, -1 do
            if self._handlers[event][i] == handler then
                table.remove(self._handlers[event], i)
            end
        end
    else
        self._handlers[event] = nil
    end
end

--- 触发事件
-- @function _emit
-- @local
-- @tparam string event 事件名
-- @param ... 参数
--- 触发事件 @en Emit event
--- 触发事件 @en Emit event
-- @tparam string event 事件名 @en Event name
-- @param ... 事件参数 @en Event arguments
function XiYuanAccount:_emit(event, ...)
    if self._handlers[event] then
        for _, handler in ipairs(self._handlers[event]) do
            local ok, err = pcall(handler, ...)
            if not ok then
                -- 记录错误但不中断
            end
        end
    end
end

------------------------------------------------------------------------------
-- 连接管理
------------------------------------------------------------------------------

--- 连接到服务器
-- @function connect
-- @tparam[opt] function callback 回调函数 @en Connect
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
--- 连接 @en Connect account
--- 连接服务器 @en Connect to server
-- @tparam[opt] function callback 回调函数 @en Callback
function XiYuanAccount:connect(callback)
    if callback then
        -- 异步执行
        local co = coroutine.create(function()
            local ok, err = self:_do_connect()
            callback(ok, err)
        end)
        coroutine.resume(co)
        return true
    else
        -- 同步执行
        return self:_do_connect()
    end
end

--- 执行连接
-- @function _do_connect
-- @local
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
--- 执行连接 @en Execute connection
--- 执行连接 @en Perform connection
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:_do_connect()
    self:set_state(ACCOUNT_STATE.CONNECTING)

    -- 获取 IMAP 客户端
    local IMAP = require("xiyan.protocol.XiYuanIMAP")
    self._imap = IMAP.new()

    -- IMAP 连接
    local ok, err = self._imap:connect(
        self._config.imap_host,
        self._config.imap_port,
        {
            security = self._config.imap_security,
            timeout = 30,
        }
    )

    if not ok then
        self:set_state(ACCOUNT_STATE.ERROR, err)
        return false, "IMAP connection failed: " .. tostring(err)
    end

    -- 认证
    ok, err = self:_do_auth_imap()
    if not ok then
        self:set_state(ACCOUNT_STATE.ERROR, err)
        return false, "IMAP authentication failed: " .. tostring(err)
    end

    -- 预热：列出文件夹
    ok, err = self._imap:list()
    if not ok then
        self:set_state(ACCOUNT_STATE.ERROR, err)
        return false, "IMAP list failed: " .. tostring(err)
    end

    self:set_state(ACCOUNT_STATE.ACTIVE)
    self:_emit("connected", self)

    return true
end

--- 断开连接 @en Disconnect
-- @function disconnect
-- @treturn boolean 是否成功
--- 断开连接 @en Disconnect
--- 断开连接 @en Disconnect from server
function XiYuanAccount:disconnect()
    if self._imap then
        self._imap:disconnect()
        self._imap = nil
    end

    if self._smtp then
        self._smtp:disconnect()
        self._smtp = nil
    end

    self:_emit("disconnected", self)
    return true
end

--- 检查连接状态
-- @function is_connected
-- @treturn boolean 是否连接
--- 检查是否已连接 @en Check if connected
--- 检查连接状态 @en Check if connected
-- @treturn boolean 是否已连接 @en Is connected
function XiYuanAccount:is_connected()
    return self._imap and self._imap:is_connected() or false
end

------------------------------------------------------------------------------
-- 认证
------------------------------------------------------------------------------

--- 执行 IMAP 认证
-- @function _do_auth_imap
-- @local
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
--- IMAP 认证 @en Authenticate IMAP
--- IMAP 认证 @en Authenticate with IMAP
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:_do_auth_imap()
    local auth = self._config.imap_auth
    local username = self._config.imap_username or self._config.email

    -- OAuth2 认证
    if auth == AUTH_TYPE.XOAUTH2 or auth == AUTH_TYPE.OAUTHBEARER then
        return self:_do_auth_oauth2("imap")
    end

    -- 普通认证
    local password = self._config.imap_password
    if not password then
        return false, "no password configured"
    end

    return self._imap:authenticate(auth, username, password)
end

--- 执行 OAuth2 认证
-- @function _do_auth_oauth2
-- @local
-- @tparam string protocol 协议 ("imap" 或 "smtp")
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
--- OAuth2 认证 @en OAuth2 authentication
-- @tparam string protocol 协议 @en Protocol
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:_do_auth_oauth2(protocol)
    local token = self._config[protocol .. "_oauth2_token"]
    if not token then
        -- 需要刷新 token
        if self._oauth2 then
            local ok, new_token = self._oauth2:refresh_token()
            if not ok then
                return false, "OAuth2 token refresh failed"
            end
            token = new_token
        else
            return false, "OAuth2 not configured"
        end
    end

    if protocol == "imap" then
        return self._imap:authenticate(AUTH_TYPE.XOAUTH2, self._config.email, token)
    else
        return self._smtp:authenticate(AUTH_TYPE.XOAUTH2, self._config.email, token)
    end
end

--- 刷新 OAuth2 token
-- @function refresh_oauth2
-- @tparam string refresh_token 刷新令牌
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
--- 刷新 OAuth2 令牌 @en Refresh OAuth2 token
-- @tparam string refresh_token 刷新令牌 @en Refresh token
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:refresh_oauth2(refresh_token)
    if not self._oauth2 then
        local OAuth2 = require("xiyan.protocol.XiYuanOAuth2")
        self._oauth2 = OAuth2.new()
    end

    local ok, err = self._oauth2:refresh_token(refresh_token)
    if ok then
        local new_token = self._oauth2:get_token()
        self._config.imap_oauth2_token = new_token
        self._config.smtp_oauth2_token = new_token
    end

    return ok, err
end

------------------------------------------------------------------------------
-- 文件夹操作
------------------------------------------------------------------------------

--- 获取文件夹列表
-- @function list_folders
-- @tparam[opt] string pattern 匹配模式
-- @treturn table|nil 文件夹列表
-- @treturn string|nil 错误信息
--- 列出文件夹 @en List folders
-- @tparam[opt] string pattern 匹配模式 @en Pattern
-- @treturn table 文件夹列表 @en Folder list
function XiYuanAccount:list_folders(pattern)
    if not self._imap then
        return nil, "not connected"
    end

    return self._imap:list(pattern)
end

--- 选择文件夹
-- @function select_folder
-- @tparam string folder 文件夹名
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
--- 选择文件夹 @en Select folder
-- @tparam string folder 文件夹名 @en Folder name
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:select_folder(folder)
    if not self._imap then
        return false, "not connected"
    end

    return self._imap:select(folder)
end

--- 获取文件夹状态
-- @function folder_status
-- @tparam string folder 文件夹名
-- @tparam[opt] table items 查询项
-- @treturn table|nil 状态
--- 获取文件夹状态 @en Get folder status
-- @tparam string folder 文件夹名 @en Folder name
-- @tparam[opt] table items 查询项 @en Items to query
-- @treturn table 状态信息 @en Status info
function XiYuanAccount:folder_status(folder, items)
    if not self._imap then
        return nil, "not connected"
    end

    items = items or {"MESSAGES", "UNSEEN", "RECENT", "UIDNEXT"}

    return self._imap:status(folder, items)
end

--- 创建文件夹
-- @function create_folder
-- @tparam string folder 文件夹名
-- @tparam[opt] boolean subscribe 是否订阅
-- @treturn boolean 是否成功
--- 创建文件夹 @en Create folder
-- @tparam string folder 文件夹名 @en Folder name
-- @tparam[opt] boolean subscribe 是否订阅 @en Subscribe
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:create_folder(folder, subscribe)
    if not self._imap then
        return false, "not connected"
    end

    return self._imap:create_mailbox(folder, subscribe)
end

--- 删除文件夹
-- @function delete_folder
-- @tparam string folder 文件夹名
-- @treturn boolean 是否成功
--- 删除文件夹 @en Delete folder
-- @tparam string folder 文件夹名 @en Folder name
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:delete_folder(folder)
    if not self._imap then
        return false, "not connected"
    end

    return self._imap:delete_mailbox(folder)
end

--- 重命名文件夹
-- @function rename_folder
-- @tparam string old_name 旧名称
-- @tparam string new_name 新名称
-- @treturn boolean 是否成功
--- 重命名文件夹 @en Rename folder
-- @tparam string old_name 原名称 @en Old name
-- @tparam string new_name 新名称 @en New name
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:rename_folder(old_name, new_name)
    if not self._imap then
        return false, "not connected"
    end

    return self._imap:rename_mailbox(old_name, new_name)
end

------------------------------------------------------------------------------
-- 邮件操作
------------------------------------------------------------------------------

--- 获取邮件列表
-- @function list_messages
-- @tparam string folder 文件夹名
-- @tparam[opt] string criteria 搜索条件
-- @tparam[opt] table options 选项
-- @treturn table|nil 邮件列表
--- 列出邮件 @en List messages
-- @tparam string folder 文件夹 @en Folder
-- @tparam[opt] string criteria 搜索条件 @en Search criteria
-- @tparam[opt] table options 选项 @en Options
-- @treturn table 邮件列表 @en Message list
function XiYuanAccount:list_messages(folder, criteria, options)
    if not self._imap then
        return nil, "not connected"
    end

    -- 选择文件夹
    local ok, err = self._imap:select(folder)
    if not ok then
        return nil, err
    end

    -- 搜索
    criteria = criteria or "ALL"
    return self._imap:search(criteria, options)
end

--- 获取邮件
-- @function get_message
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件 UID
-- @tparam[opt] string sections 需要获取的部分
-- @treturn table|nil 邮件数据
--- 获取邮件 @en Get message
-- @tparam string folder 文件夹 @en Folder
-- @tparam number uid 邮件 UID @en Message UID
-- @tparam[opt] table sections 部分 @en Sections
-- @treturn table 邮件内容 @en Message content
function XiYuanAccount:get_message(folder, uid, sections)
    if not self._imap then
        return nil, "not connected"
    end

    local ok, err = self._imap:select(folder)
    if not ok then
        return nil, err
    end

    sections = sections or "HEADER.FIELDS (FROM TO SUBJECT DATE) BODY[]"

    return self._imap:fetch(uid, sections)
end

--- 获取邮件头部
-- @function get_headers
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件 UID
-- @treturn table|nil 头部信息
--- 获取头部 @en Get message headers
-- @tparam string folder 文件夹 @en Folder
-- @tparam number uid 邮件 UID @en Message UID
-- @treturn table 头部信息 @en Headers
function XiYuanAccount:get_headers(folder, uid)
    return self:get_message(folder, uid, "HEADER")
end

--- 获取邮件正文
-- @function get_body
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件 UID
-- @tparam[opt] string subtype 正文类型 ("text" 或 "html")
-- @treturn string|nil 正文内容
-- @treturn string|nil 内容类型
--- 获取正文 @en Get message body
-- @tparam string folder 文件夹 @en Folder
-- @tparam number uid 邮件 UID @en Message UID
-- @tparam[opt] string subtype 子类型 @en Subtype
-- @treturn string 正文内容 @en Body content
-- 从 XiYuanMIME.lua 提取的本地工具函数：遍历 parts 树查找匹配的 content-type
local function get_content_by_type(parsed, subtype)
    if not parsed then return nil end
    subtype = subtype or "plain"
    if parsed.parts then
        for _, part in ipairs(parsed.parts) do
            if part.content_type and part.content_type.subtype == subtype then
                return part.content
            end
            if part.parts then
                local content = get_content_by_type(part, subtype)
                if content then return content end
            end
        end
    end
    if parsed.content_type and parsed.content_type.subtype == subtype then
        return parsed.body or parsed.text
    end
    return nil
end

function XiYuanAccount:get_body(folder, uid, subtype)
    subtype = subtype or "text"

    local data, err = self:get_message(folder, uid, "BODY[]")
    if not data then
        return nil, err
    end

    -- 解析 MIME
    local parsed = ext.mime.parse(data.raw)

    -- 提取指定类型正文
    local content = get_content_by_type(parsed, subtype)
    return content, parsed.content_type
end

--- 标记邮件
-- @function set_flags
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件 UID
-- @tparam string flags 标志
-- @tparam[opt] boolean silent 是否静默
-- @treturn boolean 是否成功
--- 设置标志 @en Set message flags
-- @tparam string folder 文件夹 @en Folder
-- @tparam number uid 邮件 UID @en Message UID
-- @tparam table flags 标志 @en Flags
-- @tparam[opt] boolean silent 静默 @en Silent
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:set_flags(folder, uid, flags, silent)
    if not self._imap then
        return false, "not connected"
    end

    local ok, err = self._imap:select(folder)
    if not ok then
        return false, err
    end

    return self._imap:store(uid, "+FLAGS", flags, silent)
end

--- 添加标志
-- @function add_flags
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件 UID
-- @tparam string flags 标志
-- @treturn boolean 是否成功
--- 添加标志 @en Add flags to message
-- @tparam string folder 文件夹 @en Folder
-- @tparam number uid 邮件 UID @en Message UID
-- @tparam table flags 标志 @en Flags
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:add_flags(folder, uid, flags)
    if not self._imap then
        return false, "not connected"
    end

    local ok, err = self._imap:select(folder)
    if not ok then
        return false, err
    end

    return self._imap:store(uid, "+FLAGS", flags)
end

--- 删除标志
-- @function remove_flags
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件 UID
-- @tparam string flags 标志
-- @treturn boolean 是否成功
--- 移除标志 @en Remove flags from message
-- @tparam string folder 文件夹 @en Folder
-- @tparam number uid 邮件 UID @en Message UID
-- @tparam table flags 标志 @en Flags
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:remove_flags(folder, uid, flags)
    if not self._imap then
        return false, "not connected"
    end

    local ok, err = self._imap:select(folder)
    if not ok then
        return false, err
    end

    return self._imap:store(uid, "-FLAGS", flags)
end

--- 移动邮件
-- @function move_message
-- @tparam string src_folder 源文件夹
-- @tparam number uid 邮件 UID
-- @tparam string dest_folder 目标文件夹
-- @treturn boolean 是否成功
--- 移动邮件 @en Move message
-- @tparam string src_folder 源文件夹 @en Source folder
-- @tparam number uid 邮件 UID @en Message UID
-- @tparam string dest_folder 目标文件夹 @en Destination folder
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:move_message(src_folder, uid, dest_folder)
    if not self._imap then
        return false, "not connected"
    end

    return self._imap:move(uid, src_folder, dest_folder)
end

--- 复制邮件
-- @function copy_message
-- @tparam string src_folder 源文件夹
-- @tparam number uid 邮件 UID
-- @tparam string dest_folder 目标文件夹
-- @treturn boolean 是否成功
--- 复制邮件 @en Copy message
-- @tparam string src_folder 源文件夹 @en Source folder
-- @tparam number uid 邮件 UID @en Message UID
-- @tparam string dest_folder 目标文件夹 @en Destination folder
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:copy_message(src_folder, uid, dest_folder)
    if not self._imap then
        return false, "not connected"
    end

    return self._imap:copy(uid, src_folder, dest_folder)
end

--- 删除邮件
-- @function delete_message
-- @tparam string folder 文件夹名
-- @tparam number uid 邮件 UID
-- @treturn boolean 是否成功
--- 删除邮件 @en Delete message
-- @tparam string folder 文件夹 @en Folder
-- @tparam number uid 邮件 UID @en Message UID
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:delete_message(folder, uid)
    -- 添加已删除标志
    local ok, err = self:add_flags(folder, uid, "\\Deleted")
    if not ok then
        return false, err
    end

    -- 执行 expunge
    return self._imap:expunge()
end

--- 彻底删除邮件
-- @function expunge_messages
-- @tparam[opt] string folder 文件夹名
-- @treturn boolean 是否成功
--- 彻底删除 @en Expunge deleted messages
-- @tparam string folder 文件夹 @en Folder
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:expunge_messages(folder)
    if not self._imap then
        return false, "not connected"
    end

    if folder then
        local ok, err = self._imap:select(folder)
        if not ok then
            return false, err
        end
    end

    return self._imap:expunge()
end

--- 草稿操作
---@function save_draft
-- @tparam table message 邮件数据
-- @treturn number|nil 保存的 UID
-- @treturn string|nil 错误信息
--- 保存草稿 @en Save draft
-- @tparam table message 邮件内容 @en Message content
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:save_draft(message)
    if not self._imap then
        return nil, "not connected"
    end

    -- 序列化邮件
    local raw = ext.mime.build(message)

    local ok, err = self._imap:select(self._config.folders.drafts)
    if not ok then
        return nil, err
    end

    local uid, err = self._imap:append(raw)
    return uid, err
end

--- 发送邮件
-- @function send_message
-- @tparam table message 邮件数据
-- @tparam[opt] function callback 回调
-- @treturn boolean 是否成功
-- @treturn string|nil 错误信息
--- 发送邮件 @en Send message
-- @tparam table message 邮件内容 @en Message content
-- @tparam[opt] function callback 回调 @en Callback
function XiYuanAccount:send_message(message, callback)
    -- 获取或创建 SMTP 客户端
    if not self._smtp then
        local SMTP = require("xiyan.protocol.XiYuanSMTP")
        self._smtp = SMTP.new()

        local ok, err = self._smtp:connect(
            self._config.smtp_host,
            self._config.smtp_port,
            {
                security = self._config.smtp_security,
            }
        )

        if not ok then
            return false, "SMTP connection failed: " .. tostring(err)
        end
    end

    -- SMTP 认证
    if self._smtp:is_authenticated() then
        -- 已认证
    else
        local auth = self._config.smtp_auth
        local username = self._config.smtp_username or self._config.email
        local password = self._config.smtp_password

        if auth == AUTH_TYPE.XOAUTH2 or auth == AUTH_TYPE.OAUTHBEARER then
            local ok, err = self:_do_auth_oauth2("smtp")
            if not ok then
                return false, "SMTP OAuth2 auth failed: " .. tostring(err)
            end
        else
            local ok, err = self._smtp:authenticate(auth, username, password)
            if not ok then
                return false, "SMTP auth failed: " .. tostring(err)
            end
        end
    end

    -- 序列化邮件
    local raw = ext.mime.build(message)

    -- 发送
    local from = message.from or self._config.identity_email or self._config.email
    local to = message.to

    local ok, err = self._smtp:mail_from(from)
    if not ok then
        return false, "MAIL FROM failed: " .. tostring(err)
    end

    if type(to) == "table" then
        for _, recipient in ipairs(to) do
            local ok2, err2 = self._smtp:rcpt_to(recipient)
            if not ok2 then
                return false, "RCPT TO failed: " .. tostring(err2)
            end
        end
    else
        local ok2, err2 = self._smtp:rcpt_to(to)
        if not ok2 then
            return false, "RCPT TO failed: " .. tostring(err2)
        end
    end

    ok, err = self._smtp:data(raw)
    if not ok then
        return false, "DATA failed: " .. tostring(err)
    end

    -- 保存到已发送
    if self._config.sync_folders and self._config.sync_folders.sent then
        self:_save_sent_message(raw)
    end

    self:_emit("message_sent", self, message)
    return true
end

--- 保存已发送邮件
-- @function _save_sent_message
-- @local
-- @tparam string raw 原始邮件
--- 保存已发送 @en Save sent message
-- @tparam string raw 原始邮件 @en Raw message
-- @treturn boolean 是否成功 @en Success
function XiYuanAccount:_save_sent_message(raw)
    if self._imap and self._config.folders.sent then
        local ok, err = self._imap:select(self._config.folders.sent)
        if ok then
            self._imap:append(raw)
        end
    end
end

------------------------------------------------------------------------------
-- IDLE 支持
------------------------------------------------------------------------------

--- 开始 IDLE
-- @function idle_start
-- @tparam function callback 回调函数
-- @treturn boolean 是否成功
--- 开始 IDLE @en Start IDLE mode
-- @tparam[opt] function callback 回调 @en Callback
function XiYuanAccount:idle_start(callback)
    if not self._imap then
        return false, "not connected"
    end

    return self._imap:idle(callback)
end

--- 停止 IDLE
-- @function idle_stop
-- @treturn boolean 是否成功
--- 停止 IDLE @en Stop IDLE mode
function XiYuanAccount:idle_stop()
    if not self._imap then
        return false, "not connected"
    end

    return self._imap:idle_done()
end

------------------------------------------------------------------------------
-- 同步
------------------------------------------------------------------------------

--- 获取最后同步时间
-- @function get_last_sync
-- @treturn number 时间戳
--- 获取上次同步时间 @en Get last sync time
-- @treturn number 时间戳 @en Timestamp
function XiYuanAccount:get_last_sync()
    return self._last_sync
end

--- 获取同步错误
-- @function get_sync_error
-- @treturn string|nil 错误信息
--- 获取同步错误 @en Get sync error
-- @treturn string|nil 错误信息 @en Error message
function XiYuanAccount:get_sync_error()
    return self._sync_error
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 生成账户 ID
--- 生成 ID @en Generate unique ID
-- @treturn string ID @en Unique ID
function XiYuanAccount:_generate_id()
    local time = string.format("%08x", os.time())
    local rand = string.format("%04x", math.random(0, 65535))
    return "acc_" .. time .. "_" .. rand
end

--- 应用服务器模板
-- @function apply_template
-- @tparam string template 模板名
-- @treturn XiYuanAccount 自身
--- 应用模板 @en Apply template
-- @tparam table template 模板数据 @en Template data
-- @treturn table 应用后的数据 @en Applied data
function XiYuanAccount:apply_template(template)
    local tpl = SERVER_TEMPLATES[template]
    if tpl then
        for k, v in pairs(tpl) do
            if self._config[k] == nil then
                self._config[k] = v
            end
        end
    end
    return self
end

--- 验证配置 @en Validate
-- @function validate @en Validate
-- @treturn boolean,string 是否有效和错误信息 @en Validate
--- 验证配置 @en Validate configuration
-- @treturn boolean 是否有效 @en Is valid
function XiYuanAccount:validate()
    if not self._config.email then
        return false, "email is required"
    end

    if not self._config.imap_host then
        return false, "IMAP host is required"
    end

    if not self._config.smtp_host then
        return false, "SMTP host is required"
    end

    -- 检查认证信息
    local auth = self._config.imap_auth
    if auth == AUTH_TYPE.PLAIN or auth == AUTH_TYPE.LOGIN then
        if not self._config.imap_password and not self._config.imap_oauth2_token then
            return false, "password or OAuth2 token is required"
        end
    elseif auth == AUTH_TYPE.XOAUTH2 or auth == AUTH_TYPE.OAUTHBEARER then
        if not self._config.imap_oauth2_token then
            return false, "OAuth2 token is required"
        end
    end

    return true
end

--- 导出为可序列化格式 @en Serialize
-- @function serialize @en Serialize
-- @tparam[opt] boolean include_secrets 是否包含敏感信息 @en Serialize
-- @treturn table 序列化数据 @en Serialize
--- 序列化为 JSON @en Serialize to JSON
-- @tparam[opt] boolean include_secrets 包含敏感信息 @en Include secrets
-- @treturn string JSON 字符串 @en JSON string
function XiYuanAccount:serialize(include_secrets)
    local data = {
        id = self.id,
        type = self.type,
        state = self.state,
        config = {
            type = self._config.type,
            name = self._config.name,
            email = self._config.email,
            identity_name = self._config.identity_name,
            identity_email = self._config.identity_email,
            imap_host = self._config.imap_host,
            imap_port = self._config.imap_port,
            imap_security = self._config.imap_security,
            imap_auth = self._config.imap_auth,
            imap_username = self._config.imap_username,
            smtp_host = self._config.smtp_host,
            smtp_port = self._config.smtp_port,
            smtp_security = self._config.smtp_security,
            smtp_auth = self._config.smtp_auth,
            smtp_username = self._config.smtp_username,
            folders = self._config.folders,
            sync_interval = self._config.sync_interval,
            signature = self._config.signature,
            signature_html = self._config.signature_html,
        },
    }

    if include_secrets then
        data.config.imap_password = self._config.imap_password
        data.config.smtp_password = self._config.smtp_password
        data.config.imap_oauth2_token = self._config.imap_oauth2_token
        data.config.smtp_oauth2_token = self._config.smtp_oauth2_token
    end

    return data
end

--- 从序列化数据创建 @en Deserialize
-- @function deserialize @en Deserialize
-- @tparam table data 序列化数据 @en Deserialize
-- @treturn XiYuanAccount 账户实例 @en Deserialize
function XiYuanAccount.deserialize(data)
    local account = XiYuanAccount.new(data.config)
    account.id = data.id
    account.state = data.state
    return account
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

XiYuanAccount.TYPE = ACCOUNT_TYPE
XiYuanAccount.STATE = ACCOUNT_STATE
XiYuanAccount.AUTH = AUTH_TYPE
XiYuanAccount.TEMPLATES = SERVER_TEMPLATES

return XiYuanAccount
