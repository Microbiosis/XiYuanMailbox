#!/usr/bin/env lua
--========================================
-- XiYuan Mailbox CLI
-- 汐源邮箱命令行工具
--========================================

-- 设置模块路径
local sep = package.config:sub(1,1)
local bin_dir = (arg[0] and arg[0]:match("^(.*[/\\])")) or ("./" .. sep)
-- 去掉末尾分隔符和 bin 目录名
local project_root = bin_dir:gsub("[\\/]?bin[\\/]?$", ""):gsub("[\\/]$", "")
if project_root == "" then project_root = "." end

-- 设置 package.path 以加载 .lua 文件
package.path = project_root .. sep .. "src" .. sep .. "xiyuan" .. sep .. "libs" .. sep .. "_vendors" .. sep .. "?.lua;" ..
               project_root .. sep .. "src" .. sep .. "xiyuan" .. sep .. "libs" .. sep .. "_vendors" .. sep .. "?/init.lua;" ..
               project_root .. sep .. "src" .. sep .. "xiyuan" .. sep .. "libs" .. sep .. "?.lua;" ..
               project_root .. sep .. "src" .. sep .. "xiyuan" .. sep .. "libs" .. sep .. "?/init.lua;" ..
               project_root .. sep .. "src" .. sep .. "xiyuan" .. sep .. "?.lua;" ..
               project_root .. sep .. "src" .. sep .. "xiyuan" .. sep .. "?/init.lua;" ..
               project_root .. sep .. "src" .. sep .. "?.lua;" ..
               project_root .. sep .. "src" .. sep .. "?/init.lua;" ..
               project_root .. sep .. "lib" .. sep .. "?.lua;" ..
               project_root .. sep .. "lib" .. sep .. "?/init.lua;" ..
               package.path

-- 设置 package.cpath 以加载 .so 文件
package.cpath = project_root .. sep .. "src" .. sep .. "xiyuan" .. sep .. "libs" .. sep .. "?.so;" ..
                project_root .. sep .. "src" .. sep .. "xiyuan" .. sep .. "libs" .. sep .. "?/?.so;" ..
                "/usr/local/lib/lua/5.5/?.so;" ..
                "/usr/local/lib/lua/5.1/?.so;" ..
                package.cpath

-- 引入公共工具模块
local io_utils = require("utils.io")

--========================================
-- 版本信息
--========================================

local function get_version()
    local version_file = io_utils.join_path(project_root, "VERSION")
    local content = io_utils.read_file(version_file)
    return (content and content:gsub("^v", "")) or "unknown"
end

--========================================
-- 命令注册
--========================================

local commands = {}
local command_list = {}

local function register_command(name, desc, func)
    commands[name] = func
    table.insert(command_list, {name = name, desc = desc})
end

--========================================
-- 内置命令
--========================================

-- help
register_command("help", "显示帮助 / Show help", function(_)
    print("╔══════════════════════════════════════════════════════════════╗")
    print("║           汐源邮箱 / XiYuan Mailbox v" .. get_version() .. "                   ║")
    print("╚══════════════════════════════════════════════════════════════╝")
    print("")
    print("用法 / Usage:")
    print("  xiyuan <command> [options]")
    print("")
    print("命令 / Commands:")

    -- 按类别分组
    local categories = {
        ["账户管理 / Account"] = {"account", "accounts", "who"},
        ["邮件操作 / Mail"] = {"send", "list", "ls", "read", "cat", "search", "delete"},
        ["文件夹 / Folder"] = {"folder", "folders"},
        ["快捷命令 / Quick"] = {"status", "shell"},
        ["系统 / System"] = {"install", "config", "doctor", "version", "start", "gui", "web"},
    }

    for category, cmds in pairs(categories) do
        print("")
        print("  " .. category .. ":")
        for _, cmd in ipairs(cmds) do
            if commands[cmd] then
                local desc = ""
                for _, info in ipairs(command_list) do
                    if info.name == cmd then
                        desc = info.desc or ""
                        break
                    end
                end
                print(string.format("    %-12s %s", cmd, desc))
            end
        end
    end

    print("")
    print("交互模式 / Interactive:")
    print("  xiyuan shell       启动交互式命令行")
    print("")
    print("快捷键 / Shortcuts (在 TUI/GUI 中):")
    print("  j/k          上/下移动        r/R        回复/全部回复")
    print("  gg/G         首/末项          f         转发")
    print("  o/Enter     打开              d         删除")
    print("  c           新邮件            s         星标")
    print("  /           搜索              t         切换主题")
    print("  gi/gs/gd    收件箱/已发送/草稿  q         退出")
    print("")
    print("详细帮助 / Detailed help:")
    print("  xiyuan <command> --help")
end)

