--[[
XiYuanPlatformWindows.lua - Windows 平台特定实现

汐源邮箱 - 潮汐之源，连接无限

Windows 平台的特定功能实现。
]]

local setmetatable = setmetatable
local os = os
local io = io
local table = table
local string = string

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanPlatformWindows - Windows 平台实现
-- @type XiYuanPlatformWindows
local XiYuanPlatformWindows = {}
XiYuanPlatformWindows.__index = XiYuanPlatformWindows
XiYuanPlatformWindows.__name = "XiYuanPlatformWindows"

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建 Windows 平台实例 @en Create new instance
-- @tparam XiYuanPlatform platform 平台抽象实例 @en Create new instance
-- @treturn XiYuanPlatformWindows Windows 平台实例 @en Create new instance
--- function XiYuanPlatformWindows.new @en Function XiYuanPlatformWindows.new
function XiYuanPlatformWindows.new(platform)
    local self = setmetatable({}, XiYuanPlatformWindows)
    self._platform = platform
    self:_init()
    return self
end

------------------------------------------------------------------------------
-- 初始化
------------------------------------------------------------------------------

--- 初始化 Windows 特定功能
function XiYuanPlatformWindows:_init()
    -- Windows 版本
    self._windows_version = self:_detect_windows_version()

    -- Windows SKU
    self._windows_sku = self:_detect_windows_sku()

    -- PowerShell 版本
    self._powershell_version = self:_detect_powershell_version()

    -- 桌面环境
    self._desktop_env = self:_detect_desktop_env()
end

--- 检测 Windows 版本
-- @treturn table 版本信息
function XiYuanPlatformWindows:_detect_windows_version()
    -- 使用 reg query 获取版本
    local handle = io.popen('reg query "HKLM\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion" /v CurrentBuild 2>nul')
    local version = {
        build = "unknown",
        major = 0,
        minor = 0,
        name = "Windows",
    }

    if handle then
        local output = handle:read("*a")
        handle:close()

        version.build = output:match("CurrentBuild%s+REG_SZ%s+(%S+)") or "unknown"

        -- 解析构建号
        local build_num = tonumber(version.build)
        if build_num then
            version.major = math.floor(build_num / 10000)
            if build_num >= 22000 then
                version.name = "Windows 11"
            else
                version.name = "Windows 10"
            end
        end
    end

    return version
end

--- 检测 Windows SKU
-- @treturn string SKU 名称
function XiYuanPlatformWindows:_detect_windows_sku()
    local sku_map = {
        [0] = "UNDEFINED",
        [1] = "ULTIMATE",
        [2] = "HOME_BASIC",
        [3] = "HOME_PREMIUM",
        [4] = "ENTERPRISE",
        [5] = "HOME_BASIC_N",
        [6] = "BUSINESS",
        [7] = "SERVER_STANDARD",
        [8] = "SERVER_DATACENTER",
        [9] = "SERVER_ENTERPRISE",
        [10] = "STARTER",
        [11] = "SERVER_DATACENTER_N",
        [12] = "SERVER_ENTERPRISE_N",
        [13] = "BUSINESS_N",
        [14] = "HOME_PREMIUM_N",
        [15] = "ULTIMATE_N",
        [16] = "ENTERPRISE_N",
        [17] = "STARTER_N",
        [24] = "PROFESSIONAL",
        [25] = "PROFESSIONAL_N",
        [26] = "PROFESSIONAL_WMC",
        [27] = "MOBILE",
        [28] = "SERVER_DC_STANDARD",
        [29] = "SERVER_DC_ENTERPRISE",
        [30] = "SERVER_SOLUTION_STANDARD",
        [31] = "SERVER_SOLUTION_ENTERPRISE",
        [36] = "SERVER_HYPERV",
        [37] = "SERVER_STORAGE_STANDARD",
        [38] = "SERVER_STORAGE_WORKGROUP",
        [39] = "SERVER_STORAGE_EXPRESS",
        [40] = "PRO_WORKSTATION",
        [41] = "PRO_WORKSTATION_N",
        [42] = "SB_SOLUTION_PARTNER",
        [43] = "SB_SOLUTION_PARTNER_SERVER",
        [44] = "PRO_FOR_EDUCATION",
        [45] = "PRO_FOR_EDUCATION_N",
        [46] = "ENTERPRISE_S",
        [47] = "ENTERPRISE_S_N",
        [48] = "EDUCATION",
        [49] = "EDUCATION_N",
        [50] = "MOBILE_ENTERPRISE",
        [63] = "IOT_UWP",
        [64] = "ENTERPRISE_IOT",
        [75] = "SERVER_AZURE_COR",
        [76] = "SERVER_AZURE_COR_N",
        [77] = "SERVER_AZURE_STACK_HCI",
        [79] = "SB_SOLUTION_RETAIL",
        [80] = "SB_SOLUTION_RETAIL_SERVER",
        [84] = "IOT_ENTERPRISE",
        [85] = "IOT_ENTERPRISE_S",
        [88] = "CLOUD",
        [89] = "CLOUD_N",
        [90] = "SERVER_CLOUD",
        [91] = "SERVER_CLOUD_N",
        [92] = "SERVER_21H1",
        [93] = "SERVER_21H1_N",
        [95] = "PRO_SINGLE_LANGUAGE",
        [96] = "SERVER_DATACENTER_AZURE_EDITION",
        [97] = "SERVER_DATACENTER_AZURE_EDITION_N",
        [98] = "PRO_WORKSTATION_N",
        [99] = "SERVER_IOT",
    }

    local handle = io.popen('reg query "HKLM\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion" /v ProductName 2>nul')
    if handle then
        local output = handle:read("*a")
        handle:close()
        return output:match("ProductName%s+REG_SZ%s+(.+)") or "Windows"
    end

    return "Windows"
end

--- 检测 PowerShell 版本
-- @treturn string PowerShell 版本
function XiYuanPlatformWindows:_detect_powershell_version()
    local handle = io.popen("powershell -NoProfile -Command \"$PSVersionTable.PSVersion.ToString()\" 2>nul")
    if handle then
        local version = handle:read("*a"):gsub("%s+", "")
        handle:close()
        if version and version ~= "" then
            return version
        end
    end
    return "unknown"
end

--- 检测桌面环境
-- @treturn string 桌面环境
function XiYuanPlatformWindows:_detect_desktop_env()
    -- Windows 桌面环境
    local handle = io.popen("tasklist /fi \"imagename eq explorer.exe\" 2>nul")
    if handle then
        local result = handle:read("*a")
        handle:close()
        if result:find("explorer") then
            return "desktop"
        end
    end

    return "unknown"
end

------------------------------------------------------------------------------
-- Windows 特定方法
------------------------------------------------------------------------------

--- 获取 Windows 版本信息
-- @treturn table 版本信息
function XiYuanPlatformWindows:get_windows_info()
    return {
        name = self._windows_version.name,
        build = self._windows_version.build,
        sku = self._windows_sku,
        powershell = self._powershell_version,
    }
end

--- 获取系统信息
-- @treturn table 系统信息
function XiYuanPlatformWindows:get_system_info()
    local info = {
        hostname = os.getenv("COMPUTERNAME") or "UNKNOWN",
        user = os.getenv("USERNAME") or "unknown",
        domain = os.getenv("USERDOMAIN") or "",
    }

    return info
end

--- 获取 CPU 信息
-- @treturn table CPU 信息
function XiYuanPlatformWindows:get_cpu_info()
    local info = {}

    local handle = io.popen("wmic cpu get Name,NumberOfCores,NumberOfLogicalProcessors /value 2>nul")
    if handle then
        local content = handle:read("*a")
        handle:close()

        info.model = content:match("Name=(.+)") or "unknown"
        info.cores = tonumber(content:match("NumberOfCores=(%d+)")) or 0
        info.logical = tonumber(content:match("NumberOfLogicalProcessors=(%d+)")) or 0
    end

    return info
end

--- 获取内存信息
-- @treturn table 内存信息
function XiYuanPlatformWindows:get_memory_info()
    local info = {}

    local handle = io.popen("wmic OS get TotalVisibleMemorySize,FreePhysicalMemory /value 2>nul")
    if handle then
        local content = handle:read("*a")
        handle:close()

        local total = content:match("TotalVisibleMemorySize=(%d+)")
        local free = content:match("FreePhysicalMemory=(%d+)")

        if total then
            info.total = tonumber(total) * 1024
        end
        if free then
            info.free = tonumber(free) * 1024
            info.available = info.free
        end
        info.used = (info.total or 0) - (info.free or 0)
    end

    return info
end

--- 获取磁盘使用情况
-- @tparam string path 路径（驱动器）
-- @treturn table 磁盘信息
function XiYuanPlatformWindows:get_disk_usage(path)
    path = path or "C:"
    local info = {}

    local handle = io.popen(string.format("wmic logicaldisk where \"DeviceID='%s'\" get Size,FreeSpace /value 2>nul", path))
    if handle then
        local content = handle:read("*a")
        handle:close()

        local free = content:match("FreeSpace=(%d+)")
        local total = content:match("Size=(%d+)")

        if free and total then
            info.total = tonumber(total)
            info.free = tonumber(free)
            info.available = info.free
            info.used = info.total - info.free
            info.percent = math.floor((info.used / info.total) * 100)
        end
    end

    return info
end

--- 获取进程列表
-- @tparam number limit 最大数量
-- @treturn table 进程列表
function XiYuanPlatformWindows:get_processes(limit)
    limit = limit or 20
    local processes = {}

    local handle = io.popen(string.format("tasklist /fo csv /nh | sort /r /+27 | head -n %d", limit))
    if handle then
        for line in handle:lines() do
            local name, pid, mem = line:match('"([^"]+)","([^"]+)","([^"]+)"')
            if name then
                table.insert(processes, {
                    name = name,
                    pid = tonumber(pid) or 0,
                    memory = mem,
                })
            end
        end
        handle:close()
    end

    return processes
end

--- 获取网络接口
-- @treturn table 网络接口列表
function XiYuanPlatformWindows:get_network_interfaces()
    local interfaces = {}

    local handle = io.popen("ipconfig /all 2>nul")
    if handle then
        local current_iface = nil
        for line in handle:lines() do
            -- 新接口开始
            if line:match("^[^%s].+:$") then
                if current_iface then
                    table.insert(interfaces, current_iface)
                end
                current_iface = {
                    name = line:match("^([^:]+):"),
                    addresses = {},
                    mac = nil,
                }
            elseif current_iface and line:find("Physical Address") then
                current_iface.mac = line:match("([0-9A-F-]+)")
            elseif current_iface and line:find("IPv4 Address") then
                local addr = line:match("(%d+%.%d+%.%d+%.%d+)")
                if addr then
                    table.insert(current_iface.addresses, { type = "ipv4", address = addr })
                end
            elseif current_iface and line:find("IPv6 Address") then
                local addr = line:match("([0-9a-f:]+)")
                if addr and addr ~= "fec0" then
                    table.insert(current_iface.addresses, { type = "ipv6", address = addr })
                end
            end
        end
        if current_iface then
            table.insert(interfaces, current_iface)
        end
        handle:close()
    end

    return interfaces
end

--- 打开控制面板
-- @tparam string panel 面板名称
-- @treturn boolean 是否成功
function XiYuanPlatformWindows:open_control_panel(panel)
    panel = panel or ""

    local cmd = string.format('control %s', panel)
    return os.execute(cmd) == 0
end

--- 打开设置应用
-- @tparam string page 页面名称
-- @treturn boolean 是否成功
function XiYuanPlatformWindows:open_settings(page)
    page = page or ""

    local cmd
    if page ~= "" then
        cmd = string.format('start ms-settings:%s', page)
    else
        cmd = 'start ms-settings:'
    end

    return os.execute(cmd) == 0
end

--- 执行 PowerShell 命令
-- @tparam string script PowerShell 脚本
-- @treturn boolean, string 是否成功和输出
function XiYuanPlatformWindows:powershell(script)
    local cmd = string.format('powershell -NoProfile -Command "%s"', script:gsub('"', '\\"'))
    local handle = io.popen(cmd)
    if handle then
        local output = handle:read("*a")
        handle:close()
        return true, output
    end
    return false, ""
end

--- 注册表操作 - 读取值
-- @tparam string key 注册表键
-- @tparam string name 值名称
-- @treturn string|nil 值
function XiYuanPlatformWindows:reg_read(key, name)
    local cmd = string.format('reg query "%s" /v "%s" 2>nul', key, name)
    local handle = io.popen(cmd)
    if handle then
        local output = handle:read("*a")
        handle:close()
        return output:match(name .. "%s+REG_%w+%s+(.+)")
    end
    return nil
end

--- 注册表操作 - 设置值
-- @tparam string key 注册表键
-- @tparam string name 值名称
-- @tparam string type 类型（REG_SZ, REG_DWORD 等）
-- @tparam string value 值
-- @treturn boolean 是否成功
function XiYuanPlatformWindows:reg_write(key, name, type, value)
    local cmd = string.format('reg add "%s" /v "%s" /t %s /d "%s" /f 2>nul', key, name, type, value)
    return os.execute(cmd) == 0
end

--- 创建快捷方式
-- @tparam string target 目标路径
-- @tparam string shortcut 快捷方式路径
-- @tparam table options 选项
-- @treturn boolean 是否成功
function XiYuanPlatformWindows:create_shortcut(target, shortcut, options)
    options = options or {}
    local args = options.args or ""
    local desc = options.description or ""

    -- PowerShell 创建快捷方式
    local script = string.format([[
$WshShell = New-Object -ComObject WScript.Shell
$Shortcut = $WshShell.CreateShortcut("%s")
$Shortcut.TargetPath = "%s"
$Shortcut.Arguments = "%s"
$Shortcut.Description = "%s"
$Shortcut.Save()
]], shortcut, target, args, desc)

    return self:powershell(script)
end

--- 获取已安装程序
-- @tparam string pattern 匹配模式
-- @treturn table 程序列表
function XiYuanPlatformWindows:get_installed_programs(pattern)
    local programs = {}

    local keys = {
        "HKLM\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\*",
        "HKLM\\SOFTWARE\\WOW6432Node\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\*",
    }

    for _, key in ipairs(keys) do
        local handle = io.popen(string.format('reg query "%s" 2>nul', key))
        if handle then
            for line in handle:lines() do
                local name = line:match("DisplayName%s+REG_SZ%s+(.+)")
                if name then
                    if not pattern or name:lower():find(pattern:lower()) then
                        table.insert(programs, name)
                    end
                end
            end
            handle:close()
        end
    end

    return programs
end

--- 检查管理员权限
-- @treturn boolean 是否为管理员
function XiYuanPlatformWindows:is_admin()
    local handle = io.popen('net session 2>nul')
    if handle then
        local result = handle:read("*a")
        handle:close()
        return result == ""
    end
    return false
end

--- 请求管理员权限（UAC）
-- @tparam string command 命令
-- @treturn boolean 是否成功
function XiYuanPlatformWindows:run_as_admin(command)
    local script = string.format([[
Start-Process cmd -ArgumentList '/c %s' -Verb RunAs
]], command)

    return self:powershell(script)
end

--- 发送 Windows 通知
-- @tparam string title 标题
-- @tparam string message 消息 @en Notify
-- @tparam number duration 持续时间（毫秒）
-- @treturn boolean 是否成功
function XiYuanPlatformWindows:notify(title, message, duration)
    duration = duration or 5000

    -- PowerShell ToastNotification
    local script = string.format([[
[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null

$template = @"
<toast duration="short">
    <visual>
        <binding template="ToastText02">
            <text id="1">%s</text>
            <text id="2">%s</text>
        </binding>
    </visual>
</toast>
"@

$xml = New-Object Windows.Data.Xml.Dom.XmlDocument
$xml.LoadXml($template)
$toast = [Windows.UI.Notifications.ToastNotification]::new($xml)
$notifier = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier("XiYuan Mailbox")
$notifier.Show($toast)
]], title, message)

    return self:powershell(script)
end

--- 获取 Windows 服务状态
-- @tparam string service 服务名称
-- @treturn string 服务状态
function XiYuanPlatformWindows:get_service_status(service)
    local handle = io.popen(string.format('sc query "%s" 2>nul', service))
    if handle then
        local content = handle:read("*a")
        handle:close()

        if content:find("RUNNING") then
            return "running"
        elseif content:find("STOPPED") then
            return "stopped"
        elseif content:find("PAUSED") then
            return "paused"
        end
    end
    return "unknown"
end

--- 启动/停止服务
-- @tparam string service 服务名称
-- @tparam string action 操作（start/stop）
-- @treturn boolean 是否成功
function XiYuanPlatformWindows:service_control(service, action)
    local cmd = string.format('sc %s "%s"', action, service)
    return os.execute(cmd) == 0
end

------------------------------------------------------------------------------
-- 电池信息 (WMIC)
------------------------------------------------------------------------------

--- 获取电池信息
function XiYuanPlatformWindows:get_battery_info()
    local info = { level = nil, charging = false, present = false }
    local handle = io.popen("wmic path Win32_Battery get EstimatedChargeRemaining, BatteryStatus /format:csv 2>nul")
    if handle then
        local output = handle:read("*a")
        handle:close()
        -- 解析 CSV: Node,EstimatedChargeRemaining,BatteryStatus
        local level, status = output:match("(%d+)%s*,(%d+)")
        if level then
            info.level = tonumber(level)
            info.present = true
            -- BatteryStatus: 1=Discharging, 2=AC, 3=Fully Charged, ...
            local status_num = tonumber(status)
            info.charging = status_num == 2 or status_num == 3 or status_num == 6
        end
    end
    return info
end

--- 打开终端
function XiYuanPlatformWindows:open_terminal(cwd)
    local cmd = cwd and string.format('start cmd /k "cd /d %s"', cwd) or "start cmd"
    return os.execute(cmd) == 0
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPlatformWindows
