---
--- IMAP 客户端
--- 汐源邮箱协议服务层 - IMAP 客户端实现
---

local xiyuan = require("xiyuan")
local xiyuan_utils = require("xiyuan.xiyuan_utils")
local xiyuan_string = xiyuan_utils.string
local xiyuan_event = require("xiyuan.xiyuan_event")
local xiyuan_error = require("xiyuan.xiyuan_error")

local command = require("protocol.xiyuan_imap.command")
local parser = require("protocol.xiyuan_imap.parser")

local xiyuan_imap_client = {}
xiyuan_imap_client.__index = xiyuan_imap_client

-- ============================================
-- 状态常量
-- ============================================

local STATE = {
    DISCONNECTED = "disconnected",
    CONNECTED = "connected",
    AUTHENTICATED = "authenticated",
    SELECTED = "selected",
    IDLE = "idle",
    LOGOUT = "logout",
}

-- ============================================
-- 工具函数
-- ============================================

--- 创建新的 IMAP 客户端
local function new(config)
    local self = setmetatable({}, xiyuan_imap_client)

    -- 配置
    self.config = xiyuan_utils.table.merge({
        host = "localhost",
        port = 993,
        ssl = true,
        timeout = 30,
        readonly = false,
        compress = false,
    }, config or {})

    -- 状态
    self.state = STATE.DISCONNECTED
    self.socket = nil
    self.tag_counter = 0
    self.pending_commands = {}
    self.capabilities = {}
    self.connected = false
    self.authenticated = false
    self.selected_mailbox = nil
    self.idle_running = false
    self.idle_callback = nil

    -- 事件
    self.event = xiyuan_event.new()

    -- 日志
    self.logger = xiyuan and xiyuan.log and xiyuan.log.get_logger and xiyuan.log.get_logger("imap") or {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end,
    }

    -- 快捷属性
    self.host = self.config.host
    self.port = self.config.port
    self.ssl = self.config.ssl

    return self
end

--- 生成标签
local function generate_tag(self)
    self.tag_counter = self.tag_counter + 1
    return "T" .. string.format("%06d", self.tag_counter)
end

--- 创建新命令
function xiyuan_imap_client:_new_command(command_str, args)
    local tag = generate_tag(self)
    return command.new(tag, command_str, args)
end

--- 规范化文件夹名称
function xiyuan_imap_client:_normalize_folder(folder)
    if not folder then return "INBOX" end
    folder = folder:gsub("^%s+", ""):gsub("%s+$", "")
    if folder == "" then return "INBOX" end
    -- 保持 INBOX 大小写
    if folder:lower() == "inbox" then
        return "INBOX"
    end
    return folder
end

--- 发送命令
local function send_command(self, cmd)
    local cmd_str = tostring(cmd)
    self.logger.debug(">>> " .. cmd_str)
    if not self.socket then
        return false, xiyuan_error.new("NET", 2001, "Not connected")
    end
    -- 发送命令
    local data = cmd_str .. "\r\n"
    local ok, err = self.socket:send(data)
    if not ok then
        return false, xiyuan_error.new("NET", 2002, "Send failed: " .. tostring(err))
    end
    cmd:mark_sent()
    table.insert(self.pending_commands, cmd)
    return true
end

--- 接收响应
local function receive_response(self, timeout)
    timeout = timeout or self.config.timeout
    if not self.socket then
        return nil, "Not connected"
    end

    -- 设置超时
    if self.socket.settimeout then
        self.socket:settimeout(timeout)
    end

    -- 读取一行
    local line, err = self.socket:receive("*l")
    if not line then
        return nil, err or "Receive timeout"
    end

    self.logger.debug("<<< " .. line)
    return line, nil
end

--- 接收字面量数据
local function receive_literal(self, size, timeout)
    timeout = timeout or self.config.timeout
    if not self.socket then
        return nil, "Not connected"
    end

    -- 设置超时
    if self.socket.settimeout then
        self.socket:settimeout(timeout)
    end

    -- 读取指定大小的数据
    local data, err = self.socket:receive(size)
    if not data then
        return nil, err
    end

    -- 读取行尾
    self.socket:receive("*l")

    self.logger.debug("[Literal data: " .. size .. " bytes]")
    return data, nil
end

--- 处理单行响应
local function process_line(self, line)
    local response = parser.parse_line(line)
    return response
end

