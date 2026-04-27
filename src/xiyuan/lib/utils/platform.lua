--[[
    Cross-platform Compatibility Module
    跨平台兼容模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides cross-platform compatibility, detects OS and hardware architecture
    提供跨平台兼容功能，检测操作系统和硬件架构

    Submodules:
    - platform_os: OS and architecture detection
    - platform_fs: File system operations
    - platform_path: Path handling and environment variables

    Author: Microbiosis (明微)
]]
local _M = {}
-- ============================================================================
-- Lua Version Detection / Lua 版本检测
-- ============================================================================
--[[
    Lua版本检测 - 确保运行环境是Lua 5.5+
    Lua Version Detection - Ensure Lua 5.5+ runtime

    Features requiring Lua 5.5+:
    - table.create() - Efficient table creation
    - Integer division // - Floor division operator
    - Built-in bitwise operations - &, |, ~, <<, >>
    - goto statement - Simplified control flow

    需要Lua 5.5+的功能:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流
]]
---@class LuaVersionInfo
---@field major number 主版本号
---@field minor number 次版本号
---@field version string 完整版本字符串
---@field is_lua55 boolean 是否为Lua 5.5或更高版本
---@field is_luajit boolean 是否为LuaJIT
---@field is_lua51 boolean 是否为Lua 5.1
---@field is_lua52 boolean 是否为Lua 5.2
-- Lua版本信息表 / Lua version information table
local VERSION_INFO = {}
-- 检测Lua版本 / Detect Lua version
local function detect_lua_version()
    local ver = _VERSION or "Lua 5.1"
    local major, minor = ver:match("Lua (%d+)%.(%d+)")
    major = tonumber(major) or 5
    minor = tonumber(minor) or 1

    -- 检测是否为LuaJIT / Detect LuaJIT
    local is_luajit = false
    if jit then
        is_luajit = true
        -- LuaJIT 2.x 基于 Lua 5.1，但提供扩展功能
        -- LuaJIT 2.x is based on Lua 5.1, but provides extended features
        minor = 1
    end

    -- 构建版本信息 / Build version info
    VERSION_INFO = {
        major = major,
        minor = minor,
        version = ver,
        is_lua55 = (major > 5) or (major == 5 and minor >= 5) or (is_luajit),
        is_luajit = is_luajit,
        is_lua51 = not is_luajit and major == 5 and minor == 1,
        is_lua52 = not is_luajit and major == 5 and minor == 2,
        is_lua53 = not is_luajit and major == 5 and minor == 3,
        is_lua54 = not is_luajit and major == 5 and minor == 4,
    }

    return VERSION_INFO
end
--[[
    检查Lua版本是否满足要求
    Check if Lua version meets requirements

    @param required_major number 所需主版本号 (默认5)
    @param required_minor number 所需次版本号 (默认5)
    @return boolean 是否满足要求
    @return string 错误信息(如果版本不满足)
]]
function _M.check_lua_version(required_major, required_minor)
    required_major = required_major or 5
    required_minor = required_minor or 5

    local info = detect_lua_version()

    if info.major < required_major or
       (info.major == required_major and info.minor < required_minor) then
        local err_msg = string.format(
            "❌ Lua版本不足 / Lua version insufficient!\n" ..
            "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n" ..
            "📌 汐源邮箱需要 / Requires: Lua %d.%d+\n" ..
            "🔍 当前版本 / Current: %s\n" ..
            "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n" ..
            "💡 解决方案 / Solutions:\n" ..
            "   1. 升级到 Lua 5.5+: https://www.lua.org/download.html\n" ..
            "   2. 或使用 OpenResty: https://openresty.org/\n" ..
            "   3. 或使用 LuaJIT: _http://luajit.org/\n" ..
            "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━",
            required_major, required_minor, info.version
        )
        return false, err_msg
    end

    return true, nil
end
--[[
    获取Lua版本信息
    Get Lua version information

    @return LuaVersionInfo 版本信息
]]
function _M.get_lua_version_info()
    if not VERSION_INFO.major then
        detect_lua_version()
    end
    return VERSION_INFO
end
--[[
    确保Lua版本满足要求 (失败则报错)
    Ensure Lua version meets requirements (error on failure)

    @param required_major number 所需主版本号 (默认5)
    @param required_minor number 所需次版本号 (默认5)
    @return boolean 总是返回true
    @throws 如果版本不满足要求则抛出错误
]]
function _M.ensure_lua_version(required_major, required_minor)
    local ok, err = _M.check_lua_version(required_major, required_minor)
    if not ok then
        error(err)
    end
    return true