-- version
register_command("version", "显示版本 / Show version", function(_)
    print(get_version())
end)

-- install
register_command("install", "安装依赖 / Install dependencies", function(_)
    local cmd = require("commands.install")
    cmd.run(project_root)
end)

-- config
register_command("config", "配置向导 / Configuration wizard", function(args)
    local cmd = require("commands.config")
    -- 如果有 --show 参数，只显示配置
    if args[1] == "--show" or args[1] == "-s" then
        cmd.show(project_root)
    else
        cmd.run(project_root)
    end
end)

-- doctor
register_command("doctor", "环境诊断 / Run diagnostics", function(_)
    local cmd = require("commands.doctor")
    cmd.run(project_root)
end)

-- start (TUI)
register_command("start", "启动TUI界面 / Start TUI", function(args)
    local cmd = require("commands.start")
    cmd.run(project_root, args)
end)

-- account
register_command("account", "账户管理 / Account management", function(args)
    local cmd = require("commands.account")
    cmd.run(project_root, args)
end)

-- send
register_command("send", "发送邮件 / Send email", function(args)
    local cmd = require("commands.send")
    cmd.run(project_root, args)
end)

-- list
register_command("list", "列出邮件 / List emails", function(args)
    local cmd = require("commands.list")
    cmd.run(project_root, args)
end)

-- read
register_command("read", "读取邮件 / Read email", function(args)
    local cmd = require("commands.read")
    cmd.run(project_root, args)
end)

-- search
register_command("search", "搜索邮件 / Search emails", function(args)
    local cmd = require("commands.search")
    cmd.run(project_root, args)
end)

-- delete
register_command("delete", "删除邮件 / Delete email", function(args)
    local cmd = require("commands.delete")
    cmd.run(project_root, args)
end)

-- folder
register_command("folder", "文件夹管理 / Folder management", function(args)
    local cmd = require("commands.folder")
    cmd.run(project_root, args)
end)

-- web
register_command("web", "Web界面 / Web UI", function(args)
    local cmd = require("commands.web")
    cmd.run(project_root, args)
end)

--========================================
-- 快捷命令 (Quick Commands)
--========================================

-- ls - 列出邮件
register_command("ls", "列出邮件 / List emails", function(args)
    local ok, cli = pcall(require, "xiyuan.cli.cli_commands")
    if ok and cli then
        cli.ls(args[1], tonumber(args[2]))
    end
end)

-- cat - 读取邮件
register_command("cat", "读取邮件 / Read email", function(args)
    local ok, cli = pcall(require, "xiyuan.cli.cli_commands")
    if ok and cli then
        cli.cat(args[1])
    end
end)

-- folders - 文件夹列表
register_command("folders", "文件夹列表 / List folders", function(args)
    local ok, cli = pcall(require, "xiyuan.cli.cli_commands")
    if ok and cli then
        cli.folders()
    end
end)

-- who - 当前账户
register_command("who", "当前账户 / Current account", function(args)
    local ok, cli = pcall(require, "xiyuan.cli.cli_commands")
    if ok and cli then
        cli.who()
    end
end)

-- accounts - 账户列表
register_command("accounts", "账户列表 / List accounts", function(args)
    local ok, cli = pcall(require, "xiyuan.cli.cli_commands")
    if ok and cli and cli.accounts then
        cli.accounts()
    else
        cli.who()
    end
end)

-- status - 系统状态
register_command("status", "系统状态 / System status", function(args)
    local ok, cli = pcall(require, "xiyuan.cli.cli_commands")
    if ok and cli then
        cli.status()
    end
end)

-- shell - 交互模式
register_command("shell", "交互模式 / Interactive shell", function(args)
    local ok, cli = pcall(require, "xiyuan.cli.cli_commands")
    if ok and cli then
        cli.shell()
    end
end)

-- gui - GUI 模式
register_command("gui", "启动GUI界面 / Start GUI", function(args)
    local cmd = require("commands.gui")
    if cmd then
        cmd.run(project_root, args)
    else
        print("[!] GUI 模块未找到")
    end
end)

--========================================
-- 命令执行入口
--========================================

local cmd_name = arg[1] or "help"
local cmd_args = {}
for i = 2, #arg do
    table.insert(cmd_args, arg[i])
end

if commands[cmd_name] then
    local ok, err = pcall(commands[cmd_name], cmd_args)
    if not ok then
        print("")
        print("[!] 命令执行错误: " .. tostring(err))
        os.exit(1)
    end
else
    print("[!] 未知命令: " .. cmd_name)
    print("    运行 'xiyuan help' 查看可用命令")
    os.exit(1)
end
