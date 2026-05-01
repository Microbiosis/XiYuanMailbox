--[[
    XiYuanDesktopNotify - 桌面通知模块
    汐源邮箱 - 潮汐之源，连接无限

    提供跨平台的桌面通知功能，支持 Linux/macOS/Windows。
]]

local XiYuanDesktopNotify = {}
XiYuanDesktopNotify.__index = XiYuanDesktopNotify

-- 支持的通知后端
XiYuanDesktopNotify.BACKEND = {
    LIBNOTIFY = "libnotify",      -- Linux (notify-send)
    DUNST = "dunst",             -- Linux (dunstify)
    KDE_NOTIFY = "kde_notify",   -- Linux (KDE)
    GNOME_NOTIFY = "gnome_notify", -- Linux (Gnome)
    MACOS = "macos",             -- macOS (osascript)
    WINDOWS = "windows",         -- Windows (PowerShell)
    TERMINAL = "terminal"        -- 终端提示
}

-- 通知图标
XiYuanDesktopNotify.ICON = {
    MAIL = "mail-unread",
    IMPORTANT = "mail-important",
    SEND = "mail-sent",
    ERROR = "dialog-error",
    WARNING = "dialog-warning",
    INFO = "dialog-information",
    SYNC = "sync",
    ALARM = "alarm"
}

-- 通知声音
XiYuanDesktopNotify.SOUND = {
    NEW_MAIL = "new-mail",
    IMPORTANT = "bell",
    ERROR = "error",
    DND = "mute"
}

-- 创建桌面通知实例
function XiYuanDesktopNotify.new(config)
    local self = setmetatable({}, XiYuanDesktopNotify)

    self._config = config or {}
    self._backend = self:_detect_backend()
    self._sound_enabled = self._config.sound_enabled ~= false
    self._default_timeout = self._config.timeout or 5000
    self._default_urgency = self._config.urgency or "normal"
    self._default_category = self._config.category or "email.arrived"

    return self
end

-- 检测可用的通知后端
function XiYuanDesktopNotify:_detect_backend()
    -- 检测操作系统
    local handle = io.popen("uname -s 2>/dev/null")
    local os_name = handle and handle:read("*a") or ""
    if handle then handle:close() end

    os_name = os_name:gsub("%s+", "")

    if os_name == "Darwin" then
        return XiYuanDesktopNotify.BACKEND.MACOS
    elseif os_name == "Linux" then
        return self:_detect_linux_backend()
    elseif os_name == "Windows" or os_name == "MINGW" then
        return XiYuanDesktopNotify.BACKEND.WINDOWS
    else
        return XiYuanDesktopNotify.BACKEND.TERMINAL
    end
end

-- 检测 Linux 桌面环境
function XiYuanDesktopNotify:_detect_linux_backend()
    -- 检查特定桌面环境
    local desktop = os.getenv("XDG_CURRENT_DESKTOP") or ""
    local session = os.getenv("GDMSESSION") or ""

    if desktop:find("KDE") or session:find("kde") then
        -- 检查 kdialog
        if os.execute("which kdialog > /dev/null 2>&1") == 0 then
            return XiYuanDesktopNotify.BACKEND.KDE_NOTIFY
        end
    end

    if desktop:find("GNOME") or session:find("gnome") then
        -- 检查 notify-send
        if os.execute("which notify-send > /dev/null 2>&1") == 0 then
            return XiYuanDesktopNotify.BACKEND.GNOME_NOTIFY
        end
    end

    -- 默认使用 dunstify (优先) 或 notify-send
    if os.execute("which dunstify > /dev/null 2>&1") == 0 then
        return XiYuanDesktopNotify.BACKEND.DUNST
    elseif os.execute("which notify-send > /dev/null 2>&1") == 0 then
        return XiYuanDesktopNotify.BACKEND.LIBNOTIFY
    end

    return XiYuanDesktopNotify.BACKEND.TERMINAL
end

-- 获取当前后端
function XiYuanDesktopNotify:get_backend()
    return self._backend
end

