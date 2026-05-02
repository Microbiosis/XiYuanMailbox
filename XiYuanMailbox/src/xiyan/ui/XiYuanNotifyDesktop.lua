--- XiYuanNotifyDesktop.lua - 桌面通知后端
--- 处理各平台桌面通知实现
-- @module XiYuanNotifyDesktop
-- @release v3.2.0

local XiYuanNotifyDesktop = {}
XiYuanNotifyDesktop.__index = XiYuanNotifyDesktop

--- 后端类型枚举
XiYuanNotifyDesktop.BACKEND = {
    LIBNOTIFY = "libnotify",
    DUNST = "dunst",
    KDE_NOTIFY = "kde_notify",
    GNOME_NOTIFY = "gnome_notify",
    MACOS = "macos",
    WINDOWS = "windows",
    TERMINAL = "terminal",
}

--- 后端检测优先级
local BACKEND_PRIORITY = {
    "macos",
    "windows",
    "libnotify",
    "gnome_notify",
    "dunst",
    "kde_notify",
}

--- 创建桌面通知管理器 @en Create new instance
---@param config table|nil 配置 @en Create new instance
---@return table @en Create new instance
function XiYuanNotifyDesktop.new(config)
    local self = setmetatable({}, XiYuanNotifyDesktop)

    self._config = config or {}
    self._backend = self:_detect_backend()
    self._timeout = self._config.timeout or 5000
    self._default_icon = self._config.default_icon or "dialog-information"

    return self
end

------------------------------------------------------------------------------
-- 后端检测
------------------------------------------------------------------------------

--- 检测可用后端
---@return string
function XiYuanNotifyDesktop:_detect_backend()
    -- 强制指定后端
    if self._config.force_backend then
        return self._config.force_backend
    end

    -- 检测操作系统
    local system = self:_detect_os()

    if system == "macos" then
        if self:_command_exists("osascript") then
            return self.BACKEND.MACOS
        end
    elseif system == "windows" then
        if self:_command_exists("powershell") then
            return self.BACKEND.WINDOWS
        end
    else
        -- Linux 桌面环境检测
        local desktop = os.getenv("XDG_CURRENT_DESKTOP") or ""

        if desktop:find("KDE") then
            if self:_command_exists("kdialog") then
                return self.BACKEND.KDE_NOTIFY
            end
        end

        if desktop:find("GNOME") or desktop:find("Unity") or desktop:find("MATE") then
            if self:_command_exists("notify-send") then
                return self.BACKEND.GNOME_NOTIFY
            end
        end

        -- 按优先级检测
        for _, backend in ipairs(BACKEND_PRIORITY) do
            if backend == "dunst" and self:_command_exists("dunstify") then
                return self.BACKEND.DUNST
            elseif backend == "libnotify" and self:_command_exists("notify-send") then
                return self.BACKEND.LIBNOTIFY
            end
        end
    end

    return self.BACKEND.TERMINAL
end

--- 检测操作系统
---@return string
function XiYuanNotifyDesktop:_detect_os()
    local handle = io.popen("uname -s 2>/dev/null", "r")
    if handle then
        local result = handle:read("*a")
        handle:close()

        if result:find("Darwin") then
            return "macos"
        elseif result:find("MINGW") or result:find("CYGWIN") or result:find("MSYS") then
            return "windows"
        end
    end

    -- 检查 Windows 环境变量
    if os.getenv("WINDIR") then
        return "windows"
    end

    return "linux"
end

--- 检查命令是否存在
---@param cmd string
---@return boolean
function XiYuanNotifyDesktop:_command_exists(cmd)
    local system = self:_detect_os()

    local test_cmd
    if system == "windows" then
        test_cmd = string.format('where %s > NUL 2>&1', cmd)
    else
        test_cmd = string.format("which %s > /dev/null 2>&1", cmd)
    end

    return os.execute(test_cmd) == 0
end

------------------------------------------------------------------------------
-- 通知发送
------------------------------------------------------------------------------

