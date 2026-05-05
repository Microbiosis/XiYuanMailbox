--[[
XiYuanPlatformLinux.lua - Linux 平台特定实现

汐源邮箱 - 潮汐之源，连接无限

Linux 平台的特定功能实现。
]]

local setmetatable = setmetatable
local os = os
local io = io
local table = table

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanPlatformLinux - Linux 平台实现
-- @type XiYuanPlatformLinux
local XiYuanPlatformLinux = {}
XiYuanPlatformLinux.__index = XiYuanPlatformLinux
XiYuanPlatformLinux.__name = "XiYuanPlatformLinux"

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建 Linux 平台实例 @en Create new instance
-- @tparam XiYuanPlatform platform 平台抽象实例 @en Create new instance
-- @treturn XiYuanPlatformLinux Linux 平台实例 @en Create new instance
--- function XiYuanPlatformLinux.new @en Function XiYuanPlatformLinux.new
function XiYuanPlatformLinux.new(platform)
    local self = setmetatable({}, XiYuanPlatformLinux)
    self._platform = platform
    self:_init()
    return self
end

------------------------------------------------------------------------------
-- 初始化
------------------------------------------------------------------------------

--- 初始化 Linux 特定功能
function XiYuanPlatformLinux:_init()
    -- 检测 Linux 发行版
    self._distro = self:_detect_distro()

    -- 桌面环境
    self._desktop_env = self:_detect_desktop_env()

    -- 显示服务器
    self._display_server = self:_detect_display_server()

    -- 包管理器
    self._package_manager = self:_detect_package_manager()

    -- init 系统
    self._init_system = self:_detect_init_system()
end

--- 检测 Linux 发行版
-- @treturn string 发行版名称
function XiYuanPlatformLinux:_detect_distro()
    -- 读取 /etc/os-release
    local file = io.open("/etc/os-release", "r")
    if file then
        local content = file:read("*a")
        file:close()

        -- ID 字段
        local id = content:match('ID="([^"]+)"')
        if id then
            return id
        end

        -- 备用方式
        id = content:match("^ID=([^\n]+)")
        if id then
            return id:gsub('"', '')
        end
    end

    -- 备用方式：检查 /etc/lsb-release
    file = io.open("/etc/lsb-release", "r")
    if file then
        local content = file:read("*a")
        file:close()

        local id = content:match('DISTRIB_ID="([^"]+)"')
        if id then
            return id:lower()
        end
    end

    -- 发行版特征文件
    local distros = {
        { file = "/etc/debian_version", name = "debian" },
        { file = "/etc/arch-release", name = "arch" },
        { file = "/etc/fedora-release", name = "fedora" },
        { file = "/etc/redhat-release", name = "rhel" },
        { file = "/etc/centos-release", name = "centos" },
        { file = "/etc/opensuse-release", name = "opensuse" },
        { file = "/etc/gentoo-release", name = "gentoo" },
        { file = "/etc/alpine-release", name = "alpine" },
        { file = "/etc/debian_version", name = "debian" },
    }

    for _, d in ipairs(distros) do
        local f = io.open(d.file, "r")
        if f then
            f:close()
            return d.name
        end
    end

    return "unknown"
end

--- 检测桌面环境
-- @treturn string 桌面环境名称
function XiYuanPlatformLinux:_detect_desktop_env()
    local desktop = os.getenv("XDG_CURRENT_DESKTOP")
    if desktop then
        return desktop:lower()
    end

    desktop = os.getenv("DESKTOP_SESSION")
    if desktop then
        desktop = desktop:lower()
        if desktop:find("gnome") then
            return "gnome"
        elseif desktop:find("kde") or desktop:find("plasma") then
            return "kde"
        elseif desktop:find("xfce") then
            return "xfce"
        elseif desktop:find("mate") then
            return "mate"
        elseif desktop:find("lxde") then
            return "lxde"
        elseif desktop:find("lxqt") then
            return "lxqt"
        end
        return desktop
    end

    -- 检查桌面环境特征
    if os.execute("which gnome-shell > /dev/null 2>&1") == 0 then
        return "gnome"
    elseif os.execute("which plasma-desktop > /dev/null 2>&1") == 0 then
        return "kde"
    end

    return "unknown"
