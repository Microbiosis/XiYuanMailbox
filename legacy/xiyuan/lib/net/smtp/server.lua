--[[
    SMTP Server Module
    SMTP 服务器模块

    提供基本的 SMTP 服务器功能。
    不再引用已删除的旧 core 模块。
]]
local _M = {}
-- 服务器状态
_M.ServerState = {
    IDLE = "idle",
    CONNECTED = "connected",
    IN_TRANSACTION = "transaction",
    IN_DATA = "data"
}
--- 创建新的 SMTP 服务器
---@param config table 服务器配置
---@return table SMTP 服务器
function _M.new(config)
    local server = {
        config = config or {},
        state = _M.ServerState.IDLE,
        handlers = {},
        mail_from = nil,
        rcpt_to = {},
        data = {},
        socket = nil
    }

    setmetatable(server, { __index = _M })
    return server
end
--- 注册命令处理器
---@param command string 命令名称
---@param handler function 处理函数
function _M:on_command(command, handler)
    self.handlers[command] = handler
end
--- 处理客户端连接
---@param socket table 客户端套接字
---@return boolean 是否成功
function _M:handle_connection(socket)
    self.socket = socket
    self.state = _M.ServerState.CONNECTED

    -- 发送问候
    if socket and socket.send then
        socket:send("220 SMTP Server Ready\r\n")
    end

    return true
end
--- 处理命令
---@param command string 原始命令
---@return string 响应
function _M:process_command(command)
    local parts = command:match("^(%w+)(.*)")
    local cmd = parts and parts[1]:upper()
    local arg = parts and parts[2]:match("^%s*(.+)")

    -- 检查注册的处理程序
    if self.handlers[cmd] then
        return self.handlers[cmd](self, arg)
    end

    -- 默认处理器
    if cmd == "EHLO" or cmd == "HELO" then
        return self:_handle_helo(arg)
    elseif cmd == "MAIL" then
        return self:_handle_mail_from(arg)
    elseif cmd == "RCPT" then
        return self:_handle_rcpt_to(arg)
    elseif cmd == "DATA" then
        return self:_handle_data(arg)
    elseif cmd == "QUIT" then
        if self.socket and self.socket.send then
            self.socket:send("221 Bye\r\n")
        end
        self.state = _M.ServerState.IDLE
        return nil
    else
        return "502 Command not implemented\r\n"
    end
end
--- 处理 HELO/EHLO 命令
function _M:_handle_helo(arg)
    self.state = _M.ServerState.IN_TRANSACTION
    self.mail_from = nil
    self.rcpt_to = {}
    return "250 Hello " .. (arg or "localhost") .. "\r\n"
end
--- 处理 MAIL FROM 命令
function _M:_handle_mail_from(arg)
    if self.state ~= _M.ServerState.IN_TRANSACTION then
        return "503 Bad sequence of commands\r\n"
    end

    local address = arg and arg:match("FROM:<(.+)>")
    if not address then
        return "501 Syntax error in parameters\r\n"
    end

    self.mail_from = address
    return "250 OK\r\n"
end
--- 处理 RCPT TO 命令
function _M:_handle_rcpt_to(arg)
    if not self.mail_from then
        return "503 Bad sequence of commands\r\n"
    end

    local address = arg and arg:match("TO:<(.+)>")
    if not address then
        return "501 Syntax error in parameters\r\n"
    end

    table.insert(self.rcpt_to, address)
    return "250 OK\r\n"
end
--- 处理 DATA 命令
function _M:_handle_data(_)
    if #self.rcpt_to == 0 then
        return "503 Need RCPT command\r\n"
    end

    self.state = _M.ServerState.IN_DATA
    self.data = {}
    return "354 Start mail input; end with <CRLF>.<CRLF>\r\n"
end
--- 处理数据行
---@param line string 数据行
---@return boolean 是否继续
function _M:process_data_line(line)
    if line == "." then
        self.state = _M.ServerState.IN_TRANSACTION
        return false
    end

    table.insert(self.data, line)
    return true
end
--- 获取收集的邮件数据
---@return string 邮件内容
function _M:get_data()
    return table.concat(self.data, "\r\n")
end
-- 模块版本
_M._VERSION = "v1.0.0"
return _M
