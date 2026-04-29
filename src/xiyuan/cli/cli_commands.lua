--[[
    XiYuan Mail - Common CLI Commands
    汐源邮箱 - 常用命令行命令

    Simple shortcuts for common operations
    常用操作的快捷命令
]]
local _M = {}
local cli = require("xiyuan.cli")

-- ============================================================================
-- Email Commands
-- ============================================================================

--- Quick list recent emails
--- @param folder string Folder name (default: INBOX)
--- @param n number Number of emails (default: 10)
function _M.ls(folder, n)
    folder = folder or "INBOX"
    n = n or 10

    cli.step("Listing " .. n .. " emails from " .. folder)
    cli.sep()

    -- Mock data for demo
    local emails = {
        {"1", "2026-04-28", "系统通知", "admin@system.com"},
        {"2", "2026-04-27", "会议邀请", "colleague@company.com"},
        {"3", "2026-04-26", "项目更新", "team@project.io"},
        {"4", "2026-04-25", "账单通知", "billing@service.com"},
        {"5", "2026-04-24", " Newsletter", "news@weekly.dev"},
    }

    cli.table(emails, {"#", "Date", "Subject", "From"})
    cli.sep()
    print("Run: xiyuan read <id>  to read an email")
end

--- Quick read email by ID
--- @param id string Email ID
function _M.cat(id)
    if not id then
        cli.error("Usage: xiyuan cat <email_id>")
        return
    end

    cli.step("Reading email #" .. id)
    cli.sep2()

    -- Mock data
    cli.kv({
        From = "sender@example.com",
        To = "me@xiyuan.dev",
        Subject = "Sample Email",
        Date = "2026-04-28 10:30:00",
        Size = "2.5 KB",
    })
    cli.sep()
    print("This is the email body content...")
    print("")
    print(cli.c.dim .. "---" .. cli.c.reset)
    print("Attachments: (none)")
end

--- Search emails by keyword
--- @param keyword string Search keyword
function _M.search(keyword)
    if not keyword or keyword == "" then
        cli.error("Usage: xiyuan search <keyword>")
        return
    end

    cli.step("Searching for: " .. keyword)
    cli.sep()

    local results = {
        {"3", "2026-04-26", "Re: 项目状态更新", "team@project.io"},
        {"7", "2026-04-20", "[项目] 周报", "manager@company.com"},
        {"12", "2026-04-15", "项目启动会议", "hr@company.com"},
    }

    if #results > 0 then
        cli.table(results, {"#", "Date", "Subject", "From"})
    else
        print("No results found for: " .. keyword)
    end
end

-- ============================================================================
-- Folder Commands
-- ============================================================================

--- List all folders
function _M.folders()
    cli.step("Mailbox folders")
    cli.sep()

    local folders = {
        {"INBOX", "15", "收件箱"},
        {"Sent", "42", "已发送"},
        {"Drafts", "3", "草稿箱"},
        {"Trash", "8", "垃圾箱"},
        {"Junk", "2", "广告邮件"},
        {"Archive", "156", "归档"},
    }

    cli.table(folders, {"Folder", "Count", "Description"})
end

--- Show folder size
--- @param folder string Folder name
function _M.du(folder)
    folder = folder or "INBOX"
    cli.step("Folder: " .. folder)
    cli.sep()

    local data = {
        {label = "Messages", value = 15},
        {label = "Size", value = 42},
        {label = "Attachments", value = 8},
    }
    cli.bar(data, 20)
end

-- ============================================================================
-- Account Commands
-- ============================================================================

--- Show current account info
function _M.who()
    cli.step("Current account")
    cli.sep2()

    cli.kv({
        Email = "user@example.com",
        Server = "imap.example.com",
        Protocol = "IMAP",
        Status = "Connected",
        LastSync = "2026-04-28 10:00:00",
    })
end

--- List all accounts
function _M.accounts()
    cli.step("Configured accounts")
    cli.sep()

    local accounts = {
        {"1", "user@example.com", "imap.example.com", "*"},
        {"2", "work@company.com", "imap.company.com", ""},
    }

    cli.table(accounts, {"#", "Email", "Server", "Active"})
end

-- ============================================================================
-- System Commands
-- ============================================================================

--- Show system status
function _M.status()
    cli.step("System Status")
    cli.sep2()

    cli.kv({
        Version = "1.0",
        Lua = _VERSION or "5.5",
        Platform = jit and "LuaJIT" or "Lua",
        WorkingDir = (function()
            local h = io.popen("pwd")
            if h then
                local dir = h:read("*all"):gsub("\n", "")
                h:close()
                return dir
            end
            return "unknown"
        end)(),
    })

    cli.sep()
    cli.info("All systems operational")
end

--- Quick help
function _M.help()
    cli.clear()
    cli.sep2()
    print(cli.c.bold .. "  XiYuan Mail - Quick Commands" .. cli.c.reset)
    cli.sep2()
    print("")
    print(cli.c.bold .. "Email:" .. cli.c.reset)
    print("  ls [folder] [n]     List recent emails")
    print("  cat <id>            Read email content")
    print("  search <keyword>    Search emails")
    print("")
    print(cli.c.bold .. "Folders:" .. cli.c.reset)
    print("  folders             List all folders")
    print("  du [folder]         Show folder stats")
    print("")
    print(cli.c.bold .. "Account:" .. cli.c.reset)
    print("  who                 Show current account")
    print("  accounts            List all accounts")
    print("")
    print(cli.c.bold .. "System:" .. cli.c.reset)
    print("  status              System status")
    print("  help                Show this help")
    cli.sep2()
    print("")
end

-- ============================================================================
-- Interactive Mode
-- ============================================================================

--- Run interactive shell
function _M.shell()
    cli.clear()
    cli.sep2()
    print(cli.c.bold .. "  XiYuan Mail Interactive Shell" .. cli.c.reset)
    print("  Type 'help' for commands, 'exit' to quit")
    cli.sep2()
    print("")

    local running = true
    while running do
        io.write(cli.c.green .. "xiyuan> " .. cli.c.reset)
        io.flush()

        local line = io.read("*line")
        if not line then break end

        line = line:gsub("^%s+", ""):gsub("%s+$", "")
        if line == "" then goto continue end

        -- Parse command
        local cmd, args = line:match("^(%S+)%s*(.*)")
        args = args or ""

        -- Split args
        local arg_list = {}
        for word in args:gmatch("%S+") do
            table.insert(arg_list, word)
        end

        -- Execute
        local success = true
        if cmd == "exit" or cmd == "quit" or cmd == "q" then
            running = false
        elseif cmd == "help" or cmd == "?" then
            _M.help()
        elseif cmd == "ls" then
            _M.ls(arg_list[1], tonumber(arg_list[2]))
        elseif cmd == "cat" then
            _M.cat(arg_list[1])
        elseif cmd == "search" or cmd == "find" then
            _M.search(arg_list[1])
        elseif cmd == "folders" or cmd == "dir" then
            _M.folders()
        elseif cmd == "du" then
            _M.du(arg_list[1])
        elseif cmd == "who" then
            _M.who()
        elseif cmd == "accounts" then
            _M.accounts()
        elseif cmd == "status" or cmd == "stat" then
            _M.status()
        elseif cmd == "clear" or cmd == "cls" then
            cli.clear()
        else
            cli.error("Unknown command: " .. cmd)
            success = false
        end

        print("")
        ::continue::
    end

    print("Goodbye!")
end

return _M
