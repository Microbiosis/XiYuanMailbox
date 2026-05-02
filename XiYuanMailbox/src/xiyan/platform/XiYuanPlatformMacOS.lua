--[[
XiYuanPlatformMacOS.lua - macOS 平台特定实现

汐源邮箱 - 潮汐之源，连接无限

macOS 平台的特定功能实现。
]]

local setmetatable = setmetatable
local os = os
local io = io
local table = table
local string = string

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanPlatformMacOS - macOS 平台实现
-- @type XiYuanPlatformMacOS
local XiYuanPlatformMacOS = {}
XiYuanPlatformMacOS.__index = XiYuanPlatformMacOS
XiYuanPlatformMacOS.__name = "XiYuanPlatformMacOS"

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建 macOS 平台实例 @en Create new instance
-- @tparam XiYuanPlatform platform 平台抽象实例 @en Create new instance
-- @treturn XiYuanPlatformMacOS macOS 平台实例 @en Create new instance
--- function XiYuanPlatformMacOS.new @en Function XiYuanPlatformMacOS.new
function XiYuanPlatformMacOS.new(platform)
    local self = setmetatable({}, XiYuanPlatformMacOS)
    self._platform = platform
    self:_init()
    return self
end

------------------------------------------------------------------------------
-- 初始化
------------------------------------------------------------------------------

--- 初始化 macOS 特定功能
function XiYuanPlatformMacOS:_init()
    -- macOS 版本
    self._macos_version = self:_detect_macos_version()

    -- Apple Silicon 检测
    self._is_apple_silicon = self:_is_apple_silicon()

    -- Homebrew 检测
    self._has_homebrew = self:_has_homebrew()

    -- LaunchAgent 路径
    self._launchagent_path = self:_get_launchagent_path()
end

--- 检测 macOS 版本
-- @treturn table 版本信息
function XiYuanPlatformMacOS:_detect_macos_version()
    local info = {
        number = 0,
        name = "Unknown",
        codename = "",
    }

    -- 获取版本号
    local handle = io.popen("sw_vers -productVersion 2>/dev/null")
    if handle then
        local version = handle:read("*a"):gsub("%s+", "")
        handle:close()

        local major, minor = version:match("^(%d+)%.(%d+)")
        info.number = tonumber(major) or 0

        -- 版本代号
        local codenames = {
            ["10.15"] = "Catalina",
            ["11.0"] = "Big Sur",
            ["11."] = "Big Sur",
            ["12.0"] = "Monterey",
            ["12."] = "Monterey",
            ["13.0"] = "Ventura",
            ["13."] = "Ventura",
            ["14.0"] = "Sonoma",
            ["14."] = "Sonoma",
            ["15.0"] = "Sequoia",
            ["15."] = "Sequoia",
        }

        for pattern, name in pairs(codenames) do
            if version:find("^" .. pattern) then
                info.codename = name
                break
            end
        end

        if info.number >= 11 then
            info.name = "macOS " .. info.codename
        else
            info.name = "macOS " .. version
        end
    end

    return info
end

--- 检测 Apple Silicon
-- @treturn boolean 是否为 Apple Silicon
function XiYuanPlatformMacOS:_is_apple_silicon()
    local handle = io.popen("sysctl -n machdep.cpu.brand_string 2>/dev/null")
    if handle then
        local cpu = handle:read("*a"):lower()
        handle:close()
        return cpu:find("apple") ~= nil
    end

    -- 备用方式
    handle = io.popen("uname -m 2>/dev/null")
    if handle then
        local arch = handle:read("*a"):gsub("%s+", "")
        handle:close()
        return arch == "arm64"
    end

    return false
end

--- 检测 Homebrew
-- @treturn boolean 是否安装了 Homebrew
function XiYuanPlatformMacOS:_has_homebrew()
    local handle = io.popen("which brew 2>/dev/null")
    if handle then
        local result = handle:read("*a")
        handle:close()
        return result ~= ""
    end
    return false
end

--- 获取 LaunchAgent 路径
-- @treturn string LaunchAgent 路径
function XiYuanPlatformMacOS:_get_launchagent_path()
    return self._platform:join_path(
        self._platform:get_home_dir(),
        "Library",
        "LaunchAgents"
    )
end

------------------------------------------------------------------------------
-- macOS 特定方法
------------------------------------------------------------------------------

--- 获取 macOS 版本信息
-- @treturn table 版本信息
function XiYuanPlatformMacOS:get_macos_info()
    return {
        version = self._macos_version,
        is_apple_silicon = self._is_apple_silicon,
        has_homebrew = self._has_homebrew,
    }
end

--- 获取系统信息
-- @treturn table 系统信息
function XiYuanPlatformMacOS:get_system_info()
    local info = {
        hostname = io.popen("hostname"):read("*a"):gsub("%s+", ""),
        user = os.getenv("USER") or "unknown",
    }

    -- 获取 Boot 内存
    local handle = io.popen("sysctl -n hw.memsize 2>/dev/null")
    if handle then
        local mem = handle:read("*a"):gsub("%s+", "")
        handle:close()
        info.memory = tonumber(mem) or 0
    end

    -- 获取 CPU 信息
    handle = io.popen("sysctl -n machdep.cpu.brand_string 2>/dev/null")
    if handle then
        local cpu = handle:read("*a"):gsub("%s+", "")
        handle:close()
        info.cpu = cpu
    end

    return info
end

--- 获取 CPU 信息
-- @treturn table CPU 信息
function XiYuanPlatformMacOS:get_cpu_info()
    local info = {}

    local handle = io.popen("sysctl -n machdep.cpu.brand_string 2>/dev/null")
    if handle then
        info.model = handle:read("*a"):gsub("%s+", "")
        handle:close()
    end

    handle = io.popen("sysctl -n hw.physicalcpu 2>/dev/null")
    if handle then
        info.physical = tonumber(handle:read("*a")) or 0
        handle:close()
    end

    handle = io.popen("sysctl -n hw.logicalcpu 2>/dev/null")
    if handle then
        info.logical = tonumber(handle:read("*a")) or 0
        handle:close()
    end

    handle = io.popen("sysctl -n hw.cpufrequency 2>/dev/null")
    if handle then
        info.frequency = tonumber(handle:read("*a")) or 0
        handle:close()
    end

    return info
end

--- 获取内存信息
-- @treturn table 内存信息
function XiYuanPlatformMacOS:get_memory_info()
    local info = {}

    local handle = io.popen("sysctl -n hw.memsize 2>/dev/null")
    if handle then
        info.total = tonumber(handle:read("*a")) or 0
        handle:close()
    end

    handle = io.popen("vm_stat 2>/dev/null")
    if handle then
        local output = handle:read("*a")
        handle:close()

        local free = output:match("Pages free:%s+(%d+)")
        local active = output:match("Pages active:%s+(%d+)")
        local inactive = output:match("Pages inactive:%s+(%d+)")
        local wired = output:match("Pages wired down:%s+(%d+)")

        local page_size = 4096  -- 默认页面大小

        -- 获取页面大小
        local ps_handle = io.popen("pagesize 2>/dev/null")
        if ps_handle then
            page_size = tonumber(ps_handle:read("*a")) or 4096
            ps_handle:close()
        end

        if free then
            info.free = tonumber(free) * page_size
        end
        if active then
            info.active = tonumber(active) * page_size
        end
        if inactive then
            info.inactive = tonumber(inactive) * page_size
        end
        if wired then
            info.wired = tonumber(wired) * page_size
        end

        info.available = (tonumber(free) or 0) + (tonumber(inactive) or 0)
        info.used = (tonumber(active) or 0) + (tonumber(wired) or 0)
    end

    return info
end

--- 获取磁盘使用情况
-- @tparam string path 路径
-- @treturn table 磁盘信息
function XiYuanPlatformMacOS:get_disk_usage(path)
    path = path or "/"
    local info = {}

    local handle = io.popen(string.format("df -k %s 2>/dev/null | tail -1", path))
    if handle then
        local result = handle:read("*a")
        handle:close()

        local filesystem, total, used, available, percent, mount = result:match("^(%S+)%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+%%)%s+(.+)")
        if total then
            info = {
                total = tonumber(total) * 1024,
                used = tonumber(used) * 1024,
                available = tonumber(available) * 1024,
                percent = tonumber(percent:gsub("%%", "")),
                mount = mount,
                filesystem = filesystem,
            }
        end
    end

    return info
end

--- 获取已挂载的卷
-- @treturn table 卷列表
function XiYuanPlatformMacOS:get_volumes()
    local volumes = {}

    local handle = io.popen("df -h 2>/dev/null")
    if handle then
        local first = true
        for line in handle:lines() do
            if first then
                first = false
            else
                local filesystem, size, used, avail, percent, mount = line:match("^(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%d+%%)%s+(.+)")
                if filesystem then
                    table.insert(volumes, {
                        filesystem = filesystem,
                        size = size,
                        used = used,
                        available = avail,
                        percent = percent,
                        mount = mount,
                    })
                end
            end
        end
        handle:close()
    end

    return volumes
end

--- 获取进程列表
-- @tparam number limit 最大数量
-- @treturn table 进程列表
function XiYuanPlatformMacOS:get_processes(limit)
    limit = limit or 20
    local processes = {}

    local handle = io.popen(string.format("ps aux --sort=-%%cpu | head -n %d", limit + 1))
    if handle then
        local first = true
        for line in handle:lines() do
            if first then
                first = false
            else
                local uid, pid, cpu, mem, vsz, rss, tty, stat, start, time, cmd = line:match("^(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(.+)")
                if pid then
                    table.insert(processes, {
                        uid = uid,
                        pid = tonumber(pid),
                        cpu = tonumber(cpu),
                        mem = tonumber(mem),
                        vsz = tonumber(vsz),
                        rss = tonumber(rss),
                        cmd = cmd,
                    })
                end
            end
        end
        handle:close()
    end

    return processes
end

--- 获取网络接口
-- @treturn table 网络接口列表
function XiYuanPlatformMacOS:get_network_interfaces()
    local interfaces = {}

    local handle = io.popen("ifconfig -l 2>/dev/null")
    if handle then
        local iflist = handle:read("*a"):gsub("%s+", "")
        handle:close()

        for iface in iflist:gmatch("%S+") do
            if iface ~= "lo0" then
                local addr = io.popen(string.format("ifconfig %s 2>/dev/null | grep 'inet '", iface))
                if addr then
                    local inet = addr:read("*a"):match("inet%s+(%d+%.%d+%.%d+%.%d+)")
                    addr:close()
                    table.insert(interfaces, {
                        name = iface,
                        address = inet,
                        type = "ipv4",
                    })
                end
            end
        end
    end

    return interfaces
end

--- 获取电池状态
-- @treturn table 电池信息
function XiYuanPlatformMacOS:get_battery_info()
    local info = {}

    local handle = io.popen("pmset -g batt 2>/dev/null")
    if handle then
        local output = handle:read("*a")
        handle:close()

        info.percent = tonumber(output:match("(%d+)%%")) or 0
        info.time_remaining = output:match("(%d+:%d+)") or "Calculating..."

        if output:find("AC Power") then
            info.charging = true
            info.power_source = "AC"
        else
            info.charging = false
            info.power_source = "Battery"
        end
    end

    return info
end

--- 获取电池列表（支持多电池）
-- @treturn table 电池信息列表
function XiYuanPlatformMacOS:get_batteries()
    local batteries = {}

    -- 尝试从系统信息获取
    local handle = io.popen("system_profiler SPPowerDataType 2>/dev/null")
    if handle then
        local content = handle:read("*a")
        handle:close()

        local battery = {}
        for line in content:gmatch("[^\r\n]+") do
            if line:find("Battery Information") then
                if battery.model then
                    table.insert(batteries, battery)
                end
                battery = {}
            end

            local model = line:match("Model Number:%s*(.+)")
            if model then battery.model = model end

            local health = line:match("Health Count:%s*(.+)")
            if health then battery.health = health end

            local count = line:match("Cycle Count:%s*(%d+)")
            if count then battery.cycle_count = tonumber(count) end

            local is_charging = line:match("Is Charging:%s*(%w+)")
            if is_charging then battery.charging = is_charging == "Yes" end
        end

        if next(battery) then
            table.insert(batteries, battery)
        end
    end

    return batteries
end

--- 安装 Homebrew 包
-- @tparam string package 包名
-- @treturn boolean, string 是否成功和消息
function XiYuanPlatformMacOS:brew_install(package)
    if not self._has_homebrew then
        return false, "Homebrew not installed"
    end

    local result = os.execute("brew install " .. package .. " 2>/dev/null")
    if result == 0 then
        return true, "Package installed successfully"
    end
    return false, "Failed to install package"
end

--- 更新 Homebrew
-- @treturn boolean, string 是否成功和消息
function XiYuanPlatformMacOS:brew_update()
    if not self._has_homebrew then
        return false, "Homebrew not installed"
    end

    local result = os.execute("brew update 2>/dev/null")
    if result == 0 then
        return true, "Homebrew updated successfully"
    end
    return false, "Failed to update Homebrew"
end

--- 创建 LaunchAgent
-- @tparam string name 服务名称
-- @tparam table config 配置
-- @treturn boolean 是否成功
function XiYuanPlatformMacOS:create_launchagent(name, config)
    local plist_path = self._platform:join_path(
        self._launchagent_path,
        name .. ".plist"
    )

    local plist = string.format([[<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>%s</string>
    <key>ProgramArguments</key>
    <array>
        <string>%s</string>
    </array>
    <key>RunAtLoad</key>
    <%s/>
    <key>KeepAlive</key>
    <%s/>
    <key>WorkingDirectory</key>
    <string>%s</string>
</dict>
</plist>
]], name, config.program or "", config.run_at_load and "<true/>" or "<false/>", config.keep_alive and "<true/>" or "<false/>", config.working_dir or "/tmp")

    local file = io.open(plist_path, "w")
    if file then
        file:write(plist)
        file:close()
        return true
    end
    return false
end

--- 加载 LaunchAgent
-- @tparam string name 服务名称
-- @treturn boolean 是否成功
function XiYuanPlatformMacOS:launchagent_load(name)
    local plist_path = self._platform:join_path(
        self._launchagent_path,
        name .. ".plist"
    )

    return os.execute("launchctl load " .. plist_path) == 0
end

--- 卸载 LaunchAgent
-- @tparam string name 服务名称
-- @treturn boolean 是否成功
function XiYuanPlatformMacOS:launchagent_unload(name)
    local plist_path = self._platform:join_path(
        self._launchagent_path,
        name .. ".plist"
    )

    return os.execute("launchctl unload " .. plist_path) == 0
end

--- 发送 macOS 通知
-- @tparam string title 标题
-- @tparam string message 消息 @en Notify
-- @tparam string sound 声音
-- @treturn boolean 是否成功
function XiYuanPlatformMacOS:notify(title, message, sound)
    sound = sound or "default"

    local script = string.format([[
osascript -e 'display notification "%s" with title "%s" sound name "%s"'
]], message, title, sound)

    return os.execute(script) == 0
end

--- 打开应用
-- @tparam string bundle_id Bundle ID
-- @tparam string path 应用路径
-- @treturn boolean 是否成功
function XiYuanPlatformMacOS:open_app(bundle_id, path)
    local cmd
    if path then
        cmd = string.format('open "%s"', path)
    elseif bundle_id then
        cmd = string.format('open -b "%s"', bundle_id)
    else
        return false
    end

    return os.execute(cmd) == 0
end

--- 获取应用列表
-- @tparam string bundle_id Bundle ID 前缀
-- @treturn table 应用列表
function XiYuanPlatformMacOS:get_applications(bundle_id)
    local apps = {}

    local search_path = "/Applications"
    if bundle_id then
        search_path = string.format("/Applications/*%s*.app", bundle_id)
    end

    local handle = io.popen("mdfind 'kMDItemContentTypeTree == \"com.apple.application\"' 2>/dev/null | grep Applications")
    if handle then
        for line in handle:lines() do
            if line:find("%.app$") then
                table.insert(apps, line)
            end
        end
        handle:close()
    end

    return apps
end

--- 获取系统声音
-- @treturn table 声音列表
function XiYuanPlatformMacOS:get_system_sounds()
    local sounds = {}

    local handle = io.popen("ls -1 /System/Library/Sounds/ 2>/dev/null")
    if handle then
        for line in handle:lines() do
            if line:find("%.aiff$") or line:find("%.caf$") then
                table.insert(sounds, line:gsub("%..+$", ""))
            end
        end
        handle:close()
    end

    return sounds
end

--- 获取音频输出设备
-- @treturn table 设备列表
function XiYuanPlatformMacOS:get_audio_devices()
    local devices = {}

    local handle = io.popen("system_profiler SPAudioDataType 2>/dev/null")
    if handle then
        local content = handle:read("*a")
        handle:close()

        local device = nil
        for line in content:gmatch("[^\r\n]+") do
            if line:match("^%s") and line:find(":") then
                if device then
                    table.insert(devices, device)
                end
                device = { name = line:match("^%s+(.+):$") }
            elseif device and line:match("^%s+%S") then
                local key, value = line:match("^%s+(%w+):%s*(.+)")
                if key and value then
                    device[key:lower()] = value
                end
            end
        end
        if device then
            table.insert(devices, device)
        end
    end

    return devices
end

--- 获取屏幕信息
-- @treturn table 屏幕信息
function XiYuanPlatformMacOS:get_displays()
    local displays = {}

    local handle = io.popen("system_profiler SPDisplaysDataType 2>/dev/null")
    if handle then
        local content = handle:read("*a")
        handle:close()

        local display = nil
        for line in content:gmatch("[^\r\n]+") do
            if line:find("Display Information") then
                display = {}
            elseif display then
                local res = line:match("Resolution:%s*(%d+x%d+)")
                if res then
                    display.resolution = res
                    table.insert(displays, display)
                    display = nil
                end
            end
        end
    end

    return displays
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPlatformMacOS
