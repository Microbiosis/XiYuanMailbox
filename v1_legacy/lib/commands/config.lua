--========================================
-- config 命令
-- 配置向导
--========================================

local _M = {}

-- 引入公共工具模块
local io_utils = require("utils.io")
local platform = require("utils.platform")

local join_path = io_utils.join_path
local write_file = io_utils.write_file
local file_exists = io_utils.file_exists

--========================================
-- 模块常量
--========================================

local SECRETS_FILE = "secrets.key"
local CONFIG_DIR = "config"

--========================================
-- 私有函数
--========================================

--- 脱敏敏感信息
--- @param value string 原始值
--- @return string 脱敏后的值
local function mask_sensitive(value)
    if not value or value == "" then
        return ""
    end
    -- 如果是密码类字段，只显示前后各1位
    if #value <= 4 then
        return string.rep("*", #value)
    end
    return value:sub(1, 1) .. string.rep("*", #value - 2) .. value:sub(-1)
end

--- 脱敏配置行（用于输出显示）
--- @param line string 配置行
--- @return string 脱敏后的行
local function mask_config_line(line)
    -- 匹配 password= 后面的值
    local masked = line:gsub("(password=)(.*)$", function(prefix, value)
        return prefix .. mask_sensitive(value)
    end)
    -- 匹配 secret= 后面的值
    masked = masked:gsub("(secret=)(.*)$", function(prefix, value)
        return prefix .. mask_sensitive(value)
    end)
    -- 匹配 token= 后面的值
    masked = masked:gsub("(token=)(.*)$", function(prefix, value)
        return prefix .. mask_sensitive(value)
    end)
    -- 匹配 api_key= 后面的值
    masked = masked:gsub("(api_key=)(.*)$", function(prefix, value)
        return prefix .. mask_sensitive(value)
    end)
    -- 匹配 auth= 后面的值
    masked = masked:gsub("(auth=)(.*)$", function(prefix, value)
        return prefix .. mask_sensitive(value)
    end)
    return masked
end

--- 读取用户输入行
--- @param prompt string 提示文本
--- @return string 用户输入内容
local function read_line(prompt)
    io.write(prompt)
    io.flush()
    return io.read("*l") or ""
end

--- 验证邮箱格式
--- @param email string 邮箱地址
--- @return boolean 是否有效
local function validate_email(email)
    if not email or email == "" then return false end
    return email:match("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+%.[a-zA-Z]{2,}$") ~= nil
end

--- 生成随机主密钥
--- @return string 随机密钥
local function generate_master_key()
    return string.format("%x%x%x", os.time(), math.random(0, 0xFFFFFF), math.random(0, 0xFFFFFF))
end

--- 获取配置文件路径
--- @param project_root string 项目根目录
--- @return string secrets.key 路径
local function get_secrets_path(project_root)
    return join_path(project_root, CONFIG_DIR, SECRETS_FILE)
end

--========================================
-- 公共函数
--========================================

--- 运行配置向导
--- @param project_root string 项目根目录
--- @return boolean 是否配置成功
function _M.run(project_root)
    print("========================================")
    print("  汐源邮箱配置向导")
    print("========================================")
    print("")

    local config_dir = join_path(project_root, CONFIG_DIR)
    local secrets_path = get_secrets_path(project_root)

    -- 检查是否已有配置
    if file_exists(secrets_path) then
        local answer = read_line("[?] 已存在配置文件，是否重新配置？[y/N]: ")
        if answer:lower() ~= "y" then
            print("[*] 保留现有配置")
            return true
        end
    end

    -- 确保目录存在
    platform.mkdir(config_dir)

    local config = {}

    -- 主密钥
    print("--- 主密钥设置 ---")
    print("主密钥用于加密存储敏感数据")
    print("")
    config.master_key = read_line("[?] 输入主密钥 (留空自动生成): ")
    if config.master_key == "" then
        config.master_key = generate_master_key()
        print("[*] 已自动生成主密钥")
    end

    -- 邮箱账户
    print("")
    print("--- 邮箱账户配置 (可选) ---")
    print("")

    local answer = read_line("[?] 是否配置 Gmail 账户？[y/N]: ")
    if answer:lower() == "y" then
        config.gmail_user = read_line("    Gmail 地址: ")
        if config.gmail_user and validate_email(config.gmail_user) then
            config.gmail_password = read_line("    应用密码: ")
        else
            print("[!] 邮箱格式无效，已跳过")
            config.gmail_user = nil
        end
    end

    answer = read_line("[?] 是否配置 QQ 邮箱账户？[y/N]: ")
    if answer:lower() == "y" then
        config.qq_user = read_line("    QQ 邮箱地址: ")
        if config.qq_user and validate_email(config.qq_user) then
            config.qq_password = read_line("    授权码: ")
        else
            print("[!] 邮箱格式无效，已跳过")
            config.qq_user = nil
        end
    end

    -- 写入配置
    print("")
    print("[*] 正在保存配置...")

    local lines = {
        "# 汐源邮箱配置文件",
        "# 生成时间: " .. os.date("%Y-%m-%d %H:%M:%S"),
        "",
        "xiyuan.master_key=" .. config.master_key,
        ""
    }

    if config.gmail_user then
        table.insert(lines, "email.gmail.user=" .. config.gmail_user)
        table.insert(lines, "email.gmail.password=" .. mask_sensitive(config.gmail_password))
        table.insert(lines, "")
    end

    if config.qq_user then
        table.insert(lines, "email.qq.user=" .. config.qq_user)
        table.insert(lines, "email.qq.password=" .. mask_sensitive(config.qq_password))
        table.insert(lines, "")
    end

    local ok, err = write_file(secrets_path, table.concat(lines, "\n"))
    if ok then
        print("[+] 配置已保存到: " .. secrets_path)
        print("[!] 安全提示: 请勿将 secrets.key 提交到版本控制")
    else
        print("[!] 配置保存失败: " .. tostring(err))
    end

    return ok
end

--- 显示当前配置（脱敏后）
--- @param project_root string 项目根目录
function _M.show(project_root)
    local secrets_path = get_secrets_path(project_root)

    if not file_exists(secrets_path) then
        print("[*] 尚未配置，请先运行配置向导")
        return false
    end

    local f = io.open(secrets_path, "r")
    if not f then
        print("[!] 无法读取配置文件")
        return false
    end

    print("")
    print("=== 当前配置（敏感信息已脱敏）===")
    print("")

    for line in f:lines() do
        -- 脱敏敏感字段后输出
        print(mask_config_line(line))
    end

    f:close()
    return true
end

return _M