--- 发送桌面通知 @en Send
---@param notification table 通知对象
---@return boolean, string|nil
function XiYuanNotifyDesktop:send(notification)
    if self._backend == self.BACKEND.TERMINAL then
        return self:_send_terminal(notification)
    elseif self._backend == self.BACKEND.LIBNOTIFY then
        return self:_send_libnotify(notification)
    elseif self._backend == self.BACKEND.DUNST then
        return self:_send_dunst(notification)
    elseif self._backend == self.BACKEND.GNOME_NOTIFY then
        return self:_send_gnome(notification)
    elseif self._backend == self.BACKEND.KDE_NOTIFY then
        return self:_send_kde(notification)
    elseif self._backend == self.BACKEND.MACOS then
        return self:_send_macos(notification)
    elseif self._backend == self.BACKEND.WINDOWS then
        return self:_send_windows(notification)
    end

    return false, "Unknown backend: " .. self._backend
end

--- 终端模式通知
---@param notification table
---@return boolean
function XiYuanNotifyDesktop:_send_terminal(notification)
    local level = notification.level or "info"
    local color_codes = {
        info = "33",     -- 黄色
        success = "32",  -- 绿色
        warning = "33",  -- 黄色
        error = "31",    -- 红色
    }

    local color = color_codes[level] or "33"
    print(string.format("\027[1;%sm[%s]\027[0m %s: %s",
        color,
        os.date("%H:%M:%S"),
        notification.title or "Notification",
        notification.body or ""
    ))

    return true
end

--- libnotify 通知 (notify-send)
---@param notification table
---@return boolean, string|nil
function XiYuanNotifyDesktop:_send_libnotify(notification)
    local urgency = self:_get_urgency(notification.level)
    local icon = notification.icon or self._default_icon
    local timeout = notification.timeout or self._timeout

    local title = self:_escape_shell(notification.title or "")
    local body = self:_escape_shell(notification.body or "")

    local cmd = string.format(
        'notify-send -u %s -i %s -t %d "%s" "%s"',
        urgency, icon, timeout, title, body
    )

    return self:_execute_command(cmd)
end

--- dunstify 通知
---@param notification table
---@return boolean, string|nil
function XiYuanNotifyDesktop:_send_dunst(notification)
    local urgency = self:_get_urgency(notification.level)
    local icon = notification.icon or self._default_icon
    local timeout = notification.timeout or self._timeout

    local title = self:_escape_shell(notification.title or "")
    local body = self:_escape_shell(notification.body or "")

    local cmd = string.format(
        'dunstify -u %s -i %s -t %d -a "xiyuan" "%s" "%s"',
        urgency, icon, timeout, title, body
    )

    return self:_execute_command(cmd)
end

--- GNOME 通知
---@param notification table
---@return boolean, string|nil
function XiYuanNotifyDesktop:_send_gnome(notification)
    -- GNOME 使用 notify-send，兼容性设置
    local urgency = self:_get_urgency(notification.level)
    local icon = notification.icon or self._default_icon
    local timeout = notification.timeout or self._timeout

    local title = self:_escape_shell(notification.title or "")
    local body = self:_escape_shell(notification.body or "")

    local cmd = string.format(
        'notify-send -u %s -i %s -t %d -a "XiYuan" "%s" "%s"',
        urgency, icon, timeout, title, body
    )

    return self:_execute_command(cmd)
end

--- KDE 通知
---@param notification table
---@return boolean, string|nil
function XiYuanNotifyDesktop:_send_kde(notification)
    local title = self:_escape_shell(notification.title or "")
    local body = self:_escape_shell(notification.body or "")

    local urgency = "normal"
    if notification.level == "error" then
        urgency = "critical"
    elseif notification.level == "warning" then
        urgency = "normal"
    end

    local cmd = string.format(
        'kdialog --passivepopup "%s\n%s" --title "%s" --icon %s',
        body, "", title, notification.icon or self._default_icon
    )

    return self:_execute_command(cmd)
end

--- macOS 通知
---@param notification table
---@return boolean, string|nil
function XiYuanNotifyDesktop:_send_macos(notification)
    local title = self:_escape_apple(notification.title or "")
    local body = self:_escape_apple(notification.body or "")

    local sound = "default"
    if notification.level == "error" then
        sound = "Basso"
    elseif notification.level == "warning" then
        sound = "Pop"
    end

    local cmd = string.format(
        'osascript -e \'display notification "%s" with title "%s" sound name "%s"\'',
        body, title, sound
    )

    return self:_execute_command(cmd)
end

--- Windows 通知
---@param notification table
---@return boolean, string|nil
function XiYuanNotifyDesktop:_send_windows(notification)
    local title = self:_escape_windows(notification.title or "")
    local body = self:_escape_windows(notification.body or "")

    local cmd = string.format(
        'powershell -c "[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null; ' ..
        '$template = [Windows.UI.Notifications.ToastNotificationManager]::GetTemplateContent([Windows.UI.Notifications.ToastNotificationEventType]::ToastText02); ' ..
        '$text = $template.GetElementsByTagName(\\\"text\\\"); ' ..
        '$text.Item(0).AppendChild($template.CreateTextNode(\\\"%s\\\")) | Out-Null; ' ..
        '$text.Item(1).AppendChild($template.CreateTextNode(\\\"%s\\\")) | Out-Null; ' ..
        '$toast = [Windows.UI.Notifications.ToastNotification]::new($template); ' ..
        '[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier(\\\"XiYuan\\\").Show($toast)"',
        title, body
    )

    return self:_execute_command(cmd)
end

------------------------------------------------------------------------------
-- 扩展功能
------------------------------------------------------------------------------

--- 发送带操作的通知
---@param notification table
---@param actions table 操作列表 { {id="action1", label="Action 1"}, ... }
---@return boolean, string|nil
function XiYuanNotifyDesktop:send_with_actions(notification, actions)
    if self._backend == self.BACKEND.MACOS then
        return self:_send_macos_with_actions(notification, actions)
    elseif self._backend == self.BACKEND.DUNST then
        return self:_send_dunst_with_actions(notification, actions)
    end

    -- 其他后端不支持操作，回退到普通通知
    return self:send(notification)
end

--- macOS 带操作通知
function XiYuanNotifyDesktop:_send_macos_with_actions(notification, actions)
    local title = self:_escape_apple(notification.title or "")
    local body = self:_escape_apple(notification.body or "")

    -- 构建 AppleScript 选项列表
    local options = {}
    for _, action in ipairs(actions) do
        table.insert(options, "\"" .. action.label .. "\"")
    end
    table.insert(options, "\"Dismiss\"")

    local options_str = table.concat(options, ", ")

    local script = string.format(
        'display alert "%s" message "%s" buttons {%s}',
        title, body, options_str
    )

    return self:_execute_command("osascript -e '" .. script .. "'")
end

--- dunstify 带操作通知
function XiYuanNotifyDesktop:_send_dunst_with_actions(notification, actions)
    local title = self:_escape_shell(notification.title or "")
    local body = self:_escape_shell(notification.body or "")

    local action_args = ""
    for _, action in ipairs(actions) do
        action_args = action_args .. string.format(" -A %s=%s", action.id, action.label)
    end

    local cmd = string.format(
        'dunstify -a "xiyuan" %s "%s" "%s"',
        action_args, title, body
    )

    return self:_execute_command(cmd)
end

--- 清除所有通知
---@return boolean, string|nil
function XiYuanNotifyDesktop:clear_all()
    if self._backend == self.BACKEND.DUNST then
        return self:_execute_command("dunstify --clear")
    elseif self._backend == self.BACKEND.GNOME_NOTIFY or self._backend == self.BACKEND.LIBNOTIFY then
        return self:_execute_command("notify-send --close")
    end

    return true
end

--- 关闭特定通知 @en Dismiss
---@param notification_id string
---@return boolean, string|nil
function XiYuanNotifyDesktop:dismiss(notification_id)
    if self._backend == self.BACKEND.DUNST then
        return self:_execute_command("dunstify --close " .. notification_id)
    end

    return true
end

------------------------------------------------------------------------------
-- 辅助方法
------------------------------------------------------------------------------

--- 获取紧急级别
---@param level string
---@return string
function XiYuanNotifyDesktop:_get_urgency(level)
    local urgency_map = {
        info = "normal",
        success = "low",
        warning = "normal",
        error = "critical",
    }
    return urgency_map[level] or "normal"
end

--- Shell 转义
---@param str string
---@return string
function XiYuanNotifyDesktop:_escape_shell(str)
    if not str then return "" end
    return str:gsub('[\\"$`!]', function(c)
        return "\\" .. c
    end)
end

--- AppleScript 转义
---@param str string
---@return string
function XiYuanNotifyDesktop:_escape_apple(str)
    if not str then return "" end
    return str:gsub('[\\"]', function(c)
        return "\\" .. c
    end)
end

--- Windows 转义
---@param str string
---@return string
function XiYuanNotifyDesktop:_escape_windows(str)
    if not str then return "" end
    return str:gsub('[\\"]', "\\%1")
end

--- 执行命令
---@param cmd string
---@return boolean, string|nil
function XiYuanNotifyDesktop:_execute_command(cmd)
    local result = os.execute(cmd .. " 2>/dev/null")
    if result == 0 or result == true then
        return true
    end
    return false, "Command failed: " .. cmd
end

------------------------------------------------------------------------------
-- 状态查询
------------------------------------------------------------------------------

--- 获取后端信息
---@return table
function XiYuanNotifyDesktop:get_backend_info()
    return {
        backend = self._backend,
        name = self:_get_backend_name(),
        supports_actions = self:_supports_actions(),
        supports_sounds = self:_supports_sounds(),
    }
end

--- 获取后端名称
---@return string
function XiYuanNotifyDesktop:_get_backend_name()
    local names = {
        [self.BACKEND.LIBNOTIFY] = "libnotify (notify-send)",
        [self.BACKEND.DUNST] = "Dunst",
        [self.BACKEND.KDE_NOTIFY] = "KDE KDialog",
        [self.BACKEND.GNOME_NOTIFY] = "GNOME Notifications",
        [self.BACKEND.MACOS] = "macOS Notification Center",
        [self.BACKEND.WINDOWS] = "Windows Toast",
        [self.BACKEND.TERMINAL] = "Terminal (Fallback)",
    }
    return names[self._backend] or "Unknown"
end

--- 是否支持操作
---@return boolean
function XiYuanNotifyDesktop:_supports_actions()
    return self._backend == self.BACKEND.MACOS or self._backend == self.BACKEND.DUNST
end

--- 是否支持声音
---@return boolean
function XiYuanNotifyDesktop:_supports_sounds()
    return self._backend ~= self.BACKEND.TERMINAL
end

--- 播放通知声音
---@param sound_name string|nil
---@return boolean, string|nil
function XiYuanNotifyDesktop:play_sound(sound_name)
    local system = self:_detect_os()

    if system == "macos" then
        local sound = sound_name or "Pop"
        return self:_execute_command(
            string.format('afplay /System/Library/Sounds/%s.aiff &', sound)
        )
    elseif system == "windows" then
        return self:_execute_command(
            string.format('powershell -c "[System.Media.SystemSounds]::%s.Play()"', sound_name or "Asterisk")
        )
    else
        -- Linux
        if self:_command_exists("paplay") then
            return self:_execute_command(
                string.format('paplay /usr/share/sounds/gnome/default/stereo/dialog-information.ogg &')
            )
        elseif self:_command_exists("aplay") then
            return self:_execute_command(
                'aplay /usr/share/sounds/default/question.wav &>/dev/null &'
            )
        end
    end

    return false, "No sound playback available"
end

--- 获取未读计数图标
---@param count number
---@return string|nil
function XiYuanNotifyDesktop:get_badge_icon(count)
    if self._backend == self.BACKEND.MACOS then
        -- macOS 可以通过脚本设置 dock 图标
        if count > 0 then
            return self:_execute_command(
                string.format('dockutil --set /path/to/app --badge "%d" 2>/dev/null || true', count)
            )
        end
    end
    return nil
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanNotifyDesktop.new,
    BACKEND = XiYuanNotifyDesktop.BACKEND,
}
