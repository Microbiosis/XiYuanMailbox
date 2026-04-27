--========================================
-- list 命令
-- 列出邮件功能
--========================================

local _M = {}

-- 引入公共工具模块

--========================================
-- 模块常量
--========================================

local DEFAULT_LIMIT = 20
local DEFAULT_FOLDER = "INBOX"

local SAMPLE_EMAILS = {
    {from = "sender@example.com", subject = "Test Email", date = "2026-04-26"},
    {from = "user@mail.com", subject = "Hello World", date = "2026-04-25"},
}

--========================================
-- 私有函数
--========================================

--- 显示列出邮件帮助信息
local function show_list_help()
    print("列出邮件 / List Emails")
    print("")
    print("用法 / Usage:")
    print("  xiyuan list [options]")
    print("")
    print("选项 / Options:")
    print("  --folder <name>    文件夹 (默认: " .. DEFAULT_FOLDER .. ")")
    print("  --limit <n>        数量限制 (默认: " .. DEFAULT_LIMIT .. ")")
    print("  --account <email>   账户 (可选)")
    print("")
    print("示例 / Examples:")
    print("  xiyuan list")
    print("  xiyuan list --folder Sent --limit 10")
end

--- 显示示例邮件列表
local function show_sample_emails()
    print("  #   发件人                 主题                      日期")
    print("  --- ---------------------- ------------------------- ----------")
    for i, mail in ipairs(SAMPLE_EMAILS) do
        print(string.format("  %-4d %-20s %-24s %s", i, mail.from, mail.subject, mail.date))
    end
    print("  ...")
end

--- 尝试从 IMAP 获取邮件列表
--- @param folder string 文件夹名称
--- @param limit number 数量限制
--- @return table|nil 邮件列表
local function try_get_emails(folder, limit)
    local ok, imap = pcall(require, "xiyuan.core.imap")
    if ok and imap and imap.list then
        return imap.list(folder, limit)
    end
    return nil
end

--- 解析命令行选项
--- @param args table 命令参数
--- @return table 选项表
local function parse_options(args)
    local opts = {
        folder = DEFAULT_FOLDER,
        limit = DEFAULT_LIMIT,
        account = nil
    }

    local i = 1
    while i <= #args do
        local arg = args[i]
        if arg == "--help" or arg == "-h" then
            opts.help = true
        elseif arg == "--folder" and args[i + 1] then
            opts.folder = args[i + 1]
            i = i + 1
        elseif arg == "--limit" and args[i + 1] then
            opts.limit = tonumber(args[i + 1]) or DEFAULT_LIMIT
            i = i + 1
        elseif arg == "--account" and args[i + 1] then
            opts.account = args[i + 1]
            i = i + 1
        end
        i = i + 1
    end

    return opts
end

--========================================
-- 公共函数
--========================================

--- 运行列出邮件命令
--- @param project_root string 项目根目录
--- @param args table 命令参数
function _M.run(_, args)
    local opts = parse_options(args)

    if opts.help then
        show_list_help()
        return
    end

    print(string.format("[*] 邮件列表: %s (最近 %d 封)", opts.folder, opts.limit))
    print("")

    -- 尝试获取真实数据
    local emails = try_get_emails(opts.folder, opts.limit)

    if emails and #emails > 0 then
        print(string.format("  %-4s %-25s %-25s %-12s", "#", "发件人", "主题", "日期"))
        print("  ---- ------------------------- ------------------------- ------------")

        for i, mail in ipairs(emails) do
            local from = (mail.from or ""):sub(1, 24)
            local subject = (mail.subject or ""):sub(1, 24)
            local date = (mail.date or ""):sub(1, 12)
            print(string.format("  %-4d %-25s %-25s %-12s", i, from, subject, date))
        end
    else
        show_sample_emails()
        print("")
        print("[*] 邮件列表功能开发中 (需要配置 IMAP 服务器)")
        print("运行 'xiyuan read <id>' 查看邮件详情")
    end
end

return _M