--- 等待标签响应
local function wait_for_tagged(self, expected_tag, timeout)
    timeout = timeout or self.config.timeout
    local deadline = os.time() + timeout

    while os.time() < deadline do
        local line, err = receive_response(self, math.min(timeout, 30))
        if not line then
            return nil, xiyuan_error.new("NET", 2003, "Response timeout: " .. tostring(err))
        end

        local response = process_line(self, line)

        -- 检查是否是预期的标签响应
        if response.type == "tagged" and response.tag == expected_tag then
            return response
        end

        -- 检查 BYE
        if response.type == "bye" then
            self.state = STATE.DISCONNECTED
            self.connected = false
            self:event("bye", response)
            return nil, xiyuan_error.new("NET", 2004, "Server sent BYE: " .. (response.message or ""))
        end

        -- 继续请求（需要发送字面量数据）
        if response.type == "continuation_request" then
            return response
        end

        -- 触发无标签响应事件
        self:event("untagged", response)
    end

    return nil, xiyuan_error.new("NET", 2003, "Response timeout")
end

-- ============================================
-- 连接管理
-- ============================================

--- 连接到服务器
function xiyuan_imap_client:connect(timeout)
    if self.connected then
        return true, "Already connected"
    end

    timeout = timeout or self.config.timeout

    -- 加载 socket 模块（需要 C 扩展或 LuaSocket）
    local socket_ok, socket = pcall(require, "socket")
    if not socket_ok then
        -- 尝试 C 扩展
        socket_ok, socket = pcall(require, "xiyuan_socket")
        if not socket_ok then
            return false, xiyuan_error.new("NET", 2005, "No socket library available")
        end
    end

    local tcp
    local err

    -- 创建 TCP 连接
    if self.config.ssl then
        -- SSL 连接
        local ssl_ok, ssl, crypto
        ssl_ok, ssl = pcall(require, "ssl")
        if not ssl_ok then
            ssl_ok, ssl = pcall(require, "xiyuan_tls")
        end

        if not ssl_ok then
            return false, xiyuan_error.new("NET", 2006, "SSL library not available")
        end

        tcp, err = socket.tcp()
        if not tcp then
            return false, xiyuan_error.new("NET", 2007, "Create socket failed: " .. tostring(err))
        end

        tcp:settimeout(timeout)
        local connect_err = tcp:connect(self.config.host, self.config.port)
        if not connect_err then
            return false, xiyuan_error.new("NET", 2008, "Connect failed")
        end

        -- SSL 握手
        self.socket = ssl.wrap(tcp, {
            mode = "client",
            protocol = "tlsv1_2",
            verify = self.config.verify_ssl and "peer" or "none",
            options = "all",
        })

        local handshake_err = self.socket:dohandshake()
        if handshake_err then
            return false, xiyuan_error.new("NET", 2009, "SSL handshake failed: " .. tostring(handshake_err))
        end
    else
        -- 普通 TCP 连接
        tcp, err = socket.tcp()
        if not tcp then
            return false, xiyuan_error.new("NET", 2007, "Create socket failed: " .. tostring(err))
        end

        tcp:settimeout(timeout)
        local connect_err = tcp:connect(self.config.host, self.config.port)
        if connect_err then
            return false, xiyuan_error.new("NET", 2008, "Connect failed: " .. tostring(connect_err))
        end

        self.socket = tcp
    end

    self.connected = true
    self.state = STATE.CONNECTED

    -- 接收服务器问候
    local greeting, err = receive_response(self, timeout)
    if not greeting then
        self:disconnect()
        return false, xiyuan_error.new("NET", 2010, "No greeting: " .. tostring(err))
    end

    local response = process_line(self, greeting)

    -- 检查服务器是否发送 BYE
    if response.type == "bye" then
        self:disconnect()
        return false, xiyuan_error.new("NET", 2011, "Server rejected connection: " .. (response.message or ""))
    end

    -- 解析问候语中的能力
    if response.type == "untagged" then
        local caps = response.response:match("CAPABILITY%s+(.+)")
        if caps then
            for cap in caps:gmatch("%S+") do
                self.capabilities[cap] = true
            end
        end
    end

    self.logger.info("Connected to " .. self.config.host .. ":" .. self.config.port)

    return true
end

--- 断开连接
function xiyuan_imap_client:disconnect()
    if self.idle_running then
        self:stop_idle()
    end

    if self.socket then
        -- 发送 LOGOUT
        if self.connected then
            pcall(function()
                local cmd = command.logout()
                send_command(self, cmd)
                self.socket:receive("*l")
            end)
        end

        self.socket:close()
        self.socket = nil
    end

    self.connected = false
    self.authenticated = false
    self.selected_mailbox = nil
    self.state = STATE.DISCONNECTED

    self.logger.info("Disconnected")
    return true
