--========================================
-- delete 命令
-- 删除邮件功能
--========================================

local _M = {}

-- 引入公共工具模块

--========================================
-- 模块常量
--========================================

local FORCE_FLAG = {"--force", "-f"}

--========================================
-- 私有函数
--========================================

--- 显示删除邮件帮助信息
local function show_delete_help()
    print("删除邮件 / Delete Email")
    print("")
    print("用法 / Usage:")
    print("  xiyuan delete <id>")
    print("  xiyuan delete <id> --force  # 不确认直接删除")
    print("")
    print("示例 / Examples:")
    print("  xiyuan delete 1")
    print("  xiyuan delete 1 --force")
end

--- 确认删除操作
--- @param id string 邮件ID
--- @return boolean 是否确认删除
local function confirm_delete(id)
    io.write("[?] 确认删除邮件 #" .. id .. "? [y/N]: ")
    local answer = io.read()
    return answer:lower() == "y"
end

--- 检查是否为强制标志
--- @param arg string 参数
--- @return boolean 是否为强制标志
local function is_force_flag(arg)
    for _, flag in ipairs(FORCE_FLAG) do
        if arg == flag then return true end
    end
    return false
end

--- 尝试从 IMAP 删除邮件
--- @param id string 邮件ID
--- @return boolean, string|nil 是否成功, 错误信息
local function try_delete_email(id)
    local ok, imap = pcall(require, "xiyuan.core.imap")
    if ok and imap and imap.delete then
        return imap.delete(id)
    end
    return nil, "IMAP 模块不可用"
end

--========================================
-- 公共函数
--========================================

--- 运行删除邮件命令
--- @param project_root string 项目根目录
--- @param args table 命令参数
function _M.run(_, args)
    local id = args[1]
    local force = false

    for i = 2, #args do
        if is_force_flag(args[i]) then
            force = true
        end
    end

    if not id or id == "--help" or id == "-h" then
        show_delete_help()
        return
    end

    if not force then
        if not confirm_delete(id) then
            print("[*] 已取消")
            return
        end
    end

    -- 尝试删除邮件
    local ok, err = try_delete_email(id)

    if ok then
        print("[+] 邮件 #" .. id .. " 已删除")
    else
        print("")
        print("[*] 邮件删除功能开发中 (需要配置 IMAP 服务器)")
        print("    当前状态: " .. tostring(err))
    end
end

return _M