end
-- 在模块加载时自动检测版本 / Auto-detect version on module load
detect_lua_version()
-- ============================================================================
-- Path and Separator Constants / 路径和分隔符常量
-- ============================================================================
-- 路径分隔符
_M.sep = package.config:sub(1, 1)
-- 行结束符
_M.eol = _M.sep == "\\" and "\r\n" or "\n"
-- 路径列表分隔符 (Windows 用分号，其他用冒号)
_M.path_sep = _M.sep == "\\" and ";" or ":"
-- ============================================================================
-- Load Submodules / 加载子模块
-- ============================================================================
-- Platform OS module (OS and architecture detection)
local platform_os = require("xiyuan.lib.utils.platform_os")
-- Platform FS module (File system operations)
local platform_fs = require("xiyuan.lib.utils.platform_fs")
-- Platform Path module (Path handling)
local platform_path = require("xiyuan.lib.utils.platform_path")
-- ============================================================================
-- Re-export OS Detection Functions / 重导出操作系统检测函数
-- ============================================================================
--[[
    获取操作系统名称 / Get operating system name
    @return string OS name (windows/linux/macos/bsd/unix/unknown)
]]
function _M.get_os()
    return platform_os.get_os()
end
--[[
    获取CPU架构 / Get CPU architecture
    @return string 架构名称 (x86/x64/arm/arm64/mips/riscv/unknown)
]]
function _M.get_arch()
    return platform_os.get_arch()
end
--[[
    判断是否是 Windows
    @return boolean 是否是 Windows
]]
function _M.is_windows()
    return platform_os.is_windows()
end
--[[
    判断是否是 Linux
    @return boolean 是否是 Linux
]]
function _M.is_linux()
    return platform_os.is_linux()
end
--[[
    判断是否是 macOS
    @return boolean 是否是 macOS
]]
function _M.is_macos()
    return platform_os.is_macos()
end
--[[
    判断是否是 Unix 系统
    @return boolean 是否是 Unix 系统
]]
function _M.is_unix()
    return platform_os.is_unix()
end
--[[
    获取系统信息
    @return table 系统信息
]]
function _M.get_system_info()
    return platform_os.get_system_info()
end
--[[
    检查依赖是否存在
    @param cmd string 命令名
    @return boolean 是否存在
]]
function _M.command_exists(cmd)
    return platform_os.command_exists(cmd)
end
--[[
    获取 Lua 版本
    @return string Lua 版本
]]
function _M.get_lua_version_full()
    return platform_os.get_lua_version()
end
--[[
    检查是否有 LuaJIT
    @return boolean 是否有 LuaJIT
]]
function _M.has_luajit()
    return platform_os.has_luajit()
end
--[[
    获取空设备路径 (跨平台)
    @return string 空设备路径
]]
function _M.null_device()
    return platform_os.null_device()
end
--[[
    获取ping命令 (跨平台)
    @param count number ping次数
    @param host string 目标主机
    @return string ping命令
]]
function _M.ping_cmd(count, host)
    return platform_os.ping_cmd(count, host)
end
--[[
    获取sleep命令 (跨平台)
    @param seconds number 秒数
    @return string sleep命令
]]
function _M.sleep_cmd(seconds)
    return platform_os.sleep_cmd(seconds)
end
--[[
    跨平台sleep函数
    @param seconds number 秒数
    @return boolean 是否成功
]]
function _M.sleep(seconds)
    return platform_os.sleep(seconds)
end
--[[
    命令重定向到空设备
    @return string 重定向字符串
]]
function _M.devnull_redirect()
    return platform_os.devnull_redirect()
end
-- ============================================================================
-- Re-export File System Functions / 重导出文件系统函数
-- ============================================================================
--[[
    获取用户主目录
    @return string 主目录路径
]]
function _M.get_home()
    return platform_fs.get_home()
end
--[[
    获取临时目录
    @return string 临时目录路径
]]
function _M.get_temp()
    return platform_fs.get_temp()
end
--[[
    获取缓存目录
    @param app_name string 应用名称
    @return string 缓存目录路径
]]
function _M.get_cache_dir(app_name)
    return platform_fs.get_cache_dir(app_name)
end
--[[
    获取配置目录
    @param app_name string 应用名称
    @return string 配置目录路径
]]
function _M.get_config_dir(app_name)
    return platform_fs.get_config_dir(app_name)
end
--[[
    获取数据目录
    @param app_name string 应用名称
    @return string 数据目录路径
]]
function _M.get_data_dir(app_name)
    return platform_fs.get_data_dir(app_name)
end
--[[
    确保目录存在 (惰性创建)
    @param path string 目录路径
    @return boolean 是否成功
]]
function _M.ensure_dir(path)
    return platform_fs.ensure_dir(path)
end
--[[
    创建目录 (支持多级)
    @param path string 目录路径
    @return boolean 是否成功
]]
function _M.mkdir(path)
    return platform_fs.mkdir(path)
end
--[[
    删除目录
    @param path string 目录路径
    @param recursive boolean 是否递归删除
    @return boolean 是否成功
]]
function _M.remove_dir(path, recursive)
    return platform_fs.remove_dir(path, recursive)
end
--[[
    获取目录大小
    @param path string 目录路径
    @return number 字节数
]]
function _M.get_dir_size(path)
    return platform_fs.get_dir_size(path)
end
--[[
    获取文件修改时间
    @param path string 文件路径
    @return number Unix 时间戳
]]
function _M.get_file_mtime(path)
    return platform_fs.get_file_mtime(path)
end
--[[
    复制文件
    @param src string 源文件
    @param dst string 目标文件
    @return boolean 是否成功
]]
function _M.copy_file(src, dst)
    return platform_fs.copy_file(src, dst)
end
--[[
    移动文件
    @param src string 源文件
    @param dst string 目标文件
    @return boolean 是否成功
]]
function _M.move_file(src, dst)
    return platform_fs.move_file(src, dst)
end
--[[
    Cross-platform directory listing
    @param dirpath string 目录路径
    @return table 文件名列表
]]
function _M.list_files(dirpath)
    return platform_fs.list_files(dirpath)
end
--[[
    列出目录文件 (扩展版本)
    @param path string 目录路径
    @param options table 选项 { recursive, pattern }
    @return table 文件列表
]]
function _M.list_files_ext(path, options)
    return platform_fs.list_files_ext(path, options)
end
--[[
    查找文件
    @param dir string 目录
    @param pattern string 匹配模式
    @return table 文件列表
]]
function _M.find_files(dir, pattern)
    return platform_fs.find_files(dir, pattern)
end
--[[
    静默执行命令
    @param cmd string 命令
    @return string 输出
    @return boolean 是否成功
]]
function _M.execute_silent(cmd)
    return platform_fs.execute_silent(cmd)
end
-- ============================================================================
-- Re-export Path Functions / 重导出路经处理函数
-- ============================================================================
--[[
    路径拼接
    @param ... string 路径部分
    @return string 完整路径
]]
function _M.join(...)
    return platform_path.join(...)
end
--[[
    获取当前工作目录
    @return string 当前工作目录路径
]]
function _M.get_cwd()
    return platform_path.get_cwd()
end
--[[
    获取汐源邮箱标准目录
    @param subpath string 子路径
    @param dir_type string 目录类型: "config" | "data" | "cache"
    @return string 完整路径
]]
function _M.get_xiyuan_dir(subpath, dir_type)
    return platform_path.get_xiyuan_dir(subpath, dir_type)
end
--[[
    获取存储目录
    @param custom_path string 自定义路径
    @return string 存储目录路径
    @return boolean 是否使用自定义路径
]]
function _M.get_storage_dir(custom_path)
    return platform_path.get_storage_dir(custom_path)
end
--[[
    获取日志目录
    @param custom_path string 自定义路径
    @return string 日志目录路径
    @return boolean 是否使用自定义路径
]]
function _M.get_log_dir(custom_path)
    return platform_path.get_log_dir(custom_path)
end
--[[
    获取环境变量
    @param name string 变量名
    @return string|nil 变量值
]]
function _M.getenv(name)
    return platform_path.getenv(name)
end
--[[
    设置环境变量
    @param name string 变量名
    @param value string 变量值
]]
function _M.setenv(name, value)
    return platform_path.setenv(name, value)
end
--[[
    执行命令
    @param cmd string 命令
    @return boolean 是否成功
    @return string 输出
    @return number 退出码
]]
function _M.execute(cmd)
    return platform_path.execute(cmd)
end
--[[
    DNS 查询
    @param hostname string 主机名
    @return string IP 地址
]]
function _M.dns_lookup(hostname)
    return platform_os.dns_lookup(hostname)
end
return _M
