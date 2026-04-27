--[[
    CLI Module
    命令行接口模块

    Provides command-line interface functionality
    提供命令行接口功能

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
]]
local _M = {}
-- Command types / 命令类型
_M.CommandType = {
    SEND = "send",
    LIST = "list",
    READ = "read",
    DELETE = "delete",
    DRAFT = "draft",
    CONFIG = "config",
    ACCOUNT = "account"
}
--[[
    Command class
    命令类
]]
local Command = {}
Command.__index = Command
_M.Command = Command
--[[
    Create new command
    创建新命令

    @param name string Command name / 命令名称
    @param cmd_type string Command type / 命令类型
    @param options table Command options / 命令选项
    @return table Command instance / 命令实例
]]
function Command.new(name, cmd_type, options)
    local cmd = {
        name = name,
        type = cmd_type,
        options = options or {},
        args = {},
        flags = {}
    }
    setmetatable(cmd, Command)
    return cmd
end
--[[
    Parse command line arguments
    解析命令行参数

    @param argv table Command line arguments / 命令行参数
    @return table Parsed command / 解析后的命令
]]
function _M.parse_args(argv)
    local cmd = Command.new(argv[1] or "help", argv[2])
    local i = 3

    while i <= #argv do
        local arg = argv[i]

        if arg:sub(1, 1) == "-" then
            -- Flag / 标志
            local flag = arg:gsub("^-+", "")
            if argv[i + 1] and argv[i + 1]:sub(1, 1) ~= "-" then
                cmd.flags[flag] = argv[i + 1]
                i = i + 1
            else
                cmd.flags[flag] = true
            end
        else
            -- Positional argument / 位置参数
            table.insert(cmd.args, arg)
        end

        i = i + 1
    end

    return cmd
end
--[[
    Execute command
    执行命令

    @param cmd table Command to execute / 要执行的命令
    @return boolean Success / 是否成功
    @return string|nil Output / 输出
    @return string|nil Error / 错误
]]
function Command:execute()
    if self.type == _M.CommandType.SEND then
        return _M.execute_send(self)
    elseif self.type == _M.CommandType.LIST then
        return _M.execute_list(self)
    elseif self.type == _M.CommandType.READ then
        return _M.execute_read(self)
    elseif self.type == _M.CommandType.DELETE then
        return _M.execute_delete(self)
    elseif self.type == _M.CommandType.CONFIG then
        return _M.execute_config(self)
    else
        return _M.execute_help(self)
    end
end
--[[
    Execute send command
    执行发送命令
]]
function _M.execute_send(cmd)
    -- Get recipients / 获取收件人
    local to = cmd.args[1]
    local subject = cmd.flags.subject or cmd.flags.s
    local body = cmd.flags.body or cmd.flags.b

    if not to then
        return false, nil, "Missing recipient"
    end

    -- Import smtp module / 导入 smtp 模块
    local smtp = require("xiyuan.lib.net.smtp")

    local mail = {
        from = cmd.flags.from,
        to = to,
        subject = subject or "",
        body = body or ""
    }

    local ok, err = smtp.send_email(mail)
    if ok then
        return true, "Email sent successfully"
    else
        return false, nil, err
    end
end
--[[
    Execute list command
    执行列表命令
]]
function _M.execute_list(cmd)
    local folder = cmd.args[1] or "INBOX"

    -- Import imap module / 导入 imap 模块
    local imap = require("xiyuan.lib.net.imap")

    local ok, connect_err = imap.connect()
    if not ok then
        return false, nil, "Failed to connect: " .. (connect_err or "unknown")
    end

    local select_ok, select_err = imap.select(folder)
    if not select_ok then
        return false, nil, "Failed to select folder: " .. (select_err or "unknown")
    end

    local messages = imap.fetch("1:*", "ENVELOPE")
    local output = {}

    for _, msg in ipairs(messages) do
        local envelope = msg.attributes.ENVELOPE
        if envelope then
            table.insert(output, string.format("[%d] %s - %s",
                msg.sequence_number,
                envelope.from and envelope.from[1] and envelope.from[1].name or "",
                envelope.subject or "(no subject)"
            ))
        end
    end

    return true, table.concat(output, "\n")
end
--[[
    Execute read command
    执行读取命令
]]
function _M.execute_read(cmd)
    local msg_id = cmd.args[1]
    if not msg_id then
        return false, nil, "Missing message ID"
    end

    local imap = require("xiyuan.lib.net.imap")

    local ok = imap.connect()
    if not ok then
        return false, nil, "Failed to connect"
    end

    local messages = imap.fetch(msg_id, "BODY[TEXT]")
    if #messages > 0 then
        return true, messages[1].attributes["BODY[TEXT]"]
    else
        return false, nil, "Message not found"
    end
end
--[[
    Execute delete command
    执行删除命令
]]
function _M.execute_delete(cmd)
    local msg_id = cmd.args[1]
    if not msg_id then
        return false, nil, "Missing message ID"
    end

    local imap = require("xiyuan.lib.net.imap")

    local ok = imap.connect()
    if not ok then
        return false, nil, "Failed to connect"
    end

    local store_ok, err = imap.store(msg_id, "\\Deleted", "add")
    if store_ok then
        if imap.expunge then
            imap.expunge()
        end
        return true, "Message deleted"
    else
        return false, nil, err
    end
end
--[[
    Execute config command
    执行配置命令
]]
function _M.execute_config(cmd)
    local action = cmd.args[1]
    local key = cmd.args[2]
    local value = cmd.args[3]

    local config = require("xiyuan.core.config.config")

    if action == "get" then
        local val = config.get(key)
        return true, tostring(val)
    elseif action == "set" then
        config.set(key, value)
        return true, "Configuration updated"
    elseif action == "list" then
        local all = config.get_all()
        local output = {}
        for k, v in pairs(all) do
            table.insert(output, string.format("%s = %s", k, tostring(v)))
        end
        return true, table.concat(output, "\n")
    else
        return _M.execute_help(cmd)
    end
end
--[[
    Execute help command
    执行帮助命令
]]
function _M.execute_help(_)
    local help_text = [[
Usage: xiyuan <command> [options]
Commands:
  send <recipient>     Send email to recipient
  list [folder]          List emails in folder
  read <id>             Read email by ID
  delete <id>            Delete email by ID
  config <action>        Manage configuration
Options:
  -s, --subject TEXT    Email subject
  -b, --body TEXT       Email body
  -f, --from ADDRESS    Sender address
  --help                Show this help message
Examples:
  xiyuan send user@example.com -s "Hello" -b "Message body"
  xiyuan list INBOX
  xiyuan read 1
]]
    return true, help_text
end
-- Module export / 模块导出
_M._VERSION = "1.0.0"
return _M
