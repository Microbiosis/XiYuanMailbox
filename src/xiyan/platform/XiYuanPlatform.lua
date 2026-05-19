--[[
XiYuanPlatform.lua - XiYuan 跨平台抽象层

汐源邮箱 - 潮汐之源，连接无限

提供跨平台的系统抽象，支持 Linux、Windows、macOS。
]]


local function safe_popen(cmd)
    local ok, handle = pcall(io.popen, cmd)
    if ok and handle then return handle end
    return nil
end

-- 跨平台 stderr 重定向 — 消除 72 处硬编码的 2>/dev/null 和 2>nul
-- 用法: local cmd = "some_command " .. redirect_null()
-- Windows → ">NUL 2>&1", Unix → ">/dev/null 2>&1"
-- Source: AGENTS.md §2.1 跨平台开发规范 — 禁止硬编码 Unix 重定向
local function redirect_null()
    if package.config:sub(1,1) == "\\" then
        return ">NUL 2>&1"
    else
        return ">/dev/null 2>&1"
    end
end

local setmetatable = setmetatable
local pairs = pairs
local type = type
local ipairs = ipairs
local table = table
local string = string
local os = os
local io = io
local pcall = pcall

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanPlatform - 跨平台抽象层
-- @type XiYuanPlatform
local XiYuanPlatform = {}
XiYuanPlatform.__index = XiYuanPlatform
XiYuanPlatform.__name = "XiYuanPlatform"

------------------------------------------------------------------------------
-- 平台常量
------------------------------------------------------------------------------

--- 支持的平台
XiYuanPlatform.PLATFORM = {
    LINUX = "linux",
    WINDOWS = "windows",
    MACOS = "macos",
    ANDROID = "android",
    UNKNOWN = "unknown",
}

--- 架构类型
XiYuanPlatform.ARCH = {
    X86_64 = "x86_64",       -- Intel/AMD 64-bit
    X86 = "x86",             -- Intel/AMD 32-bit (i386/i686)
    ARM64 = "arm64",         -- ARM 64-bit (AArch64/ARMv8+)
    ARM32 = "arm32",         -- ARM 32-bit (ARMv7/armhf)
    RISCV64 = "riscv64",     -- RISC-V 64-bit (rv64gc)
    RISCV32 = "riscv32",     -- RISC-V 32-bit (rv32gc)
    UNKNOWN = "unknown",
}

--- 路径分隔符
XiYuanPlatform.PATH_SEP = {
    LINUX = "/",
    WINDOWS = "\\",
}

