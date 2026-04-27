--[[
    Cross-Platform UI Utilities
    跨平台UI工具模块

    Provides platform detection, capability queries, and cross-platform abstractions
    for the GUI system. Supports TUI, Web, and Desktop environments.

    提供平台检测、能力查询和跨平台抽象层，支持TUI、Web和桌面环境。

    Lua 5.5 Features:
    - Integer division (//) for floor division
    - Bitwise operators (&, |, ~, <<, >>)
    - table.create() for efficient table creation

    Author: Microbiosis (明微)
]]
local _M = {}
--============================================
-- 平台类型定义
-- Platform Type Definitions
--============================================
--[[
    Platform type constants
    平台类型常量
]]
_M.PlatformType = {
    TUI = "tui",           -- Terminal User Interface / 终端用户界面
    WEB = "web",           -- Web Browser Environment / Web 浏览器环境
    DESKTOP = "desktop",   -- Desktop Application / 桌面应用程序
    MOBILE = "mobile",     -- Mobile Application / 移动应用程序
    EMBEDDED = "embedded", -- Embedded System / 嵌入式系统
}
--============================================
-- 平台检测
-- Platform Detection
--============================================
-- Cached detection result
-- 缓存的检测结果
local cachedPlatform = nil
local cachedCapabilities = nil
--[[
    Detect current platform
    检测当前运行环境

    Detection priority:
    1. Environment variable (XYYUAN_UI_PLATFORM)
    2. Web environment indicators
    3. Mobile indicators
    4. TUI environment (terminal)
    5. Desktop environment (default)

    @return string 平台类型 / Platform type
]]
function _M.detectPlatform()
    -- Return cached result
    -- 返回缓存结果
    if cachedPlatform then
        return cachedPlatform
    end

    -- Priority 1: Environment variable override
    -- 优先级1: 环境变量覆盖
    local envPlatform = os.getenv("XYYUAN_UI_PLATFORM")
    if envPlatform then
        cachedPlatform = envPlatform:lower()
        return cachedPlatform
    end

    -- Priority 2: Web environment detection
    -- 优先级2: Web环境检测
    if _M._isWebEnvironment() then
        cachedPlatform = _M.PlatformType.WEB
        return cachedPlatform
    end

    -- Priority 3: Mobile environment detection
    -- 优先级3: 移动环境检测
    if _M._isMobileEnvironment() then
        cachedPlatform = _M.PlatformType.MOBILE
        return cachedPlatform
    end

    -- Priority 4: Terminal/TUI detection
    -- 优先级4: 终端/TUI检测
    if _M._isTerminalEnvironment() then
        cachedPlatform = _M.PlatformType.TUI
        return cachedPlatform
    end

    -- Priority 5: Desktop (default)
    -- 优先级5: 桌面（默认）
    cachedPlatform = _M.PlatformType.DESKTOP
    return cachedPlatform
end
--[[
    Internal: Check for Web environment indicators
    内部: 检查Web环境标识
    @return boolean
]]
function _M._isWebEnvironment()
    -- HTTP-related environment variables
    -- HTTP相关环境变量
    if os.getenv("HTTP_HOST") or os.getenv("REQUEST_METHOD") then
        return true
    end

    -- Browser environment indicators
    -- 浏览器环境标识
    if os.getenv("BROWSER") == "true" then
        return true
    end

    return false
end
--[[
    Internal: Check for mobile environment indicators
    内部: 检查移动环境标识
    @return boolean
]]
function _M._isMobileEnvironment()
    -- Mobile platform indicators
    -- 移动平台标识
    local platform = os.getenv("PLATFORM")
    if platform then
        local lower = platform:lower()
        if lower:find("ios") or lower:find("android") then
            return true
        end
    end

    return false
end
--[[
    Internal: Check for terminal/TUI environment
    内部: 检查终端/TUI环境
    @return boolean
]]
function _M._isTerminalEnvironment()
    local term = os.getenv("TERM")

    -- No terminal type defined
    -- 未定义终端类型
    if not term or term == "" or term == "dumb" then
        return false
    end

    -- Check for terminal emulators
    -- 检查终端模拟器
    local termLower = term:lower()
    local terminalIndicators = {
        "xterm", "xterm-", "linux", "vt100", "vt220",
        "screen", "tmux", "rxvt", "konsole", "gnome",
        "putty", "mintty", "cygwin", "msys"
    }

    for _, indicator in ipairs(terminalIndicators) do
        if termLower:find(indicator, 1, true) then
            -- Found terminal indicator, check if GUI is available
            -- 找到终端标识，检查是否有GUI
            if not os.getenv("DISPLAY") and not os.getenv("WAYLAND_DISPLAY") then
                return true
            end
            -- Even with GUI, still check for specific TUI mode
            if os.getenv("XYYUAN_FORCE_TUI") == "1" then
                return true
            end
            break
        end
    end

    return false
end
--============================================
-- 平台类型快捷方法
-- Platform Type Shortcut Methods
--============================================
--[[
    Get current platform
    获取当前平台
    @return string 平台类型 / Platform type
]]
function _M.getPlatform()
    return _M.detectPlatform()
end
--[[
    Check if current platform is TUI
    检查当前是否为TUI环境
    @return boolean
]]
function _M.isTUI()
    return _M.detectPlatform() == _M.PlatformType.TUI
end
--[[
    Check if current platform is Web
    检查当前是否为Web环境
    @return boolean
]]
function _M.isWeb()
    return _M.detectPlatform() == _M.PlatformType.WEB
end
--[[
    Check if current platform is Desktop
    检查当前是否为桌面环境
    @return boolean
]]
function _M.isDesktop()
    return _M.detectPlatform() == _M.PlatformType.DESKTOP
end
--[[
    Check if current platform is Mobile
    检查当前是否为移动环境
    @return boolean
]]
function _M.isMobile()
    return _M.detectPlatform() == _M.PlatformType.MOBILE
end
--[[
    Check if current platform is Embedded
    检查当前是否为嵌入式环境
    @return boolean
]]
function _M.isEmbedded()
    return _M.detectPlatform() == _M.PlatformType.EMBEDDED
end
--[[
    Check if platform is a specific type
    检查平台是否为指定类型

    @param platformType string 平台类型 / Platform type
    @return boolean
]]
function _M.isPlatform(platformType)
    return _M.detectPlatform() == platformType
end
--============================================
-- 平台能力定义
-- Platform Capabilities
--============================================
--[[
    Platform capabilities table
    平台能力表

    Defines what features each platform supports.
    定义每个平台支持的特性。
]]
_M.Capabilities = {
    [_M.PlatformType.TUI] = {
        -- Input capabilities / 输入能力
        touch = false,           -- No touch support / 不支持触摸
        multiTouch = false,      -- No multi-touch / 不支持多点触摸
        mouse = true,            -- Mouse support / 支持鼠标
        keyboard = true,         -- Keyboard support / 支持键盘
        gamepad = false,         -- No gamepad / 不支持游戏手柄

        -- Window capabilities / 窗口能力
        multiWindow = false,     -- No multiple windows / 不支持多窗口
        windowLayers = false,    -- No window layering / 不支持窗口层叠
        transparency = false,    -- No transparency / 不支持透明
        shadows = false,         -- No shadows / 不支持阴影
        roundedCorners = false,   -- No rounded corners / 不支持圆角

        -- Visual capabilities / 视觉能力
        animations = false,      -- No animations / 不支持动画
        gradients = false,       -- No gradients / 不支持渐变
        blur = false,            -- No blur effects / 不支持模糊效果

        -- System capabilities / 系统能力
        clipboard = true,        -- Clipboard access / 支持剪贴板
        notifications = false,   -- No notifications / 不支持通知
        dragDrop = false,        -- No drag and drop / 不支持拖放
        fullscreen = true,       -- Fullscreen support / 支持全屏
        systemTray = false,      -- No system tray / 不支持系统托盘

        -- File system / 文件系统
        fileDialogs = true,      -- Native file dialogs / 支持原生文件对话框
        fileWatch = false,       -- No file watching / 不支持文件监视

        -- Network / 网络
        webSockets = true,       -- WebSocket support / 支持WebSocket

        -- UI layout / UI布局
        flexbox = false,         -- No flexbox / 不支持弹性盒子
        grid = false,            -- No grid layout / 不支持网格布局
        absolute = true,         -- Absolute positioning / 支持绝对定位
    },

    [_M.PlatformType.WEB] = {
        -- Input capabilities / 输入能力
        touch = true,            -- Touch support (varies by device) / 支持触摸
        multiTouch = true,       -- Multi-touch support / 支持多点触摸
        mouse = true,            -- Mouse support / 支持鼠标
        keyboard = true,         -- Keyboard support / 支持键盘
        gamepad = true,          -- Gamepad API support / 支持游戏手柄API

        -- Window capabilities / 窗口能力
        multiWindow = true,      -- Multiple windows/tabs / 支持多窗口/标签
        windowLayers = true,     -- Z-index layering / 支持Z轴层叠
        transparency = true,      -- CSS transparency / 支持透明度
        shadows = true,          -- CSS shadows / 支持阴影
        roundedCorners = true,    -- Border radius / 支持圆角

        -- Visual capabilities / 视觉能力
        animations = true,        -- CSS/JS animations / 支持动画
        gradients = true,         -- CSS gradients / 支持渐变
        blur = true,             -- CSS blur filter / 支持模糊

        -- System capabilities / 系统能力
        clipboard = true,        -- Clipboard API / 支持剪贴板API
        notifications = true,    -- Web Notifications / 支持通知
        dragDrop = true,         -- HTML5 Drag and Drop / 支持拖放
        fullscreen = true,       -- Fullscreen API / 支持全屏API
        systemTray = false,       -- No system tray / 不支持系统托盘

        -- File system / 文件系统
        fileDialogs = true,      -- File input API / 支持文件输入API
        fileWatch = false,       -- Limited file watching / 有限的文件监视

        -- Network / 网络
        webSockets = true,       -- WebSocket support / 支持WebSocket

        -- UI layout / UI布局
        flexbox = true,          -- Flexbox support / 支持弹性盒子
        grid = true,             -- CSS Grid support / 支持网格布局
        absolute = true,         -- Absolute positioning / 支持绝对定位
    },

    [_M.PlatformType.DESKTOP] = {
        -- Input capabilities / 输入能力
        touch = false,           -- Typically no touch / 通常无触摸
        multiTouch = false,      -- Typically no multi-touch / 通常无多点触摸
        mouse = true,            -- Mouse support / 支持鼠标
        keyboard = true,         -- Keyboard support / 支持键盘
        gamepad = true,          -- Gamepad support / 支持游戏手柄

        -- Window capabilities / 窗口能力
        multiWindow = true,      -- Multiple windows / 支持多窗口
        windowLayers = true,     -- Window stacking / 支持窗口层叠
        transparency = true,     -- Window transparency / 支持窗口透明
        shadows = true,          -- Window shadows / 支持窗口阴影
        roundedCorners = true,   -- Rounded windows / 支持圆角窗口

        -- Visual capabilities / 视觉能力
        animations = true,        -- Smooth animations / 支持平滑动画
        gradients = true,         -- Gradient rendering / 支持渐变渲染
        blur = true,             -- Blur effects / 支持模糊效果

        -- System capabilities / 系统能力
        clipboard = true,        -- System clipboard / 支持系统剪贴板
        notifications = true,    -- System notifications / 支持系统通知
        dragDrop = true,         -- System drag and drop / 支持系统拖放
        fullscreen = true,       -- Fullscreen mode / 支持全屏模式
        systemTray = true,       -- System tray / 支持系统托盘

        -- File system / 文件系统
        fileDialogs = true,      -- Native file dialogs / 支持原生文件对话框
        fileWatch = true,        -- File system watching / 支持文件监视

        -- Network / 网络
        webSockets = true,       -- WebSocket support / 支持WebSocket

        -- UI layout / UI布局
        flexbox = true,          -- Flexbox layout / 支持弹性盒子
        grid = true,             -- Grid layout / 支持网格布局
        absolute = true,         -- Absolute positioning / 支持绝对定位
    },

    [_M.PlatformType.MOBILE] = {
        -- Input capabilities / 输入能力
        touch = true,            -- Primary touch input / 主要触摸输入
        multiTouch = true,       -- Multi-touch gestures / 支持多点触摸
        mouse = false,           -- Limited mouse support / 有限的鼠标支持
        keyboard = true,         -- Virtual keyboard / 支持虚拟键盘
        gamepad = false,         -- Limited gamepad / 有限的游戏手柄

        -- Window capabilities / 窗口能力
        multiWindow = false,     -- Single window / 单窗口
        windowLayers = false,    -- No layering / 无层叠
        transparency = false,    -- Limited transparency / 有限的透明
        shadows = false,         -- Limited shadows / 有限的阴影
        roundedCorners = true,   -- Rounded corners / 支持圆角

        -- Visual capabilities / 视觉能力
        animations = true,        -- Hardware accelerated / 支持硬件加速动画
        gradients = true,         -- Gradient rendering / 支持渐变渲染
        blur = false,            -- Limited blur / 有限的模糊

        -- System capabilities / 系统能力
        clipboard = true,        -- Clipboard access / 支持剪贴板
        notifications = true,    -- Push notifications / 支持推送通知
        dragDrop = false,        -- Limited drag / 有限的拖放
        fullscreen = true,       -- Immersive mode / 支持沉浸模式
        systemTray = false,      -- No system tray / 不支持系统托盘

        -- File system / 文件系统
        fileDialogs = true,      -- Native file pickers / 支持原生文件选择
        fileWatch = false,       -- No file watching / 不支持文件监视

        -- Network / 网络
        webSockets = true,       -- WebSocket support / 支持WebSocket

        -- UI layout / UI布局
        flexbox = true,          -- Flexbox layout / 支持弹性盒子
        grid = true,             -- Grid layout / 支持网格布局
        absolute = true,         -- Absolute positioning / 支持绝对定位
    },

    [_M.PlatformType.EMBEDDED] = {
        -- Input capabilities / 输入能力
        touch = false,           -- Varies by device / 因设备而异
        multiTouch = false,      -- No multi-touch / 无多点触摸
        mouse = false,           -- May not have mouse / 可能无鼠标
        keyboard = true,        -- May have limited keyboard / 可能有限键盘
        gamepad = false,         -- No gamepad / 无游戏手柄

        -- Window capabilities / 窗口能力
        multiWindow = false,     -- Single window / 单窗口
        windowLayers = false,    -- No layering / 无层叠
        transparency = false,    -- No transparency / 无透明
        shadows = false,         -- No shadows / 无阴影
        roundedCorners = false,   -- No rounded corners / 无圆角

        -- Visual capabilities / 视觉能力
        animations = false,      -- Limited animations / 有限的动画
        gradients = false,       -- No gradients / 无渐变
        blur = false,            -- No blur / 无模糊

        -- System capabilities / 系统能力
        clipboard = false,       -- No clipboard / 无剪贴板
        notifications = false,   -- No notifications / 无通知
        dragDrop = false,        -- No drag and drop / 无拖放
        fullscreen = false,      -- No fullscreen / 无全屏
        systemTray = false,      -- No system tray / 无系统托盘

        -- File system / 文件系统
        fileDialogs = false,    -- No file dialogs / 无文件对话框
        fileWatch = false,       -- No file watching / 无文件监视

        -- Network / 网络
        webSockets = false,     -- Limited networking / 有限的网络

        -- UI layout / UI布局
        flexbox = false,          -- No flexbox / 无弹性盒子
        grid = false,             -- No grid / 无网格
        absolute = true,         -- Absolute positioning / 支持绝对定位
    },
}
--============================================
-- 能力查询方法
-- Capability Query Methods
--============================================
--[[
    Get all capabilities for current platform
    获取当前平台的所有能力
    @return table 能力表 / Capabilities table
]]
function _M.getCapabilities()
    local platform = _M.detectPlatform()

    if cachedCapabilities then
        return cachedCapabilities
    end

    cachedCapabilities = _M.Capabilities[platform] or {}
    return cachedCapabilities
end
--[[
    Check if current platform has a specific capability
    检查当前平台是否有特定能力

    @param capability string 能力名称 / Capability name
    @return boolean
]]
function _M.hasCapability(capability)
    local caps = _M.getCapabilities()
    return caps[capability] == true
end
--[[
    Check if platform supports touch input
    检查平台是否支持触摸输入
    @return boolean
]]
function _M.supportsTouch()
    return _M.hasCapability("touch")
end
--[[
    Check if platform supports multi-touch
    检查平台是否支持多点触摸
    @return boolean
]]
function _M.supportsMultiTouch()
    return _M.hasCapability("multiTouch")
end
--[[
    Check if platform supports mouse input
    检查平台是否支持鼠标输入
    @return boolean
]]
function _M.supportsMouse()
    return _M.hasCapability("mouse")
end
--[[
    Check if platform supports keyboard input
    检查平台是否支持键盘输入
    @return boolean
]]
function _M.supportsKeyboard()
    return _M.hasCapability("keyboard")
end
--[[
    Check if platform supports multiple windows
    检查平台是否支持多窗口
    @return boolean
]]
function _M.supportsMultiWindow()
    return _M.hasCapability("multiWindow")
end
--[[
    Check if platform supports window layering (z-index)
    检查平台是否支持窗口层叠
    @return boolean
]]
function _M.supportsWindowLayers()
    return _M.hasCapability("windowLayers")
end
--[[
    Check if platform supports window transparency
    检查平台是否支持窗口透明
    @return boolean
]]
function _M.supportsTransparency()
    return _M.hasCapability("transparency")
end
--[[
    Check if platform supports window shadows
    检查平台是否支持窗口阴影
    @return boolean
]]
function _M.supportsShadows()
    return _M.hasCapability("shadows")
end
--[[
    Check if platform supports animations
    检查平台是否支持动画
    @return boolean
]]
function _M.supportsAnimations()
    return _M.hasCapability("animations")
end
--[[
    Check if platform supports gradients
    检查平台是否支持渐变
    @return boolean
]]
function _M.supportsGradients()
    return _M.hasCapability("gradients")
end
--[[
    Check if platform supports clipboard access
    检查平台是否支持剪贴板访问
    @return boolean
]]
function _M.supportsClipboard()
    return _M.hasCapability("clipboard")
end
--[[
    Check if platform supports system notifications
    检查平台是否支持系统通知
    @return boolean
]]
function _M.supportsNotifications()
    return _M.hasCapability("notifications")
end
--[[
    Check if platform supports drag and drop
    检查平台是否支持拖放
    @return boolean
]]
function _M.supportsDragDrop()
    return _M.hasCapability("dragDrop")
end
--[[
    Check if platform supports fullscreen mode
    检查平台是否支持全屏模式
    @return boolean
]]
function _M.supportsFullscreen()
    return _M.hasCapability("fullscreen")
end
--[[
    Check if platform supports system tray
    检查平台是否支持系统托盘
    @return boolean
]]
function _M.supportsSystemTray()
    return _M.hasCapability("systemTray")
end
--[[
    Check if platform supports native file dialogs
    检查平台是否支持原生文件对话框
    @return boolean
]]
function _M.supportsFileDialogs()
    return _M.hasCapability("fileDialogs")
end
--[[
    Check if platform supports flexbox layout
    检查平台是否支持弹性盒子布局
    @return boolean
]]
function _M.supportsFlexbox()
    return _M.hasCapability("flexbox")
end
--[[
    Check if platform supports grid layout
    检查平台是否支持网格布局
    @return boolean
]]
function _M.supportsGrid()
    return _M.hasCapability("grid")
end
--============================================
-- 布局模式方法
-- Layout Mode Methods
--============================================
--[[
    Get the preferred layout mode for current platform
    获取当前平台的首选布局模式

    @return string 布局模式 / Layout mode
        - "layered": 窗口层叠模式（桌面/Web）
        - "panel": 面板区域模式（TUI/移动端）
        - "single": 单窗口模式（嵌入式）
]]
function _M.getLayoutMode()
    if _M.isTUI() or _M.isMobile() then
        return "panel"
    elseif _M.isDesktop() or _M.isWeb() then
        return "layered"
    else
        return "single"
    end
end
--[[
    Check if should use panel-based layout
    检查是否应使用基于面板的布局

    @return boolean
]]
function _M.usePanelLayout()
    return _M.getLayoutMode() == "panel"
end
--[[
    Check if should use layered window layout
    检查是否应使用层叠窗口布局

    @return boolean
]]
function _M.useLayeredLayout()
    return _M.getLayoutMode() == "layered"
end
--[[
    Check if should use single window layout
    检查是否应使用单窗口布局

    @return boolean
]]
function _M.useSingleLayout()
    return _M.getLayoutMode() == "single"
end
--============================================
-- 输入模式方法
-- Input Mode Methods
--============================================
--[[
    Get the primary input mode for current platform
    获取当前平台的主要输入模式

    @return string 输入模式 / Input mode
        - "touch": 触摸为主
        - "mouse": 鼠标为主
        - "keyboard": 键盘为主
        - "pointer": 通用指针
]]
function _M.getPrimaryInputMode()
    if _M.isMobile() or _M.isTUI() then
        return "pointer"
    elseif _M.isDesktop() then
        return "mouse"
    elseif _M.isWeb() then
        -- Web can be either, prefer mouse for desktop-like experience
        -- Web 可以是任一，桌面体验优先鼠标
        return "mouse"
    else
        return "keyboard"
    end
end
--[[
    Check if mouse simulation is needed for touch events
    检查触摸事件是否需要鼠标模拟

    This is typically true on desktop platforms
    that want to receive touch-like events from mouse input.

    @return boolean
]]
function _M.needsMouseSimulation()
    return _M.isDesktop() or (_M.isWeb() and not _M._hasTouchScreen())
end
--[[
    Internal: Check if device has touch screen
    内部: 检查设备是否有触摸屏
    @return boolean
]]
function _M._hasTouchScreen()
    -- This would typically be detected via JavaScript on web
    -- or system calls on desktop
    -- 這通常通過 Web 上的 JavaScript 或桌面上的系統調用檢測
    return false
end
--============================================
-- 平台适配辅助函数
-- Platform Adaptation Helpers
--============================================
--[[
    Get platform-specific default values
    获取平台特定的默认值

    @param key string 配置键 / Configuration key
    @param defaultValue any 默认值 / Default value
    @return any 平台适配后的值 / Adapted value
]]
function _M.getPlatformDefault(key, defaultValue)
    local platform = _M.detectPlatform()
    local defaults = {
        -- Animation durations (ms) / 动画持续时间
        animationDuration = {
            [_M.PlatformType.TUI] = 0,
            [_M.PlatformType.WEB] = 300,
            [_M.PlatformType.DESKTOP] = 200,
            [_M.PlatformType.MOBILE] = 250,
            [_M.PlatformType.EMBEDDED] = 0,
        },

        -- Window minimum sizes / 窗口最小尺寸
        minWindowWidth = {
            [_M.PlatformType.TUI] = 20,
            [_M.PlatformType.WEB] = 200,
            [_M.PlatformType.DESKTOP] = 100,
            [_M.PlatformType.MOBILE] = 0,
            [_M.PlatformType.EMBEDDED] = 0,
        },
        minWindowHeight = {
            [_M.PlatformType.TUI] = 10,
            [_M.PlatformType.WEB] = 150,
            [_M.PlatformType.DESKTOP] = 80,
            [_M.PlatformType.MOBILE] = 0,
            [_M.PlatformType.EMBEDDED] = 0,
        },

        -- Touch thresholds / 触摸阈值
        touchSlop = {
            [_M.PlatformType.TUI] = 0,
            [_M.PlatformType.WEB] = 8,
            [_M.PlatformType.DESKTOP] = 0,
            [_M.PlatformType.MOBILE] = 10,
            [_M.PlatformType.EMBEDDED] = 0,
        },

        -- Font sizes / 字体大小
        defaultFontSize = {
            [_M.PlatformType.TUI] = 14,
            [_M.PlatformType.WEB] = 16,
            [_M.PlatformType.DESKTOP] = 14,
            [_M.PlatformType.MOBILE] = 16,
            [_M.PlatformType.EMBEDDED] = 12,
        },
    }

    local category = defaults[key]
    if category then
        return category[platform] or defaultValue
    end

    return defaultValue
end
--[[
    Adapt configuration for current platform
    为当前平台适配配置

    @param config table 基础配置 / Base configuration
    @return table 适配后的配置 / Adapted configuration
]]
function _M.adaptConfig(base_config)
    local config = base_config or {}

    local adapted = {}

    -- Copy all config values
    -- 复制所有配置值
    for k, v in pairs(config) do
        adapted[k] = v
    end

    -- Apply platform-specific defaults for missing values
    -- 为缺失的值应用平台特定默认值
    adapted.animationDuration = adapted.animationDuration
        or _M.getPlatformDefault("animationDuration", 200)
    adapted.minWidth = adapted.minWidth
        or _M.getPlatformDefault("minWindowWidth", 100)
    adapted.minHeight = adapted.minHeight
        or _M.getPlatformDefault("minWindowHeight", 80)
    adapted.touchSlop = adapted.touchSlop
        or _M.getPlatformDefault("touchSlop", 8)
    adapted.fontSize = adapted.fontSize
        or _M.getPlatformDefault("defaultFontSize", 14)

    -- Platform-specific flags
    -- 平台特定的标志
    if _M.isTUI() then
        adapted.flags = adapted.flags or {}
        adapted.flags.movable = adapted.flags.movable or false
        adapted.flags.resizable = adapted.flags.resizable or false
    end

    -- Mark as adapted
    -- 标记为已适配
    adapted._platformAdapted = true
    adapted._platform = _M.detectPlatform()

    return adapted
end
--============================================
-- 缓存管理
-- Cache Management
--============================================
--[[
    Reset all cached values
    重置所有缓存值

    Useful for testing or when platform changes dynamically.
    用于测试或平台动态变化的场景。
]]
function _M.resetCache()
    cachedPlatform = nil
    cachedCapabilities = nil
end
--[[
    Force platform detection to run again
    强制重新运行平台检测

    @return string 新检测到的平台类型 / Newly detected platform type
]]
function _M.forceRedetect()
    cachedPlatform = nil
    cachedCapabilities = nil
    return _M.detectPlatform()
end
--============================================
-- 导出模块
-- Export Module
--============================================
return _M
