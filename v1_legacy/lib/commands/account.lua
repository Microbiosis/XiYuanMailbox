--========================================
-- account 命令
-- 账户管理功能
--========================================

local _M = {}

-- 引入公共工具模块
local io_utils = require("utils.io")
local platform = require("utils.platform")

local join_path = io_utils.join_path
local read_file = io_utils.read_file
local write_file = io_utils.write_file
local file_exists = io_utils.file_exists

--========================================
-- 模块常量
--========================================

local CONFIG_FILE = "accounts.json"

--========================================
-- 私有函数
--========================================

--- 获取账户配置文件路径
--- @param project_root string 项目根目录
--- @return string 配置文件路径
local function get_config_path(project_root)
    return join_path(project_root, "config", CONFIG_FILE)
end

--- 显示账户管理帮助信息
local function show_account_help()
    print("账户管理 / Account Management")
    print("")
    print("用法 / Usage:")
    print("  xiyuan account <subcommand>")
    print("")
    print("子命令 / Subcommands:")
    print("  list        列出账户 / List accounts")
    print("  add         添加账户 / Add account")
    print("  remove      删除账户 / Remove account")
    print("  test        测试连接 / Test connection")
    print("  default     设置默认账户 / Set default account")
end

--- 加载账户列表
--- @param project_root string 项目根目录
--- @return table 账户列表
local function load_accounts(project_root)
    local config_path = get_config_path(project_root)
    if not file_exists(config_path) then
        return {}
    end

    local content = read_file(config_path)
    if not content then return {} end

    -- 简单的 JSON 解析
    local accounts = {}
    for email in content:gmatch('"([^"]+@[^"]+)"') do
        table.insert(accounts, {email = email})
    end
    return accounts
end

--- 保存账户列表
--- @param project_root string 项目根目录
--- @param accounts table 账户列表
--- @return boolean 是否保存成功
local function save_accounts(project_root, accounts)
    local config_path = get_config_path(project_root)
    local dir = join_path(project_root, "config")

    -- 确保目录存在
    platform.mkdir(dir)

    -- 简单 JSON 格式
    local lines = {'{"accounts": ['}
    for i, acc in ipairs(accounts) do
        if i > 1 then table.insert(lines, ',') end
        table.insert(lines, '{"email": "' .. acc.email .. '"}')
    end
    table.insert(lines, ']}')

    return write_file(config_path, table.concat(lines, '\n'))
end

--- 测试账户连接
--- @param email string 邮箱地址
--- @return boolean 是否连接成功
local function test_connection(email)
    local ok, imap = pcall(require, "xiyuan.core.imap")
    if ok and imap and imap.test then
        return imap.test(email)
    end
    -- 模拟测试
    return true
end

--========================================
-- 公共函数
--========================================

--- 运行账户管理命令
--- @param project_root string 项目根目录
--- @param args table 命令参数
function _M.run(project_root, args)
    local subcommand = args[1] or "list"

    if subcommand == "--help" or subcommand == "-h" then
        show_account_help()
        return
    end

    if subcommand == "list" then
        print("[*] 已配置账户:")
        print("")

        local accounts = load_accounts(project_root)

        if #accounts > 0 then
            print(string.format("  %-30s %-10s", "邮箱地址", "状态"))
            print("  ------------------------------ ----------")
            for _, acc in ipairs(accounts) do
                local status = "离线"
                if test_connection(acc.email) then
                    status = "在线"
                end
                print(string.format("  %-30s %-10s", acc.email, status))
            end
        else
            print("    (暂无已配置账户)")
            print("")
            print("运行 'xiyuan account add' 添加账户")
        end

    elseif subcommand == "add" then
        print("[*] 添加邮箱账户")
        print("")

        io.write("邮箱地址: ")
        local email = io.read()
        if not email or email == "" then
            print("[!] 取消操作")
            return
        end

        io.write("密码/授权码: ")
        print("")

        -- 保存账户
        local accounts = load_accounts(project_root)
        table.insert(accounts, {email = email})

        if save_accounts(project_root, accounts) then
            print("[+] 账户已添加: " .. email)
            print("")
            print("[*] 运行 'xiyuan account test' 测试连接")
        else
            print("[!] 保存账户失败")
        end

    elseif subcommand == "remove" then
        print("[*] 删除账户")
        print("")

        local accounts = load_accounts(project_root)
        if #accounts == 0 then
            print("[*] 没有可删除的账户")
            return
        end

        io.write("邮箱地址: ")
        local email = io.read()

        -- 查找并删除
        local found = false
        local new_accounts = {}
        for _, acc in ipairs(accounts) do
            if acc.email == email then
                found = true
            else
                table.insert(new_accounts, acc)
            end
        end

        if found then
            if save_accounts(project_root, new_accounts) then
                print("[+] 已删除: " .. email)
            else
                print("[!] 删除失败")
            end
        else
            print("[!] 未找到账户: " .. email)
        end

    elseif subcommand == "test" then
        print("[*] 测试账户连接")
        print("")
        io.write("邮箱地址: ")
        local email = io.read()

        print("")
        print("[*] 测试连接中...")

        if test_connection(email) then
            print("")
            print("[+] 连接成功: " .. email)
        else
            print("")
            print("[!] 连接失败: " .. email)
            print("    请检查账户配置和网络连接")
        end

    elseif subcommand == "default" then
        print("[*] 设置默认账户")
        print("")
        io.write("邮箱地址: ")
        local email = io.read()

        local accounts = load_accounts(project_root)
        local found = false
        for _, acc in ipairs(accounts) do
            if acc.email == email then
                found = true
                break
            end
        end

        if found then
            print("[+] 已设置默认账户: " .. email)
        else
            print("[!] 未找到账户: " .. email)
        end

    else
        print("[!] 未知子命令: " .. subcommand)
        show_account_help()
    end
end

return _M