end

--- 检测显示服务器
-- @treturn string 显示服务器类型
function XiYuanPlatformLinux:_detect_display_server()
    -- Wayland
    if os.getenv("WAYLAND_DISPLAY") then
        return "wayland"
    end

    -- X11
    if os.getenv("DISPLAY") then
        return "x11"
    end

    -- TTY
    return "tty"
end

--- 检测包管理器
-- @treturn string 包管理器类型
function XiYuanPlatformLinux:_detect_package_manager()
    local managers = {
        { cmd = "apt-get", name = "apt" },
        { cmd = "aptitude", name = "aptitude" },
        { cmd = "pacman", name = "pacman" },
        { cmd = "dnf", name = "dnf" },
        { cmd = "yum", name = "yum" },
        { cmd = "zypper", name = "zypper" },
        { cmd = "emerge", name = "portage" },
        { cmd = "apk", name = "apk" },
        { cmd = "xbps-install", name = "xbps" },
        { cmd = "eopkg", name = "eopkg" },
    }

    for _, m in ipairs(managers) do
        if os.execute(string.format("which %s > /dev/null 2>&1", m.cmd)) == 0 then
            return m.name
        end
    end

    return "unknown"
end

--- 检测 init 系统
-- @treturn string init 系统类型
function XiYuanPlatformLinux:_detect_init_system()
    -- systemd
    if os.execute("which systemctl > /dev/null 2>&1") == 0 then
        return "systemd"
    end

    -- OpenRC
    if os.execute("which rc-status > /dev/null 2>&1") == 0 then
        return "openrc"
    end

    -- runit
    if os.execute("which runsvdir > /dev/null 2>&1") == 0 then
        return "runit"
    end

    -- sysvinit
    if os.execute("which service > /dev/null 2>&1") == 0 then
        return "sysvinit"
    end

    return "unknown"
end

------------------------------------------------------------------------------
-- Linux 特定方法
------------------------------------------------------------------------------

--- 获取发行版信息
-- @treturn table 发行版信息
function XiYuanPlatformLinux:get_distro_info()
    local info = {
        id = self._distro,
        name = self._distro,
        version = "",
        family = self:_get_distro_family(),
    }

    -- 读取 /etc/os-release 获取详细信息
    local file = io.open("/etc/os-release", "r")
    if file then
        local content = file:read("*a")
        file:close()

        info.name = content:match('NAME="([^"]+)"') or info.name
        info.version = content:match('VERSION_ID="([^"]+)"') or ""

        local version = content:match('VERSION="([^"]+)"')
        if version then
            info.version = version
        end
    end

    return info
end

--- 获取发行版家族
-- @treturn string 家族名称
function XiYuanPlatformLinux:_get_distro_family()
    local families = {
        debian = { "debian", "ubuntu", "linuxmint", "pop" },
        redhat = { "fedora", "rhel", "centos", "rocky", "alma" },
        arch = { "arch", "manjaro", "endeavouros" },
        suse = { "opensuse", "sles" },
        gentoo = { "gentoo", "funtoo" },
        alpine = { "alpine" },
    }

    for family, distros in pairs(families) do
        for _, d in ipairs(distros) do
            if self._distro == d then
                return family
            end
        end
    end

    return "other"
end

--- 获取桌面环境信息
-- @treturn table 桌面环境信息
function XiYuanPlatformLinux:get_desktop_info()
    return {
        name = self._desktop_env,
        display_server = self._display_server,
    }
end

--- 获取 init 系统信息
-- @treturn table init 系统信息
function XiYuanPlatformLinux:get_init_info()
    return {
        name = self._init_system,
        pid1 = self:_get_pid1_process(),
    }