-- 显示桌面通知
function XiYuanDesktopNotify:show(notification)
    local title = notification.title or "汐源邮箱"
    local body = notification.body or ""
    local icon = notification.icon or XiYuanDesktopNotify.ICON.MAIL
    local urgency = self:_get_urgency_level(notification.priority)
    local timeout = notification.timeout or self._default_timeout

    -- 根据后端选择显示方法
    local cmd
    if self._backend == XiYuanDesktopNotify.BACKEND.LIBNOTIFY then
        cmd = self:_build_libnotify_cmd(title, body, icon, urgency, timeout)
    elseif self._backend == XiYuanDesktopNotify.BACKEND.DUNST then
        cmd = self:_build_dunstify_cmd(title, body, icon, urgency, timeout, notification)
    elseif self._backend == XiYuanDesktopNotify.BACKEND.KDE_NOTIFY then
        cmd = self:_build_kde_cmd(title, body, icon, timeout)
    elseif self._backend == XiYuanDesktopNotify.BACKEND.GNOME_NOTIFY then
        cmd = self:_build_gnome_cmd(title, body, icon, urgency, timeout)
    elseif self._backend == XiYuanDesktopNotify.BACKEND.MACOS then
        cmd = self:_build_macos_cmd(title, body)
    elseif self._backend == XiYuanDesktopNotify.BACKEND.WINDOWS then
        cmd = self:_build_windows_cmd(title, body, icon)
    else
        cmd = self:_build_terminal_cmd(title, body)
    end

    -- 执行命令
    local result = os.execute(cmd)

    -- 播放声音
    if self._sound_enabled then
        self:_play_sound(notification)
    end

    return result == 0, result
end

-- 构建 notify-send 命令
function XiYuanDesktopNotify:_build_libnotify_cmd(title, body, icon, urgency, timeout)
    local escaped_title = self:_escape_shell(title)
    local escaped_body = self:_escape_shell(body)
    return string.format(
        'notify-send -u %s -i %s -t %d "%s" "%s"',
        urgency, icon, timeout, escaped_title, escaped_body
    )
end

-- 构建 dunstify 命令
function XiYuanDesktopNotify:_build_dunstify_cmd(title, body, icon, urgency, timeout, notification)
    local escaped_title = self:_escape_shell(title)
    local escaped_body = self:_escape_shell(body)

    local cmd = string.format(
        'dunstify -u %s -i %s -t %d -a "xiyuan" ',
        urgency, icon, timeout
    )

    -- 添加操作按钮
    if notification.actions and #notification.actions > 0 then
        for _, action in ipairs(notification.actions) do
            cmd = cmd .. string.format(' -A "%s=%s"', action.id, action.label)
        end
    end

    -- 添加聚合计数
    if notification.group_count and notification.group_count > 1 then
        cmd = cmd .. string.format(' -r %d', notification.group_count)
    end

    cmd = cmd .. string.format(' "%s" "%s"', escaped_title, escaped_body)

    return cmd
end

-- 构建 KDE kdialog 命令
function XiYuanDesktopNotify:_build_kde_cmd(title, body, icon, timeout)
    local escaped_title = self:_escape_shell(title)
    local escaped_body = self:_escape_shell(body)
    return string.format(
        'kdialog --passivepopup "%s\\n%s" --icon %s --title "%s"',
        escaped_body, escaped_title, icon, escaped_title
    )
end

-- 构建 GNOME notify-send 命令 (带类别)
function XiYuanDesktopNotify:_build_gnome_cmd(title, body, icon, urgency, timeout)
    local escaped_title = self:_escape_shell(title)
    local escaped_body = self:_escape_shell(body)
    return string.format(
        'notify-send -u %s -i %s -t %d -c "%s" "%s" "%s"',
        urgency, icon, timeout, self._default_category, escaped_title, escaped_body
    )
end

-- 构建 macOS osascript 命令
function XiYuanDesktopNotify:_build_macos_cmd(title, body)
    local escaped_title = self:_escape_apple(title)
    local escaped_body = self:_escape_apple(body)
    return string.format(
        'osascript -e \'display notification "%s" with title "%s" sound name "default"\'',
        escaped_body, escaped_title
    )
end

-- 构建 Windows PowerShell 命令
function XiYuanDesktopNotify:_build_windows_cmd(title, body, icon)
    -- 使用 PowerShell 的 BurntToast 模块或 ToastNotification
    local escaped_title = self:_escape_powershell(title)
    local escaped_body = self:_escape_powershell(body)
    return string.format(
        'powershell -Command "[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null; $xml = [Windows.UI.Notifications.ToastNotificationManager]::GetTemplateContent([Windows.UI.Notifications.ToastTemplateType]::ToastText02); $xml.GetElementsByTagName(\"text\")[0].AppendChild($xml.CreateTextNode(\"%s\")) | Out-Null; $xml.GetElementsByTagName(\"text\")[1].AppendChild($xml.CreateTextNode(\"%s\")) | Out-Null; [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier(\"XiYuan Mailbox\").Show([Windows.UI.Notifications.ToastNotification]::new($xml))"',
        escaped_title, escaped_body
    )
end

-- 构建终端提示命令
function XiYuanDesktopNotify:_build_terminal_cmd(title, body)
    return string.format('echo "\\033[1;33m%s\\033[0m: %s"', title, body)
end

-- 获取紧急级别
function XiYuanDesktopNotify:_get_urgency_level(priority)
    if priority == 3 then  -- URGENT
        return "critical"
    elseif priority == 2 then  -- HIGH
        return "normal"
    else
        return "low"
    end
end

-- 转义 shell 参数
function XiYuanDesktopNotify:_escape_shell(str)
    if not str then return "" end
    return str:gsub('"', '\\"'):gsub("'", "'\\''")
end

-- 转义 AppleScript 参数
function XiYuanDesktopNotify:_escape_apple(str)
    if not str then return "" end
    return str:gsub('"', '\\"'):gsub("\\", "\\\\")
end

-- 转义 PowerShell 参数
function XiYuanDesktopNotify:_escape_powershell(str)
    if not str then return "" end
    return str:gsub('"', '`"'):gsub("'", "''")
end

-- 播放通知声音
function XiYuanDesktopNotify:_play_sound(notification)
    local sound_name

    if notification.priority == 3 then  -- URGENT
        sound_name = XiYuanDesktopNotify.SOUND.IMPORTANT
    elseif notification.priority == 2 then  -- HIGH
        sound_name = XiYuanDesktopNotify.SOUND.IMPORTANT
    elseif notification.type == "error" or notification.type == "send_failed" then
        sound_name = XiYuanDesktopNotify.SOUND.ERROR
    else
        sound_name = XiYuanDesktopNotify.SOUND.NEW_MAIL
    end

    self:play_sound(sound_name)
end

-- 播放指定声音
function XiYuanDesktopNotify:play_sound(sound_name)
    sound_name = sound_name or XiYuanDesktopNotify.SOUND.NEW_MAIL

    local cmd
    if self._backend == XiYuanDesktopNotify.BACKEND.MACOS then
        cmd = string.format('afplay /System/Library/Sounds/%s.aiff', sound_name)
    elseif self._backend == XiYuanDesktopNotify.BACKEND.WINDOWS then
        -- Windows 系统音
        cmd = string.format('powershell -c "[System.Media.SystemSounds]::%s.Play()"', sound_name)
    else
        -- Linux 使用 paplay 或 aplay
        cmd = string.format(
            'paplay /usr/share/sounds/ubuntu/notifications/%s.ogg 2>/dev/null || aplay /usr/share/sounds/alsa/%s.wav 2>/dev/null || true',
            sound_name, sound_name
        )
    end

    os.execute(cmd .. " &")  -- 后台播放
    return true
end

-- 显示带操作的通知
function XiYuanDesktopNotify:show_with_actions(notification, actions)
    local success, result = self:show(notification)
    return success, result
end

-- 显示带图像的通知
function XiYuanDesktopNotify:show_with_image(notification, image_path)
    -- 大多数通知后端支持图片
    local cmd

    if self._backend == XiYuanDesktopNotify.BACKEND.LIBNOTIFY then
        local escaped_title = self:_escape_shell(notification.title or "")
        local escaped_body = self:_escape_shell(notification.body or "")
        cmd = string.format(
            'notify-send -u normal -i "%s" -t %d "%s" "%s"',
            image_path, self._default_timeout, escaped_title, escaped_body
        )
    else
        -- 其他后端暂不支持图片
        cmd = nil
    end

    if cmd then
        return os.execute(cmd) == 0
    end

    return self:show(notification)
end

-- 显示进度通知 (仅 dunstify 支持)
function XiYuanDesktopNotify:show_progress(title, body, progress)
    if self._backend ~= XiYuanDesktopNotify.BACKEND.DUNST then
        return self:show({title = title, body = body})
    end

    local escaped_title = self:_escape_shell(title)
    local escaped_body = self:_escape_shell(body)

    local cmd = string.format(
        'dunstify -u normal -a "xiyuan" -p -r 9999 -t 0 "%s" "%s (%.0f%%)"',
        escaped_title, escaped_body, progress
    )

    return os.execute(cmd) == 0
end

-- 更新进度通知
function XiYuanDesktopNotify:update_progress(progress, body)
    if self._backend ~= XiYuanDesktopNotify.BACKEND.DUNST then
        return false
    end

    local escaped_body = self:_escape_shell(body or "")

    local cmd = string.format(
        'dunstify -u normal -a "xiyuan" -p -r 9999 -t 0 "" "%s (%.0f%%)"',
        escaped_body, progress
    )

    return os.execute(cmd) == 0
end

-- 关闭进度通知
function XiYuanDesktopNotify:close_progress()
    if self._backend == XiYuanDesktopNotify.BACKEND.DUNST then
        os.execute('dunstify -C -r 9999')
    end
end

-- 显示应用角标 (Dock badge)
function XiYuanDesktopNotify:set_badge(count)
    if self._backend == XiYuanDesktopNotify.BACKEND.MACOS then
        local cmd = string.format(
            'dockutil --set "XiYuan Mailbox" --badge "%d" 2>/dev/null || true',
            count
        )
        return os.execute(cmd) == 0
    end

    -- 其他平台暂不支持
    return false
end

-- 清除应用角标
function XiYuanDesktopNotify:clear_badge()
    return self:set_badge(0)
end

-- 获取支持的特性
function XiYuanDesktopNotify:get_capabilities()
    local caps = {
        actions = false,
        body_markup = false,
        images = false,
        sounds = true,
        progress = false,
        badge = false
    }

    if self._backend == XiYuanDesktopNotify.BACKEND.DUNST then
        caps.actions = true
        caps.body_markup = true
        caps.images = true
        caps.progress = true
    elseif self._backend == XiYuanDesktopNotify.BACKEND.LIBNOTIFY then
        caps.body_markup = true
        caps.images = true
    elseif self._backend == XiYuanDesktopNotify.BACKEND.GNOME_NOTIFY then
        caps.body_markup = true
        caps.images = true
    elseif self._backend == XiYuanDesktopNotify.BACKEND.MACOS then
        caps.actions = true
    elseif self._backend == XiYuanDesktopNotify.BACKEND.WINDOWS then
        caps.actions = true
        caps.images = true
    end

    return caps
end

-- 检查通知是否可用
function XiYuanDesktopNotify:is_available()
    if self._backend == XiYuanDesktopNotify.BACKEND.TERMINAL then
        return true  -- 终端总是可用
    end

    local cmd
    if self._backend == XiYuanDesktopNotify.BACKEND.MACOS then
        cmd = "which osascript > /dev/null 2>&1"
    elseif self._backend == XiYuanDesktopNotify.BACKEND.WINDOWS then
        cmd = "powershell -c 'echo 1' > /dev/null 2>&1"
    else
        cmd = "which " .. self:_get_backend_command() .. " > /dev/null 2>&1"
    end

    return os.execute(cmd) == 0
end

-- 获取后端命令
function XiYuanDesktopNotify:_get_backend_command()
    if self._backend == XiYuanDesktopNotify.BACKEND.LIBNOTIFY then
        return "notify-send"
    elseif self._backend == XiYuanDesktopNotify.BACKEND.DUNST then
        return "dunstify"
    elseif self._backend == XiYuanDesktopNotify.BACKEND.KDE_NOTIFY then
        return "kdialog"
    elseif self._backend == XiYuanDesktopNotify.BACKEND.GNOME_NOTIFY then
        return "notify-send"
    end
    return "echo"
end

-- 设置声音启用状态
function XiYuanDesktopNotify:set_sound_enabled(enabled)
    self._sound_enabled = enabled
end

-- 设置默认超时
function XiYuanDesktopNotify:set_timeout(timeout)
    self._default_timeout = timeout
end

-- 获取版本信息
function XiYuanDesktopNotify:get_version()
    return {
        backend = self._backend,
        version = "1.0.0",
        available = self:is_available()
    }
end

return XiYuanDesktopNotify