end

-- ============================================
-- 认证
-- ============================================

--- 获取能力
function xiyuan_imap_client:capability()
    local cmd = command.capability()
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    -- 解析能力列表
    self.capabilities = {}
    for _, resp in ipairs(self.pending_commands) do
        if resp.response and resp.response.capabilities then
            for _, cap in ipairs(resp.response.capabilities) do
                self.capabilities[cap] = true
            end
        end
    end

    return true, self.capabilities
end

--- 登录
function xiyuan_imap_client:login(username, password)
    if not self.connected then
        return false, xiyuan_error.new("NET", 2001, "Not connected")
    end

    local cmd = command.login(username, password)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    if response.ok then
        self.authenticated = true
        self.state = STATE.AUTHENTICATED
        self.username = username
        self.logger.info("Logged in as " .. username)
        self:event("login", { username = username })
        return true
    end

    return false, xiyuan_error.new("AUTH", 5001, response.response_text or "Login failed")
end

--- OAuth2 认证
function xiyuan_imap_client:oauth2(token)
    if not self.connected then
        return false, xiyuan_error.new("NET", 2001, "Not connected")
    end

    -- 检查是否支持 AUTHENTICATE XOAUTH2
    if not self.capabilities["AUTH=XOAUTH2"] then
        -- 尝试获取能力
        self:capability()
        if not self.capabilities["AUTH=XOAUTH2"] then
            return false, xiyuan_error.new("AUTH", 5002, "OAuth2 not supported")
        end
    end

    -- 构建 XOAUTH2 字符串
    local auth_string = "user=" .. self.username .. "\1auth=Bearer " .. token .. "\1"

    local cmd, initial_response = command.authenticate("XOAUTH2", auth_string)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    -- 发送初始响应
    if initial_response then
        self.socket:send(initial_response .. "\r\n")
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    if response.ok then
        self.authenticated = true
        self.state = STATE.AUTHENTICATED
        self.logger.info("OAuth2 authenticated")
        self:event("oauth2", { success = true })
        return true
    end

    return false, xiyuan_error.new("AUTH", 5003, response.response_text or "OAuth2 failed")
end

-- ============================================
-- 邮箱操作
-- ============================================

--- 列出邮箱
function xiyuan_imap_client:list(reference, mailbox)
    if not self.authenticated then
        return false, xiyuan_error.new("AUTH", 5004, "Not authenticated")
    end

    reference = reference or ""
    mailbox = mailbox or "*"

    local cmd = command.list(reference, mailbox)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    -- 收集所有邮箱列表
    local mailboxes = {}
    for _, pending in ipairs(self.pending_commands) do
        if pending.response and pending.response.type == "list" then
            table.insert(mailboxes, {
                name = pending.response.name,
                attributes = pending.response.attributes,
                delimiter = pending.response.delimiter,
            })
        end
    end

    return true, mailboxes
end

--- 选择邮箱
function xiyuan_imap_client:select(mailbox, readonly)
    if not self.authenticated then
        return false, xiyuan_error.new("AUTH", 5004, "Not authenticated")
    end

    readonly = readonly or self.config.readonly

    local cmd
    if readonly then
        cmd = command.examine(mailbox)
    else
        cmd = command.select(mailbox)
    end

    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    if response.ok then
        self.selected_mailbox = mailbox
        self.state = STATE.SELECTED

        -- 收集邮箱状态
        local mailbox_info = {
            exists = 0,
            recent = 0,
            unseen = 0,
            uidvalidity = nil,
            uidnext = nil,
            flags = {},
            permanentflags = {},
        }

        for _, pending in ipairs(self.pending_commands) do
            if pending.response then
                if pending.response.type == "number" then
                    if pending.response.message_type == "exists" then
                        mailbox_info.exists = pending.response.number
                    elseif pending.response.message_type == "recent" then
                        mailbox_info.recent = pending.response.number
                    end
                elseif pending.response.type == "flags" then
                    mailbox_info.flags = pending.response.flags
                elseif pending.response.type == "untagged" then
                    -- 解析响应码
                    local resp_code = pending.response.response:match("%[(%w+)[^%]]*%]")
                    if resp_code then
                        if resp_code == "UIDVALIDITY" then
                            mailbox_info.uidvalidity = tonumber(pending.response.response:match("UIDVALIDITY%s+(%d+)"))
                        elseif resp_code == "UIDNEXT" then
                            mailbox_info.uidnext = tonumber(pending.response.response:match("UIDNEXT%s+(%d+)"))
                        elseif resp_code == "UNSEEN" then
                            mailbox_info.unseen = tonumber(pending.response.response:match("UNSEEN%s+(%d+)"))
                        elseif resp_code == "PERMANENTFLAGS" then
                            mailbox_info.permanentflags = pending.response.response:match("PERMANENTFLAGS%s+(%b())")
                        end
                    end
                end
            end
        end

        self.mailbox_info = mailbox_info
        self.logger.info("Selected mailbox: " .. mailbox .. " (" .. mailbox_info.exists .. " messages)")
        self:event("mailbox:selected", { mailbox = mailbox, info = mailbox_info })

        return true, mailbox_info
    end

    return false, xiyuan_error.new("PROT", 3001, response.response_text or "Select failed")