end

--- 获取 PID 1 进程
-- @treturn string 进程名称
function XiYuanPlatformLinux:_get_pid1_process()
    local handle = io.popen("ls -l /proc/1/exe 2>/dev/null | sed 's/.* //'")
    if handle then
        local exe = handle:read("*a"):gsub("%s+", "")
        handle:close()
        return exe
    end
    return "unknown"
end

--- 检查是否支持某功能
-- @tparam string feature 功能名称
-- @treturn boolean 是否支持
function XiYuanPlatformLinux:has_feature(feature)
    local features = {
        -- 系统调用
        epoll = os.execute("grep -q epoll /proc/sys/fs/epoll/max_user_watches 2>/dev/null") == 0,
        inotify = os.execute("grep -q inotify /proc/sys/fs/inotify/max_user_watches 2>/dev/null") == 0,
        fanotify = os.execute("grep -q fanotify /proc/sys/fs/fanotify/max_user_watches 2>/dev/null") == 0,

        -- 桌面环境
        wayland = self._display_server == "wayland",
        x11 = self._display_server == "x11",
        wayland_compositor = os.execute("pgrep -x wayland > /dev/null 2>&1") == 0,
        x11_compositor = os.execute("pgrep -x picom > /dev/null 2>&1") == 0,

        -- 显示管理器
        systemd = self._init_system == "systemd",
        sysvinit = self._init_system == "sysvinit",
        openrc = self._init_system == "openrc",

        -- 网络
        network_manager = os.execute("pgrep -x NetworkManager > /dev/null 2>&1") == 0,
        systemd_networkd = os.execute("pgrep -x systemd-networkd > /dev/null 2>&1") == 0,

        -- 声音
        pulseaudio = os.execute("pgrep -x pulseaudio > /dev/null 2>&1") == 0,
        pipewire = os.execute("pgrep -x pipewire > /dev/null 2>&1") == 0,
        alsa = os.execute("which alsa > /dev/null 2>&1") == 0,
    }

    return features[feature] or false
end

--- 安装包（需要权限）
-- @tparam string package 包名
-- @treturn boolean, string 是否成功和消息
function XiYuanPlatformLinux:install_package(package)
    if self._package_manager == "apt" or self._package_manager == "aptitude" then
        local result = os.execute(string.format("sudo apt-get install -y %s", package))
        if result == 0 then
            return true, "Package installed successfully"
        end
        return false, "Failed to install package"

    elseif self._package_manager == "pacman" then
        local result = os.execute(string.format("sudo pacman -S --noconfirm %s", package))
        if result == 0 then
            return true, "Package installed successfully"
        end
        return false, "Failed to install package"

    elseif self._package_manager == "dnf" then
        local result = os.execute(string.format("sudo dnf install -y %s", package))
        if result == 0 then
            return true, "Package installed successfully"
        end
        return false, "Failed to install package"

    elseif self._package_manager == "zypper" then
        local result = os.execute(string.format("sudo zypper install -y %s", package))
        if result == 0 then
            return true, "Package installed successfully"
        end
        return false, "Failed to install package"

    elseif self._package_manager == "apk" then
        local result = os.execute(string.format("apk add %s", package))
        if result == 0 then
            return true, "Package installed successfully"
        end
        return false, "Failed to install package"
    end

    return false, "Unsupported package manager"
end

