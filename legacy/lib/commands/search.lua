--========================================
-- search 命令
-- 搜索邮件功能
--========================================

local _M = {}

-- 引入公共工具模块

--========================================
-- 模块常量
--========================================

local DEFAULT_LIMIT = 20

local SAMPLE_RESULTS = {
    {from = "user@example.com", subject = "Re: ", folder = "INBOX"},
    {from = "team@mail.com", subject = " update", folder = "Sent"},
}

--========================================
-- 私有函数
--========================================

--- 显示搜索邮件帮助信息
local function show_search_help()
    print("搜索邮件 / Search Emails")
    print("")
    print("用法 / Usage:")
    print("  xiyuan search <query> [options]")
    print("")
    print("选项 / Options:")
    print("  --folder <name>    文件夹 (默认: 所有)")
    print("  --limit <n>        数量限制 (默认: " .. DEFAULT_LIMIT .. ")")
    print("")
    print("示例 / Examples:")
    print("  xiyuan search keyword")
    print("  xiyuan search 'project update' --folder INBOX")
end

--- 显示示例搜索结果
--- @param query string 搜索关键词
local function show_sample_results(query)
    print("  #   发件人                 主题                      文件夹")
    print("  --- ---------------------- ------------------------- --------")
    for i, mail in ipairs(SAMPLE_RESULTS) do
        print(string.format("  %-4d %-20s %-24s %s", i, mail.from, mail.subject .. query, mail.folder))
    end
end

--- 尝试从 IMAP 搜索邮件
--- @param query string 搜索关键词
--- @param opts table 搜索选项
--- @return table|nil 搜索结果
local function try_search_emails(query, opts)
    local ok, imap = pcall(require, "xiyuan.core.imap")
    if ok and imap and imap.search then
        return imap.search(query, opts)
    end
    return nil
end

--- 解析命令行选项
--- @param args table 命令参数
--- @return table 选项表
local function parse_options(args)
    local opts = {
        folder = nil,
        limit = DEFAULT_LIMIT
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
        end
        i = i + 1
    end

    return opts
end

--========================================
-- 公共函数
--========================================

--- 运行搜索邮件命令
--- @param project_root string 项目根目录
--- @param args table 命令参数
function _M.run(_, args)
    local query = args[1]
    local opts = parse_options(args)

    if opts.help or not query then
        if not query then
            print("[!] 错误: 缺少搜索关键词")
        end
        show_search_help()
        os.exit(1)
    end

    print("[*] 搜索: " .. query)
    if opts.folder then
        print("    文件夹: " .. opts.folder)
    end
    print("")

    -- 尝试获取真实搜索结果
    local results = try_search_emails(query, opts)

    if results and #results > 0 then
        print(string.format("  %-4s %-25s %-25s %-10s", "#", "发件人", "主题", "文件夹"))
        print("  ---- ------------------------- ------------------------- ----------")

        for i, mail in ipairs(results) do
            local from = (mail.from or ""):sub(1, 24)
            local subject = (mail.subject or ""):sub(1, 24)
            local folder = (mail.folder or ""):sub(1, 10)
            print(string.format("  %-4d %-25s %-25s %-10s", i, from, subject, folder))
        end
        print("")
        print("找到 " .. #results .. " 封匹配邮件")
    else
        show_sample_results(query)
        print("")
        print("[*] 邮件搜索功能开发中 (需要配置 IMAP 服务器)")
    end
end

return _M