end

--- 关闭邮箱
function xiyuan_imap_client:close()
    if self.state ~= STATE.SELECTED then
        return true
    end

    local cmd = command.close()
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    if response.ok then
        self.selected_mailbox = nil
        self.state = STATE.AUTHENTICATED
        self:event("mailbox:closed")
        return true
    end

    return false, xiyuan_error.new("PROT", 3002, response.response_text or "Close failed")
end

--- 获取邮箱状态
function xiyuan_imap_client:status(mailbox, items)
    if not self.authenticated then
        return false, xiyuan_error.new("AUTH", 5004, "Not authenticated")
    end

    items = items or { "MESSAGES", "RECENT", "UIDNEXT", "UIDVALIDITY", "UNSEEN" }

    local cmd = command.status(mailbox, items)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    -- 收集状态信息
    local status = {}
    for _, pending in ipairs(self.pending_commands) do
        if pending.response and pending.response.type == "status" then
            status = pending.response.items
        end
    end

    return true, status
end

-- ============================================
-- 邮件操作
-- ============================================

--- 获取邮件
function xiyuan_imap_client:fetch(sequence_set, items)
    if self.state ~= STATE.SELECTED then
        return false, xiyuan_error.new("PROT", 3003, "No mailbox selected")
    end

    items = items or { "UID", "FLAGS", "ENVELOPE", "BODY.PEEK[]" }

    local cmd = command.fetch(sequence_set, items)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local messages = {}
    local timeout = self.config.timeout
    local deadline = os.time() + timeout

    while os.time() < deadline do
        local line, err = receive_response(self, math.min(30, deadline - os.time()))
        if not line then
            break
        end

        local response = parser.parse_line(line)

        if response.type == "tagged" and response.tag == cmd.tag then
            break
        end

        if response.type == "fetch" and response.type == "fetch" then
            table.insert(messages, response.items)
        end

        -- 处理字面量数据
        if response.type == "untagged" and line:match("BODY%[%[]?%{%d+%}") then
            local size = tonumber(line:match("{%(%d+%)") or line:match("{%d+}"))
            if size then
                local data, data_err = receive_literal(self, size)
                if data and messages[#messages] then
                    messages[#messages].body = data
                end
            end
        end
    end

    return true, messages
end

--- 搜索邮件
function xiyuan_imap_client:search(criteria, charset)
    if self.state ~= STATE.SELECTED then
        return false, xiyuan_error.new("PROT", 3003, "No mailbox selected")
    end

    criteria = criteria or {}
    charset = charset or "UTF-8"

    local cmd = command.search(charset, criteria)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    -- 收集搜索结果
    local results = {}
    for _, pending in ipairs(self.pending_commands) do
        if pending.response and pending.response.type == "search" then
            results = pending.response.numbers
        end
    end

    return true, results
end

--- 标记邮件
function xiyuan_imap_client:store(sequence_set, flags)
    if self.state ~= STATE.SELECTED then
        return false, xiyuan_error.new("PROT", 3003, "No mailbox selected")
    end

    local cmd = command.store(sequence_set, flags)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    if response.ok then
        self:event("messages:updated", { sequence_set = sequence_set, flags = flags })
        return true
    end

    return false, xiyuan_error.new("PROT", 3004, response.response_text or "Store failed")
end

--- 移动邮件
function xiyuan_imap_client:move(sequence_set, mailbox)
    if self.state ~= STATE.SELECTED then
        return false, xiyuan_error.new("PROT", 3003, "No mailbox selected")
    end

    -- 检查是否支持 MOVE
    if not self.capabilities["MOVE"] then
        -- 降级为 COPY + DELETE
        local ok, err = self:copy(sequence_set, mailbox)
        if not ok then
            return false, err
        end
        return self:delete_messages(sequence_set)
    end

    local cmd = command.move(sequence_set, mailbox)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    if response.ok then
        self:event("messages:moved", { sequence_set = sequence_set, mailbox = mailbox })
        return true
    end

    return false, xiyuan_error.new("PROT", 3005, response.response_text or "Move failed")
end

--- 复制邮件
function xiyuan_imap_client:copy(sequence_set, mailbox)
    if self.state ~= STATE.SELECTED then
        return false, xiyuan_error.new("PROT", 3003, "No mailbox selected")
    end

    local cmd = command.copy(sequence_set, mailbox)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    if response.ok then
        self:event("messages:copied", { sequence_set = sequence_set, mailbox = mailbox })
        return true
    end

    return false, xiyuan_error.new("PROT", 3006, response.response_text or "Copy failed")
end

--- 删除邮件
function xiyuan_imap_client:delete_messages(sequence_set)
    return self:store(sequence_set, { "+FLAGS", { "\\Deleted" } })
end

--- 标记为已读
function xiyuan_imap_client:mark_read(sequence_set)
    return self:store(sequence_set, { "+FLAGS", { "\\Seen" } })
end

--- 标记为未读
function xiyuan_imap_client:mark_unread(sequence_set)
    return self:store(sequence_set, { "-FLAGS", { "\\Seen" } })
end

--- 添加旗帜
function xiyuan_imap_client:add_flag(sequence_set, flag)
    return self:store(sequence_set, { "+FLAGS", { flag } })
end

--- 移除旗帜
function xiyuan_imap_client:remove_flag(sequence_set, flag)
    return self:store(sequence_set, { "-FLAGS", { flag } })
end

-- ============================================
-- IDLE
-- ============================================

--- 开始 IDLE
function xiyuan_imap_client:idle(callback)
    if self.state ~= STATE.SELECTED then
        return false, xiyuan_error.new("PROT", 3003, "No mailbox selected")
    end

    if self.idle_running then
        return false, xiyuan_error.new("PROT", 3007, "IDLE already running")
    end

    self.idle_callback = callback
    self.idle_running = true

    -- 在后台线程中运行 IDLE
    local co = coroutine.create(function()
        while self.idle_running do
            local cmd = command.idle()
            local ok = send_command(self, cmd)
            if not ok then
                self.idle_running = false
                break
            end

            -- 等待通知
            local timeout = 29 * 60 -- RFC 建议最长 29 分钟
            local start = os.time()

            while self.idle_running and (os.time() - start) < timeout do
                local line, err = receive_response(self, 60)
                if not line then
                    break
                end

                local response = parser.parse_line(line)

                -- 检查是否是标签响应（IDLE 结束）
                if response.type == "tagged" and response.tag == cmd.tag then
                    if self.idle_running then
                        -- 重新开始 IDLE
                        break
                    else
                        return
                    end
                end

                -- 检查是否有新消息
                if response.type == "number" then
                    if response.message_type == "exists" then
                        self:event("idle:exists", { count = response.number })
                        if self.idle_callback then
                            self.idle_callback("exists", { count = response.number })
                        end
                    elseif response.message_type == "expunge" then
                        self:event("idle:expunge", { seqnum = response.number })
                        if self.idle_callback then
                            self.idle_callback("expunge", { seqnum = response.number })
                        end
                    end
                end

                -- 触发无标签响应事件
                if response.type == "untagged" then
                    self:event("idle:untagged", response)
                end
            end

            -- 停止 IDLE
            if self.idle_running then
                self:stop_idle()
            end
        end
    end)

    coroutine.resume(co)
    return true
end

--- 停止 IDLE
function xiyuan_imap_client:stop_idle()
    if not self.idle_running then
        return true
    end

    self.idle_running = false

    -- 发送 DONE
    if self.socket then
        pcall(function()
            self.socket:send("DONE\r\n")
        end)
    end

    self:event("idle:stopped")
    return true
end

-- ============================================
-- 邮件上传
-- ============================================

--- 追加邮件
function xiyuan_imap_client:append(mailbox, message, flags, date_time)
    if not self.authenticated then
        return false, xiyuan_error.new("AUTH", 5004, "Not authenticated")
    end

    flags = flags or {}
    date_time = date_time or nil

    local cmd, literal_data = command.append(mailbox, message, flags, date_time)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    -- 发送字面量数据
    if literal_data then
        self.socket:send(literal_data .. "\r\n")
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    if response.ok then
        self:event("message:appended", { mailbox = mailbox })
        return true
    end

    return false, xiyuan_error.new("PROT", 3008, response.response_text or "Append failed")
end

--- 发送邮件 (SMTP)
function xiyuan_imap_client:send(from, to, message)
    -- IMAP 不能发送邮件，需要使用 SMTP
    return false, xiyuan_error.new("PROT", 3009, "Use SMTP to send mail")
end

-- ============================================
-- 工具方法
-- ============================================

--- 同步邮箱
function xiyuan_imap_client:sync()
    if self.state ~= STATE.SELECTED then
        return false, xiyuan_error.new("PROT", 3003, "No mailbox selected")
    end

    local ok, err = self:noop()
    if ok then
        -- 重新获取状态
        ok, err = self:select(self.selected_mailbox)
    end
    return ok, err
end

--- NOOP
function xiyuan_imap_client:noop()
    if not self.connected then
        return false, xiyuan_error.new("NET", 2001, "Not connected")
    end

    local cmd = command.noop()
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    return response.ok
end

--- 检查邮箱是否存在
function xiyuan_imap_client:exists(mailbox)
    local ok, status = self:status(mailbox, { "MESSAGES" })
    if ok and status.messages then
        return true, status.messages > 0
    end
    return ok, false
end

--- 创建邮箱
function xiyuan_imap_client:create_mailbox(mailbox)
    if not self.authenticated then
        return false, xiyuan_error.new("AUTH", 5004, "Not authenticated")
    end

    local cmd = command.create(mailbox)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    if response.ok then
        self:event("mailbox:created", { mailbox = mailbox })
        return true
    end

    return false, xiyuan_error.new("PROT", 3010, response.response_text or "Create failed")
end

--- 删除邮箱
function xiyuan_imap_client:delete_mailbox(mailbox)
    if not self.authenticated then
        return false, xiyuan_error.new("AUTH", 5004, "Not authenticated")
    end

    local cmd = command.delete(mailbox)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    if response.ok then
        self:event("mailbox:deleted", { mailbox = mailbox })
        return true
    end

    return false, xiyuan_error.new("PROT", 3011, response.response_text or "Delete failed")
end

--- 重命名邮箱
function xiyuan_imap_client:rename_mailbox(old_name, new_name)
    if not self.authenticated then
        return false, xiyuan_error.new("AUTH", 5004, "Not authenticated")
    end

    local cmd = command.rename(old_name, new_name)
    local ok = send_command(self, cmd)
    if not ok then
        return false, cmd:get_error()
    end

    local response, err = wait_for_tagged(self, cmd.tag)
    if not response then
        return false, err
    end

    if response.ok then
        self:event("mailbox:renamed", { old_name = old_name, new_name = new_name })
        return true
    end

    return false, xiyuan_error.new("PROT", 3012, response.response_text or "Rename failed")
end

-- ============================================
-- 事件系统
-- ============================================

--- 绑定事件
function xiyuan_imap_client:on(event, callback)
    self.event:on(event, callback)
    return self
end

--- 解绑事件
function xiyuan_imap_client:off(event, callback)
    self.event:off(event, callback)
    return self
end

--- 触发事件
function xiyuan_imap_client:event(event, data)
    self.event:emit("imap:" .. event, data or {})
    self.event:emit(event, data or {})
end

-- ============================================
-- 属性
-- ============================================

--- 获取状态
function xiyuan_imap_client:get_state()
    return self.state
end

--- 是否已连接
function xiyuan_imap_client:is_connected()
    return self.connected
end

--- 是否已认证
function xiyuan_imap_client:is_authenticated()
    return self.authenticated
end

--- 是否已选择邮箱
function xiyuan_imap_client:is_selected()
    return self.state == STATE.SELECTED
end

--- 获取已选邮箱
function xiyuan_imap_client:get_selected_mailbox()
    return self.selected_mailbox
end

--- 获取能力
function xiyuan_imap_client:get_capabilities()
    return self.capabilities
end

-- ============================================
-- 导出
-- ============================================

return {
    new = new,
    STATE = STATE,
}