--- 列出已安装的包
-- @tparam string pattern 匹配模式（可选）
-- @treturn table 包列表
function XiYuanPlatformLinux:list_packages(pattern)
    local packages = {}

    if self._package_manager == "apt" or self._package_manager == "aptitude" then
        local handle = io.popen("dpkg -l 2>/dev/null | tail -n +6")
        if handle then
            for line in handle:lines() do
                local pkg = line:match("^ii%s+(%S+)")
                if pkg then
                    if not pattern or pkg:find(pattern) then
                        table.insert(packages, pkg)
                    end
                end
            end
            handle:close()
        end

    elseif self._package_manager == "pacman" then
        local handle = io.popen("pacman -Q")
        if handle then
            for line in handle:lines() do
                local pkg = line:match("^(%S+)")
                if pkg then
                    if not pattern or pkg:find(pattern) then
                        table.insert(packages, pkg)
                    end
                end
            end
            handle:close()
        end

    elseif self._package_manager == "dnf" or self._package_manager == "yum" then
        local handle = io.popen("rpm -qa")
        if handle then
            for line in handle:lines() do
                if line then
                    if not pattern or line:find(pattern) then
                        table.insert(packages, line)
                    end
                end
            end
            handle:close()
        end
    end

    return packages
end

--- 获取系统信息
-- @treturn table 系统信息
function XiYuanPlatformLinux:get_system_info()
    local info = {
        kernel = self:_get_kernel_version(),
        hostname = io.popen("hostname"):read("*a"):gsub("%s+", ""),
        uptime = self:_get_uptime(),
        load_average = self:_get_load_average(),
    }

    return info
end

--- 获取内核版本
-- @treturn string 内核版本
function XiYuanPlatformLinux:_get_kernel_version()
    local handle = io.popen("uname -r")
    if handle then
        local version = handle:read("*a"):gsub("%s+", "")
        handle:close()
        return version
    end
    return "unknown"
end

--- 获取运行时间
-- @treturn number 运行时间（秒）
function XiYuanPlatformLinux:_get_uptime()
    local handle = io.popen("cat /proc/uptime")
    if handle then
        local result = handle:read("*a")
        handle:close()
        local uptime = result:match("^([%d%.]+)")
        return tonumber(uptime) or 0
    end
    return 0
end

--- 获取负载平均值
-- @treturn table 负载平均值
function XiYuanPlatformLinux:_get_load_average()
    local handle = io.open("/proc/loadavg", "r")
    if handle then
        local content = handle:read("*a")
        handle:close()

        local load1, load5, load15 = content:match("^([%d%.]+)%s+([%d%.]+)%s+([%d%.]+)")
        return {
            [1] = tonumber(load1) or 0,
            [5] = tonumber(load5) or 0,
            [15] = tonumber(load15) or 0,
        }
    end
    return { [1] = 0, [5] = 0, [15] = 0 }
end

--- 获取进程列表
-- @tparam number limit 最大数量
-- @treturn table 进程列表
function XiYuanPlatformLinux:get_processes(limit)
    limit = limit or 20
    local processes = {}

    local handle = io.popen("ps aux --sort=-%cpu | head -" .. (limit + 1))
    if handle then
        local first = true
        for line in handle:lines() do
            if first then
                first = false
            else
                local pid, cpu, mem, cmd = line:match("^%S+%s+(%S+)%s+(%S+)%s+(%S+)%s+%S+%s+%S+%s+%S+%s+(.+)")
                if pid then
                    table.insert(processes, {
                        pid = tonumber(pid),
                        cpu = tonumber(cpu),
                        mem = tonumber(mem),
                        cmd = cmd,
                    })
                end
            end
        end
        handle:close()
    end

    return processes
end

--- 获取磁盘使用情况
-- @tparam string path 路径
-- @treturn table 磁盘信息
function XiYuanPlatformLinux:get_disk_usage(path)
    path = path or "/"
    local info = {}

    local handle = io.popen(string.format("df -B1 %s 2>/dev/null | tail -1", path))
    if handle then
        local result = handle:read("*a")
        handle:close()

        local total, used, available, percent, mount = result:match("(%S+)%s+(%S+)%s+(%S+)%s+(%d+%%)%s+(.+)")
        if total then
            info = {
                total = tonumber(total),
                used = tonumber(used),
                available = tonumber(available),
                percent = tonumber(percent:gsub("%%", "")),
                mount = mount,
            }
        end
    end

    return info
end

