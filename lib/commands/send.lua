--========================================
-- send 命令
-- 发送邮件功能
--========================================

local _M = {}

-- 引入公共工具模块

--========================================
-- 模块常量
--========================================

--========================================
-- 私有函数
--========================================

--- 显示发送邮件帮助信息
local function show_send_help()
    print("发送邮件 / Send Email")
    print("")
    print("用法 / Usage:")
    print("  xiyuan send [options]")
    print("")
    print("选项 / Options:")
    print("  --to <email>       收件人 / Recipient")
    print("  --subject <text>   主题 / Subject")
    print("  --body <text>      正文 / Body")
    print("  --file <path>      附件 / Attachment")
    print("  --from <email>     发件人 / Sender (可选)")
    print("")
    print("示例 / Examples:")
    print("  xiyuan send --to user@mail.com --subject 'Hello' --body 'Test'")
    print("  echo 'Body text' | xiyuan send --to user@mail.com --subject 'Hello'")
end

--- 尝试通过 SMTP 发送邮件
--- @param opts table 邮件选项
--- @return boolean, string|nil 是否成功, 错误信息
local function try_smtp_send(opts)
    local ok, smtp = pcall(require, "xiyuan.core.smtp")
    if ok and smtp and smtp.send then
        return smtp.send(opts)
    end
    return nil, "SMTP 模块不可用"
end

--- 验证必填选项
--- @param opts table 邮件选项
--- @return boolean, string|nil 是否有效, 错误信息
local function validate_options(opts)
    if not opts.to then
        return false, "缺少收件人 (--to)"
    end
    if not opts.subject then
        return false, "缺少主题 (--subject)"
    end
    return true
end

--- 解析命令行选项
--- @param args table 命令参数
--- @return table 选项表
local function parse_options(args)
    local opts = {
        to = nil,
        subject = nil,
        body = nil,
        file = nil,
        from = nil
    }

    local i = 1
    while i <= #args do
        local arg = args[i]
        if arg == "--help" or arg == "-h" then
            opts.help = true
        elseif arg == "--to" and args[i + 1] then
            opts.to = args[i + 1]
            i = i + 1
        elseif arg == "--subject" and args[i + 1] then
            opts.subject = args[i + 1]
            i = i + 1
        elseif arg == "--body" and args[i + 1] then
            opts.body = args[i + 1]
            i = i + 1
        elseif arg == "--file" and args[i + 1] then
            opts.file = args[i + 1]
            i = i + 1
        elseif arg == "--from" and args[i + 1] then
            opts.from = args[i + 1]
            i = i + 1
        end
        i = i + 1
    end

    return opts
end

--- 交互式读取邮件正文
--- @return string 邮件正文
local function read_body_interactive()
    print("[*] 输入邮件正文 (Ctrl+D 结束):")
    local lines = {}
    for line in io.lines() do
        table.insert(lines, line)
    end
    return table.concat(lines, "\n")
end

--========================================
-- 公共函数
--========================================

--- 运行发送邮件命令
--- @param project_root string 项目根目录
--- @param args table 命令参数
function _M.run(_, args)
    local opts = parse_options(args)

    if opts.help then
        show_send_help()
        return
    end

    -- 验证必需参数
    local valid, err = validate_options(opts)
    if not valid then
        print("[!] 错误: " .. err)
        print("")
        show_send_help()
        os.exit(1)
    end

    -- 交互式输入正文
    if not opts.body then
        opts.body = read_body_interactive()
    end

    -- 发送邮件
    print("")
    print("[*] 发送邮件...")
    print("    收件人: " .. opts.to)
    print("    主题: " .. opts.subject)

    -- 尝试发送
    local ok, _ = try_smtp_send(opts)
    if ok then
        print("")
        print("[+] 邮件已发送")
    else
        print("")
        print("[*] 邮件发送功能开发中 (需要配置 SMTP 服务器)")
        print("    当前状态: " .. tostring(err))
    end
end

return _M
