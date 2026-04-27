--========================================
-- folder 命令
-- 文件夹管理功能
--========================================

local _M = {}

-- 引入公共工具模块

--========================================
-- 模块常量
--========================================

local DEFAULT_FOLDERS = {
    {name = "INBOX", count = 42},
    {name = "Sent", count = 15},
    {name = "Drafts", count = 2},
    {name = "Trash", count = 5},
    {name = "Archive", count = 10},
}

--========================================
-- 私有函数
--========================================

--- 显示文件夹管理帮助信息
local function show_folder_help()
    print("文件夹管理 / Folder Management")
    print("")
    print("用法 / Usage:")
    print("  xiyuan folder <subcommand>")
    print("")
    print("子命令 / Subcommands:")
    print("  list              列出文件夹")
    print("  create <name>     创建文件夹")
    print("  delete <name>     删除文件夹")
    print("  rename <old> <new>  重命名文件夹")
end

--- 显示示例文件夹列表
local function show_sample_folders()
    print("  名称                   邮件数")
    print("  ---------------------- ------")
    for _, folder in ipairs(DEFAULT_FOLDERS) do
        print(string.format("  %-20s %6d", folder.name, folder.count))
    end
end

--- 尝试从 IMAP 获取文件夹列表
--- @return table|nil 文件夹列表
local function try_list_folders()
    local ok, imap = pcall(require, "xiyuan.core.imap")
    if ok and imap and imap.list_folders then
        return imap.list_folders()
    end
    return nil
end

--- 尝试创建文件夹
--- @param name string 文件夹名称
--- @return boolean, string|nil 是否成功, 错误信息
local function try_create_folder(name)
    local ok, imap = pcall(require, "xiyuan.core.imap")
    if ok and imap and imap.create_folder then
        return imap.create_folder(name)
    end
    return nil, "IMAP 模块不可用"
end

--- 尝试删除文件夹
--- @param name string 文件夹名称
--- @return boolean, string|nil 是否成功, 错误信息
local function try_delete_folder(name)
    local ok, imap = pcall(require, "xiyuan.core.imap")
    if ok and imap and imap.delete_folder then
        return imap.delete_folder(name)
    end
    return nil, "IMAP 模块不可用"
end

--- 尝试重命名文件夹
--- @param old_name string 原名称
--- @param new_name string 新名称
--- @return boolean, string|nil 是否成功, 错误信息
local function try_rename_folder(old_name, new_name)
    local ok, imap = pcall(require, "xiyuan.core.imap")
    if ok and imap and imap.rename_folder then
        return imap.rename_folder(old_name, new_name)
    end
    return nil, "IMAP 模块不可用"
end

--- 确认操作
--- @param prompt string 提示文本
--- @return boolean 是否确认
local function confirm(prompt)
    io.write(prompt)
    local answer = io.read()
    return answer:lower() == "y"
end

--========================================
-- 公共函数
--========================================

--- 运行文件夹管理命令
--- @param project_root string 项目根目录
--- @param args table 命令参数
function _M.run(_, args)
    local subcommand = args[1] or "list"

    if subcommand == "--help" or subcommand == "-h" then
        show_folder_help()
        return
    end

    if subcommand == "list" then
        print("[*] 文件夹列表:")
        print("")

        local folders = try_list_folders()

        if folders and #folders > 0 then
            print(string.format("  %-25s %8s", "名称", "邮件数"))
            print("  ------------------------- --------")
            for _, folder in ipairs(folders) do
                print(string.format("  %-25s %8d", folder.name, folder.count or 0))
            end
        else
            show_sample_folders()
            print("")
            print("[*] 文件夹列表功能开发中 (需要配置 IMAP 服务器)")
        end

    elseif subcommand == "create" then
        local name = args[2]
        if not name then
            print("[!] 错误: 缺少文件夹名称")
            return
        end

        local ok, _ = try_create_folder(name)
        if ok then
            print("[+] 已创建文件夹: " .. name)
        else
            print("")
            print("[*] 创建文件夹功能开发中 (需要配置 IMAP 服务器)")
        end

    elseif subcommand == "delete" then
        local name = args[2]
        if not name then
            print("[!] 错误: 缺少文件夹名称")
            return
        end
        print("[*] 删除文件夹: " .. name)
        if confirm("    确认删除? [y/N]: ") then
            local ok, _ = try_delete_folder(name)
            if ok then
                print("[+] 已删除文件夹: " .. name)
            else
                print("")
                print("[*] 删除文件夹功能开发中 (需要配置 IMAP 服务器)")
            end
        else
            print("[*] 已取消")
        end

    elseif subcommand == "rename" then
        local old_name = args[2]
        local new_name = args[3]
        if not old_name or not new_name then
            print("[!] 错误: 缺少参数")
            print("    用法: xiyuan folder rename <旧名称> <新名称>")
            return
        end

        local ok, _ = try_rename_folder(old_name, new_name)
        if ok then
            print("[+] 已重命名: " .. old_name .. " -> " .. new_name)
        else
            print("")
            print("[*] 重命名文件夹功能开发中 (需要配置 IMAP 服务器)")
        end

    else
        print("[!] 未知子命令: " .. subcommand)
        show_folder_help()
    end
end

return _M
