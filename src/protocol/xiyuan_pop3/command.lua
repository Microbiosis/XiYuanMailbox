--[[
  xiyuan_pop3/command.lua - POP3 命令封装

  提供 POP3 命令的构建
]]

local Command = {}
Command.__index = Command

-- POP3 命令
local POP3_COMMAND = {
    USER = "USER",
    PASS = "PASS",
    APOP = "APOP",
    STAT = "STAT",
    LIST = "LIST",
    RETR = "RETR",
    DELE = "DELE",
    NOOP = "NOOP",
    QUIT = "QUIT",
    RSET = "RSET",
    TOP = "TOP",
    UIDL = "UIDL",
    CAPA = "CAPA",
    AUTH = "AUTH",
    STLS = "STLS",
}

-- 创建命令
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

-- USER 命令
function Command.user(username)
    return Command.new("USER", { username })
end

-- PASS 命令
function Command.pass(password)
    return Command.new("PASS", { password })
end

-- APOP 命令
function Command.apop(username, digest)
    return Command.new("APOP", { username, digest })
end

-- 构建 APOP digest
function Command.build_apop_digest(username, password, timestamp)
    -- 格式: timestamp<digest>
    -- digest = MD5(timestamp + password)
    local Crypto = require("src.xiyuan.xiyuan_crypto")

    local input = timestamp .. password
    local hash = Crypto.Hash.md5(input)

    return hash
end

-- STAT 命令
function Command.stat()
    return Command.new("STAT")
end

-- LIST 命令
function Command.list(message_number)
    if message_number then
        return Command.new("LIST", { tostring(message_number) })
    end
    return Command.new("LIST")
end

-- RETR 命令
function Command.retr(message_number)
    return Command.new("RETR", { tostring(message_number) })
end

-- DELE 命令
function Command.dele(message_number)
    return Command.new("DELE", { tostring(message_number) })
end

-- NOOP 命令
function Command.noop()
    return Command.new("NOOP")
end

-- QUIT 命令
function Command.quit()
    return Command.new("QUIT")
end

-- RSET 命令
function Command.rset()
    return Command.new("RSET")
end

-- TOP 命令
function Command.top(message_number, line_count)
    return Command.new("TOP", { tostring(message_number), tostring(line_count) })
end

-- UIDL 命令
function Command.uidl(message_number)
    if message_number then
        return Command.new("UIDL", { tostring(message_number) })
    end
    return Command.new("UIDL")
end

-- CAPA 命令
function Command.capa()
    return Command.new("CAPA")
end

-- AUTH 命令
function Command.auth(mechanism)
    if mechanism then
        return Command.new("AUTH", { mechanism })
    end
    return Command.new("AUTH")
end

-- STLS 命令
function Command.stls()
    return Command.new("STLS")
end

-- 验证命令
function Command.validate(command_name)
    return POP3_COMMAND[command_name:upper()] ~= nil
end

Command.CMD = POP3_COMMAND

return Command
