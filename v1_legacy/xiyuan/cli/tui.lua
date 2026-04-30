--[[
    XiYuan Mail - Terminal UI Components
    汐源邮箱 - 终端界面组件

    Provides TUI building blocks for email client
    提供邮件客户端所需的 TUI 构建块
]]
local _M = {}
local cli = require("xiyuan.cli")

-- ============================================================================
-- Layout Constants
-- ============================================================================

_M.layout = {
    sidebar_width = 25,
    list_width = 40,
    status_height = 3,
    header_height = 2,
}

-- ============================================================================
-- Header Component
-- ============================================================================

--- Render application header
--- @param title string Window title
--- @param width number Terminal width
function _M.header(title, width)
    width = width or 80
    local padding = width - #title - 4
    local left_pad = math.floor(padding / 2)
    local right_pad = padding - left_pad

    print(cli.c.bg_blue .. cli.c.white .. cli.c.bold)
    print(string.format("  %s%s%s%s  ",
        string.rep(" ", left_pad),
        title,
        string.rep(" ", right_pad),
        cli.c.reset))
end

-- ============================================================================
-- Sidebar Component
-- ============================================================================

--- Render folder sidebar
--- @param folders table Array of {name, count, unread}
--- @param current string Current folder
--- @param width number Sidebar width
function _M.sidebar(folders, current, width)
    width = width or _M.layout.sidebar_width

    print(cli.c.bold .. "  文件夹" .. cli.c.reset)
    cli.sep("─", width)

    for _, f in ipairs(folders) do
        local marker = "  "
        local style = ""

        if f.name == current then
            marker = cli.c.cyan .. "> " .. cli.c.reset
            style = cli.c.bold
        else
            marker = "  "
        end

        -- Folder icon
        local icon = "📁"
        if f.name == "INBOX" then icon = "📥"
        elseif f.name == "Sent" then icon = "📤"
        elseif f.name == "Drafts" then icon = "📝"
        elseif f.name == "Trash" then icon = "🗑"
        elseif f.name == "Junk" then icon = "🚫"
        end

        -- Count
        local count_str = ""
        if f.unread and f.unread > 0 then
            count_str = cli.c.bold .. cli.c.green .. " (" .. f.unread .. ")" .. cli.c.reset
        elseif f.count then
            count_str = cli.c.dim .. " (" .. f.count .. ")" .. cli.c.reset
        end

        local name = string.format("%-" .. (width - 12) .. "s", f.name)
        print(string.format("%s%s %s%s%s%s",
            marker, icon, style, name, cli.c.reset, count_str))
    end

    cli.sep("─", width)
end

-- ============================================================================
-- Email List Component
-- ============================================================================

--- Render email list
--- @param emails table Array of {id, from, subject, date, read}
--- @param current number Current selection
--- @param width number List width
function _M.email_list(emails, current, width)
    width = width or _M.layout.list_width

    print(cli.c.bold .. "  邮件列表" .. cli.c.reset)
    cli.sep("─", width)
    print(string.format("  %-4s %-20s %-30s %s",
        cli.c.dim .. "ID" .. cli.c.reset,
        "发件人",
        "主题",
        "日期"))
    cli.sep("─", width)

    for i, email in ipairs(emails) do
        local marker = "  "
        local style = ""
        local date = email.date or ""
        local from = cli.truncate(email.from or "", 18)
        local subject = cli.truncate(email.subject or "", 28)

        if i == current then
            marker = cli.c.cyan .. "> " .. cli.c.reset
            style = cli.c.bold
        end

        if not email.read then
            subject = cli.c.bold .. subject .. cli.c.reset
        end

        print(string.format("%s%-4d %-" .. 20 .. "s %-" .. 30 .. "s %s",
            marker, email.id, from, subject, cli.truncate(date, 10)))
    end
end

-- ============================================================================
-- Email View Component
-- ============================================================================

--- Render email content
--- @param email table Email data
--- @param width number View width
function _M.email_view(email, width)
    width = width or 80

    print(cli.c.bold .. "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" .. cli.c.reset)
    print("")
    print(cli.c.bold .. "主题: " .. cli.c.reset .. (email.subject or "(无主题)"))
    print("")
    print(string.format("%s  %s  %s  %s",
        cli.c.dim .. "发件人:" .. cli.c.reset,
        email.from or "unknown",
        cli.c.dim .. "日期:" .. cli.c.reset,
        email.date or ""))
    print(string.format("%s  %s",
        cli.c.dim .. "收件人:" .. cli.c.reset,
        email.to or ""))
    print("")
    cli.sep("─", width)
    print("")
    print(email.body or "")
    print("")
    cli.sep("─", width)

    -- Attachments
    if email.attachments and #email.attachments > 0 then
        print(cli.c.bold .. "附件:" .. cli.c.reset)
        for _, att in ipairs(email.attachments) do
            print(string.format("  📎 %s (%s)", att.name, att.size))
        end
    end
end

-- ============================================================================
-- Status Bar Component
-- ============================================================================

--- Render status bar
--- @param info table Status information
--- @param width number Terminal width
function _M.status_bar(info, width)
    width = width or 80

    print(cli.c.bg_black .. cli.c.white)
    local left = info.left or ""
    local center = info.center or ""
    local right = info.right or ""

    -- Pad to width
    local line = string.format("%-" .. width .. "s", "")
    line = left .. string.rep(" ", width - #left - #right - 4) .. right

    print(" " .. line .. " " .. cli.c.reset)
end

-- ============================================================================
-- Compose Component
-- ============================================================================

--- Render compose form
--- @param draft table Draft email data
function _M.compose(draft)
    cli.sep2()
    print(cli.c.bold .. "  新建邮件" .. cli.c.reset)
    cli.sep2()
    print("")

    local to = cli.input("收件人 (To)", draft and draft.to)
    local cc = cli.input("抄送 (Cc)")
    local subject = cli.input("主题 (Subject)", draft and draft.subject)

    print("")
    print(cli.c.dim .. "按 Ctrl+D 发送, Ctrl+C 取消" .. cli.c.reset)
    print("")
    print("正文:")
    print("────────────────────────────────────────")

    -- Read body
    local lines = {}
    while true do
        local line = io.read("*line")
        if not line then break end
        table.insert(lines, line)
    end

    return {
        to = to,
        cc = cc,
        subject = subject,
        body = table.concat(lines, "\n"),
    }
end

-- ============================================================================
-- Menu Component
-- ============================================================================

--- Render a simple menu
--- @param title string Menu title
--- @param items table Array of {label, action, shortcut}
function _M.menu(title, items)
    cli.sep()
    print(cli.c.bold .. "  " .. title .. cli.c.reset)
    cli.sep()

    for i, item in ipairs(items) do
        local shortcut = item.shortcut and cli.c.cyan .. "[" .. item.shortcut .. "]" .. cli.c.reset or "   "
        print(string.format("  %s  %s", shortcut, item.label))
    end

    cli.sep()
end

-- ============================================================================
-- Demo Application
-- ============================================================================

--- Run demo TUI
function _M.demo()
    local w, h = cli.term_size()

    -- Header
    _M.header("汐源邮箱 v1.0", w)

    -- Sidebar
    local folders = {
        {name = "INBOX", count = 15, unread = 3},
        {name = "Sent", count = 42},
        {name = "Drafts", count = 3},
        {name = "Trash", count = 8},
        {name = "Junk", count = 2},
        {name = "Archive", count = 156},
    }
    print("")
    _M.sidebar(folders, "INBOX", _M.layout.sidebar_width)

    -- Email List (next to sidebar)
    local emails = {
        {id = 1, from = "system@mail.com", subject = "系统通知", date = "10:30", read = false},
        {id = 2, from = "colleague@co.com", subject = "会议邀请", date = "09:15", read = false},
        {id = 3, from = "team@project.io", subject = "项目更新周报", date = "昨天", read = false},
        {id = 4, from = "billing@sv.com", subject = "账单通知", date = "04-26", read = true},
        {id = 5, from = "news@weekly.dev", subject = "技术周刊", date = "04-25", read = true},
    }
    print("")
    _M.email_list(emails, 1, _M.layout.list_width)

    -- Status bar
    print("")
    _M.status_bar({
        left = "汐源邮箱",
        center = "INBOX",
        right = "已连接",
    }, w)
end

return _M