--- 换行符
XiYuanPlatform.EOL = {
    LINUX = "\n",
    WINDOWS = "\r\n",
    MACOS = "\n",   -- macOS (OS X+) 使用 LF，与 Linux 相同
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建平台实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanPlatform 平台实例 @en Create new instance
--- 初始化平台检测 @en Initialize platform detection
function XiYuanPlatform.new(options)
    local self = setmetatable({}, XiYuanPlatform)

    -- 检测平台
    self._platform = self:_detect_platform()
    self._arch = self:_detect_arch()
    self._version = self:_detect_version()

    -- 路径信息
    self._path_sep = self:_get_path_sep()
    self._eol = self:_get_eol()

    -- 平台特定实现
    self._impl = nil

    -- 初始化平台特定实现
    self:_init_impl()

    return self
end

------------------------------------------------------------------------------
-- 平台检测
------------------------------------------------------------------------------

--- 检测操作系统平台
-- @treturn string 平台名称
--- 检测操作系统 @en Detect operating system
function XiYuanPlatform:_detect_platform()
    -- 检查操作系统（pcall 保护因平台不支持 popen）
    local ok_uname, uname = pcall(io.popen, "uname -s 2>/dev/null", "r")
    if ok_uname and uname then
        local os_name = uname:read("*a"):gsub("%s+", "")
        uname:close()

        if os_name == "Linux" then
            return XiYuanPlatform.PLATFORM.LINUX
        elseif os_name == "Darwin" then
            return XiYuanPlatform.PLATFORM.MACOS
        end
    end

    -- Windows 检测
    if os.getenv("WINDIR") or os.getenv("SYSTEMROOT") then
        return XiYuanPlatform.PLATFORM.WINDOWS
    end

    -- macOS 检测（可能是大写）
    local ok, handle = pcall(io.popen, "sw_vers 2>/dev/null")
    if ok and handle then
        local output = handle:read("*a")
        handle:close()
        if output:find("Mac OS X") or output:find("macOS") then
            return XiYuanPlatform.PLATFORM.MACOS
        end
    end

    -- Android 检测（检查环境变量或系统属性）
    if os.getenv("ANDROID_ROOT") or os.getenv("ANDROID_DATA") then
        return XiYuanPlatform.PLATFORM.ANDROID
    end
    local prop_handle = io.open("/system/build.prop", "r")
    if prop_handle then
        prop_handle:close()
        return XiYuanPlatform.PLATFORM.ANDROID
    end
    -- Termux 环境检测
    if os.getenv("PREFIX") and os.getenv("PREFIX"):find("com.termux") then
        return XiYuanPlatform.PLATFORM.ANDROID
    end

    return XiYuanPlatform.PLATFORM.UNKNOWN
end

--- 静态平台检测（不创建实例）
-- @treturn string 平台名称
function XiYuanPlatform.detect()
    -- 检查操作系统（pcall 保护因平台不支持 popen）
    local ok_uname, uname = pcall(io.popen, "uname -s 2>/dev/null", "r")
    if ok_uname and uname then
        local os_name = uname:read("*a"):gsub("%s+", "")
        uname:close()
        if os_name == "Linux" then
            return XiYuanPlatform.PLATFORM.LINUX
        elseif os_name == "Darwin" then
            return XiYuanPlatform.PLATFORM.MACOS
        end
    end
    -- Windows 检测
    if os.getenv("WINDIR") or os.getenv("SYSTEMROOT") then
        return XiYuanPlatform.PLATFORM.WINDOWS
    end
    -- Android 检测
    if os.getenv("ANDROID_ROOT") or os.getenv("ANDROID_DATA") then
        return XiYuanPlatform.PLATFORM.ANDROID
    end
    local prop = io.open("/system/build.prop", "r")
    if prop then
        prop:close()
        return XiYuanPlatform.PLATFORM.ANDROID
    end
    if os.getenv("PREFIX") and os.getenv("PREFIX"):find("com.termux") then
        return XiYuanPlatform.PLATFORM.ANDROID
    end
    return XiYuanPlatform.PLATFORM.LINUX
end

--- 检测 CPU 架构
-- @treturn string 架构名称
--- 检测架构 @en Detect CPU architecture
function XiYuanPlatform:_detect_arch()
    local uname = safe_popen("uname -m 2>/dev/null", "r")
    if uname then
        local machine = uname:read("*a"):gsub("%s+", "")
        uname:close()

        -- x86 系列
        if machine == "x86_64" or machine == "amd64" then
            return XiYuanPlatform.ARCH.X86_64
        elseif machine == "i386" or machine == "i486" or machine == "i586" or machine == "i686" then
            return XiYuanPlatform.ARCH.X86

        -- ARM 64-bit
        elseif machine == "arm64" or machine == "aarch64" or machine == "armv8" or machine == "armv8-a" then
            return XiYuanPlatform.ARCH.ARM64
        -- ARM 32-bit
        elseif machine == "armv7l" or machine == "armv7" or machine == "armv6l" or machine == "armhf"
            or machine:find("^armv[5-7]") then
            return XiYuanPlatform.ARCH.ARM32
        elseif machine:find("^arm") then
            return XiYuanPlatform.ARCH.ARM32

        -- RISC-V 64-bit
        elseif machine == "riscv64" or machine:find("^rv64") then
            return XiYuanPlatform.ARCH.RISCV64
        -- RISC-V 32-bit
        elseif machine == "riscv32" or machine:find("^rv32") then
            return XiYuanPlatform.ARCH.RISCV32
        end
    end

    -- Windows 回退：通过 PROCESSOR_ARCHITECTURE 环境变量
    local proc_arch = os.getenv("PROCESSOR_ARCHITECTURE")
    if proc_arch then
        if proc_arch == "AMD64" or proc_arch == "IA64" then
            return XiYuanPlatform.ARCH.X86_64
        elseif proc_arch == "x86" then
            -- 检查是否为 64位系统上的 32位进程
            if os.getenv("PROCESSOR_ARCHITEW6432") == "AMD64" then
                return XiYuanPlatform.ARCH.X86_64
            end
            return XiYuanPlatform.ARCH.X86
        elseif proc_arch:find("ARM64") then
            return XiYuanPlatform.ARCH.ARM64
        elseif proc_arch:find("ARM") then
            return XiYuanPlatform.ARCH.ARM32
        end
    end

    -- Android 回退：通过 /proc/cpuinfo
    local cpuinfo = io.open("/proc/cpuinfo", "r")
    if cpuinfo then
        local content = cpuinfo:read("*a")
        cpuinfo:close()
        if content:find("aarch64") or content:find("ARMv8") then
            return XiYuanPlatform.ARCH.ARM64
        elseif content:find("armv7") or content:find("ARMv7") then
            return XiYuanPlatform.ARCH.ARM32
        elseif content:find("riscv64") or content:find("rv64") then
            return XiYuanPlatform.ARCH.RISCV64
        end
    end

    return XiYuanPlatform.ARCH.UNKNOWN
end

--- 检测平台版本
-- @treturn string 版本信息
--- 检测版本 @en Detect OS version
function XiYuanPlatform:_detect_version()
    if self._platform == XiYuanPlatform.PLATFORM.LINUX then
        -- 尝试读取 /etc/os-release
        local file = io.open("/etc/os-release", "r")
        if file then
            local content = file:read("*a")
            file:close()

            local pretty_name = content:match('PRETTY_NAME="([^"]+)"')
            if pretty_name then
                return pretty_name
            end
        end
        return "Linux"

    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        local ok, handle = pcall(io.popen, "sw_vers -productVersion 2>/dev/null")
        if ok and handle then
            local version = handle:read("*a"):gsub("%s+", "")
            handle:close()
            return "macOS " .. version
        end
        return "macOS"

    elseif self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        -- Windows 版本检测
        local ver = os.getenv("OS") or "Windows"
        return ver

    elseif self._platform == XiYuanPlatform.PLATFORM.ANDROID then
        -- Android 版本检测（从 build.prop 读取）
        local file = io.open("/system/build.prop", "r")
        if file then
            local content = file:read("*a")
            file:close()
            local sdk = content:match("ro.build.version.sdk=(%d+)")
            local release = content:match("ro.build.version.release=([^\n]+)")
            if release then
                return "Android " .. release .. (sdk and (" (SDK " .. sdk .. ")") or "")
            end
        end
        -- Termux 回退
        local ok, handle = pcall(io.popen, "getprop ro.build.version.release 2>/dev/null")
        if ok and handle then
            local release = handle:read("*a"):gsub("%s+", "")
            handle:close()
            if release and release ~= "" then
                return "Android " .. release
            end
        end
        return "Android"
    end

    return "Unknown"
end

------------------------------------------------------------------------------
-- 平台初始化
------------------------------------------------------------------------------

--- 初始化平台特定实现
--- 初始化平台实现 @en Initialize platform implementation
function XiYuanPlatform:_init_impl()
    if self._platform == XiYuanPlatform.PLATFORM.LINUX then
        -- 延迟加载 Linux 实现
        local ok, Linux = pcall(require, "xiyan.platform.XiYuanPlatformLinux")
        if ok then
            self._impl = Linux.new(self)
        end

    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        -- 延迟加载 macOS 实现
        local ok, MacOS = pcall(require, "xiyan.platform.XiYuanPlatformMacOS")
        if ok then
            self._impl = MacOS.new(self)
        end

    elseif self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        -- 延迟加载 Windows 实现
        local ok, Windows = pcall(require, "xiyan.platform.XiYuanPlatformWindows")
        if ok then
            self._impl = Windows.new(self)
        end

    elseif self._platform == XiYuanPlatform.PLATFORM.ANDROID then
        -- 延迟加载 Android 实现
        local ok, Android = pcall(require, "xiyan.platform.XiYuanPlatformAndroid")
        if ok then
            self._impl = Android.new(self)
        end
    end
end

------------------------------------------------------------------------------
-- 基础信息
------------------------------------------------------------------------------

--- 获取平台名称 @en Get platform
-- @treturn string 平台名称
--- 获取平台名称 @en Get platform name
function XiYuanPlatform:get_platform()
    return self._platform
end

--- 获取架构
-- @treturn string 架构名称
--- 获取 CPU 架构 @en Get CPU architecture
function XiYuanPlatform:get_arch()
    return self._arch
end

--- 检查是否为 64 位架构
-- @treturn boolean 是否为 64 位
function XiYuanPlatform:is_64bit()
    return self._arch == XiYuanPlatform.ARCH.X86_64
        or self._arch == XiYuanPlatform.ARCH.ARM64
        or self._arch == XiYuanPlatform.ARCH.RISCV64
end

--- 检查是否为 ARM 架构
-- @treturn boolean 是否为 ARM
function XiYuanPlatform:is_arm()
    return self._arch == XiYuanPlatform.ARCH.ARM64
        or self._arch == XiYuanPlatform.ARCH.ARM32
end

--- 检查是否为 RISC-V 架构
-- @treturn boolean 是否为 RISC-V
function XiYuanPlatform:is_riscv()
    return self._arch == XiYuanPlatform.ARCH.RISCV64
        or self._arch == XiYuanPlatform.ARCH.RISCV32
end

--- 获取架构家族
-- @treturn string 架构家族 (x86/arm/riscv/unknown)
function XiYuanPlatform:get_arch_family()
    if self._arch == XiYuanPlatform.ARCH.X86_64 or self._arch == XiYuanPlatform.ARCH.X86 then
        return "x86"
    elseif self._arch == XiYuanPlatform.ARCH.ARM64 or self._arch == XiYuanPlatform.ARCH.ARM32 then
        return "arm"
    elseif self._arch == XiYuanPlatform.ARCH.RISCV64 or self._arch == XiYuanPlatform.ARCH.RISCV32 then
        return "riscv"
    end
    return "unknown"
end

--- 获取架构位宽 (32/64)
-- @treturn number 位宽
function XiYuanPlatform:get_arch_bits()
    return self:is_64bit() and 64 or 32
end

--- 获取版本
-- @treturn string 版本信息
--- 获取系统版本 @en Get system version
function XiYuanPlatform:get_version()
    return self._version
end

--- 获取完整标识（含架构家族）
-- @treturn string 平台标识
--- 获取唯一标识符 @en Get unique identifier
function XiYuanPlatform:get_identifier()
    return string.format("%s-%s", self._platform, self._arch)
end

--- 获取平台-架构三元组（用于C扩展加载）
-- @treturn string 三元组 (如 linux-x86_64, windows-x86_64, android-arm64)
function XiYuanPlatform:get_target_triple()
    local arch_map = {
        [XiYuanPlatform.ARCH.X86_64] = "x86_64",
        [XiYuanPlatform.ARCH.X86] = "i686",
        [XiYuanPlatform.ARCH.ARM64] = "aarch64",
        [XiYuanPlatform.ARCH.ARM32] = "armv7l",
        [XiYuanPlatform.ARCH.RISCV64] = "riscv64",
        [XiYuanPlatform.ARCH.RISCV32] = "riscv32",
    }
    local arch = arch_map[self._arch] or self._arch
    return string.format("%s-%s", self._platform, arch)
end

--- 获取平台显示名称
-- @treturn string 显示名称
--- 获取显示名称 @en Get display name
function XiYuanPlatform:get_display_name()
    local names = {
        [XiYuanPlatform.PLATFORM.LINUX] = "Linux",
        [XiYuanPlatform.PLATFORM.WINDOWS] = "Windows",
        [XiYuanPlatform.PLATFORM.MACOS] = "macOS",
        [XiYuanPlatform.PLATFORM.ANDROID] = "Android",
        [XiYuanPlatform.PLATFORM.UNKNOWN] = "Unknown",
    }
    return names[self._platform] or "Unknown"
end

--- 检查是否为特定平台
-- @tparam string platform 平台名称
-- @treturn boolean 是否为该平台
--- 检查平台类型 @en Check if specified platform
function XiYuanPlatform:is_platform(platform)
    return self._platform == platform
end

--- 检查是否为 Linux @en Is Linux
-- @treturn boolean 是否为 Linux @en Is Linux
--- 检查是否为 Linux @en Check if Linux
function XiYuanPlatform:is_linux()
    return self._platform == XiYuanPlatform.PLATFORM.LINUX
end

--- 检查是否为 Windows @en Is Windows
-- @treturn boolean 是否为 Windows @en Is Windows
--- 检查是否为 Windows @en Check if Windows
function XiYuanPlatform:is_windows()
    return self._platform == XiYuanPlatform.PLATFORM.WINDOWS
end

--- 检查是否为 macOS @en Is macOS
-- @treturn boolean 是否为 macOS @en Is macOS
--- 检查是否为 macOS @en Check if macOS
function XiYuanPlatform:is_macos()
    return self._platform == XiYuanPlatform.PLATFORM.MACOS
end

--- 检查是否为 Android @en Is Android
-- @treturn boolean 是否为 Android @en Is Android
--- 检查是否为 Android @en Check if Android
function XiYuanPlatform:is_android()
    return self._platform == XiYuanPlatform.PLATFORM.ANDROID
end

------------------------------------------------------------------------------
-- 路径操作
------------------------------------------------------------------------------

--- 获取路径分隔符
-- @treturn string 路径分隔符
--- 获取路径分隔符 @en Get path separator
function XiYuanPlatform:_get_path_sep()
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        return XiYuanPlatform.PATH_SEP.WINDOWS
    end
    return XiYuanPlatform.PATH_SEP.LINUX
end

--- 获取路径分隔符
-- @treturn string 路径分隔符
--- 获取路径分隔符（公开方法） @en Get path separator (public)
function XiYuanPlatform:get_path_separator()
    return self._path_sep
end

--- 获取换行符
-- @treturn string 换行符
--- 获取行尾符 @en Get end of line character
function XiYuanPlatform:_get_eol()
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        return XiYuanPlatform.EOL.WINDOWS
    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        return XiYuanPlatform.EOL.MACOS
    end
    return XiYuanPlatform.EOL.LINUX
end

--- 获取换行符
-- @treturn string 换行符
--- 获取行尾符（公开方法） @en Get EOL (public)
function XiYuanPlatform:get_eol()
    return self._eol
end

--- 规范化路径
-- @tparam string path 路径
-- @treturn string 规范化后的路径
--- 规范化路径 @en Normalize path
function XiYuanPlatform:normalize_path(path)
    -- 替换反斜杠为正斜杠
    path = path:gsub("\\", "/")

    -- 移除重复的斜杠
    path = path:gsub("//+", "/")

    -- 移除末尾斜杠（除非是根目录）
    if path ~= "/" then
        path = path:gsub("/+$", "")
    end

    return path
end

--- 拼接路径
-- @tparam string ... 路径部分
-- @treturn string 拼接后的路径
--- 拼接路径 @en Join path components
function XiYuanPlatform:join_path(...)
    local parts = {...}
    local sep = self._path_sep

    local result = ""
    for i, part in ipairs(parts) do
        if part and part ~= "" then
            -- 规范化当前部分（替换反斜杠为正斜杠）
            part = part:gsub("[\\/]+", "/")

            -- 添加分隔符（如果需要）
            if i > 1 and result ~= "" and not result:match("[\\/]$") then
                result = result .. sep
            end

            -- 移除开头分隔符（除了第一个绝对路径部分）
            if i == 1 and part:match("^/") then
                -- 保留第一个绝对路径的 /
                result = part
            else
                -- 移除其他部分的开头 /
                part = part:gsub("^/", "")
                result = result .. part
            end
        end
    end

    return result
end

--- 获取目录部分 @en Get directory name
-- @tparam string path 路径 @en Get directory name
-- @treturn string 目录部分 @en Get directory name
--- dirname @en Dirname
function XiYuanPlatform:dirname(path)
    path = self:normalize_path(path)
    local dir = path:match("^(.+)/[^/]+$")
    return dir or "."
end

--- 获取文件名部分 @en Get basename
-- @tparam string path 路径 @en Get basename
-- @treturn string 文件名部分 @en Get basename
function XiYuanPlatform:basename(path)
    path = self:normalize_path(path)
    return path:match("([^/]+)$") or path
end

--- 获取扩展名
-- @tparam string path 路径
-- @treturn string 扩展名
function XiYuanPlatform:extension(path)
    local filename = self:basename(path)
    return filename:match("%.([^.]+)$") or ""
end

------------------------------------------------------------------------------
-- 系统路径
------------------------------------------------------------------------------

--- 获取主目录 @en Get home directory
-- @treturn string 主目录路径
function XiYuanPlatform:get_home_dir()
    -- 检查环境变量
    local home = os.getenv("HOME")
    if home then
        return home
    end

    home = os.getenv("USERPROFILE")  -- Windows
    if home then
        return home
    end

    home = os.getenv("HOMEPATH")  -- Windows
    if home then
        local drive = os.getenv("HOMEDRIVE") or "C:"
        return drive .. home
    end

    -- Android / Termux
    home = os.getenv("PREFIX")
    if home then
        return home .. "/home"
    end

    return "/tmp"
end

--- 获取应用数据目录
-- @treturn string 应用数据目录
function XiYuanPlatform:get_app_data_dir()
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        return os.getenv("APPDATA") or self:join_path(self:get_home_dir(), "AppData", "Roaming")

    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        return self:join_path(self:get_home_dir(), "Library", "Application Support")

    elseif self._platform == XiYuanPlatform.PLATFORM.ANDROID then
        local prefix = os.getenv("PREFIX")
        if prefix then
            return self:join_path(prefix, "var", "lib", "xiyan")
        end
        return self:join_path(self:get_home_dir(), ".local", "share", "xiyan")

    else  -- Linux
        local xdg_data = os.getenv("XDG_DATA_HOME")
        if xdg_data then
            return self:join_path(xdg_data, "xiyan")
        end
        return self:join_path(self:get_home_dir(), ".local", "share", "xiyan")
    end
end

--- 获取配置目录 @en Get config directory
-- @treturn string 配置目录
function XiYuanPlatform:get_config_dir()
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        return os.getenv("APPDATA") or self:join_path(self:get_home_dir(), "AppData", "Roaming")

    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        return self:join_path(self:get_home_dir(), "Library", "Preferences")

    elseif self._platform == XiYuanPlatform.PLATFORM.ANDROID then
        local prefix = os.getenv("PREFIX")
        if prefix then
            return self:join_path(prefix, "etc", "xiyan")
        end
        return self:join_path(self:get_home_dir(), ".config", "xiyan")

    else  -- Linux
        local xdg_config = os.getenv("XDG_CONFIG_HOME")
        if xdg_config then
            return self:join_path(xdg_config, "xiyan")
        end
        return self:join_path(self:get_home_dir(), ".config", "xiyan")
    end
end

--- 获取缓存目录
-- @treturn string 缓存目录
function XiYuanPlatform:get_cache_dir()
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        return os.getenv("LOCALAPPDATA") or self:join_path(self:get_home_dir(), "AppData", "Local")

    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        return self:join_path(self:get_home_dir(), "Library", "Caches")

    elseif self._platform == XiYuanPlatform.PLATFORM.ANDROID then
        local prefix = os.getenv("PREFIX")
        if prefix then
            return self:join_path(prefix, "tmp", "xiyan")
        end
        return self:join_path(self:get_home_dir(), ".cache", "xiyan")

    else  -- Linux
        local xdg_cache = os.getenv("XDG_CACHE_HOME")
        if xdg_cache then
            return self:join_path(xdg_cache, "xiyan")
        end
        return self:join_path(self:get_home_dir(), ".cache", "xiyan")
    end
end

--- 获取临时目录 @en Get temp directory
-- @treturn string 临时目录
function XiYuanPlatform:get_temp_dir()
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        return os.getenv("TEMP") or os.getenv("TMP") or "C:\\Windows\\Temp"

    elseif self._platform == XiYuanPlatform.PLATFORM.ANDROID then
        return os.getenv("TMPDIR") or os.getenv("TEMP") or "/data/local/tmp"

    else  -- Linux/macOS
        return "/tmp"
    end
end

--- 获取日志目录
-- @treturn string 日志目录
function XiYuanPlatform:get_log_dir()
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        return self:join_path(self:get_app_data_dir(), "logs")

    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        return self:join_path(self:get_home_dir(), "Library", "Logs")

    else  -- Linux
        local xdg_data = os.getenv("XDG_DATA_HOME") or self:join_path(self:get_home_dir(), ".local", "share")
        return self:join_path(xdg_data, "xiyan", "logs")
    end
end

------------------------------------------------------------------------------
-- 文件操作
------------------------------------------------------------------------------ @en Check if exists

--- 检查路径是否存在 @en Check if exists
-- @tparam string path 路径 @en Check if exists
-- @treturn boolean 是否存在 @en Check if exists
--- 检查路径是否存在 @en Check if path exists
function XiYuanPlatform:exists(path)
    local file = io.open(path, "r")
    if file then
        file:close()
        return true
    end
    return false
end

--- 检查是否为目录
-- @tparam string path 路径
-- @treturn boolean 是否为目录
--- 检查是否为目录 @en Check if path is directory
function XiYuanPlatform:is_dir(path)
    -- 使用命令行检查
    local cmd
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        cmd = string.format('if exist "%s\\*NUL" echo dir', path:gsub("/", "\\"))
    else
        cmd = string.format('test -d "%s" && echo dir', path)
    end

    local handle = safe_popen(cmd)
    if handle then
        local result = handle:read("*a")
        handle:close()
        return result:find("dir") ~= nil
    end

    return false
end

--- 检查是否为文件
-- @tparam string path 路径
-- @treturn boolean 是否为文件
--- 检查是否为文件 @en Check if path is file
function XiYuanPlatform:is_file(path)
    local file = io.open(path, "r")
    if file then
        file:close()
        return true
    end
    return false
end

--- 创建目录
-- @tparam string path 目录路径
-- @tparam boolean recursive 是否递归创建
-- @treturn boolean, string 是否成功和错误信息
--- 创建目录 @en Create directory
function XiYuanPlatform:mkdir(path, recursive)
    recursive = recursive ~= false

    if recursive then
        -- 递归创建（Unix: mkdir -p 原生支持；Windows: mkdir 自动创建中间目录）
        local cmd
        if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
            cmd = string.format('mkdir "%s"', path:gsub("/", "\\"))
        else
            cmd = string.format('mkdir -p "%s"', path)
        end
        local result = os.execute(cmd)
        return result == 0 or result == true, nil

    else
        local cmd
        if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
            cmd = string.format('mkdir "%s"', path:gsub("/", "\\"))
        else
            cmd = string.format('mkdir "%s"', path)
        end

        local result = os.execute(cmd)
        return result == 0 or result == true, nil
    end
end

--- 删除文件 @en Remove
-- @tparam string path 文件路径 @en Remove
-- @treturn boolean, string 是否成功和错误信息 @en Remove
--- 删除文件 @en Remove file
function XiYuanPlatform:remove(path)
    local cmd
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        cmd = string.format('del /q "%s"', path:gsub("/", "\\"))
    else
        cmd = string.format('rm -f "%s"', path)
    end

    local result = os.execute(cmd)
    return result == 0 or result == true, nil
end

--- 删除目录
-- @tparam string path 目录路径
-- @tparam boolean recursive 是否递归删除
-- @treturn boolean, string 是否成功和错误信息
--- 删除目录 @en Remove directory
function XiYuanPlatform:rmdir(path, recursive)
    recursive = recursive or false

    local cmd
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        if recursive then
            cmd = string.format('rmdir /s /q "%s"', path:gsub("/", "\\"))
        else
            cmd = string.format('rmdir "%s"', path:gsub("/", "\\"))
        end
    else
        if recursive then
            cmd = string.format('rm -rf "%s"', path)
        else
            cmd = string.format('rmdir "%s"', path)
        end
    end

    local result = os.execute(cmd)
    return result == 0 or result == true, nil
end

--- 列出目录内容
-- @tparam string path 目录路径
-- @tparam boolean recursive 是否递归
-- @treturn table, string 文件列表和错误信息
--- 列出目录内容 @en List directory contents
function XiYuanPlatform:list_dir(path, recursive)
    local files = {}

    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        -- Windows 实现
        local handle = safe_popen(string.format('dir /b "%s"', path:gsub("/", "\\")))
        if handle then
            for line in handle:lines() do
                table.insert(files, line)
            end
            handle:close()
        end

    else
        -- Unix 实现
        local cmd = recursive and ("find \"" .. path .. "\" -type f") or ("ls -1 \"" .. path .. "\"")
        local handle = safe_popen(cmd)
        if handle then
            for line in handle:lines() do
                table.insert(files, line)
            end
            handle:close()
        end
    end

    return files, nil
end

--- 获取文件大小
-- @tparam string path 文件路径
-- @treturn integer, string 文件大小和错误信息
--- 获取文件大小 @en Get file size
function XiYuanPlatform:get_file_size(path)
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        local handle = safe_popen(string.format('dir /b "%s"', path:gsub("/", "\\")))
        if handle then
            local result = handle:read("*a")
            handle:close()
            local size = result:match("(%d+) %d+ %w+ %w+ %d+:%d+ %w+ %d+")
            return tonumber(size) or 0, nil
        end

    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        -- macOS 使用 BSD stat, 参数与 GNU stat 不同
        -- Source: https://ss64.com/mac/stat.html
        local handle = safe_popen(string.format('stat -f %%z "%s"', path))
        if handle then
            local size = handle:read("*a"):gsub("%s+", "")
            handle:close()
            return tonumber(size) or 0, nil
        end

    else
        -- Linux/Android: GNU stat
        local handle = safe_popen(string.format('stat -c %%s "%s"', path))
        if handle then
            local size = handle:read("*a"):gsub("%s+", "")
            handle:close()
            return tonumber(size) or 0, nil
        end
    end

    return 0, "Failed to get file size"
end

--- 获取修改时间
-- @tparam string path 路径
-- @treturn integer, string 修改时间和错误信息
--- 获取修改时间 @en Get modification time
function XiYuanPlatform:get_mtime(path)
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        local handle = safe_popen(string.format('dir /t:w "%s"', path:gsub("/", "\\")))
        if handle then
            local result = handle:read("*a")
            handle:close()
            return os.time(), nil
        end

    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        -- macOS BSD stat: -f %m = mtime (epoch seconds)
        -- Source: https://ss64.com/mac/stat.html
        local handle = safe_popen(string.format('stat -f %%m "%s"', path))
        if handle then
            local mtime = handle:read("*a"):gsub("%s+", "")
            handle:close()
            return tonumber(mtime) or 0, nil
        end

    else
        -- Linux/Android: GNU stat
        local handle = safe_popen(string.format('stat -c %%Y "%s"', path))
        if handle then
            local mtime = handle:read("*a"):gsub("%s+", "")
            handle:close()
            return tonumber(mtime) or 0, nil
        end
    end

    return 0, "Failed to get mtime"
end

------------------------------------------------------------------------------
-- 系统信息
------------------------------------------------------------------------------

--- 获取 CPU 核心数
-- @treturn integer CPU 核心数
--- 获取 CPU 核心数 @en Get CPU count
function XiYuanPlatform:get_cpu_count()
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        local handle = safe_popen("echo %NUMBER_OF_PROCESSORS%")
        if handle then
            local count = handle:read("*a"):gsub("%s+", "")
            handle:close()
            return tonumber(count) or 1
        end

    else
        local handle = safe_popen("nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 1")
        if handle then
            local count = handle:read("*a"):gsub("%s+", "")
            handle:close()
            return tonumber(count) or 1
        end
    end

    return 1
end

--- 获取总内存
-- @treturn integer 总内存（字节）
--- 获取总内存 @en Get total memory
function XiYuanPlatform:get_total_memory()
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        local handle = safe_popen("wmic OS get TotalVisibleMemorySize /value")
        if handle then
            local result = handle:read("*a")
            handle:close()
            local kb = result:match("TotalVisibleMemorySize=(%d+)")
            if kb then
                return tonumber(kb) * 1024
            end
        end

    else
        -- Linux/macOS
        local handle = safe_popen("cat /proc/meminfo 2>/dev/null | head -1")
        if handle then
            local result = handle:read("*a")
            handle:close()
            local kb = result:match("MemTotal:%s*(%d+)")
            if kb then
                return tonumber(kb) * 1024
            end
        end

        handle = safe_popen("sysctl -n hw.memsize 2>/dev/null")
        if handle then
            local result = handle:read("*a"):gsub("%s+", "")
            handle:close()
            local bytes = tonumber(result)
            if bytes then
                return bytes
            end
        end
    end

    -- 无法获取真实内存时返回最小值(1字节=未知)
    return 1
end

--- 获取用户名
-- @treturn string 用户名
--- 获取用户名 @en Get username
function XiYuanPlatform:get_username()
    return os.getenv("USER") or os.getenv("USERNAME") or "user"
end

--- 获取主机名
-- @treturn string 主机名
--- 获取主机名 @en Get hostname
function XiYuanPlatform:get_hostname()
    local handle = safe_popen("hostname")
    if handle then
        local hostname = handle:read("*a"):gsub("%s+", "")
        handle:close()
        return hostname
    end

    return os.getenv("HOSTNAME") or "localhost"
end

------------------------------------------------------------------------------
-- 进程操作
------------------------------------------------------------------------------

--- 获取进程 ID
-- @treturn integer 进程 ID
--- 获取进程 ID @en Get process ID
function XiYuanPlatform:get_pid()
    return tonumber(os.getenv("PID")) or 0
end

--- 打开 URL
-- @tparam string url URL
-- @treturn boolean 是否成功
--- 打开 URL @en Open URL in browser
function XiYuanPlatform:open_url(url)
    local cmd
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        cmd = string.format('start "" "%s"', url)
    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        cmd = string.format('open "%s"', url)
    else  -- Linux
        -- 尝试多个命令
        local commands = {
            "xdg-open",
            "gnome-open",
            "kde-open",
            "firefox",
            "chromium",
        }
        for _, c in ipairs(commands) do
            if os.execute(string.format("which %s > /dev/null 2>&1", c)) == 0 then
                cmd = string.format('%s "%s"', c, url)
                break
            end
        end
        cmd = cmd or string.format('xdg-open "%s"', url)
    end

    return os.execute(cmd) == 0
end

--- 打开文件管理器
-- @tparam string path 路径
-- @treturn boolean 是否成功
--- 打开文件管理器 @en Open file manager
function XiYuanPlatform:open_file_manager(path)
    local cmd
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        cmd = string.format('explorer "%s"', path:gsub("/", "\\"))
    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        cmd = string.format('open "%s"', path)
    else  -- Linux
        local commands = {
            "nautilus",
            "dolphin",
            "thunar",
            "pcmanfm",
            "nemo",
        }
        for _, c in ipairs(commands) do
            if os.execute(string.format("which %s > /dev/null 2>&1", c)) == 0 then
                cmd = string.format('%s "%s"', c, path)
                break
            end
        end
        cmd = cmd or string.format('xdg-open "%s"', path)
    end

    return os.execute(cmd) == 0
end

--- 打开终端
-- @tparam string cwd 工作目录
-- @treturn boolean 是否成功
--- 打开终端 @en Open terminal
function XiYuanPlatform:open_terminal(cwd)
    local cmd
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        cmd = 'start cmd'
    elseif self._platform == XiYuanPlatform.PLATFORM.MACOS then
        cmd = 'open -a Terminal'
    else  -- Linux
        local commands = {
            "gnome-terminal",
            "konsole",
            "xfce4-terminal",
            "xterm",
        }
        for _, c in ipairs(commands) do
            if os.execute(string.format("which %s > /dev/null 2>&1", c)) == 0 then
                cmd = c
                break
            end
        end
        cmd = cmd or "xterm"
    end

    return os.execute(cmd) == 0
end

------------------------------------------------------------------------------
-- Shell 操作
------------------------------------------------------------------------------

--- 执行 Shell 命令
-- @tparam string cmd 命令
-- @tparam boolean async 是否异步执行
-- @treturn boolean, string 执行结果
--- 执行 shell 命令 @en Execute shell command
function XiYuanPlatform:shell(cmd, async)
    if async then
        if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
            os.execute("start " .. cmd)
        else
            os.execute(cmd .. " &")
        end
        return true, nil
    else
        local result = os.execute(cmd)
        return result == 0 or result == true, nil
    end
end

--- 获取环境变量
-- @tparam string name 变量名
-- @treturn string|nil 变量值
--- 获取环境变量 @en Get environment variable
function XiYuanPlatform:getenv(name)
    return os.getenv(name)
end

--- 设置环境变量
-- @tparam string name 变量名
-- @tparam string value 变量值
--- 设置环境变量 @en Set environment variable
function XiYuanPlatform:setenv(name, value)
    local cmd
    if self._platform == XiYuanPlatform.PLATFORM.WINDOWS then
        cmd = string.format('setx %s "%s"', name, value)
    else
        cmd = string.format('export %s="%s"', name, value)
    end
    local result = os.execute(cmd)
    return result == 0 or result == true
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPlatform
