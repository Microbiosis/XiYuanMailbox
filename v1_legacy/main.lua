--[[
    Main Entry File / 主入口文件
    This is the main entry point for the XiYuan Mail application.
    这是汐源邮箱应用的主入口文件。
]]
package.path = package.path .. ";./?.lua;./?/init.lua;./xiyuan/?.lua;./xiyuan/?/init.lua;./xiyuan/core/?.lua;./xiyuan/core/?/init.lua;./xiyuan/lib/?.lua;./xiyuan/lib/?/init.lua;./xiyuan/lib/net/?.lua;./xiyuan/lib/net/?/init.lua;./xiyuan/lib/utils/?.lua;./xiyuan/lib/storage/?.lua;./xiyuan/lib/storage/?/init.lua;./xiyuan/gui/?.lua;./xiyuan/gui/?/init.lua;./xiyuan/cli/?.lua;./xiyuan/platform/?.lua;./lib/?.lua;./config/?.lua"
local mail = require("xiyuan")
local version = require("xiyuan.version")
-- 显示欢迎信息 / Display welcome message
print("========================================")
print(string.format("  %s %s", version.NAME_CN, version.VERSION))
print("  Lua 实现的邮件客户端")
print("========================================")
print()
-- 如果存在配置文件，则自动加载 / Load config if exists
local config_path = "src/config/default.lua"
local config_loader = loadfile(config_path)
if config_loader then
    local config = config_loader()
    mail.init(config)
    print("[+] 配置加载成功")
else
    print("[*] 未找到配置文件，请手动调用 mail.init(config)")
end
print()
print("可用模块 / Available Modules:")
print("  mail.imap  - IMAP 邮件同步")
print("  mail.smtp  - SMTP 邮件发送")
print("  mail.pop3  - POP3 邮件接收")
print()
-- 返回邮件模块供外部使用 / Return mail module for external use
return mail
