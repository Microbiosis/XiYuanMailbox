--========================================
-- start 命令 (TUI)
-- 启动汐源邮箱终端界面
--========================================

local _M = {}

-- 引入公共工具模块
local io_utils = require("utils.io")
local platform = require("utils.platform")

local join_path = io_utils.join_path
local read_file = io_utils.read_file
local write_file = io_utils.write_file
local file_exists = io_utils.file_exists
local sep = package.config:sub(1,1)

--========================================
-- 模块常量
--========================================

local MAIN_LUA = "main.lua"
local VERSION_FILE = "VERSION"
local XIYUAN_DIR = "xiyuan"
local SRC_DIR = "src"
local VERSION_LUA = "version.lua"

--========================================
-- 私有函数
--========================================

--- 获取版本号
--- @param project_root string 项目根目录
--- @return string 版本号
local function get_version(project_root)
    local v = read_file(join_path(project_root, VERSION_FILE))
    return v and v:gsub("^v", "") or "unknown"
end

--- 注入版本信息到模块
--- @param project_root string 项目根目录
--- @return string 版本号
local function inject_version(project_root)
    local version = get_version(project_root)
    local path = join_path(project_root, SRC_DIR, XIYUAN_DIR, VERSION_LUA)

    -- 确保目录存在（跨平台）
    local dir = join_path(project_root, SRC_DIR, XIYUAN_DIR)
    platform.mkdir(dir)

    local content = table.concat({
        "-- 版本模块（自动生成）",
        "local M = {}",
        '_M.VERSION = "' .. version .. '"',
        "return M",
        ""
    }, "\n")

    local ok, err = write_file(path, content)
    if not ok then
        print("[!] 警告: 无法写入版本文件: " .. tostring(err))
    end
    return version
end

--- 设置模块路径
--- @param project_root string 项目根目录
local function setup_package_path(project_root)
    local src_path = io_utils.normalize_path(join_path(project_root, SRC_DIR))
    local xiyuan_path = io_utils.normalize_path(join_path(project_root, SRC_DIR, XIYUAN_DIR))

    package.path = io_utils.normalize_package_path(
        src_path .. sep .. "?.lua",
        src_path .. sep .. "?/init.lua",
        xiyuan_path .. sep .. "?.lua",
        package.path
    )
end

--========================================
-- 公共函数
--========================================

--- 运行启动命令
--- @param project_root string 项目根目录
--- @param args table 命令参数
function _M.run(project_root, _)
    local version = inject_version(project_root)

    print("========================================")
    print("  汐源邮箱 / XiYuan Mailbox")
    print("  Version: " .. version)
    print("========================================")
    print("")

    -- 检查主程序是否存在
    local main_path = join_path(project_root, SRC_DIR, MAIN_LUA)
    if not file_exists(main_path) then
        print("[!] 错误: 主程序不存在")
        print("    路径: " .. main_path)
        os.exit(1)
    end

    -- 启动 TUI
    print("[*] 启动 TUI 界面...")
    print("")

    -- 设置模块路径并运行
    setup_package_path(project_root)

    dofile(main_path)
end

return _M