--- 获取网络接口
-- @treturn table 网络接口列表
function XiYuanPlatformLinux:get_network_interfaces()
    local interfaces = {}

    local handle = io.popen("ip -j addr 2>/dev/null || ip addr")
    if handle then
        local output = handle:read("*a")
        handle:close()

        -- 简化解析
        for iface in output:gmatch("^%d+:%s+([^:@]+)") do
            table.insert(interfaces, iface)
        end
    end

    return interfaces
end

--- 获取 CPU 信息
-- @treturn table CPU 信息
function XiYuanPlatformLinux:get_cpu_info()
    local info = {}

    local handle = io.open("/proc/cpuinfo", "r")
    if handle then
        local content = handle:read("*a")
        handle:close()

        info.model = content:match("model name%s+:%s+(.+)")
        info.vendor = content:match("vendor_id%s+:%s+(.+)")
        info.cores = #content:gmatch("processor%s+:%s+%d+")
        info.cache = content:match("cache size%s+:%s+(%d+)")
        info.flags = content:match("flags%s+:%s+(.+)")

        -- MHz
        local mhz = content:match("cpu MHz%s+:%s+([%d%.]+)")
        if mhz then
            info.mhz = tonumber(mhz)
        end
    end

    return info
end

--- 获取内存信息
-- @treturn table 内存信息
function XiYuanPlatformLinux:get_memory_info()
    local info = {}

    local handle = io.open("/proc/meminfo", "r")
    if handle then
        local content = handle:read("*a")
        handle:close()

        info.total = tonumber(content:match("MemTotal:%s*(%d+)")) * 1024
        info.available = tonumber(content:match("MemAvailable:%s*(%d+)")) * 1024
        info.free = tonumber(content:match("MemFree:%s*(%d+)")) * 1024
        info.buffers = tonumber(content:match("Buffers:%s*(%d+)")) * 1024
        info.cached = tonumber(content:match("Cached:%s*(%d+)")) * 1024
        info.swap_total = tonumber(content:match("SwapTotal:%s*(%d+)")) * 1024
        info.swap_free = tonumber(content:match("SwapFree:%s*(%d+)")) * 1024

        info.used = info.total - info.available
    end

    return info
end

------------------------------------------------------------------------------
-- 电池信息 (sysfs)
------------------------------------------------------------------------------

--- 获取电池信息
function XiYuanPlatformLinux:get_battery_info()
    local info = { level = nil, charging = false, present = false }
    local capacity_file = io.open("/sys/class/power_supply/BAT0/capacity", "r")
    if not capacity_file then
        capacity_file = io.open("/sys/class/power_supply/BAT1/capacity", "r")
    end
    if capacity_file then
        info.level = tonumber(capacity_file:read("*a"):gsub("%s+", ""))
        capacity_file:close()
        info.present = true
    end
    local status_file = io.open("/sys/class/power_supply/BAT0/status", "r")
    if not status_file then
        status_file = io.open("/sys/class/power_supply/BAT1/status", "r")
    end
    if status_file then
        local status = status_file:read("*a"):gsub("%s+", "")
        status_file:close()
        info.charging = status == "Charging" or status == "Full"
    end
    return info
end

--- 获取进程 ID
function XiYuanPlatformLinux:get_pid()
    local file = io.open("/proc/self/status", "r")
    if file then
        local content = file:read("*a")
        file:close()
        local pid = content:match("Pid:%s*(%d+)")
        return tonumber(pid) or 0
    end
    return 0
end

--- 打开终端
function XiYuanPlatformLinux:open_terminal(cwd)
    local terminals = { "gnome-terminal", "konsole", "xfce4-terminal", "xterm" }
    for _, term in ipairs(terminals) do
        if os.execute("which " .. term .. " > /dev/null 2>&1") == 0 then
            local cmd = cwd and string.format('%s --working-directory="%s"', term, cwd) or term
            os.execute(cmd .. " &")
            return true
        end
    end
    return false
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPlatformLinux
