--[[
XiYuanPlatformAndroid.lua - Android 平台特定实现

汐源邮箱 - 潮汐之源，连接无限

Android 平台的特定功能实现，支持 Termux 和原生 Android 环境。
]]

local setmetatable = setmetatable
local os = os
local io = io
local table = table
local string = string

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanPlatformAndroid - Android 平台实现
-- @type XiYuanPlatformAndroid
local XiYuanPlatformAndroid = {}
XiYuanPlatformAndroid.__index = XiYuanPlatformAndroid
XiYuanPlatformAndroid.__name = "XiYuanPlatformAndroid"

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建 Android 平台实例
-- @tparam XiYuanPlatform platform 平台抽象实例
-- @treturn XiYuanPlatformAndroid Android 平台实例
function XiYuanPlatformAndroid.new(platform)
    local self = setmetatable({}, XiYuanPlatformAndroid)
    self._platform = platform
    self._is_termux = os.getenv("PREFIX") and os.getenv("PREFIX"):find("com.termux") ~= nil
    return self
end

------------------------------------------------------------------------------
-- 平台信息
------------------------------------------------------------------------------

--- 获取平台显示名称
function XiYuanPlatformAndroid:get_display_name()
    return "Android"
end

--- 获取 Android SDK 版本
function XiYuanPlatformAndroid:get_sdk_version()
    local file = io.open("/system/build.prop", "r")
    if file then
        local content = file:read("*a")
        file:close()
        return tonumber(content:match("ro.build.version.sdk=(%d+)"))
    end
    return nil
end

--- 获取设备型号
function XiYuanPlatformAndroid:get_device_model()
    local file = io.open("/system/build.prop", "r")
    if file then
        local content = file:read("*a")
        file:close()
        return content:match("ro.product.model=([^\n]+)") or "Unknown"
    end
    return "Unknown"
end

--- 获取设备制造商
function XiYuanPlatformAndroid:get_manufacturer()
    local file = io.open("/system/build.prop", "r")
    if file then
        local content = file:read("*a")
        file:close()
        return content:match("ro.product.manufacturer=([^\n]+)") or "Unknown"
    end
    return "Unknown"
end

--- 检查是否为 Termux 环境
function XiYuanPlatformAndroid:is_termux()
    return self._is_termux
end

------------------------------------------------------------------------------
-- 系统信息
------------------------------------------------------------------------------

--- 获取 CPU 架构详情（从 /proc/cpuinfo）
function XiYuanPlatformAndroid:get_cpu_arch_info()
    local info = { cores = 0, arch = "unknown", features = {} }
    local file = io.open("/proc/cpuinfo", "r")
    if not file then return info end
    local content = file:read("*a")
    file:close()
    -- 检测架构
    if content:find("aarch64") or content:find("ARMv8") then
        info.arch = "arm64"
    elseif content:find("armv7") or content:find("ARMv7") then
        info.arch = "arm32"
    elseif content:find("riscv64") or content:find("rv64") then
        info.arch = "riscv64"
    elseif content:find("x86_64") then
        info.arch = "x86_64"
    end
    -- 核心数
    for _ in content:gmatch("processor%s-:") do
        info.cores = info.cores + 1
    end
    -- 特性列表
    local feats = content:match("Features%s-:%s*(.+)")
    if feats then
        for feat in feats:gmatch("%S+") do
            info.features[#info.features + 1] = feat
        end
    end
    return info
end

--- 获取 CPU 核心数
function XiYuanPlatformAndroid:get_cpu_count()
    if self._is_termux then
        local handle = io.popen("nproc 2>/dev/null")
        if handle then
            local count = handle:read("*a"):gsub("%s+", "")
            handle:close()
            return tonumber(count) or 4
        end
    end
    -- 读取 /proc/cpuinfo
    local file = io.open("/proc/cpuinfo", "r")
    if file then
        local content = file:read("*a")
        file:close()
        local _, count = content:gsub("processor%s-:", "")
        return count > 0 and count or 4
    end
    return 4
end

--- 获取总内存 (字节)
function XiYuanPlatformAndroid:get_total_memory()
    local file = io.open("/proc/meminfo", "r")
    if file then
        local content = file:read("*a")
        file:close()
        local kb = content:match("MemTotal:%s*(%d+)")
        if kb then
            return tonumber(kb) * 1024
        end
    end
    return 0
end

--- 获取可用存储空间 (字节)
function XiYuanPlatformAndroid:get_available_storage(path)
    path = path or "/data"
    if self._is_termux then
        local handle = io.popen("df -B1 '" .. path .. "' 2>/dev/null | tail -1")
        if handle then
            local line = handle:read("*a")
            handle:close()
            local avail = line:match("%S+%s+%S+%s+%S+%s+(%d+)")
            if avail then
                return tonumber(avail)
            end
        end
    end
    return 0
end

--- 获取电池电量
function XiYuanPlatformAndroid:get_battery_level()
    -- 尝试读取 Android sysfs
    local file = io.open("/sys/class/power_supply/battery/capacity", "r")
    if file then
        local level = file:read("*a"):gsub("%s+", "")
        file:close()
        return tonumber(level)
    end
    -- Termux 方式
    if self._is_termux then
        local handle = io.popen("termux-battery-status 2>/dev/null")
        if handle then
            local result = handle:read("*a")
            handle:close()
            local pct = result:match('"percentage":(%d+)')
            if pct then
                return tonumber(pct)
            end
        end
    end
    return nil
end

--- 检查是否在充电
function XiYuanPlatformAndroid:is_charging()
    local file = io.open("/sys/class/power_supply/battery/status", "r")
    if file then
        local status = file:read("*a"):gsub("%s+", "")
        file:close()
        return status == "Charging" or status == "Full"
    end
    return false
end

--- 获取网络类型 (WiFi/移动数据)
function XiYuanPlatformAndroid:get_network_type()
    if self._is_termux then
        local handle = io.popen("ip route get 8.8.8.8 2>/dev/null | head -1")
        if handle then
            local line = handle:read("*l")
            handle:close()
            if line and line:find("wlan") then
                return "wifi"
            elseif line and line:find("rmnet") then
                return "mobile"
            end
        end
    end
    return "unknown"
end

------------------------------------------------------------------------------
-- 通知
------------------------------------------------------------------------------

--- 发送 Android 通知（Termux API）
function XiYuanPlatformAndroid:send_notification(title, message, options)
    options = options or {}
    if self._is_termux then
        local cmd = string.format(
            'termux-notification --title "%s" --content "%s"',
            title:gsub('"', '\\"'),
            message:gsub('"', '\\"')
        )
        if options.priority then
            cmd = cmd .. ' --priority ' .. options.priority
        end
        if options.id then
            cmd = cmd .. ' --id ' .. options.id
        end
        if options.sound then
            cmd = cmd .. ' --sound'
        end
        if options.vibrate then
            local pattern = type(options.vibrate) == "string" and options.vibrate or "500,1000"
            cmd = cmd .. ' --vibrate "' .. pattern .. '"'
        end
        os.execute(cmd .. " 2>/dev/null")
    end
end

--- 移除通知
function XiYuanPlatformAndroid:remove_notification(id)
    if self._is_termux and id then
        os.execute("termux-notification-remove " .. id .. " 2>/dev/null")
    end
end

--- 检查通知权限
function XiYuanPlatformAndroid:has_notification_permission()
    if self._is_termux then
        local result = os.execute("termux-notification --help 2>/dev/null")
        return result == 0
    end
    return false
end

------------------------------------------------------------------------------
-- 应用管理
------------------------------------------------------------------------------

--- 打开 URL（使用 Android Intent）
function XiYuanPlatformAndroid:open_url(url)
    if self._is_termux then
        return os.execute(string.format('termux-open-url "%s" 2>/dev/null', url)) == 0
    end
    -- 尝试 am start
    return os.execute(string.format('am start -a android.intent.action.VIEW -d "%s" 2>/dev/null', url)) == 0
end

--- 打开文件
function XiYuanPlatformAndroid:open_file(path)
    if self._is_termux then
        return os.execute(string.format('termux-open "%s" 2>/dev/null', path)) == 0
    end
    return false
end

--- 分享文本
function XiYuanPlatformAndroid:share_text(text, title)
    if self._is_termux then
        local cmd = string.format(
            'termux-share -a send -c "text/plain" -t "%s" 2>/dev/null',
            title and title:gsub('"', '\\"') or "Share"
        )
        -- 通过 stdin 传入文本
        local handle = io.popen(cmd, "w")
        if handle then
            handle:write(text)
            handle:close()
            return true
        end
    end
    return false
end

------------------------------------------------------------------------------
-- 系统设置
------------------------------------------------------------------------------

--- 检查权限
function XiYuanPlatformAndroid:check_permission(permission)
    if self._is_termux then
        local handle = io.popen("termux-permission 2>/dev/null")
        if handle then
            local result = handle:read("*a")
            handle:close()
            return result:find(permission, 1, true) ~= nil
        end
    end
    return false
end

--- 获取剪贴板内容
function XiYuanPlatformAndroid:get_clipboard()
    if self._is_termux then
        local handle = io.popen("termux-clipboard-get 2>/dev/null")
        if handle then
            local content = handle:read("*a")
            handle:close()
            return content
        end
    end
    return nil
end

--- 设置剪贴板内容
function XiYuanPlatformAndroid:set_clipboard(text)
    if self._is_termux then
        local handle = io.popen("termux-clipboard-set 2>/dev/null", "w")
        if handle then
            handle:write(text)
            handle:close()
            return true
        end
    end
    return false
end

------------------------------------------------------------------------------
-- 存储路径
------------------------------------------------------------------------------

--- 获取外部存储路径 (SD卡)
function XiYuanPlatformAndroid:get_external_storage()
    return os.getenv("EXTERNAL_STORAGE") or "/sdcard"
end

--- 获取 Termux home
function XiYuanPlatformAndroid:get_termux_home()
    if self._is_termux then
        return os.getenv("HOME") or (os.getenv("PREFIX") and os.getenv("PREFIX") .. "/home")
    end
    return nil
end

------------------------------------------------------------------------------
-- 进程管理
------------------------------------------------------------------------------

--- 获取进程 ID
function XiYuanPlatformAndroid:get_pid()
    local file = io.open("/proc/self/status", "r")
    if file then
        local content = file:read("*a")
        file:close()
        local pid = content:match("Pid:%s*(%d+)")
        if pid then return tonumber(pid) end
    end
    return tonumber(os.getenv("PID")) or 0
end

--- 获取进程列表 (Termux)
function XiYuanPlatformAndroid:get_process_list()
    local procs = {}
    if self._is_termux then
        local handle = io.popen("ps -A -o pid,comm 2>/dev/null")
        if handle then
            for line in handle:lines() do
                local pid, name = line:match("^(%d+)%s+(%S+)")
                if pid and name then
                    procs[#procs + 1] = { pid = tonumber(pid), name = name }
                end
            end
            handle:close()
        end
    end
    return procs
end

--- 打开终端 (Termux)
function XiYuanPlatformAndroid:open_terminal(cwd)
    if self._is_termux then
        -- Termux 已经运行在终端中，无需额外打开
        return true
    end
    return false
end

--- 执行 Shell 命令
function XiYuanPlatformAndroid:shell(cmd, async)
    if async then
        os.execute(cmd .. " &")
        return true
    end
    local result = os.execute(cmd .. " 2>/dev/null")
    return result == 0 or result == true
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPlatformAndroid
