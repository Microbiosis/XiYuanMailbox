--[[
  xiyuan_smtp/command.lua - SMTP 命令封装

  提供 SMTP 命令的构建和发送
]]

local Command = {}
Command.__index = Command

-- SMTP 命令
local SMTP_COMMAND = {
    HELO = "HELO",
    EHLO = "EHLO",
    AUTH = "AUTH",
    MAIL = "MAIL",
    RCPT = "RCPT",
    DATA = "DATA",
    RSET = "RSET",
    NOOP = "NOOP",
    QUIT = "QUIT",
    HELP = "HELP",
    VRFY = "VRFY",
    TURN = "TURN",
}

-- 创建命令对象
function Command.new(name, args)
    local self = setmetatable({}, Command)

    self.name = name:upper()
    self.args = args or {}
    self.command_string = nil

    return self
end

-- 构建命令字符串
function Command:build()
    if self.command_string then
        return self.command_string
    end

    local cmd_str = self.name

    if #self.args > 0 then
        cmd_str = cmd_str .. " " .. table.concat(self.args, " ")
    end

    self.command_string = cmd_str
    return cmd_str
end

-- 转换为字符串
function Command:__tostring()
    return self:build()
end

-- HELO 命令
function Command.helo(domain)
    domain = domain or "localhost"
    return Command.new("HELO", { domain })
end

-- EHLO 命令
function Command.ehlo(domain)
    domain = domain or "localhost"
    return Command.new("EHLO", { domain })
end

-- AUTH 命令
function Command.auth(mechanism, initial_response)
    local args = { mechanism }

    if initial_response then
        table.insert(args, initial_response)
    end

    return Command.new("AUTH", args)
end

-- AUTH PLAIN 响应
function Command.auth_plain(identity, username, password)
    local auth_string = string.format("%s\0%s\0%s", identity, username, password)
    local Crypto = require("src.xiyuan.xiyuan_crypto")
    return Crypto.Base64.encode(auth_string)
end

-- AUTH LOGIN 响应
function Command.auth_login(username, password)
    local Crypto = require("src.xiyuan.xiyuan_crypto")
    return {
        username = Crypto.Base64.encode(username),
        password = Crypto.Base64.encode(password),
    }
end

-- MAIL FROM 命令
function Command.mail_from(sender, size)
    local args = { "FROM:<" .. sender .. ">" }

    if size then
        table.insert(args, "SIZE=" .. tostring(size))
    end

    return Command.new("MAIL", args)
end

-- RCPT TO 命令
function Command.rcpt_to(recipient)
    return Command.new("RCPT", { "TO:<" .. recipient .. ">" })
end

-- DATA 命令
function Command.data()
    return Command.new("DATA")
end

-- RSET 命令
function Command.rset()
    return Command.new("RSET")
end

-- NOOP 命令
function Command.noop()
    return Command.new("NOOP")
end

-- QUIT 命令
function Command.quit()
    return Command.new("QUIT")
end

-- HELP 命令
function Command.help(topic)
    local args = topic and { topic } or {}
    return Command.new("HELP", args)
end

-- VRFY 命令
function Command.vrfy(user)
    return Command.new("VRFY", { user })
end

-- TURN 命令
function Command.turn()
    return Command.new("TURN")
end

-- 生成 SMTP 命令序列
function Command.build_message(sender, recipients, message_data)
    local commands = {}

    -- MAIL FROM
    table.insert(commands, Command.mail_from(sender))

    -- RCPT TO (每个收件人)
    if type(recipients) == "table" then
        for _, recipient in ipairs(recipients) do
            table.insert(commands, Command.rcpt_to(recipient))
        end
    else
        table.insert(commands, Command.rcpt_to(recipients))
    end

    -- DATA
    table.insert(commands, Command.data())

    -- DATA 内容（单独发送）
    table.insert(commands, {
        is_data = true,
        content = message_data,
    })

    return commands
end

-- 转义消息内容
function Command.escape_data(content)
    if not content then
        return ""
    end

    -- SMTP 要求以 . 开头的行需要加 ..
    return content:gsub("^\.", "..")
end

-- 验证命令
function Command.validate(command_name)
    return SMTP_COMMAND[command_name:upper()] ~= nil
end

-- 获取命令帮助
function Command.get_help(command_name)
    local help = {
        HELO = "HELO domain - 标识客户端",
        EHLO = "EHLO domain - 扩展标识（推荐）",
        AUTH = "AUTH mechanism [initial_response] - 认证",
        MAIL = "MAIL FROM:<address> [SIZE=n] - 发件人",
        RCPT = "RCPT TO:<address> - 收件人",
        DATA = "DATA - 开始发送邮件内容",
        RSET = "RSET - 重置会话",
        NOOP = "NOOP - 空操作",
        QUIT = "QUIT - 关闭连接",
        HELP = "HELP [topic] - 获取帮助",
        VRFY = "VRFY user - 验证用户",
        TURN = "TURN - 切换角色",
    }

    return help[command_name:upper()]
end

Command.CMD = SMTP_COMMAND

return Command
