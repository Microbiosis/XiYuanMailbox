--========================================
-- read 命令
-- 读取邮件内容
--========================================

local _M = {}

-- 引入公共工具模块

--========================================
-- 模块常量
--========================================

local SAMPLE_EMAIL = {
    from = "sender@example.com",
    to = "me@mail.com",
    subject = "Test Email",
    date = "2026-04-26 16:00:00",
    body = "这是一封测试邮件。",
}

--========================================
-- 私有函数
--========================================

--- 显示读取邮件帮助信息
local function show_read_help()
    print("读取邮件 / Read Email")
    print("")
    print("用法 / Usage:")
    print("  xiyuan read <id>")
    print("")
    print("示例 / Examples:")
    print("  xiyuan read 1")
end

--- 显示示例邮件内容
local function show_sample_email()
    print("========================================")
    print("发件人: " .. SAMPLE_EMAIL.from)
    print("收件人: " .. SAMPLE_EMAIL.to)
    print("主题: " .. SAMPLE_EMAIL.subject)
    print("日期: " .. SAMPLE_EMAIL.date)
    print("========================================")
    print("")
    print("邮件正文:")
    print("")
    print(SAMPLE_EMAIL.body)
    print("")
    print("[*] 邮件读取功能开发中 (需要配置 IMAP 服务器)")
end

--- 尝试从 IMAP 读取邮件
--- @param id string 邮件ID
--- @return table|nil 邮件内容
local function try_read_email(id)
    local ok, imap = pcall(require, "xiyuan.core.imap")
    if ok and imap and imap.read then
        return imap.read(id)
    end
    return nil
end

--========================================
-- 公共函数
--========================================

--- 运行读取邮件命令
--- @param project_root string 项目根目录
--- @param args table 命令参数
function _M.run(_, args)
    local id = args[1]

    if not id or id == "--help" or id == "-h" then
        show_read_help()
        return
    end

    print("[*] 读取邮件 #" .. id)
    print("")

    -- 尝试获取真实数据
    local mail = try_read_email(id)

    if mail then
        -- 显示真实邮件
        print("========================================")
        print("发件人: " .. (mail.from or ""))
        print("收件人: " .. (mail.to or ""))
        print("主题: " .. (mail.subject or ""))
        print("日期: " .. (mail.date or ""))
        print("========================================")
        print("")
        print("邮件正文:")
        print("")
        print(mail.body or "")

        if mail.attachments and #mail.attachments > 0 then
            print("")
            print("附件:")
            for i, att in ipairs(mail.attachments) do
                print(string.format("  %d. %s", i, att.filename or ""))
            end
        end
    else
        show_sample_email()
    end
end

return _M
